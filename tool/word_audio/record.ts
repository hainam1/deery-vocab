// Records the arena words. Run it again to go on where it stopped.
//   deno run -A --no-lock record.ts --dry-run            count only
//   deno run -A --no-lock record.ts --pilot              about 60 hard words
//   deno run -A --no-lock record.ts                      everything still missing
//   deno run -A --no-lock record.ts --languages=ja,zh    some languages
//   deno run -A --no-lock record.ts --redo=redo.tsv      record these files again
// redo.tsv: path <tab> … <tab> optional last column "say=" + SSML, or "say=plain".
// Needs RESERVE_URL and RESERVE_SERVICE_KEY: the Supabase project that counts.
import { readAloud } from "file:///D:/01_Projects/CapyVocabApp/supabase/functions/word-audio/word_audio.ts";
import { need, socialKey } from "./env.ts";
import { billed, ENGLISH, loadTerms, RUSSIAN, type Term } from "./terms.ts";

export const MANIFEST = "manifest.jsonl";

export interface RecordOptions {
  terms: Term[];
  out: string;
  key: string;
  reserveUrl: string;
  reserveKey: string;
  redo?: boolean;
  parallel?: number;
  perMinute?: number; // Google allows 1,000 a minute
  batch?: number;
  attempts?: number;
  pause?: number; // first wait before a retry, in ms
  fetcher?: typeof fetch;
}

export interface RecordResult {
  recorded: number;
  skipped: number;
  characters: number; // reserved
  failed: { path: string; error: string }[];
  stopped?: string;
}

class Stop extends Error {}

const exists = async (path: string) => {
  try {
    return (await Deno.stat(path)).size > 0;
  } catch {
    return false;
  }
};

export async function record(o: RecordOptions): Promise<RecordResult> {
  const {
    parallel = 8, perMinute = 900, batch = 20, attempts = 5, pause = 1000,
    fetcher = fetch,
  } = o;
  const result: RecordResult = {
    recorded: 0, skipped: 0, characters: 0, failed: [],
  };
  for (const language of new Set(o.terms.map((t) => t.language))) {
    await Deno.mkdir(`${o.out}/${language}`, { recursive: true });
  }
  const todo: Term[] = [];
  for (const t of o.terms) {
    if (!o.redo && await exists(`${o.out}/${t.path}`)) result.skipped++;
    else todo.push(t);
  }

  const wait = (ms: number) => new Promise((done) => setTimeout(done, ms));
  const reserve = async (characters: number) => {
    const call = () =>
      fetch(`${o.reserveUrl.replace(/\/+$/, "")}/rest/v1/rpc/reserve_word_audio`, {
        method: "POST",
        headers: {
          apikey: o.reserveKey,
          Authorization: `Bearer ${o.reserveKey}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ p_user_id: null, p_characters: characters }),
        signal: AbortSignal.timeout(15_000),
      });
    // A short network fault must not end a run of half an hour.
    let response = await call().catch(() => null);
    for (let i = 1; i < 4 && (!response || response.status >= 500); i++) {
      await response?.body?.cancel();
      await wait(pause * 2 ** i);
      response = await call().catch(() => null);
    }
    if (!response) throw new Stop("the counter cannot be reached");
    const body = await response.text();
    if (!response.ok) {
      throw new Stop(
        body.includes("word_audio_monthly_limit")
          ? "monthly limit reached; go on next month"
          : `could not count characters: ${response.status} ${body.slice(0, 200)}`,
      );
    }
    result.characters += characters;
  };

  let turn = 0;
  const gap = 60_000 / perMinute;
  const inTurn = async () => {
    const at = Math.max(Date.now(), turn);
    turn = at + gap;
    await wait(Math.max(0, at - Date.now()));
  };

  let inARow = 0;
  const say = async (t: Term) => {
    for (let attempt = 1;; attempt++) {
      await inTurn();
      let error: string, status = 0;
      try {
        const mp3 = await readAloud(t.language, t.text, o.key, fetcher, t.ssml);
        const sound = mp3[0] === 0xff || (mp3[0] === 0x49 && mp3[1] === 0x44);
        if (!sound || mp3.length < 500 || mp3.length > 200 * 1024) {
          throw new Error(`not a usable MP3 (${mp3.length} bytes)`);
        }
        // Rename last, so that a file that exists is always whole.
        await Deno.writeFile(`${o.out}/${t.path}.part`, mp3);
        await Deno.rename(`${o.out}/${t.path}.part`, `${o.out}/${t.path}`);
        result.recorded++;
        inARow = 0;
        return;
      } catch (e) {
        error = (e instanceof Error ? e.message : String(e))
          .replaceAll(o.key, "***");
        status = Number(error.match(/answered (\d+)/)?.[1] ?? 0);
      }
      if (status === 401 || status === 403) {
        throw new Stop(`Google refused the key (${status})`);
      }
      const again = status === 0 || status === 429 || status >= 500;
      if (!again || attempt >= attempts || stopped) {
        result.failed.push({ path: t.path, error });
        if (++inARow >= 20) throw new Stop(`20 failures in a row: ${error}`);
        return;
      }
      await wait(pause * 2 ** (attempt - 1) * (0.75 + Math.random() / 2));
      // A lost answer may have been billed, so it is counted again.
      if (status === 0) await reserve(billed(t));
    }
  };

  let next = 0, stopped = false;
  const started = Date.now();
  const worker = async () => {
    while (!stopped && next < todo.length) {
      const mine = todo.slice(next, next += batch);
      try {
        await reserve(mine.reduce((n, t) => n + billed(t), 0));
        for (const t of mine) {
          if (stopped) return;
          await say(t);
        }
      } catch (e) {
        stopped = true;
        result.stopped ??= e instanceof Error ? e.message : String(e);
      }
    }
  };
  const clock = setInterval(() => {
    const seconds = (Date.now() - started) / 1000;
    const rate = result.recorded / seconds;
    console.log(
      `${result.recorded}/${todo.length}  ${rate.toFixed(1)}/s  ${
        Math.round((todo.length - result.recorded) / (rate || 1) / 60)
      } min left  ${result.failed.length} failed`,
    );
  }, 15_000);
  const ctrlC = () => {
    stopped = true;
    result.stopped ??= "stopped by hand";
  };
  Deno.addSignalListener("SIGINT", ctrlC);
  try {
    await Promise.all(Array.from({ length: parallel }, worker));
  } finally {
    clearInterval(clock);
    Deno.removeSignalListener("SIGINT", ctrlC);
  }
  return result;
}

/** Words that show whether Google takes our readings the way we mean them. */
export function pilot(terms: Term[]): Term[] {
  const hard: Record<string, Set<string>> = {
    zh: new Set("女儿 绿色的 战略 不一样 一起 不道德 儿子 水果 雨伞 朋友 象牙 银行 音乐".split(" ")),
    ja: new Set("橋 箸 雨 飴 花 鼻 女王 今日 大人 学校 本 紙 神".split(" ")),
    en: new Set(Object.keys(ENGLISH)),
    ru: new Set(Object.keys(RUSSIAN)),
  };
  return Object.entries(Object.groupBy(terms, (t) => t.language)).flatMap(
    ([language, all]) => {
      const chosen = all!.filter((t) => hard[language]?.has(t.text));
      return [...chosen.slice(0, 15), ...all!.filter((t) => !t.ssml).slice(0, 3)];
    },
  );
}

/** redo.tsv lines; the last column may say how to read the word this time. */
export function redoTerms(terms: Term[], file: string): Term[] {
  const byPath = new Map(terms.map((t) => [t.path, t]));
  return file.split(/\r?\n/).filter((l) => /^[a-z]{2}\//.test(l)).map((line) => {
    const cells = line.split("\t");
    const t = byPath.get(cells[0]);
    if (!t) throw new Error(`Unknown path in the list: ${cells[0]}`);
    const say = cells.find((c) => c.startsWith("say="))?.slice(4);
    return !say ? t : { ...t, ssml: say === "plain" ? undefined : say };
  });
}

if (import.meta.main) {
  const option = (name: string) =>
    Deno.args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);
  const known = /^--(dry-run|pilot|(languages|redo|out|parallel)=.+)$/;
  const strange = Deno.args.filter((a) => !known.test(a));
  if (strange.length) {
    console.error(`Unknown option: ${strange.join(" ")}`);
    Deno.exit(2);
  }
  const out = option("out") ?? "mp3";
  const all = await loadTerms();
  let terms = all;
  const languages = option("languages")?.split(",");
  if (languages) terms = terms.filter((t) => languages.includes(t.language));
  if (Deno.args.includes("--pilot")) terms = pilot(terms);
  const redo = option("redo");
  if (redo) terms = redoTerms(terms, await Deno.readTextFile(redo));
  await Deno.mkdir(out, { recursive: true });
  await Deno.writeTextFile(
    `${out}/${MANIFEST}`,
    all.map((t) => JSON.stringify(t)).join("\n") + "\n",
  );
  let left = 0, characters = 0;
  for (const t of terms) {
    if (redo || !await exists(`${out}/${t.path}`)) {
      left++;
      characters += billed(t);
    }
  }
  console.log(`${left} of ${terms.length} words to record, ${characters} billed characters.`);
  if (left && !Deno.args.includes("--dry-run")) {
    const result = await record({
      terms,
      out,
      key: socialKey("GOOGLE_TTS_KEY"),
      reserveUrl: need("RESERVE_URL"),
      reserveKey: need("RESERVE_SERVICE_KEY"),
      redo: Boolean(redo),
      parallel: Number(option("parallel") ?? 8),
    });
    console.log(
      `Recorded ${result.recorded}, already there ${result.skipped}, failed ${result.failed.length}, counted ${result.characters} characters.`,
    );
    if (result.failed.length) {
      await Deno.writeTextFile(
        "failed.tsv",
        result.failed.map((f) => `${f.path}\t${f.error}`).join("\n") + "\n",
      );
      console.log("The failures are in failed.tsv; the same command tries them again.");
    }
    if (result.stopped) console.log(`Stopped early: ${result.stopped}`);
    if (result.stopped || result.failed.length) Deno.exit(3);
  }
}
