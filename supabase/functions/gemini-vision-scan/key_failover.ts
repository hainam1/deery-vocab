import {
  fetchGeminiModelChain,
  GeminiChainError,
  type GeminiChainResult,
  GeminiCircuitOpenError,
  type GeminiHealthStore,
} from "./gemini_client.ts";

type EnvironmentReader = (name: string) => string | undefined;
type ChainOptions = Parameters<typeof fetchGeminiModelChain>[0];

export interface KeyFailoverOptions
  extends Omit<ChainOptions, "apiKey" | "maxAttempts"> {
  readonly apiKeys: readonly string[];
  readonly now?: () => number;
}

// The app stops waiting after 90 seconds, and one request may take 35.
const MAX_SCAN_MS = 80_000;
const MAX_REQUEST_MS = 35_000;

/** The main key first, then the spare ones that are set. */
export function resolveScanApiKeys(readEnv: EnvironmentReader): string[] {
  const keys = ["GEMINI_API_KEY", "GEMINI_API_KEY_2", "GEMINI_API_KEY_3"]
    .map((name) => readEnv(name)?.trim() ?? "");
  // Without a main key the setup is incomplete, and that must stay visible.
  return keys[0] ? [...new Set(keys.filter(Boolean))] : [];
}

/** A refused key, no credit left, too many requests, or a broken service. */
function isKeyOrServiceFailure(status: number): boolean {
  return [401, 402, 403, 408, 429].includes(status) || status >= 500;
}

/** Each key has its own breaker, so a dead key never blocks a working one. */
function healthStoreForKey(
  store: GeminiHealthStore | undefined,
  index: number,
): GeminiHealthStore | undefined {
  if (!store || index === 0) return store;
  const name = (model: string) => `${model}#key${index + 1}`;
  const { acquireAttempt, recordQuotaError } = store;
  return {
    getModelHealth: (models) => store.getModelHealth(models.map(name)),
    acquireAttempt: acquireAttempt &&
      ((model) => acquireAttempt.call(store, name(model))),
    recordSuccess: (model, token) => store.recordSuccess(name(model), token),
    recordSystemFailure: (model, token) =>
      store.recordSystemFailure(name(model), token),
    recordQuotaError: recordQuotaError &&
      ((model, kind, token) =>
        recordQuotaError.call(store, name(model), kind, token)),
  };
}

/**
 * Scans with the first key and moves on to the next one when that key is over
 * its limit, refused, or its service fails. While a spare key is left, a key is
 * asked once for each model and never waited for. The last key keeps the usual
 * retry. No request starts that could end after the app has stopped waiting.
 */
export async function fetchWithSpareKeys(
  options: KeyFailoverOptions,
): Promise<GeminiChainResult> {
  const { apiKeys, now = Date.now, ...chain } = options;
  const startedAt = now();
  const requestsLeft = () =>
    Math.floor((MAX_SCAN_MS - (now() - startedAt)) / MAX_REQUEST_MS);
  const models = chain.modelPolicy.fallbackModel ? 2 : 1;
  const logger = options.logger ?? console;
  let earlierAttempts = 0;

  for (const [index, apiKey] of apiKeys.entries()) {
    const isLast = index === apiKeys.length - 1;
    let usable = true;
    let failure: string;
    try {
      const result = await fetchGeminiModelChain({
        ...chain,
        apiKey,
        healthStore: healthStoreForKey(options.healthStore, index),
        maxAttempts: Math.min(isLast ? 2 : models, Math.max(1, requestsLeft())),
        validateSuccessfulResponse: options.validateSuccessfulResponse &&
          (async (response) =>
            usable = await options.validateSuccessfulResponse!(response)),
      });
      const total = {
        ...result,
        upstreamAttempts: earlierAttempts + result.upstreamAttempts,
      };
      const { status, ok } = result.response;
      if (
        isLast || requestsLeft() < 1 ||
        // Two models saw nothing to name: a spare key would not either.
        (ok ? usable || result.modelsTried > 1 : !isKeyOrServiceFailure(status))
      ) {
        return total;
      }
      failure = ok ? "unusable_answer" : `status_${status}`;
      earlierAttempts = total.upstreamAttempts;
      await result.response.body?.cancel();
    } catch (error) {
      if (error instanceof GeminiCircuitOpenError) {
        const attempts = earlierAttempts + error.upstreamAttempts;
        if (isLast) {
          throw new GeminiCircuitOpenError(
            error.model,
            error.modelsTried,
            attempts,
            error.retryAfterSeconds,
          );
        }
        failure = "circuit_open";
        earlierAttempts = attempts;
      } else if (error instanceof GeminiChainError) {
        const attempts = earlierAttempts + error.upstreamAttempts;
        if (isLast || requestsLeft() < 1) {
          throw new GeminiChainError(
            error.kind,
            error.model,
            error.modelsTried,
            attempts,
            error.cause,
          );
        }
        failure = error.kind;
        earlierAttempts = attempts;
      } else {
        throw error;
      }
    }
    // The number of the key only: the key itself never reaches a log.
    logger.warn(
      "Scan key failover",
      JSON.stringify({
        scanId: options.scanId,
        fromKey: index + 1,
        toKey: index + 2,
        failure,
      }),
    );
  }
  throw new Error("No scan API key is configured");
}
