import {
  authenticateRequest,
  RequestAuthenticationError,
} from "../_shared/auth.ts";

const MAX_BODY_BYTES = 2_048;
const MAX_CHARACTERS = 80;
const SPEECH_TIMEOUT_MS = 8_000;
const DATABASE_TIMEOUT_MS = 5_000;

/** One native voice for each language that can be learned. */
export const VOICES: Record<string, { code: string; name: string }> = {
  vi: { code: "vi-VN", name: "vi-VN-Wavenet-A" },
  en: { code: "en-US", name: "en-US-Wavenet-F" },
  zh: { code: "cmn-CN", name: "cmn-CN-Wavenet-A" },
  ja: { code: "ja-JP", name: "ja-JP-Wavenet-A" },
  ko: { code: "ko-KR", name: "ko-KR-Wavenet-A" },
  fr: { code: "fr-FR", name: "fr-FR-Wavenet-F" },
  de: { code: "de-DE", name: "de-DE-Wavenet-G" },
  es: { code: "es-ES", name: "es-ES-Wavenet-F" },
  it: { code: "it-IT", name: "it-IT-Wavenet-E" },
  pt: { code: "pt-BR", name: "pt-BR-Wavenet-A" },
  ru: { code: "ru-RU", name: "ru-RU-Wavenet-A" },
  th: { code: "th-TH", name: "th-TH-Standard-A" },
  id: { code: "id-ID", name: "id-ID-Wavenet-A" },
};

export interface WordAudioOptions {
  readonly supabaseUrl?: string;
  readonly publicApiKey?: string;
  readonly serviceRoleKey?: string;
  readonly speechApiKey?: string;
  readonly fetcher?: typeof fetch;
}

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const reply = (status: number, error: string) =>
  Response.json({ error }, { status, headers: CORS_HEADERS });

/** The word as it is read and named. Keep in step with wordAudioPath in the app. */
export function cleanWord(text: string): string {
  return text.normalize("NFC").replace(/\s+/gu, " ").trim();
}

export async function wordAudioPath(
  language: string,
  text: string,
): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(`${language}\n${cleanWord(text)}`),
  );
  const name = [...new Uint8Array(digest)].slice(0, 16)
    .map((byte) => byte.toString(16).padStart(2, "0")).join("");
  return `${language}/${name}.mp3`;
}

export function parseWord(
  value: unknown,
): { language: string; text: string } | null {
  if (!value || typeof value !== "object") return null;
  const { language, text } = value as Record<string, unknown>;
  if (typeof language !== "string" || !Object.hasOwn(VOICES, language)) {
    return null;
  }
  if (typeof text !== "string") return null;
  const word = cleanWord(text);
  if (!/\p{L}/u.test(word) || /\p{C}/u.test(word)) return null;
  if ([...word].length > MAX_CHARACTERS) return null;
  return { language, text: word };
}

/** The spoken word as MP3. [ssml] says how, when the spelling is not enough. */
export async function readAloud(
  language: string,
  text: string,
  speechApiKey: string,
  fetcher: typeof fetch = fetch,
  ssml?: string,
): Promise<Uint8Array<ArrayBuffer>> {
  const voice = VOICES[language];
  const response = await fetcher(
    "https://texttospeech.googleapis.com/v1/text:synthesize",
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "X-Goog-Api-Key": speechApiKey,
      },
      body: JSON.stringify({
        input: ssml ? { ssml } : { text },
        voice: { languageCode: voice.code, name: voice.name },
        audioConfig: { audioEncoding: "MP3", speakingRate: 0.9 },
      }),
      signal: AbortSignal.timeout(SPEECH_TIMEOUT_MS),
    },
  );
  const body = await response.json();
  if (!response.ok || typeof body?.audioContent !== "string") {
    throw new Error(`Speech service answered ${response.status}`);
  }
  return Uint8Array.from(atob(body.audioContent), (c) => c.charCodeAt(0));
}

const audio = (bytes: BodyInit | null) =>
  // The Dart client hands over bytes for this type and text for others.
  new Response(bytes, {
    headers: { ...CORS_HEADERS, "Content-Type": "application/octet-stream" },
  });

export function createWordAudioHandler(
  options: WordAudioOptions,
): (request: Request) => Promise<Response> {
  const fetcher = options.fetcher ?? fetch;

  return async (request) => {
    if (request.method === "OPTIONS") {
      return new Response("ok", { headers: CORS_HEADERS });
    }
    if (request.method !== "POST") return reply(405, "method_not_allowed");
    const { supabaseUrl, publicApiKey, serviceRoleKey, speechApiKey } = options;
    if (!supabaseUrl || !publicApiKey || !serviceRoleKey || !speechApiKey) {
      return reply(503, "server_misconfigured");
    }
    const baseUrl = supabaseUrl.replace(/\/+$/, "");
    const service = {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
    };

    let userId: string;
    try {
      userId = (await authenticateRequest(request, {
        supabaseUrl,
        publicApiKey,
        fetcher,
      })).id;
    } catch (error) {
      if (error instanceof RequestAuthenticationError) {
        return reply(error.status, error.code);
      }
      throw error;
    }

    let word: { language: string; text: string } | null = null;
    // The app prepares a word that nobody has tapped yet. The database refuses
    // these earlier, so that a part of each limit is left for tapped words.
    let ahead = false;
    try {
      const text = await request.text();
      if (text.length <= MAX_BODY_BYTES) {
        const body = JSON.parse(text);
        word = parseWord(body);
        ahead = body?.ahead === true;
      }
    } catch {
      // Not JSON: answered below.
    }
    if (!word) return reply(400, "invalid_word");

    try {
      const path = await wordAudioPath(word.language, word.text);
      const stored = await fetcher(
        `${baseUrl}/storage/v1/object/word-audio/${path}`,
        { headers: service, signal: AbortSignal.timeout(DATABASE_TIMEOUT_MS) },
      );
      if (stored.ok) return audio(await stored.arrayBuffer());
      await stored.body?.cancel();

      const reserved = await fetcher(
        `${baseUrl}/rest/v1/rpc/${
          ahead ? "reserve_word_audio_ahead" : "reserve_word_audio"
        }`,
        {
          method: "POST",
          headers: { ...service, "Content-Type": "application/json" },
          body: JSON.stringify({
            p_user_id: userId,
            p_characters: word.text.length,
          }),
          signal: AbortSignal.timeout(DATABASE_TIMEOUT_MS),
        },
      );
      if (!reserved.ok) {
        const message = String((await reserved.json())?.message);
        const limit = /word_audio_(?:daily|monthly)_limit/.exec(message);
        if (limit) return reply(429, limit[0]);
        throw new Error(`Database answered ${reserved.status}`);
      }
      await reserved.body?.cancel();

      const bytes = await readAloud(
        word.language,
        word.text,
        speechApiKey,
        fetcher,
      );
      const saved = await fetcher(
        `${baseUrl}/storage/v1/object/word-audio/${path}`,
        {
          method: "POST",
          headers: {
            ...service,
            "Content-Type": "audio/mpeg",
            "Cache-Control": "max-age=31536000",
            "x-upsert": "true",
          },
          body: bytes,
          signal: AbortSignal.timeout(DATABASE_TIMEOUT_MS),
        },
      );
      await saved.body?.cancel();
      if (!saved.ok) console.error("Word audio was not kept", saved.status);
      return audio(bytes);
    } catch (error) {
      console.error("Word audio failed", (error as Error).message);
      return reply(503, "word_audio_unavailable");
    }
  };
}
