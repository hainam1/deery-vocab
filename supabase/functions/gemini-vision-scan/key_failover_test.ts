import assert from "node:assert/strict";
import test from "node:test";

import {
  GeminiChainError,
  GeminiCircuitOpenError,
  type GeminiHealthStore,
} from "./gemini_client.ts";
import { fetchWithSpareKeys, resolveScanApiKeys } from "./key_failover.ts";

const MODEL = "gemini-3.5-flash-lite";
type Answer = (init?: RequestInit) => Promise<Response>;
const answer = (status: number, headers?: HeadersInit): Answer => () =>
  Promise.resolve(new Response("{}", { status, headers }));
const usable = answer(200);
const stalled: Answer = (init) =>
  new Promise((_, reject) =>
    init?.signal?.addEventListener("abort", () => reject(new Error("abort")))
  );

function setup(
  answers: Record<string, Answer[]>,
  extra: Partial<Parameters<typeof fetchWithSpareKeys>[0]> = {},
) {
  const calls: string[] = [];
  const logs: string[] = [];
  const sleeps: number[] = [];
  const scan = () =>
    fetchWithSpareKeys({
      apiKeys: Object.keys(answers),
      scanId: "scan",
      modelPolicy: { tier: "free", primaryModel: MODEL, fallbackModel: null },
      createRequestBody: (model) => ({ model }),
      openAiBaseUrl: "https://gateway.test/v1",
      attemptTimeoutMs: 5,
      sleep: (ms) => {
        sleeps.push(ms);
        return Promise.resolve();
      },
      logger: {
        warn: (...parts: unknown[]) => void logs.push(parts.join(" ")),
        error() {},
      },
      fetcher: (_input, init) => {
        const key = new Headers(init?.headers).get("authorization")!
          .replace("Bearer ", "");
        calls.push(key);
        return answers[key].shift()!(init);
      },
      ...extra,
    });
  return { calls, logs, sleeps, scan };
}

test("reads the main key, then the spare ones", () => {
  const read = (env: Record<string, string>) =>
    resolveScanApiKeys((name) => env[name]);
  assert.deepEqual(read({ GEMINI_API_KEY: " a " }), ["a"]);
  assert.deepEqual(
    read({ GEMINI_API_KEY: "a", GEMINI_API_KEY_2: "b", GEMINI_API_KEY_3: "a" }),
    ["a", "b"],
  );
  assert.deepEqual(read({ GEMINI_API_KEY_2: "b" }), []);
});

test("a working main key is the only one used", async () => {
  const { calls, scan } = setup({ first: [usable], second: [] });
  const result = await scan();
  assert.deepEqual([result.response.status, calls], [200, ["first"]]);
});

for (const status of [401, 402, 403, 429, 500, 502, 503, 504]) {
  test(`status ${status} on the main key moves to the spare key`, async () => {
    const { calls, logs, sleeps, scan } = setup({
      // A wait the service asks for is skipped while a spare key is left.
      first: [answer(status, { "retry-after": "4" })],
      second: [usable],
    });
    const result = await scan();
    assert.deepEqual(calls, ["first", "second"]);
    assert.deepEqual([result.response.status, result.upstreamAttempts], [
      200,
      2,
    ]);
    assert.deepEqual(sleeps, []);
    assert.equal(logs.some((line) => /first|second/.test(line)), false);
  });
}

test("a refused photo is not sent again with another key", async () => {
  const { calls, scan } = setup({ first: [answer(400)], second: [] });
  assert.equal((await scan()).response.status, 400);
  assert.deepEqual(calls, ["first"]);
});

test("an answer without words gets its second chance on the spare key", async () => {
  const verdicts = [false, true];
  const { calls, scan } = setup({ first: [usable], second: [usable] }, {
    validateSuccessfulResponse: () => Promise.resolve(verdicts.shift()!),
  });
  assert.equal((await scan()).upstreamAttempts, 2);
  assert.deepEqual(calls, ["first", "second"]);
});

test("after a timeout the spare key is asked only once", async () => {
  let clock = 0;
  const { calls, scan } = setup({ first: [stalled], second: [stalled] }, {
    now: () => clock,
    attemptTimeoutMs: 5,
    healthStore: {
      getModelHealth: () => Promise.resolve([]),
      recordSuccess: () => Promise.resolve(),
      recordSystemFailure: () => {
        clock += 35_000;
        return Promise.resolve();
      },
    },
  });
  await assert.rejects(
    scan(),
    (error: unknown) =>
      error instanceof GeminiChainError && error.kind === "timeout" &&
      error.upstreamAttempts === 2,
  );
  assert.deepEqual(calls, ["first", "second"]);
});

test("the answer of the last key counts when every key is busy", async () => {
  const { calls, scan } = setup({
    first: [answer(429)],
    second: [answer(503), answer(429)],
  });
  const result = await scan();
  assert.deepEqual(calls, ["first", "second", "second"]);
  assert.deepEqual([result.response.status, result.upstreamAttempts], [429, 3]);
});

const BACKUP = "gemini-backup";
function setupModels(
  answers: Record<string, Answer>,
  extra: Partial<Parameters<typeof fetchWithSpareKeys>[0]> = {},
) {
  const calls: string[] = [];
  const { scan } = setup({ first: [], second: [] }, {
    modelPolicy: { tier: "free", primaryModel: MODEL, fallbackModel: BACKUP },
    fetcher: (_input, init) => {
      const key = new Headers(init?.headers).get("authorization")!
        .replace("Bearer ", "");
      const call = `${key} ${
        JSON.parse(String(init?.body)).model === BACKUP ? "backup" : "main"
      }`;
      calls.push(call);
      return answers[call](init);
    },
    ...extra,
  });
  return { calls, scan };
}

for (const status of [403, 404, 429, 503]) {
  test(`status ${status} asks the backup model of the same key`, async () => {
    const { calls, scan } = setupModels({
      "first main": answer(status, { "retry-after": "4" }),
      "first backup": usable,
    });
    const result = await scan();
    assert.deepEqual([result.response.status, result.model], [200, BACKUP]);
    assert.deepEqual(calls, ["first main", "first backup"]);
  });
}

test("a key without credit hands both models to the spare key", async () => {
  const { calls, scan } = setupModels({
    "first main": answer(402),
    "second main": answer(403),
    "second backup": usable,
  });
  assert.equal((await scan()).response.status, 200);
  assert.deepEqual(calls, ["first main", "second main", "second backup"]);
});

test("a photo with nothing to name is not sent to the spare key", async () => {
  const { calls, scan } = setupModels(
    { "first main": usable, "first backup": usable },
    { validateSuccessfulResponse: () => Promise.resolve(false) },
  );
  assert.equal((await scan()).response.status, 200);
  assert.deepEqual(calls, ["first main", "first backup"]);
});

test("no request starts that would outlast the wait of the app", async () => {
  let clock = 0;
  const slow = (next: Answer): Answer => (init) => {
    clock += 35_000;
    return next(init);
  };
  const both = setupModels(
    { "first main": slow(stalled), "first backup": slow(stalled) },
    { now: () => clock },
  );
  await assert.rejects(both.scan(), GeminiChainError);
  assert.deepEqual(both.calls, ["first main", "first backup"]);

  clock = 0;
  const one = setupModels(
    {
      "first main": slow(stalled),
      "first backup": answer(402),
      "second main": slow(stalled),
    },
    { now: () => clock },
  );
  await assert.rejects(one.scan(), GeminiChainError);
  assert.deepEqual(one.calls, ["first main", "first backup", "second main"]);
});

test("each key has its own circuit breaker", async () => {
  const open = new Set([MODEL]);
  const failures: string[] = [];
  const healthStore: GeminiHealthStore = {
    getModelHealth: () => Promise.resolve([]),
    acquireAttempt: (name) =>
      Promise.resolve({
        allowed: !open.has(name),
        state: open.has(name) ? "open" : "healthy",
        probeToken: null,
        retryAfterSeconds: open.has(name) ? 30 : null,
      }),
    recordSuccess: () => Promise.resolve(),
    recordSystemFailure: (name) => {
      failures.push(name);
      return Promise.resolve();
    },
  };
  const first = setup({ first: [], second: [answer(502)] }, { healthStore });
  assert.equal((await first.scan()).response.status, 502);
  assert.deepEqual(first.calls, ["second"]);
  assert.deepEqual(failures, [`${MODEL}#key2`]);

  open.add(`${MODEL}#key2`);
  await assert.rejects(
    setup({ first: [], second: [] }, { healthStore }).scan(),
    GeminiCircuitOpenError,
  );
});
