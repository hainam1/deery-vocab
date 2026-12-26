import type { EntitlementTier } from "../_shared/entitlements.ts";

/** The names on Vilao. The backup answers when the first model cannot. */
export const DEFAULT_SCAN_MODEL = "gem/gemini-3.6-flash";
export const DEFAULT_SCAN_FALLBACK_MODEL = "gemini-3.5-flash-lite";

export interface GeminiModelPolicy {
  readonly tier: EntitlementTier;
  readonly primaryModel: string;
  readonly fallbackModel: string | null;
}

export type GeminiModelFailure =
  | { readonly status: number }
  | { readonly kind: "network" | "timeout" };

type EnvironmentReader = (name: string) => string | undefined;

function readModel(
  readEnv: EnvironmentReader,
  name: string,
  fallback: string,
): string {
  return readEnv(name)?.trim() || fallback;
}

export function resolveModelPolicy(
  tier: EntitlementTier,
  readEnv: EnvironmentReader = (name) => Deno.env.get(name),
): GeminiModelPolicy {
  const primaryModel = readModel(readEnv, "GEMINI_MODEL", DEFAULT_SCAN_MODEL);
  const fallbackModel = readModel(
    readEnv,
    "GEMINI_FALLBACK_MODEL",
    DEFAULT_SCAN_FALLBACK_MODEL,
  );
  return {
    tier,
    primaryModel,
    fallbackModel: fallbackModel === primaryModel ? null : fallbackModel,
  };
}

// 403 and 404: the key does not offer the model. 429: the model is over its
// limit. A refused key (401) or no credit (402) stops every model of that key.
const FALLBACK_STATUSES = new Set([403, 404, 429, 500, 502, 503, 504]);

export function shouldFallbackModelFailure(
  policy: GeminiModelPolicy,
  failure: GeminiModelFailure,
): boolean {
  if (!policy.fallbackModel) return false;
  return "status" in failure
    ? FALLBACK_STATUSES.has(failure.status)
    : failure.kind === "network" || failure.kind === "timeout";
}

export function shouldRetryModelFailure(
  failure: GeminiModelFailure,
): boolean {
  return "status" in failure
    ? failure.status === 503
    : failure.kind === "network" || failure.kind === "timeout";
}
