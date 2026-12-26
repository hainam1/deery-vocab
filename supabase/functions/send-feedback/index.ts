import "edge-runtime";

import { resolveSupabasePublicApiKey } from "../_shared/auth.ts";
import { createFeedbackHandler } from "./feedback.ts";

const env = (name: string) => Deno.env.get(name)?.trim() || undefined;

Deno.serve(createFeedbackHandler({
  supabaseUrl: env("SUPABASE_URL"),
  publicApiKey: resolveSupabasePublicApiKey(env),
  serviceRoleKey: env("SUPABASE_SERVICE_ROLE_KEY"),
  resendApiKey: env("FEEDBACK_RESEND_API_KEY"),
  // The publisher's address stays on the server, never in the app.
  recipient: env("FEEDBACK_TO_EMAIL"),
  sender: env("FEEDBACK_FROM_EMAIL"),
}));
