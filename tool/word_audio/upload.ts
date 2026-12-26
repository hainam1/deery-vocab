// Puts the recordings in the bucket. Shows what it would do unless --go is given.
//   deno run -A --no-lock upload.ts                  dry run
//   deno run -A --no-lock upload.ts --go             upload what is not there
//   deno run -A --no-lock upload.ts --go --replace   also files of another size
// Needs STORAGE_URL and STORAGE_SERVICE_KEY.
import { need } from "./env.ts";

export interface UploadOptions {
  folder: string;
  url: string;
  key: string;
  bucket?: string;
  go?: boolean;
  replace?: boolean;
  page?: number;
  parallel?: number;
}

const retry = async (call: () => Promise<Response>): Promise<Response> => {
  for (let attempt = 1;; attempt++) {
    let response: Response | undefined, error: unknown;
    try {
      response = await call();
      if (response.status !== 429 && response.status < 500) return response;
    } catch (e) {
      error = e;
    }
    if (attempt === 4) {
      if (response) return response;
      throw error;
    }
    await response?.body?.cancel();
    await new Promise((done) => setTimeout(done, 500 * 2 ** attempt));
  }
};

export async function upload(o: UploadOptions) {
  const { bucket = "word-audio", parallel = 12, page: pageSize = 1000 } = o;
  const base = `${o.url.replace(/\/+$/, "")}/storage/v1/object`;
  const headers = { apikey: o.key, Authorization: `Bearer ${o.key}` };
  const local = new Map<string, number>(), strange: string[] = [];
  for await (const dir of Deno.readDir(o.folder)) {
    if (!dir.isDirectory) continue;
    for await (const file of Deno.readDir(`${o.folder}/${dir.name}`)) {
      const path = `${dir.name}/${file.name}`;
      const { size } = await Deno.stat(`${o.folder}/${path}`);
      if (/^[a-z]{2}\/[0-9a-f]{32}\.mp3$/.test(path) && size > 0 && size <= 200 * 1024) {
        local.set(path, size);
      } else strange.push(path);
    }
  }
  const there = new Map<string, number>();
  await Promise.all(
    [...new Set([...local.keys()].map((p) => p.slice(0, 2)))].map(async (language) => {
      for (let offset = 0;; offset += pageSize) {
        const response = await retry(() =>
          fetch(`${base}/list/${bucket}`, {
            method: "POST",
            headers: { ...headers, "Content-Type": "application/json" },
            body: JSON.stringify({
              prefix: `${language}/`,
              limit: pageSize,
              offset,
              sortBy: { column: "name", order: "asc" },
            }),
            signal: AbortSignal.timeout(30_000),
          })
        );
        const page = await response.json();
        if (!response.ok) {
          throw new Error(`Listing answered ${response.status}: ${page?.message ?? ""}`);
        }
        for (const f of page) there.set(`${language}/${f.name}`, f.metadata?.size ?? 0);
        if (page.length < pageSize) break;
      }
    }),
  );
  const missing = [...local.keys()].filter((p) => !there.has(p));
  const other = [...local.keys()].filter((p) => there.has(p) && there.get(p) !== local.get(p));
  const todo = o.replace ? [...missing, ...other] : missing;
  const bytes = todo.reduce((n, p) => n + local.get(p)!, 0);
  let uploaded = 0;
  const failed: string[] = [];
  if (o.go) {
    let next = 0;
    await Promise.all(Array.from({ length: parallel }, async () => {
      while (next < todo.length && failed.length < 20) {
        const path = todo[next++];
        try {
          const body = await Deno.readFile(`${o.folder}/${path}`);
          const response = await retry(() =>
            fetch(`${base}/${bucket}/${path}`, {
              method: "POST",
              headers: {
                ...headers,
                "Content-Type": "audio/mpeg",
                "Cache-Control": "max-age=31536000",
                "x-upsert": String(Boolean(o.replace)),
              },
              body,
              signal: AbortSignal.timeout(30_000),
            })
          );
          const answer = await response.text();
          // Someone asked for this word while we were uploading: it is there.
          if (response.ok || /duplicate|already exists/i.test(answer)) uploaded++;
          else failed.push(`${path}: ${response.status} ${answer.slice(0, 120)}`);
        } catch (e) {
          failed.push(`${path}: ${e instanceof Error ? e.message : e}`);
        }
        if (uploaded && uploaded % 1000 === 0) console.log(`${uploaded}/${todo.length}`);
      }
    }));
  }
  return {
    local: local.size, there: local.size - missing.length, missing: missing.length,
    otherSize: other.length, todo: todo.length, bytes, uploaded, failed, strange,
  };
}

if (import.meta.main) {
  const strange = Deno.args.filter((a) => !/^--(go|replace|(folder|bucket)=.+)$/.test(a));
  if (strange.length) {
    console.error(`Unknown option: ${strange.join(" ")}`);
    Deno.exit(2);
  }
  const option = (n: string) => Deno.args.find((a) => a.startsWith(`--${n}=`))?.slice(n.length + 3);
  const url = need("STORAGE_URL"), go = Deno.args.includes("--go");
  console.log(`${go ? "Uploading to" : "Dry run against"} ${new URL(url).host}`);
  const r = await upload({
    folder: option("folder") ?? "mp3",
    bucket: option("bucket"),
    url,
    key: need("STORAGE_SERVICE_KEY"),
    go,
    replace: Deno.args.includes("--replace"),
  });
  console.log(
    `${r.local} files here, ${r.there} already there (${r.otherSize} of another size), ${r.todo} to upload, ${(r.bytes / 1e6).toFixed(1)} MB.`,
  );
  if (r.strange.length) console.log(`Left out: ${r.strange.slice(0, 10).join(", ")}`);
  if (go) console.log(`Uploaded ${r.uploaded}, failed ${r.failed.length}.`);
  else if (r.todo) console.log("Nothing was sent. Add --go to upload.");
  if (r.failed.length) console.log(r.failed.slice(0, 20).join("\n"));
  if (r.failed.length) Deno.exit(3);
}
