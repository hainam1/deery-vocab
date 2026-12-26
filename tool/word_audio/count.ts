import { billed, clashes, loadTerms } from "./terms.ts";
const terms = await loadTerms();
const by: Record<string, number[]> = {};
for (const t of terms) {
  const r = by[t.language] ??= [0, 0, 0, 0];
  r[0]++, r[1] += [...t.text].length, r[2] += billed(t), r[3] += t.ssml ? 1 : 0;
}
console.table(Object.fromEntries(Object.entries(by).map(([l, r]) => [l, { files: r[0], plain: r[1], billed: r[2], ssml: r[3] }])));
console.log("total", terms.length, "files", terms.reduce((n, t) => n + billed(t), 0), "billed characters");
console.log("same spelling, two readings:", clashes.map(([a, b]) => `${a.language} ${a.label} [${a.meaning}] / ${b.label} [${b.meaning}]`));
if (Deno.args.includes("--show")) for (const t of terms.filter((t) => t.language === "zh" && /[一不儿ü]|[ǖǘǚǜ]/.test(t.label))) console.log(t.label, t.ssml);
