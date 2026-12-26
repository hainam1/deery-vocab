import "edge-runtime";

import { resolveSupabasePublicApiKey } from "../_shared/auth.ts";
import { createWordAudioHandler } from "./word_audio.ts";

const env = (name: string) => Deno.env.get(name)?.trim() || undefined;

Deno.serve(createWordAudioHandler({
  supabaseUrl: env("SUPABASE_URL"),
  publicApiKey: resolveSupabasePublicApiKey(env),
  serviceRoleKey: env("SUPABASE_SERVICE_ROLE_KEY"),
  speechApiKey: env("GOOGLE_TTS_KEY"),
}));
