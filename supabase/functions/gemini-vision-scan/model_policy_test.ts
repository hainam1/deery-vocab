import assert from "node:assert/strict";
import test from "node:test";

import {
  resolveModelPolicy,
  shouldFallbackModelFailure,
  shouldRetryModelFailure,
} from "./model_policy.ts";

const noSecrets = () => undefined;

const MAIN = "gem/gemini-3.6-flash";
const BACKUP = "gemini-3.5-flash-lite";

test("Free and Pro use 3.6 Flash, with 3.5 Flash Lite as backup", () => {
  for (const tier of ["free", "pro"] as const) {
    assert.deepEqual(resolveModelPolicy(tier, noSecrets), {
      tier,
      primaryModel: MAIN,
      fallbackModel: BACKUP,
    });
  }
});

test("reads model names only from server environment", () => {
  const read = (env: Record<string, string>) => {
    const { primaryModel, fallbackModel } = resolveModelPolicy(
      "free",
      (name) => env[name],
    );
    return [primaryModel, fallbackModel];
  };
  assert.deepEqual(read({ GEMINI_MODEL: "custom" }), ["custom", BACKUP]);
  assert.deepEqual(read({ GEMINI_FALLBACK_MODEL: "other" }), [MAIN, "other"]);
  assert.deepEqual(read({ GEMINI_MODEL: BACKUP }), [BACKUP, null]);
});

test("the backup answers for a missing, busy or broken model only", () => {
  const policy = resolveModelPolicy("free", noSecrets);
  for (const status of [403, 404, 429, 500, 502, 503, 504]) {
    assert.equal(shouldFallbackModelFailure(policy, { status }), true);
  }
  for (const status of [400, 401, 402, 413, 422]) {
    assert.equal(shouldFallbackModelFailure(policy, { status }), false);
  }
  assert.equal(shouldFallbackModelFailure(policy, { kind: "network" }), true);
  assert.equal(shouldFallbackModelFailure(policy, { kind: "timeout" }), true);
  assert.equal(
    shouldFallbackModelFailure({ ...policy, fallbackModel: null }, {
      status: 503,
    }),
    false,
  );
});

test("only 503 and network failures get one same-model retry", () => {
  assert.equal(shouldRetryModelFailure({ status: 503 }), true);
  assert.equal(shouldRetryModelFailure({ kind: "network" }), true);
  assert.equal(shouldRetryModelFailure({ kind: "timeout" }), true);

  for (const status of [400, 401, 403, 422, 429, 500, 502, 504]) {
    assert.equal(shouldRetryModelFailure({ status }), false);
  }
});
