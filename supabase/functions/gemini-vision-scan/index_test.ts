import assert from "node:assert/strict";
import test, { mock } from "node:test";

test("scan handler preserves Vilao, auth, ledger replay and token accounting", async () => {
  const env = new Map([
    ["SUPABASE_URL", "https://scan-test.invalid"],
    ["SUPABASE_ANON_KEY", "fixture-public-key"],
    ["SUPABASE_PUBLISHABLE_KEY", "fixture-public-key"],
    ["SUPABASE_SERVICE_ROLE_KEY", "fixture-service-key"],
    ["GEMINI_API_KEY", "fixture-vilao-key"],
    ["GEMINI_BASE_URL", "https://api.vilao.ai/v1"],
    ["GEMINI_API_BASE_URL", ""],
    ["GEMINI_MODEL", ""],
    ["GEMINI_HIERARCHY_RANKING_ENABLED", "false"],
    ["GEMINI_CIRCUIT_FAILURE_THRESHOLD", "3"],
    ["GEMINI_CIRCUIT_COOLDOWN_SECONDS", "60"],
    ["GEMINI_CIRCUIT_HALF_OPEN_LEASE_SECONDS", "45"],
  ]);
  const savedEnv = new Map(
    [...env.keys()].map((key) => [key, Deno.env.get(key)]),
  );
  const previousRuntime = Object.getOwnPropertyDescriptor(
    globalThis,
    "EdgeRuntime",
  );
  const tasks: Promise<unknown>[] = [];
  const calls: string[] = [];
  const unexpectedCalls: string[] = [];
  const prompts: string[] = [];
  let handler: ((request: Request) => Promise<Response>) | undefined;
  let tier: "free" | "pro" = "free";
  let cachedResult: unknown = null;
  const queuedGatewayContents: string[] = [];
  const completions: Record<string, unknown>[] = [];
  const previousServe = Object.getOwnPropertyDescriptor(Deno, "serve");
  Object.defineProperty(Deno, "serve", {
    configurable: true,
    value: (callback: (request: Request) => Promise<Response>) => {
      handler = callback;
    },
  });
  const fetchMock = mock.method(
    globalThis,
    "fetch",
    (input: string | URL | Request, init?: RequestInit) => {
      const url = new URL(String(input));
      calls.push(url.hostname + url.pathname);
      if (url.hostname === "api.vilao.ai") {
        assert.equal(url.pathname, "/v1/chat/completions");
        assert.equal(
          new Headers(init?.headers).get("authorization"),
          "Bearer fixture-vilao-key",
        );
        const body = JSON.parse(String(init?.body));
        // The backup model is only asked for a second chance.
        assert.ok(
          ["gem/gemini-3.6-flash", "gemini-3.5-flash-lite"].includes(
            body.model,
          ),
        );
        prompts.push(body.messages[0].content[0].text);
        assert.match(prompts.at(-1)!, /schema_version/);
        const content = queuedGatewayContents.shift() ?? JSON.stringify({
          schema_version: 2,
          words: [{
            number: 1,
            id: "d1",
            kind: "object",
            parent_id: null,
            english: "cup",
            ipa: "/kʌp/",
            vietnamese: "cái cốc",
            box_2d: [100, 100, 700, 700],
          }],
        });
        return Promise.resolve(Response.json({
          choices: [{
            finish_reason: "stop",
            message: {
              content: "```json\n" + content + "\n```",
            },
          }],
          usage: { prompt_tokens: 12, completion_tokens: 8, total_tokens: 20 },
        }));
      }
      assert.equal(url.hostname, "scan-test.invalid");
      if (url.pathname === "/auth/v1/user") {
        return Promise.resolve(
          Response.json({ id: "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa" }),
        );
      }
      if (url.pathname === "/rest/v1/subscriptions") {
        return Promise.resolve(Response.json(
          tier === "free" ? [] : [{
            plan_type: "capy_pro_monthly",
            end_date: "2099-01-01T00:00:00Z",
          }],
        ));
      }
      if (url.pathname.endsWith("/reserve_ai_scan_request")) {
        return Promise.resolve(Response.json([{
          decision: cachedResult ? "replay" : "reserved",
          attempt_count: 0,
          result_json: cachedResult,
          model_used: null,
          service_tier: tier,
          input_token_count: 0,
          output_token_count: 0,
          total_token_count: 0,
        }]));
      }
      if (url.pathname.endsWith("/acquire_gemini_model_attempt")) {
        return Promise.resolve(Response.json([{
          allowed: true,
          circuit_state: "healthy",
          probe_token: null,
          retry_after_seconds: null,
        }]));
      }
      if (url.pathname.endsWith("/record_gemini_model_outcome")) {
        return Promise
          .resolve(Response.json(null));
      }
      if (
        url.pathname === "/rest/v1/ai_scan_requests" && init?.method === "PATCH"
      ) {
        completions.push(JSON.parse(String(init.body)));
        return Promise.resolve(Response.json([{ id: "fixture-ledger" }]));
      }
      unexpectedCalls.push(url.pathname);
      return Promise.resolve(
        new Response("unexpected fixture request", { status: 500 }),
      );
    },
  );

  try {
    for (const [key, value] of env) Deno.env.set(key, value);
    Object.defineProperty(globalThis, "EdgeRuntime", {
      configurable: true,
      value: { waitUntil: (task: Promise<unknown>) => tasks.push(task) },
    });
    await import("./index.ts");
    assert.ok(handler);
    const request = (
      requestId: string,
      learningLanguage?: unknown,
      scanTopic?: unknown,
    ) =>
      new Request("https://scan-test.invalid/functions/v1/gemini-vision-scan", {
        method: "POST",
        headers: {
          authorization: "Bearer fixture-user-jwt",
          "content-type": "application/json",
        },
        body: JSON.stringify({
          image_base64: "/9j/",
          request_id: requestId,
          learning_language: learningLanguage,
          scan_topic: scanTopic,
        }),
      });
    for (tier of ["free", "pro"] as const) {
      const requestId = crypto.randomUUID();
      const response = await handler(request(requestId));
      assert.equal(response.status, 200);
      const body = await response.json();
      assert.equal(body.model_used, "gem/gemini-3.6-flash");
      assert.equal(body.service_tier, tier);
      assert.equal(body.request_id, requestId);
      assert.equal(body.schema_version, 2);
      assert.equal(body.words[0].word, "cup");
      assert.equal(body.words[0].meaning_vi, "cái cốc");
      assert.equal(body.words[0].english, undefined);
      assert.ok(body.words[0].box.w > 0);
      const completion = completions.at(-1);
      assert.equal(completion?.status, "succeeded");
      assert.equal(completion?.input_token_count, 12);
      assert.equal(completion?.output_token_count, 8);
      assert.equal(completion?.total_token_count, 20);
      assert.equal(completion?.attempt_count, 1);
      cachedResult = body;
      const beforeReplay = calls.filter((url) =>
        url.startsWith("api.vilao.ai")
      ).length;
      const replay = await handler(request(requestId));
      assert.equal(replay.headers.get("X-Idempotency-Replayed"), "true");
      assert.deepEqual(await replay.json(), body);
      assert.equal(
        calls.filter((url) => url.startsWith("api.vilao.ai")).length,
        beforeReplay,
      );
      cachedResult = null;
    }
    tier = "free";
    const emptyContent = JSON.stringify({ schema_version: 2, words: [] });
    queuedGatewayContents.push(emptyContent);
    const beforeRetry = calls.filter((url) =>
      url.startsWith("api.vilao.ai")
    ).length;
    const recovered = await handler(request(crypto.randomUUID()));
    assert.equal(recovered.status, 200);
    assert.equal((await recovered.json()).words[0].word, "cup");
    assert.equal(
      calls.filter((url) => url.startsWith("api.vilao.ai")).length -
        beforeRetry,
      2,
    );

    queuedGatewayContents.push(emptyContent, emptyContent);
    const emptyResult = await handler(request(crypto.randomUUID()));
    assert.equal(emptyResult.status, 422);
    assert.equal((await emptyResult.json()).error, "empty_response");
    assert.equal(completions.at(-1)?.status, "failed");
    assert.equal(completions.at(-1)?.error_code, "empty_response");

    const detection = (id: string, word: string, box: unknown) => ({
      number: 1,
      id,
      kind: "object",
      parent_id: null,
      word,
      phonetic: "/x/",
      meaning_vi: "nghĩa",
      box_2d: box,
    });
    // One unreadable detection must not cost the user the whole scan.
    queuedGatewayContents.push(JSON.stringify({
      schema_version: 2,
      words: [
        detection("d1", "laptop", [[127, 169, 824, 876]]),
        detection("d2", "pen", null),
        { ...detection("d3", "cup", [1, 1, 90, 90]), phonetic: null },
      ],
    }));
    const partial = await handler(request(crypto.randomUUID()));
    assert.equal(partial.status, 200);
    const partialBody = await partial.json();
    assert.deepEqual(
      partialBody.words.map((word: { word: string }) => word.word),
      ["laptop"],
    );
    assert.deepEqual(partialBody.words[0].box, {
      x: 434,
      y: 389,
      w: 177,
      h: 174,
    });
    // The whole object travels beside the reduced box older apps read.
    assert.deepEqual(partialBody.words[0].full_box, {
      x: 169,
      y: 127,
      w: 707,
      h: 697,
    });
    assert.equal("box_2d" in partialBody.words[0], false);
    assert.equal("point" in partialBody.words[0], false);

    // Missing hierarchy details cost nothing, and only a point on the object
    // itself is passed on.
    queuedGatewayContents.push(JSON.stringify({
      words: [
        {
          word: "lamp",
          phonetic: "/x/",
          meaning_vi: "nghĩa",
          box_2d: [100, 100, 300, 300],
          point: [120, 280],
        },
        { ...detection("d1", "desk", [400, 0, 1000, 1000]), point: [1, 1] },
      ],
    }));
    const loose = await handler(request(crypto.randomUUID()));
    assert.equal(loose.status, 200);
    const looseBody = await loose.json();
    assert.equal(looseBody.schema_version, 2);
    assert.deepEqual(
      looseBody.words.map((
        { word, number, kind, point }: Record<string, unknown>,
      ) => [word, number, kind, point]),
      [
        ["desk", 1, "object", undefined],
        ["lamp", 2, "unknown", { x: 280, y: 120 }],
      ],
    );
    assert.match(prompts.at(-1)!, /In `point`, return one spot \[y, x\]/);

    // Broken JSON from a finished answer is a one-off slip, so it is retried.
    queuedGatewayContents.push('{"schema_version":2,"words":[{"number":1,');
    const repaired = await handler(request(crypto.randomUUID()));
    assert.equal(repaired.status, 200);
    assert.equal((await repaired.json()).words[0].word, "cup");

    // A second broken answer keeps its precise error.
    queuedGatewayContents.push("{broken", "{broken");
    const broken = await handler(request(crypto.randomUUID()));
    assert.equal(broken.status, 422);
    assert.equal((await broken.json()).error, "truncated_response");

    // No readable detection at all is retried like an empty result.
    queuedGatewayContents.push(JSON.stringify({
      schema_version: 2,
      words: [detection("d1", "pen", null)],
    }));
    const retried = await handler(request(crypto.randomUUID()));
    assert.equal(retried.status, 200);
    assert.equal((await retried.json()).words[0].word, "cup");

    // The word follows the language being studied; the meaning stays Vietnamese.
    for (
      const [code, expected] of [
        [undefined, /accurate English name.*IPA/],
        ["vi", /accurate English name/],
        ["../x", /accurate English name/],
        ["ja", /accurate Japanese name.*romaji/],
        ["zh", /accurate Mandarin Chinese name.*Pinyin/],
      ] as const
    ) {
      await handler(request(crypto.randomUUID(), code));
      assert.match(prompts.at(-1)!, expected);
      assert.match(prompts.at(-1)!, /natural Vietnamese meaning/);
    }

    // A noun reaches the app with its article, and the helper field does not.
    const box = [100, 100, 500, 500];
    queuedGatewayContents.push(JSON.stringify({
      schema_version: 2,
      words: [{ ...detection("d1", "tasse", box), article: "die" }],
    }));
    const german = await handler(request(crypto.randomUUID(), "de"));
    const [tasse] = (await german.json()).words;
    assert.equal(tasse.word, "die Tasse");
    assert.equal("article" in tasse, false);

    // The chosen topic reaches the model, and its topics reach the app.
    queuedGatewayContents.push(JSON.stringify({
      schema_version: 2,
      words: [
        { ...detection("d1", "beef", box), topic: "food" },
        { ...detection("d2", "lime", box), topic: "nonsense" },
      ],
    }));
    const dish = await handler(request(crypto.randomUUID(), "en", "food"));
    const dishBody = await dish.json();
    assert.equal(dishBody.scan_topic, "food");
    assert.deepEqual(
      dishBody.words.map((item: { topic?: string }) => item.topic),
      ["food", undefined],
    );
    assert.match(prompts.at(-1)!, /The learner chose what to learn/);
    assert.doesNotMatch(prompts.at(-1)!, /must be that activity/);

    // Without one, or with one nobody knows, the scan decides by itself.
    for (const topic of [undefined, "../food"]) {
      const plain = await handler(request(crypto.randomUUID(), "en", topic));
      assert.equal("scan_topic" in await plain.json(), false);
      assert.match(prompts.at(-1)!, /First decide what the photo is mainly/);
      assert.match(prompts.at(-1)!, /must be that activity/);
    }

    // Words in the wrong script are dropped; the readable one stays.
    queuedGatewayContents.push(JSON.stringify({
      schema_version: 2,
      words: [detection("d1", "cup", box), detection("d2", "椅子", box)],
    }));
    const chinese = await handler(request(crypto.randomUUID(), "zh"));
    assert.deepEqual(
      (await chinese.json()).words.map((item: { word: string }) => item.word),
      ["椅子"],
    );

    const beforeUnauthorized = calls.length;
    const unauthorized = await handler(
      new Request("https://scan-test.invalid/", { method: "POST" }),
    );
    assert.equal(unauthorized.status, 401);
    assert.equal(calls.length, beforeUnauthorized);
    assert.deepEqual(unexpectedCalls, []);
    await Promise.all(tasks);
  } finally {
    fetchMock.mock.restore();
    if (previousServe) Object.defineProperty(Deno, "serve", previousServe);
    if (previousRuntime) {
      Object.defineProperty(globalThis, "EdgeRuntime", previousRuntime);
    } else Reflect.deleteProperty(globalThis, "EdgeRuntime");
    for (const [key, value] of savedEnv) {
      if (value === undefined) Deno.env.delete(key);
      else Deno.env.set(key, value);
    }
  }
});
