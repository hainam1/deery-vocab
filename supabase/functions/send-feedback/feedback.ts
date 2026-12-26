import {
  authenticateRequest,
  RequestAuthenticationError,
} from "../_shared/auth.ts";

const MAX_BODY_BYTES = 16_384;
const MAIL_TIMEOUT_MS = 8_000;
const DATABASE_TIMEOUT_MS = 5_000;

export type FeedbackKind = "bug" | "idea";

export interface FeedbackReport {
  readonly kind: FeedbackKind;
  readonly message: string;
  readonly appVersion: string;
  readonly platform: string;
}

export interface FeedbackSender {
  readonly email: string | null;
  readonly username: string | null;
}

export interface FeedbackHandlerOptions {
  readonly supabaseUrl?: string;
  readonly publicApiKey?: string;
  readonly serviceRoleKey?: string;
  readonly resendApiKey?: string;
  readonly recipient?: string;
  readonly sender?: string;
  readonly fetcher?: typeof fetch;
}

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

/** One line of plain text: no line breaks, so nothing can add a mail header. */
function oneLine(value: unknown, maxLength: number): string {
  return typeof value === "string"
    ? value.replace(/[\p{Cc}\p{Cf}\s]+/gu, " ").trim().slice(0, maxLength)
    : "";
}

export function parseFeedback(value: unknown): FeedbackReport | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const body = value as Record<string, unknown>;
  if (body.kind !== "bug" && body.kind !== "idea") return null;
  if (typeof body.message !== "string") return null;
  const message = body.message
    .replace(/\r\n?/g, "\n")
    .replace(/(?!\n)\p{Cc}/gu, " ")
    .trim();
  const length = [...message].length;
  if (length < 10 || length > 2000) return null;
  return {
    kind: body.kind,
    message,
    appVersion: oneLine(body.appVersion, 40),
    platform: oneLine(body.platform, 20),
  };
}

export function buildFeedbackMail(
  report: FeedbackReport,
  sender: FeedbackSender,
  id: string,
  addresses: { from: string; to: string },
): Record<string, unknown> {
  const label = report.kind === "bug" ? "Báo lỗi" : "Góp ý";
  const preview = [...oneLine(report.message, 200)];
  const shortened = preview.length > 60
    ? `${preview.slice(0, 60).join("")}…`
    : preview.join("");
  const username = oneLine(sender.username, 60);
  return {
    from: `Deery Vocab <${addresses.from}>`,
    to: [addresses.to],
    subject: `[Deery Vocab] ${label}: ${shortened}`,
    // Text only: whatever a person types is never read as markup.
    text: [
      report.message,
      "",
      "--",
      `Loại: ${label}`,
      `Người gửi: ${username ? `@${username}` : "(chưa đặt tên người dùng)"}`,
      `Email: ${sender.email ?? "(tài khoản không có email)"}`,
      `Phiên bản: ${report.appVersion || "?"} · ${report.platform || "?"}`,
      `Mã: ${id}`,
      ...(sender.email ? ["", "Bấm Trả lời để viết thẳng cho người gửi."] : []),
    ].join("\n"),
    ...(sender.email ? { reply_to: sender.email } : {}),
  };
}

async function readBody(request: Request): Promise<unknown> {
  const text = await request.text();
  if (new TextEncoder().encode(text).length > MAX_BODY_BYTES) return null;
  try {
    return JSON.parse(text);
  } catch {
    return null;
  }
}

export function createFeedbackHandler(
  options: FeedbackHandlerOptions,
): (request: Request) => Promise<Response> {
  const fetcher = options.fetcher ?? fetch;

  return async (request) => {
    if (request.method === "OPTIONS") {
      return new Response("ok", { headers: CORS_HEADERS });
    }
    if (request.method !== "POST") {
      return reply(405, { error: "method_not_allowed" });
    }
    const { supabaseUrl, publicApiKey, serviceRoleKey } = options;
    if (!supabaseUrl || !publicApiKey || !serviceRoleKey) {
      return reply(503, { error: "server_misconfigured" });
    }
    const baseUrl = supabaseUrl.replace(/\/+$/, "");
    const callDatabase = (name: string, body: Record<string, unknown>) =>
      fetcher(`${baseUrl}/rest/v1/rpc/${name}`, {
        method: "POST",
        headers: {
          apikey: serviceRoleKey,
          Authorization: `Bearer ${serviceRoleKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(DATABASE_TIMEOUT_MS),
      });

    let userId: string;
    try {
      userId = (await authenticateRequest(request, {
        supabaseUrl,
        publicApiKey,
        fetcher,
      })).id;
    } catch (error) {
      if (error instanceof RequestAuthenticationError) {
        return reply(error.status, { error: error.code });
      }
      throw error;
    }

    const report = parseFeedback(await readBody(request));
    if (!report) return reply(400, { error: "invalid_feedback" });

    let stored: {
      feedback_id: string;
      send_mail: boolean;
      sender_email: string | null;
      sender_username: string | null;
    };
    try {
      const response = await callDatabase("reserve_user_feedback", {
        p_user_id: userId,
        p_kind: report.kind,
        p_message: report.message,
        p_app_version: report.appVersion,
        p_platform: report.platform,
      });
      const body = await response.json();
      if (!response.ok) {
        if (String(body?.message).includes("feedback_daily_limit")) {
          return reply(429, { error: "feedback_daily_limit" });
        }
        throw new Error(`Database answered ${response.status}`);
      }
      if (!Array.isArray(body) || typeof body[0]?.feedback_id !== "string") {
        throw new Error("Database returned an invalid row");
      }
      stored = body[0];
    } catch (error) {
      console.error("Feedback was not stored", (error as Error).name);
      return reply(503, { error: "feedback_unavailable" });
    }

    // From here on the report is safe, so the person is told it arrived. The
    // logs carry its id only, never what was written or by whom.
    const { resendApiKey, recipient, sender } = options;
    if (stored.send_mail) {
      if (!resendApiKey || !recipient || !sender) {
        console.error("Feedback mail is not configured", stored.feedback_id);
      } else {
        try {
          const response = await fetcher("https://api.resend.com/emails", {
            method: "POST",
            headers: {
              Authorization: `Bearer ${resendApiKey}`,
              "Content-Type": "application/json",
              "Idempotency-Key": `feedback-${stored.feedback_id}`,
            },
            body: JSON.stringify(buildFeedbackMail(
              report,
              { email: stored.sender_email, username: stored.sender_username },
              stored.feedback_id,
              { from: sender, to: recipient },
            )),
            signal: AbortSignal.timeout(MAIL_TIMEOUT_MS),
          });
          await response.body?.cancel();
          if (!response.ok) throw new Error(`Mail ${response.status}`);
          const marked = await callDatabase("mark_user_feedback_mailed", {
            p_feedback_id: stored.feedback_id,
          });
          await marked.body?.cancel();
        } catch (error) {
          console.error(
            "Feedback mail failed",
            stored.feedback_id,
            (error as Error).message,
          );
        }
      }
    }
    return reply(200, { ok: true });
  };
}
