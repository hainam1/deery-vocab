import {
  buildFeedbackMail,
  createFeedbackHandler,
  parseFeedback,
} from "./feedback.ts";

function assertEquals(actual: unknown, expected: unknown) {
  const [a, b] = [JSON.stringify(actual), JSON.stringify(expected)];
  if (a !== b) throw new Error(`Expected ${b}, got ${a}`);
}

const ID = "3f0c7a52-6d3a-4a39-9d2a-0d6c0a3b7f11";
const REPORT = {
  kind: "bug",
  message: "Nút quét ảnh không bấm được",
  appVersion: "1.0.0",
  platform: "web",
};

interface Call {
  url: string;
  headers: Headers;
  body: Record<string, unknown>;
}

function setup(
  answers: {
    auth?: Response;
    reserve?: Response;
    mail?: () => Promise<Response>;
  } = {},
  options: Record<string, string | undefined> = {},
) {
  const calls: Call[] = [];
  const fetcher = ((url: string, init?: RequestInit) => {
    calls.push({
      url,
      headers: new Headers(init?.headers),
      body: init?.body ? JSON.parse(String(init.body)) : {},
    });
    if (url.includes("/auth/v1/user")) {
      return Promise.resolve(answers.auth ?? Response.json({ id: "user-1" }));
    }
    if (url.includes("reserve_user_feedback")) {
      return Promise.resolve(
        answers.reserve ?? Response.json([{
          feedback_id: ID,
          send_mail: true,
          sender_email: "lan@example.test",
          sender_username: "lan",
        }]),
      );
    }
    if (url.includes("api.resend.com")) {
      return answers.mail?.() ?? Promise.resolve(Response.json({ id: "m" }));
    }
    return Promise.resolve(new Response(null, { status: 204 }));
  }) as typeof fetch;
  const handler = createFeedbackHandler({
    supabaseUrl: "https://project.test",
    publicApiKey: "public",
    serviceRoleKey: "service",
    resendApiKey: "mail-key",
    recipient: "publisher@example.test",
    sender: "noreply@example.test",
    fetcher,
    ...options,
  });
  const send = (body: unknown = REPORT, headers = {
    Authorization: "Bearer token",
  } as Record<string, string>) =>
    handler(
      new Request("https://project.test/functions/v1/send-feedback", {
        method: "POST",
        headers,
        body: typeof body === "string" ? body : JSON.stringify(body),
      }),
    );
  return {
    calls,
    send,
    mails: () => calls.filter((c) => c.url.includes("resend")),
  };
}

Deno.test("stores the report, mails the publisher and marks it", async () => {
  const { calls, send, mails } = setup();
  const response = await send();
  assertEquals([response.status, await response.json()], [200, { ok: true }]);
  assertEquals(calls.map((call) => call.url.split("/").pop()), [
    "user",
    "reserve_user_feedback",
    "emails",
    "mark_user_feedback_mailed",
  ]);
  const mail = mails()[0];
  assertEquals(mail.body.to, ["publisher@example.test"]);
  assertEquals(mail.body.reply_to, "lan@example.test");
  assertEquals(mail.headers.get("Idempotency-Key"), `feedback-${ID}`);
  assertEquals(calls[1].body.p_user_id, "user-1");
});

Deno.test("needs a real session before anything is stored", async () => {
  for (
    const { send, calls } of [
      setup({ auth: new Response(null, { status: 401 }) }),
    ]
  ) {
    assertEquals((await send()).status, 401);
    assertEquals((await send(REPORT, {})).status, 401);
    assertEquals(calls.length, 1);
  }
});

Deno.test("the caller cannot choose the sender or the recipient", async () => {
  const { calls, send, mails } = setup();
  await send({
    ...REPORT,
    to: "victim@example.test",
    email: "fake@example.test",
    p_user_id: "user-2",
  });
  assertEquals(calls[1].body.p_user_id, "user-1");
  assertEquals(JSON.stringify(mails()[0].body).includes("victim"), false);
  assertEquals(JSON.stringify(mails()[0].body).includes("fake@"), false);
});

Deno.test("refuses malformed, short, long and oversized reports", async () => {
  const { calls, send } = setup();
  for (
    const body of [
      "not json",
      [],
      { ...REPORT, kind: "other" },
      { ...REPORT, message: "ngắn" },
      { ...REPORT, message: "a".repeat(2001) },
      { ...REPORT, extra: "a".repeat(17_000) },
    ]
  ) assertEquals((await send(body)).status, 400);
  assertEquals(calls.every((call) => call.url.includes("/auth/")), true);
});

Deno.test("reports the daily limit and a database failure", async () => {
  const limited = setup({
    reserve: Response.json({ message: "feedback_daily_limit" }, {
      status: 400,
    }),
  });
  assertEquals((await limited.send()).status, 429);
  const broken = setup({ reserve: new Response("oops", { status: 500 }) });
  assertEquals((await broken.send()).status, 503);
  assertEquals([limited.mails().length, broken.mails().length], [0, 0]);
});

Deno.test("a stored report counts as sent when the mail fails", async () => {
  for (
    const { send, calls } of [
      setup({ mail: () => Promise.resolve(new Response("", { status: 500 })) }),
      setup({ mail: () => Promise.reject(new Error("offline")) }),
      setup({}, { resendApiKey: undefined }),
    ]
  ) {
    assertEquals((await send()).status, 200);
    assertEquals(calls.some((call) => call.url.includes("mark_")), false);
  }
});

Deno.test("sends no mail above the shared mail limit", async () => {
  const { send, mails } = setup({
    reserve: Response.json([{
      feedback_id: ID,
      send_mail: false,
      sender_email: null,
      sender_username: null,
    }]),
  });
  assertEquals((await send()).status, 200);
  assertEquals(mails().length, 0);
});

Deno.test("a typed line break never reaches the subject", () => {
  const report = parseFeedback({
    ...REPORT,
    message: "Dòng một\r\nBcc: victim@example.test\r\n<b>đậm</b>",
    platform: "web\r\nX-Header: 1",
  })!;
  const mail = buildFeedbackMail(report, { email: null, username: null }, ID, {
    from: "noreply@example.test",
    to: "publisher@example.test",
  });
  assertEquals(/[\r\n]/.test(String(mail.subject)), false);
  assertEquals(report.platform, "web X-Header: 1".slice(0, 20));
  assertEquals("html" in mail || "reply_to" in mail, false);
});
