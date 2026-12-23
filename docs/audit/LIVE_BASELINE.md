# CapyVocab Phase A live baseline

**2026-12-06 · Source `7179ac4` plus existing working-tree changes**

## GATE REPORT

**Phase A2 production evidence collected.** Production has **23 of 59 local migrations**, with **36 local versions absent from migration history** and **zero production-only versions**. The missing versions include operational chat, learning groups, social group chat, daily missions, and lesson completion and reward settlement. All six owner-reported security findings were confirmed. Deployed scan v41 differs from local source. The earlier Flutter baseline passed, including the debug APK build.

## Project identity and commands

`supabase orgs list` confirmed org `ovjpjpylufqouvvmyrin`. `supabase projects list` confirmed production `vmxonxqxrlkssdzsucrg` is `ACTIVE_HEALTHY` and `linked:true`. Staging `nxteaznowkfennxpqjmt` is `INACTIVE`. The workspace already linked to production. Staging migration history remains unknown.

```text
> Get-Content supabase/.temp/project-ref
vmxonxqxrlkssdzsucrg
```

[Raw organizations output](prod-a2/orgs.txt) · [Raw projects output](prod-a2/projects.txt)

| Production check | Exit | Evidence |
|---|---:|---|
| `supabase migration list --linked --project-ref vmxonxqxrlkssdzsucrg` | 0 | [Raw migration list](prod-a2/migrations.txt) |
| `supabase db query --linked --project-ref vmxonxqxrlkssdzsucrg --file docs/audit/audit-catalog.sql --output json` | 0 | [Original SQL](audit-catalog.sql) · [Raw result](prod-a2/catalog.txt) |
| `supabase db advisors --linked --project-ref vmxonxqxrlkssdzsucrg --type all --level info --fail-on none --output json` | 0 | [Raw advisors](prod-a2/advisors.txt) |
| `supabase functions list --project-ref vmxonxqxrlkssdzsucrg --output json` | 0 | [Raw deployment metadata](prod-a2/functions.txt) |
| `supabase functions download gemini-vision-scan --project-ref vmxonxqxrlkssdzsucrg --use-api --workdir <external temp dir>` | 0 | [Raw download output](prod-a2/download.txt) |

## Migration drift

The table records migration history and the features or contracts introduced or changed by each missing file. Runtime behavior was outside the read-only check. Social group chat, operational chat, learning groups, and daily-mission versions below are absent from production history. The separate manual flame check-in migration is applied.

| Migration file | Applied on prod? | Applied on staging? | Feature or contract affected by absence on prod |
|---|---|---|---|
| `20260725204011_initial_schema.sql` | Yes | Unknown · paused | — |
| `20260729065229_add_auto_create_public_user_trigger.sql` | Yes | Unknown · paused | — |
| `20260729065255_restrict_photo_notes_bucket_listing.sql` | Yes | Unknown · paused | — |
| `20260729074440_harden_users_arena_and_photo_notes_rls.sql` | Yes | Unknown · paused | — |
| `20260730074054_add_onboarding_fields_to_users.sql` | Yes | Unknown · paused | — |
| `20260730074241_add_onboarding_fields_to_users.sql` | Yes | Unknown · paused | — |
| `20260730091212_complete_onboarding_rpc.sql` | Yes | Unknown · paused | — |
| `20260730145012_secure_public_profile_projection.sql` | Yes | Unknown · paused | — |
| `20260730151830_harden_onboarding_security.sql` | Yes | Unknown · paused | — |
| `20260801070841_clear_duplicate_test_phone_and_add_unique.sql` | Yes | Unknown · paused | — |
| `20260801072258_add_username_phone_availability_rpc.sql` | Yes | Unknown · paused | — |
| `20260804065808_add_reset_my_onboarding_debug_rpc.sql` | Yes | Unknown · paused | — |
| `20260806080704_add_study_end_time_and_update_onboarding_rpc.sql` | Yes | Unknown · paused | — |
| `20260806081825_allow_overnight_study_time_range.sql` | Yes | Unknown · paused | — |
| `20260815141623_add_gemini_model_health.sql` | Yes | Unknown · paused | — |
| `20260827203358_harden_subscription_entitlements.sql` | Yes | Unknown · paused | — |
| `20260828173421_add_ai_scan_request_ledger.sql` | Yes | Unknown · paused | — |
| `20260828174457_restrict_ai_scan_ledger_service_role.sql` | Yes | Unknown · paused | — |
| `20260829152311_add_gemini_model_circuit_breaker.sql` | Yes | Unknown · paused | — |
| `20260903120000_add_library_cloud_storage_contract.sql` | Yes | Unknown · paused | — |
| `20260910120000_add_library_cloud_pull_feed.sql` | Yes | Unknown · paused | — |
| `20260914120000_add_chat_language_profiles.sql` | No | Unknown · paused | Account language profiles for chat and language-aware onboarding. |
| `20260915120000_add_operational_chat_security.sql` | No | Unknown · paused | Operational inbox, direct conversations, membership rules, messages, translations, and corrections. |
| `20260916120000_add_onboarding_language_preferences.sql` | Yes | Unknown · paused | — |
| `20260917120000_merge_onboarding_language_contracts.sql` | No | Unknown · paused | Onboarding RPC that combines learning preferences and the chat language-profile contract. |
| `20260918120000_add_chat_translation_queue_claim.sql` | No | Unknown · paused | Translation queue, leasing, completion and failure RPCs, provider state, and retry handling. |
| `20260918125000_enable_chat_translation_wakeup_extensions.sql` | No | Unknown · paused | pg_net dependency for translation-worker HTTP wakeup. |
| `20260918130000_add_chat_translation_worker_wakeup.sql` | No | Unknown · paused | Automatic translation-worker wakeup after queue insertion. |
| `20260920120000_add_chat_correction_resolution_audit.sql` | No | Unknown · paused | Chat correction acceptance or rejection and correction history. |
| `20260920130000_add_chat_manual_span_annotations.sql` | No | Unknown · paused | Manual chat phrase annotations, member reads, and realtime delivery. |
| `20260921120000_add_vilao_chat_translation_v2.sql` | No | Unknown · paused | ViLao v2 translation enqueue, claim, and worker wakeup. |
| `20260922120000_add_friend_management_contract.sql` | No | Unknown · paused | Friend discovery preferences, lookup, rate limits, requests, and management RPCs. |
| `20260923120000_accept_supabase_auth_phone_format.sql` | No | Unknown · paused | Verified-phone friend discovery and search using Supabase Auth phone formatting. |
| `20260924120000_add_verified_account_contacts.sql` | No | Unknown · paused | Verified email and phone sync, contact visibility, accepted-friend contacts, and contact snapshots. |
| `20260928120000_add_daily_mission_contract.sql` | No | Unknown · paused | Timezone-aware daily mission settings and immutable mission storage. |
| `20260928130000_ensure_daily_mission.sql` | No | Unknown · paused | Home daily mission retrieval or creation through ensure_daily_mission. |
| `20260928140000_enable_users_realtime.sql` | No | Unknown · paused | Realtime clients subscribed to changes on public.users. |
| `20260929132557_add_chat_album_image_shares.sql` | No | Unknown · paused | Private chat album-image messages, Storage access, and invalidation when a source photo note is deleted. |
| `20260929143000_add_chat_album_image_labels.sql` | No | Unknown · paused | Chat album-image vocabulary labels and label validation. |
| `20260930130000_restore_chat_label_validator_execute.sql` | No | Unknown · paused | Authenticated insertion of labeled chat album-image messages through the label validator. |
| `20260930160000_add_lesson_completion_sync.sql` | No | Unknown · paused | Cloud sync, replay protection, and owner reads for lesson-completion receipts. |
| `20261001014150_harden_friend_client_writes.sql` | No | Unknown · paused | Friend-request write boundary and owner-scoped friend connection reads. |
| `20261001014152_validate_chat_image_payloads.sql` | No | Unknown · paused | Chat album-image payload and vocabulary-label validation. |
| `20261001014515_order_library_change_feed.sql` | No | Unknown · paused | Ordered Library change-feed capture for cloud pull and restricted execution of the capture routine. |
| `20261001014725_retry_chat_image_cleanup.sql` | No | Unknown · paused | Retryable cleanup of chat album images invalidated by source-note deletion. |
| `20261004120000_settle_lesson_rewards.sql` | No | Unknown · paused | Server-side lesson reward settlement, Yuzu reward ledger, and lesson streak updates. |
| `20261004130000_add_weekly_yuzu_leaderboard.sql` | No | Unknown · paused | Weekly Yuzu leaderboard. |
| `20261008120000_add_period_yuzu_leaderboard.sql` | No | Unknown · paused | Period-selectable Yuzu leaderboard. |
| `20261008130000_add_daily_flame_checkin.sql` | Yes | Unknown · paused | — |
| `20261008173000_rank_wallet_and_earned_coins.sql` | No | Unknown · paused | Period leaderboard ranking by wallet total or ledger earnings in the requested period. |
| `20261013120000_add_teacher_identity_contract.sql` | No | Unknown · paused | Teacher profiles, verification history, and verified-teacher eligibility. |
| `20261013130000_harden_teacher_verification_service_auth.sql` | No | Unknown · paused | Service-only authorization for teacher verification writes. |
| `20261013140000_add_learning_groups.sql` | No | Unknown · paused | Learning group creation, membership, invitations, announcements, and moderation. |
| `20261017120000_add_learning_group_chat.sql` | No | Unknown · paused | Learning-group chat creation, member synchronization, and chat permissions. |
| `20261020120000_add_learning_group_management_reads.sql` | No | Unknown · paused | Learning-group management reads for invite status and moderation history. |
| `20261020130000_add_learning_group_assignments.sql` | No | Unknown · paused | Learning-group assignments, opt-in vocabulary sharing, and vocabulary progress from lesson receipts. |
| `20261021110000_add_gemini_chat_translation_v3.sql` | No | Unknown · paused | Gemini v3 chat translation enqueue, claim, and worker wakeup. |
| `20261021120000_add_social_group_chat.sql` | No | Unknown · paused | Social group chat creation, inbox listing, membership, and group-message rules. |
| `20261022120000_complete_social_group_beta.sql` | No | Unknown · paused | Social group chat member list, rename, close, leave, and audit trail. |

## Production catalog

The original catalog script succeeded. The CLI displayed its final migration-history result set, which matches the 23 production versions above. Separate SELECT queries returned the other requested metadata.

- **65 tables across seven schemas.** RLS is on for 50 and off for 15. All 23 public tables and all eight Storage tables have RLS enabled. `private.chat_translation_provider_state` and `private.social_chat_group_audit` are absent.
- **33 policies.** Four have literal `USING (true)`: public reads on `lessons`, `pet_items`, and `vocabularies`, and a `service_role` update policy on `gemini_model_health`. The catalog lists each table’s anon grants, schema USAGE, RLS and force status, and policy predicates.
- **One private Storage bucket.** `photo_notes` has no per-bucket size limit or MIME allowlist in its catalog row.
- **One active cron job.** `purge-ai-scan-result-json-hourly` uses `17 * * * *`. The audit selected job metadata only.

[Per-table RLS, anon privileges, policies, buckets, and cron](prod-a2/CATALOG.md)

## Production advisors

The CLI returned **42 findings**. Security had 7 warnings and 1 informational finding. Performance had 16 warnings and 18 informational findings. The catalog independently confirmed the routine grants. No routine was invoked.

| Owner-reported finding | Verdict | Live evidence |
|---|---|---|
| `anon` can execute `capture_library_change_event()` as `SECURITY DEFINER` | Confirmed | Advisor flags it. Catalog reports `anon_execute=true` and `security_definer=true`. |
| `authenticated` can execute `reset_my_onboarding()` | Confirmed | Advisor flags it. Catalog reports `authenticated_execute=true`. |
| `authenticated` can execute `check_phone_available(text)` | Confirmed | Advisor flags it. Catalog reports `authenticated_execute=true`. |
| `authenticated` can execute `check_username_available(text)` | Confirmed | Advisor flags it. Catalog reports `authenticated_execute=true`. |
| `authenticated` can execute `light_streak_flame()` | Confirmed | Advisor flags it. Catalog reports `authenticated_execute=true`. |
| Leaked password protection is off | Confirmed | Security advisor returned `auth_leaked_password_protection`, titled “Leaked Password Protection Disabled”. |

The catalog also confirms authenticated execution of `capture_library_change_event()`. The performance output covers unindexed foreign keys, auth RLS initplans, unused indexes, and multiple permissive policies. [Raw advisors](prod-a2/advisors.txt) · [Routine grants](prod-a2/routine-grants.txt)

## Production scan function drift

The function list returned the same versions and bundle hashes before and after download. Production `gemini-vision-scan` is **v41**, updated **2026-09-10 15:57:08 ICT**. The canary is **v19**, updated **2026-08-29 23:56:36 ICT**. The list contains no `chat-translation-worker`. The download returned four v41 files to a Windows temporary directory outside the repo. The downloaded source and full line diffs remain there. [Deployment listing](prod-a2/functions.txt) · [Download result](prod-a2/download.txt)

| Area | Deployed v41 | Local source at `7179ac4` |
|---|---|---|
| Model and gateway | Defaults to ViLao and `gemini-3.8-flash`, honors `GEMINI_BASE_URL` and `GEMINI_MODEL`, and passes one configured model to the request chain. Chooses OpenAI-compatible or native Google request formatting from the gateway URL. | Uses the same defaults and overrides. The active gateway forces OpenAI-compatible `/chat/completions` and passes one primary model with no fallback. It checks successful responses for the empty-result retry path. |
| Prompt and response schema | Asks for up to 12 distinct root objects, normally one representative per type. The result is a flat `words` array with number, word, IPA, Vietnamese meaning, and `box_2d`. | The active handler retains the root-object prompt and appends a schema-v2 JSON example with `id`, `kind`, and `parent_id`, plus an empty-result example. The checkout also contains a broader object-and-part prompt in `scan_prompt.ts`. The active handler uses its inline prompt. |
| Parsing and ranking | `cleanJsonText` accepts a fenced block embedded in other text or extracts the first-to-last brace span. It parses JSON, normalizes detections, ranks by full box area, deduplicates labels, limits to 12, shrinks boxes, and renumbers. A parsed empty `words` array can reach HTTP 200. | Trims and unwraps a fully fenced response, then parses JSON directly. Validates and normalizes the v2 hierarchy, uses legacy area ranking by default or hierarchy ranking on the canary unless overridden, then revalidates the selected hierarchy and emits request, model, tier, and ranking metadata. An empty result remaining after retry returns HTTP 422. |

Production environment overrides and live inference were outside the evidence collected. [Local gateway](../../supabase/functions/gemini-vision-scan/scan_gateway.ts) · [Local active request and parser](../../supabase/functions/gemini-vision-scan/index.ts) · [Local standalone prompt](../../supabase/functions/gemini-vision-scan/scan_prompt.ts)

| Downloaded file | Local additions / deletions vs v41 | Deployed SHA-256 | Local SHA-256 |
|---|---:|---|---|
| `bounding_box.ts` | 0 / 0 | `b9a7080fa5dd3f7157520e37ab34fa5b8a1518b5a090ab6ae3f0babecb5eda06` | Same |
| `gemini_client.ts` | 423 / 194 | `4717ed40458dee35d6571d2613c7d23a6c82725c5810d79de7c84ee9e2aa478b` | `36f7212e6b8433e87c8e472082307dea924cc75196ff13620a4c443a257fe836` |
| `gemini_model_health.ts` | 245 / 32 | `4a2cebb8c5fc5d14f4d53d882f6ab631dd77e03c529d5d24555b02c34f7a201e` | `5bee8858d14c113fe54957d80effd5330e04c77c0fbc82aedd80f7168546a552` |
| `index.ts` | 495 / 76 | `0a42a95e479ce4ae84db2bf1eceb846827b178fadec73f688cfc9122b74bc5c2` | `08af2a40a55c936e65dcd04b5fac248efcbc2f3eb841efc8ebc55d5a4abb3d63` |

Diff counts use `git diff --no-index --ignore-cr-at-eol`. The local handler imports modules absent from the v41 download, including `scan_gateway.ts`, `scan_ledger.ts`, `detection_hierarchy.ts`, and `detection_ranking.ts`. The comparison covers the four downloaded files and the local modules involved in request generation and parsing.

All production commands were for inspection. No migration was applied and no function was deployed.


## Flutter baseline

The command shell still had no Flutter entry on its inherited or persisted PATH. The runs used the existing Puro `env_stable` launcher with its bin folder prepended for the audit process. Flutter ran against a temporary copy of the current working files, including the existing untracked social-group test. The source checkout and its Supabase link were left intact.

Raw output files combine stdout and stderr. The test commands used Flutter's machine reporter to preserve test identities, errors, skip events and final run status.

| Command | Exit | Result | Raw output |
|---|---:|---|---|
| `flutter --version` | 0 | Flutter 3.44.4, Dart 3.12.2, framework `ad70ec4617` | [Version](flutter-version.txt) |
| `flutter pub get` | 0 | Dependencies resolved. The CLI reported 71 newer versions outside current dependency constraints. The lockfile remained byte-identical. | [Pub get](flutter-pub-get.txt) |
| `flutter analyze` | 0 | No issues found. | [Analyze](flutter-analyze.txt) |
| `flutter test --machine` | 0 | 878 passed, 0 failed, 1 skipped across 129 suites. | [Test run](flutter-test.txt) |
| `flutter test --coverage --machine` | 0 | 878 passed, 0 failed, 1 skipped across 129 suites. | [Coverage run](flutter-coverage.txt), [LCOV](flutter-lcov.info) |
| `flutter build apk --debug` | 0 | Built `build/app/outputs/flutter-apk/app-debug.apk` in the temporary checkout. | [Build output](flutter-apk.txt) |

### Test failures and skip

**Failing tests: none.** Both runs ended with `done.success = true`. Counts use `testDone` records, excluding successful hidden suite-load records. The single skipped test in each run was `explicit pre-consent backfill uploads then permanently purges Staging data` in `test/features/library/data/remote/library_sync_staging_e2e_test.dart`. The reporter emitted this skip message.

```text
Skip: Run through tool/run_staging_library_sync_e2e.ps1 only.
```

That dedicated test writes and purges staging data. It remained skipped during the read-only baseline. The captured coverage output redacts ephemeral localhost Dart VM service authentication paths.

### Line coverage

The fresh LCOV file has 243 records. Summing every `LH` and `LF` entry gives:

```text
sum(LH) = 22,535
sum(LF) = 27,754
100 × 22,535 ÷ 27,754 = 81.19550335% ≈ 81.20%
```

### Debug APK

The fresh APK is 169,154,670 bytes. SHA-256 is `216de2027e3261a1c668d932674b32b6b0694d68b23975e55aaa852a14f2ca14`. The build log includes Kotlin Gradle Plugin migration and Android SDK XML compatibility warnings. The APK was built and hashed in the temporary checkout. Device installation and runtime smoke testing were outside this gate.
