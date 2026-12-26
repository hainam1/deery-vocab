import {
  cleanWord,
  createWordAudioHandler,
  parseWord,
  wordAudioPath,
} from "./word_audio.ts";

function assertEquals(actual: unknown, expected: unknown) {
  const [a, b] = [JSON.stringify(actual), JSON.stringify(expected)];
  if (a !== b) throw new Error(`Expected ${b}, got ${a}`);
}

function setup(
  answers: { stored?: Response; reserve?: Response; speech?: Response } = {},
  key: string | undefined = "speech-key",
) {
  const calls: {
    url: string;
    method: string;
    body: unknown;
    headers: Headers;
  }[] = [];
  const fetcher = ((url: string, init?: RequestInit) => {
    calls.push({
      url,
      method: init?.method ?? "GET",
      body: init?.body,
      headers: new Headers(init?.headers),
    });
    if (url.includes("/auth/v1/user")) {
      return Promise.resolve(Response.json({ id: "user-1" }));
    }
    if (url.includes("texttospeech")) {
      return Promise.resolve(
        answers.speech ?? Response.json({ audioContent: btoa("mp3") }),
      );
    }
    if (url.includes("reserve_word_audio")) {
      return Promise.resolve(
        answers.reserve ?? new Response(null, { status: 204 }),
      );
    }
    if (init?.method === "POST") return Promise.resolve(Response.json({}));
    return Promise.resolve(
      answers.stored ?? new Response("no", { status: 400 }),
    );
  }) as typeof fetch;
  const handler = createWordAudioHandler({
    supabaseUrl: "https://project.test",
    publicApiKey: "public",
    serviceRoleKey: "service",
    speechApiKey: key,
    fetcher,
  });
  const send = (body: unknown, token = "jwt") =>
    handler(
      new Request("https://project.test/functions/v1/word-audio", {
        method: "POST",
        headers: token ? { Authorization: `Bearer ${token}` } : {},
        body: JSON.stringify(body),
      }),
    );
  return { calls, send };
}

Deno.test("a word has the same file name as in the app", async () => {
  assertEquals(cleanWord("  der \n Hund "), "der Hund");
  assertEquals(
    await wordAudioPath("de", "der  Hund"),
    await wordAudioPath("de", "der Hund"),
  );
  // The app's test expects the same two names.
  assertEquals(
    await wordAudioPath("de", "der Hund"),
    "de/076e496f2e2ac3db11917b9cd4b3055d.mp3",
  );
  assertEquals(
    await wordAudioPath("vi", "bác sĩ".normalize("NFD")),
    "vi/c9b9717686cc3c61e2eec84976fd1d49.mp3",
  );
});

Deno.test("only short words in a known language are read", () => {
  assertEquals(parseWord({ language: "fr", text: " la  table " }), {
    language: "fr",
    text: "la table",
  });
  for (
    const bad of [
      null,
      { language: "xx", text: "a" },
      { language: "toString", text: "a" },
      { language: "fr", text: "" },
      { language: "fr", text: "123" },
      { language: "fr", text: "a\u0000b" },
      { language: "fr", text: "a".repeat(81) },
      { language: "fr", text: 5 },
    ]
  ) assertEquals(parseWord(bad), null);
});

Deno.test("a stored word is handed over without the speech service", async () => {
  const { calls, send } = setup({ stored: new Response("kept") });
  const response = await send({ language: "de", text: "der Hund" });
  assertEquals([response.status, await response.text()], [200, "kept"]);
  assertEquals(calls.length, 2);
});

Deno.test("a new word is counted, read by its native voice and kept", async () => {
  const { calls, send } = setup();
  const response = await send({ language: "de", text: "der Hund" });
  assertEquals([response.status, await response.text()], [200, "mp3"]);
  assertEquals(
    response.headers.get("Content-Type"),
    "application/octet-stream",
  );
  const [, , reserve, speech, save] = calls;
  assertEquals(JSON.parse(String(reserve.body)), {
    p_user_id: "user-1",
    p_characters: 8,
  });
  const request = JSON.parse(String(speech.body));
  assertEquals(
    [request.input, request.voice.languageCode],
    [{ text: "der Hund" }, "de-DE"],
  );
  if (speech.url.includes("speech-key")) throw new Error("Key in the address");
  assertEquals(
    [
      save.method,
      save.headers.get("Content-Type"),
      save.headers.get("x-upsert"),
    ],
    ["POST", "audio/mpeg", "true"],
  );
  assertEquals(
    save.url.endsWith(`/word-audio/${await wordAudioPath("de", "der Hund")}`),
    true,
  );
});

Deno.test("hearing a word again never counts", async () => {
  // Another person, another device or the tenth time: the file is there.
  for (
    const body of [
      { language: "de", text: "der Hund" },
      { language: "de", text: " der  Hund ", ahead: true },
    ]
  ) {
    for (let time = 0; time < 5; time++) {
      const { calls, send } = setup({ stored: new Response("kept") });
      assertEquals((await send(body)).status, 200);
      assertEquals(
        calls.filter((call) => /reserve|texttospeech/.test(call.url)),
        [],
      );
    }
  }
});

Deno.test("a word prepared ahead has its own, lower limit", async () => {
  for (
    const [ahead, name] of [
      [true, "reserve_word_audio_ahead"],
      [false, "reserve_word_audio"],
      ["yes", "reserve_word_audio"],
      [undefined, "reserve_word_audio"],
    ]
  ) {
    const { calls, send } = setup();
    const response = await send({ language: "de", text: "der Hund", ahead });
    assertEquals(response.status, 200);
    assertEquals(calls[2].url, `https://project.test/rest/v1/rpc/${name}`);
    assertEquals(JSON.parse(String(calls[2].body)), {
      p_user_id: "user-1",
      p_characters: 8,
    });
  }
});

Deno.test("nothing is read beyond a limit", async () => {
  for (const limit of ["word_audio_daily_limit", "word_audio_monthly_limit"]) {
    const { calls, send } = setup({
      reserve: Response.json({ message: limit }, { status: 400 }),
    });
    const response = await send({ language: "de", text: "der Hund" });
    assertEquals([response.status, await response.json()], [429, {
      error: limit,
    }]);
    assertEquals(
      calls.some((call) => call.url.includes("texttospeech")),
      false,
    );
  }
});

Deno.test("failures are answered without details", async () => {
  const failed = setup({ speech: new Response("{}", { status: 403 }) });
  const response = await failed.send({ language: "de", text: "der Hund" });
  assertEquals([response.status, await response.json()], [503, {
    error: "word_audio_unavailable",
  }]);
  assertEquals((await setup().send({ language: "de" })).status, 400);
  assertEquals(
    (await setup().send({ language: "de", text: "a" }, "")).status,
    401,
  );
  assertEquals(
    (await setup({}, "").send({ language: "de", text: "a" })).status,
    503,
  );
});
