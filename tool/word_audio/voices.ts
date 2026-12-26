// deno run -A --no-lock voices.ts
// Free call: lists Google's voices and checks the names in VOICES.
import { VOICES } from "file:///D:/01_Projects/CapyVocabApp/supabase/functions/word-audio/word_audio.ts";
import { socialKey } from "./env.ts";

export async function checkVoices(
  key: string,
  fetcher: typeof fetch = fetch,
): Promise<string[]> {
  const missing: string[] = [];
  await Promise.all(
    Object.entries(VOICES).map(async ([language, { code, name }]) => {
      const response = await fetcher(
        `https://texttospeech.googleapis.com/v1/voices?languageCode=${code}`,
        {
          headers: { "X-Goog-Api-Key": key },
          signal: AbortSignal.timeout(15_000),
        },
      );
      const body = await response.json();
      if (!response.ok) {
        throw new Error(
          `Google answered ${response.status}: ${body?.error?.message ?? ""}`
            .replaceAll(key, "***"),
        );
      }
      const voices: { name: string; ssmlGender: string }[] = body.voices ?? [];
      const found = voices.some((v) => v.name === name);
      if (!found) missing.push(name);
      const wavenet = voices.filter((v) => /wavenet/i.test(v.name)).map((v) =>
        `${v.name.replace(`${code}-`, "")} (${v.ssmlGender.toLowerCase()})`
      ).sort();
      console.log(
        `${language}  ${found ? "ok     " : "MISSING"} ${name}  | ${
          wavenet.join(", ") || "no WaveNet voice"
        }`,
      );
    }),
  );
  return missing;
}

if (import.meta.main) {
  const missing = await checkVoices(socialKey("GOOGLE_TTS_KEY"));
  console.log(missing.length ? `Missing: ${missing.join(", ")}` : "All voices exist.");
  if (missing.length) Deno.exit(1);
}
