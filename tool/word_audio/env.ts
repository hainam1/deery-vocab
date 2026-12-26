/** Reads one key from the project's .env.social. Never print the result. */
export function socialKey(name: string): string {
  const file = Deno.env.get("ENV_SOCIAL") ??
    "D:/01_Projects/CapyVocabApp/.env.social";
  for (const line of Deno.readTextFileSync(file).split(/\r?\n/)) {
    const m = line.match(/^\s*(?:export\s+)?([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
    if (m?.[1] === name) {
      const value = m[2].replace(/^(["'])(.*)\1$/, "$2");
      if (value) return value;
    }
  }
  console.error(`${name} is not in .env.social yet.`);
  Deno.exit(2);
}

export function need(name: string): string {
  const value = Deno.env.get(name);
  if (value) return value;
  console.error(`Set ${name} first.`);
  Deno.exit(2);
}
