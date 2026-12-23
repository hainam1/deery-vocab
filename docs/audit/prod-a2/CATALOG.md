# Production catalog

**2026-12-06 · CapyVocab production `vmxonxqxrlkssdzsucrg`**

65 tables across seven schemas. RLS is on for 50 and off for 15. The inventory contains 33 policies. It includes all ordinary, partitioned, and foreign tables outside PostgreSQL system schemas. Production has no table named `private.chat_translation_provider_state` or `private.social_chat_group_audit`.

The table privileges are effective PostgreSQL grants for `anon`, including inherited grants. Schema USAGE, applicable row policies, and Data API schema exposure are separate checks. `All` expands to SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, and MAINTAIN. No table has an additional column-only grant. Managed schemas such as `auth` and `realtime` are included in the database inventory. [Raw table metadata](table-catalog.txt) · [SQL](table-catalog.sql)

## Tables and RLS

| Table | RLS | Forced | Anon schema USAGE | Anon table privileges | Policies |
|---|---|---|---|---|---:|
| `auth.audit_log_entries` | On | No | Yes | — | 0 |
| `auth.custom_oauth_providers` | **Off** | No | Yes | — | 0 |
| `auth.flow_state` | On | No | Yes | — | 0 |
| `auth.identities` | On | No | Yes | — | 0 |
| `auth.instances` | On | No | Yes | — | 0 |
| `auth.mfa_amr_claims` | On | No | Yes | — | 0 |
| `auth.mfa_challenges` | On | No | Yes | — | 0 |
| `auth.mfa_factors` | On | No | Yes | — | 0 |
| `auth.mfa_recovery_code_sets` | **Off** | No | Yes | — | 0 |
| `auth.mfa_recovery_codes` | **Off** | No | Yes | — | 0 |
| `auth.oauth_authorizations` | **Off** | No | Yes | — | 0 |
| `auth.oauth_client_states` | **Off** | No | Yes | — | 0 |
| `auth.oauth_clients` | **Off** | No | Yes | — | 0 |
| `auth.oauth_consents` | **Off** | No | Yes | — | 0 |
| `auth.one_time_tokens` | On | No | Yes | — | 0 |
| `auth.refresh_tokens` | On | No | Yes | — | 0 |
| `auth.saml_providers` | On | No | Yes | — | 0 |
| `auth.saml_relay_states` | On | No | Yes | — | 0 |
| `auth.schema_migrations` | On | No | Yes | — | 0 |
| `auth.scim_tokens` | **Off** | No | Yes | — | 0 |
| `auth.scim_users` | **Off** | No | Yes | — | 0 |
| `auth.sessions` | On | No | Yes | — | 0 |
| `auth.sso_domains` | On | No | Yes | — | 0 |
| `auth.sso_providers` | On | No | Yes | — | 0 |
| `auth.users` | On | No | Yes | — | 0 |
| `auth.webauthn_challenges` | **Off** | No | Yes | — | 0 |
| `auth.webauthn_credentials` | **Off** | No | Yes | — | 0 |
| `cron.job` | On | No | No | SELECT | 1 |
| `cron.job_run_details` | On | No | No | SELECT, DELETE | 1 |
| `public.ai_scan_requests` | On | No | Yes | — | 0 |
| `public.chat_messages` | On | No | Yes | All | 1 |
| `public.friends` | On | No | Yes | All | 2 |
| `public.gemini_model_health` | On | No | Yes | — | 2 |
| `public.lessons` | On | No | Yes | All | 1 |
| `public.library_change_events` | On | No | Yes | — | 1 |
| `public.manual_streak_days` | On | No | Yes | — | 1 |
| `public.media_assets` | On | No | Yes | — | 1 |
| `public.notifications` | On | No | Yes | All | 1 |
| `public.pet_items` | On | No | Yes | All | 1 |
| `public.photo_note_vocabularies` | On | No | Yes | All | 1 |
| `public.photo_notes` | On | No | Yes | All | 1 |
| `public.scan_runs` | On | No | Yes | — | 1 |
| `public.shop_purchases` | On | No | Yes | All | 1 |
| `public.solo_arena_matches` | On | No | Yes | All | 3 |
| `public.subscriptions` | On | No | Yes | — | 1 |
| `public.user_pet_inventory` | On | No | Yes | All | 1 |
| `public.user_settings` | On | No | Yes | — | 1 |
| `public.user_vocab_progress` | On | No | Yes | All | 1 |
| `public.users` | On | No | Yes | All | 2 |
| `public.vocab_annotations` | On | No | Yes | — | 1 |
| `public.vocab_detections` | On | No | Yes | — | 1 |
| `public.vocabularies` | On | No | Yes | All | 1 |
| `realtime.messages` | On | No | Yes | SELECT, INSERT, UPDATE | 0 |
| `realtime.schema_migrations` | **Off** | No | Yes | — | 0 |
| `realtime.subscription` | **Off** | No | Yes | SELECT | 0 |
| `storage.buckets` | On | No | Yes | All | 0 |
| `storage.buckets_analytics` | On | No | Yes | All | 0 |
| `storage.buckets_vectors` | On | No | Yes | SELECT | 0 |
| `storage.migrations` | On | No | Yes | — | 0 |
| `storage.objects` | On | No | Yes | All | 4 |
| `storage.s3_multipart_uploads` | On | No | Yes | SELECT | 0 |
| `storage.s3_multipart_uploads_parts` | On | No | Yes | SELECT | 0 |
| `storage.vector_indexes` | On | No | Yes | SELECT | 0 |
| `supabase_migrations.schema_migrations` | **Off** | No | No | — | 0 |
| `vault.secrets` | **Off** | No | No | — | 0 |

## Policies

A zero count in the table inventory means the catalog returned zero policies for that table. Literal unconditional USING predicates are flagged below. Predicate whitespace is normalized for display.

| Table | Policy | Mode | Command | Roles | USING | WITH CHECK |
|---|---|---|---|---|---|---|
| `cron.job` | `cron_job_policy` | PERMISSIVE | ALL | `public` | `(username = CURRENT_USER)` | — |
| `cron.job_run_details` | `cron_job_run_details_policy` | PERMISSIVE | ALL | `public` | `(username = CURRENT_USER)` | — |
| `public.chat_messages` | `Users manage their chat messages` | PERMISSIVE | ALL | `public` | `(auth.uid() = user_id)` | — |
| `public.friends` | `Users manage friend requests` | PERMISSIVE | ALL | `public` | `((auth.uid() = user_id) OR (auth.uid() = friend_id))` | — |
| `public.friends` | `Users view their friend connections` | PERMISSIVE | SELECT | `public` | `((auth.uid() = user_id) OR (auth.uid() = friend_id))` | — |
| `public.gemini_model_health` | `Service role can insert Gemini model health` | PERMISSIVE | INSERT | `service_role` | — | `true` |
| `public.gemini_model_health` | `Service role can update Gemini model health` | PERMISSIVE | UPDATE | `service_role` | `true` **USING (true)** | `true` |
| `public.lessons` | `Lessons are viewable by all` | PERMISSIVE | SELECT | `public` | `true` **USING (true)** | — |
| `public.library_change_events` | `Users read their own library change feed` | PERMISSIVE | SELECT | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | — |
| `public.manual_streak_days` | `Users read their own manual streak days` | PERMISSIVE | SELECT | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | — |
| `public.media_assets` | `Users manage their own media assets` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.notifications` | `Users manage their notifications` | PERMISSIVE | ALL | `public` | `(auth.uid() = user_id)` | — |
| `public.pet_items` | `Pet items are viewable by all` | PERMISSIVE | SELECT | `public` | `true` **USING (true)** | — |
| `public.photo_note_vocabularies` | `Users manage photo note vocabs` | PERMISSIVE | ALL | `public` | `(EXISTS ( SELECT 1 FROM photo_notes WHERE ((photo_notes.id = photo_note_vocabularies.photo_note_id) AND (photo_notes.user_id = auth.uid()))))` | — |
| `public.photo_notes` | `Users manage their own photo notes` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.scan_runs` | `Users manage their own scan runs` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.shop_purchases` | `Users view their purchases` | PERMISSIVE | ALL | `public` | `(auth.uid() = user_id)` | — |
| `public.solo_arena_matches` | `Authenticated users can create match` | PERMISSIVE | INSERT | `public` | — | `(auth.uid() = host_user_id)` |
| `public.solo_arena_matches` | `Match players can view match` | PERMISSIVE | SELECT | `public` | `((auth.uid() = host_user_id) OR (auth.uid() = guest_user_id) OR (status = 'waiting'::text))` | — |
| `public.solo_arena_matches` | `Players can update their match` | PERMISSIVE | UPDATE | `authenticated` | `((( SELECT auth.uid() AS uid) = host_user_id) OR (( SELECT auth.uid() AS uid) = guest_user_id))` | `((( SELECT auth.uid() AS uid) = host_user_id) OR (( SELECT auth.uid() AS uid) = guest_user_id))` |
| `public.subscriptions` | `Users view their subscriptions` | PERMISSIVE | SELECT | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | — |
| `public.user_pet_inventory` | `Users manage their pet inventory` | PERMISSIVE | ALL | `public` | `(auth.uid() = user_id)` | — |
| `public.user_settings` | `Users manage their own settings` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.user_vocab_progress` | `Users manage their own SRS progress` | PERMISSIVE | ALL | `public` | `(auth.uid() = user_id)` | — |
| `public.users` | `Users update own profile` | PERMISSIVE | UPDATE | `authenticated` | `(( SELECT auth.uid() AS uid) = id)` | `(( SELECT auth.uid() AS uid) = id)` |
| `public.users` | `Users view own profile` | PERMISSIVE | SELECT | `authenticated` | `(( SELECT auth.uid() AS uid) = id)` | — |
| `public.vocab_annotations` | `Users manage their own vocab annotations` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.vocab_detections` | `Users manage their own vocab detections` | PERMISSIVE | ALL | `authenticated` | `(( SELECT auth.uid() AS uid) = user_id)` | `(( SELECT auth.uid() AS uid) = user_id)` |
| `public.vocabularies` | `Vocabularies are viewable by all` | PERMISSIVE | SELECT | `public` | `true` **USING (true)** | — |
| `storage.objects` | `Users delete their own photo note media` | PERMISSIVE | DELETE | `authenticated` | `((bucket_id = 'photo_notes'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))` | — |
| `storage.objects` | `Users read their own photo note media` | PERMISSIVE | SELECT | `authenticated` | `((bucket_id = 'photo_notes'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))` | — |
| `storage.objects` | `Users update their own photo note media` | PERMISSIVE | UPDATE | `authenticated` | `((bucket_id = 'photo_notes'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))` | `((bucket_id = 'photo_notes'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))` |
| `storage.objects` | `Users upload their own photo note media` | PERMISSIVE | INSERT | `authenticated` | — | `((bucket_id = 'photo_notes'::text) AND ((storage.foldername(name))[1] = (( SELECT auth.uid() AS uid))::text))` |

## Storage buckets

| ID | Name | Public | Per-bucket size limit | MIME allowlist |
|---|---|---|---|---|
| `photo_notes` | `photo_notes` | No | Unset | Unset |

[Raw bucket metadata](buckets.txt)

## Cron jobs

| Job ID | Name | Schedule | Active |
|---:|---|---|---|
| 1 | `purge-ai-scan-result-json-hourly` | `17 * * * *` | Yes |

[Raw job metadata](cron-jobs.txt) · [pg_cron extension check](cron-status.txt)
