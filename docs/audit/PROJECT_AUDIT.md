# CapyVocab project audit

**2026-12-06 · Read-only audit · Source at `7179ac4` plus the working-tree changes shown in the Git evidence.**

**Gate result: partial.** The source implements the scan → local Library → photo lesson flow. Production Supabase metadata, deployed function versions, and fresh Flutter build and test results remain unverified. The strongest verified web-readiness gaps are the absent cloud sync contract for albums and SRS, client-side lesson grading and completion construction, and production host gates on the social gateways.

Finding labels refer to the evidence actually checked. **VERIFIED** covers source reads, commands, and artifacts, with their scope stated. **INFERRED** covers conclusions that still depend on runtime conditions. **UNKNOWN** covers missing evidence. A **DONE** inventory row means the source wires the described flow from its entry point. **PARTIAL** identifies a specific missing or gated part. **STUB** renders a placeholder. **BROKEN** requires a reproduced failure or a direct source contradiction on the named path. **DEAD** means no normal caller was found in the inspected checkout. Production and device acceptance are separate evidence gates.

## 1. Repo overview

- [VERIFIED] **Architecture.** `lib/main.dart:17–87` initializes Flutter, loads client configuration, initializes Supabase, and supplies Riverpod overrides via `ProviderScope`. `lib/core/routes/app_router.dart:34–80` owns GoRouter and auth/recovery/onboarding redirects. `lib/app.dart:59–82` composes chat, Library sync, lesson completion, daily mission, and onboarding runtimes. Scan DI uses Riverpod service interfaces and a notifier (`lib/features/ai_scan/presentation/providers/scan_provider.dart:15–43,114–124`). Lesson flow also uses a `ChangeNotifier` with injected persistence and ID factories (`lib/features/mini_games/application/lesson_session_controller.dart:176–199`).
- [VERIFIED] **SDK evidence.** The declared Dart constraint is `>=3.3.0 <4.0.0` (`pubspec.yaml:6–7`). Existing `.dart_tool/package_config.json` reports Flutter `3.44.4` and Dart generator `3.12.2`. Those are artifact metadata. The SDK binary was absent at the configured path and command lookup failed. Exact current Flutter command errors are in the execution evidence below.
- [VERIFIED] **Packages and Git.** The evidence appendix contains the depth-three source tree, declared and locked dependency versions, current branch, twenty-commit log, pre-existing changes, and raw TODO/FIXME/HACK matches with calculation. The current branch is `integration/app-sync-20261112`. `audioplayers` and `confetti` have no Dart imports in `lib`, `test` or `tool`. Their proposed wrappers contain TODO-only bodies (`lib/core/services/audio_service.dart:1–6`, `lib/core/services/confetti_service.dart:1–6`). `audioplayers` still appears in generated desktop plugin registration. `video_player_win` is imported by `lib/main.dart:5`. `flutter_lints` is loaded by `analysis_options.yaml:7`.
- [UNKNOWN] **Fresh Flutter verification.** `flutter --version`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter test --coverage` and `flutter build apk --debug` could not start. No fresh analyzer results, Flutter pass/fail counts, LCOV coverage, or fresh Android APK were produced. The saved APK was inspected separately.

## 2. Feature inventory

All rows below describe source behavior. Evidence after the pipe is relative to the repository root. The appendix lists route declarations and named screens, sheets, and dialogs.

| Finding | Screen or feature | Entry | Status | What is wired and what remains | Evidence |
|---|---|---|---|---|---|
| [VERIFIED] | Login, signup and email confirmation | `/auth` | DONE | Password sign-in, signup, confirmation view and resend are wired. Google is exposed in the screen. OAuth deployment settings and email delivery remain checks for the running project. | `lib/core/routes/app_router.dart:114–124` · `lib/features/auth/presentation/screens/auth_screen.dart:236,658–707,823` · `lib/features/auth/data/repositories/auth_repository_impl.dart:42–94` |
| [VERIFIED] | Password recovery | `/auth` → `/reset-password` | DONE | Repository sends reset email and updates password. The router has a recovery redirect and dedicated screen. | `lib/features/auth/data/repositories/auth_repository_impl.dart:101–112` · `lib/core/routes/app_router.dart:51–56,126–134` |
| [VERIFIED] | Onboarding and language profile | `/onboarding` after auth | DONE | Wizard has source-backed draft/profile state and calls an onboarding completion RPC. Router allows a persisted authenticated session through while onboarding status is unknown. | `lib/features/onboarding/presentation/screens/onboarding_wizard_screen.dart:19` · `lib/features/onboarding/data/repositories/onboarding_repository.dart:33–50,85–99,129–157` · `lib/core/routes/app_router.dart:63–74` |
| [VERIFIED] | Home, daily mission, map, check-in and leaderboard | `/home` | DONE | Home combines the lesson map and period leaderboard. Daily mission and check-in have dedicated gateways. Source includes offline cache and a fresh remote fetch path. | `lib/features/home/presentation/screens/home_screen.dart:34–35,107–119` · `lib/features/home/data/remote/supabase_daily_mission_gateway.dart:18–35` · `lib/features/home/data/remote/streak_flame_gateway.dart:31–39` · `lib/features/home/data/remote/supabase_period_yuzu_leaderboard_gateway.dart:18–38` |
| [VERIFIED] | Camera/gallery, inline AI scan and labels | `/scan` bottom sheet | DONE | Picker or web-camera path, image preparation, Edge call, local save and inline overlay are connected. Actual production AI call and rotation results remain unverified. | `lib/core/routes/app_router.dart:206–215` · `lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart:106–216,257–278,396,474,825–841` · `lib/features/ai_scan/presentation/providers/scan_provider.dart:67–104` |
| [VERIFIED] | Template picker, label fields, sticker/style editor, emoji | Scan and Library detail subviews | DONE | Inline controls switch word, phonetic, and meaning visibility. Template/style access is entitlement-aware. Custom templates are persisted through preferences. | `lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart:557–601` · `lib/features/ai_scan/presentation/widgets/note_template_selector.dart:17–35,118` · `lib/features/ai_scan/presentation/label_template_store.dart:35–88` · `lib/features/ai_scan/presentation/widgets/custom_label_style_editor.dart:766` · `lib/features/ai_scan/presentation/widgets/emoji_picker_dialog.dart:31` |
| [VERIFIED] | Legacy standalone scan result | `/scan-overlay` with `extra` | DEAD | Still registered and renders with a valid record. The only source producer found is `scanAndNavigate()`, whose callers are tests. Main flow shows the result in place. | `lib/core/routes/app_router.dart:217–230` · `lib/features/ai_scan/presentation/controllers/scan_flow_controller.dart:16–34` · `lib/features/ai_scan/presentation/screens/scan_result_overlay_screen.dart:11–32` · `test/features/ai_scan/scan_flow_controller_test.dart:79,110` |
| [VERIFIED] | Library, saving detected words and photo note detail | `/storage` and `/storage/:photoNoteId` | DONE | Successful scan saves a local result; Library lists stored photos and uses saved detections plus corrections in detail. Detail is keyed by note ID. | `lib/features/ai_scan/presentation/providers/scan_provider.dart:88–100` · `lib/core/routes/app_router.dart:149–172,197–205` · `lib/features/library/presentation/screens/storage_album_screen.dart:944` · `lib/features/library/presentation/screens/storage_album_detail.dart:254,457–470` |
| [VERIFIED] | Selected vocabulary list | `/storage/vocabulary` | PARTIAL | Photo selection opens real vocabulary UI. The GoRouter route requires a Dart list of selected notes in `extra`, so the URL alone cannot identify the selection on reload. The legacy `SelectedVocabScreen` is a separate unused scaffold. | `lib/core/routes/app_router.dart:174–188` · `lib/features/library/presentation/screens/storage_album_screen.dart:51,827,874` · `lib/features/ai_scan/presentation/screens/selected_vocab_screen.dart:9–17` |

| [VERIFIED] | Albums / collections | `/storage` → Albums | PARTIAL | Creation, selection, photo assignment and opening album photos are implemented locally. Cloud worker rejects album/album-membership entities. No separate deck UI surfaced in the route/review inventory. | `lib/features/library/presentation/screens/storage_album_albums.dart:157–165,293,657,707` · `lib/features/library/presentation/screens/storage_album_screen.dart:900,1029–1045` · `lib/features/library/application/library_sync_worker.dart:314–320` |
| [VERIFIED] | Library Trash, restore, media recovery | `/storage` → Trash or `/storage/trash`; Library detail/settings | DONE | Trash route, soft delete, restore and explicit recovery code are present. Retention and permanent deletion go through the Library services. Cloud behavior depends on rollout and consent. | `lib/core/routes/app_router.dart:190–195` · `lib/features/library/presentation/screens/storage_album_screen.dart:589–711,1170–1202` · `lib/features/library/presentation/screens/storage_album_recovery.dart:72,302–312` · `lib/features/library/application/library_photo_note_deletion_service.dart:3` |
| [VERIFIED] | Daily lesson, practice, replay and photo games | Home map or Library detail → `/lesson` | PARTIAL | Photo order, single fill and multi-fill have controller handlers, grading, persistence, pause/resume, and submission. Route requires a `LessonStartRequest` in `extra`. Generic cross-device scheduler is unverified. | `lib/core/routes/app_router.dart:93–107` · `lib/features/library/presentation/screens/storage_album_detail.dart:813,862–905` · `lib/features/mini_games/application/lesson_session_controller.dart:211,305,343,422–480,509–598,683–721` |
| [VERIFIED] | SRS and progress | Home/daily lessons; legacy vocabulary repository | PARTIAL | Live lesson mastery is distinct from `SrsProgress`. The legacy repo increments review counts and takes a caller-supplied next date. Library cloud worker rejects SRS entities. No routed automatic review queue surfaced. | `lib/features/library/domain/entities/learning_models.dart:89–122` · `lib/features/home/data/repositories/vocab_repository.dart:47–71` · `lib/features/library/application/library_sync_worker.dart:314–320` |
| [VERIFIED] | Profile, account settings, backup and theme | `/settings` from Home | PARTIAL | Profile reads, account/contact RPCs, language editor, reset/sign-out, and backup actions are wired. App supplies `AppTheme.light`. The separate theme provider is a `StateProvider<bool>` and does not establish a persisted toggle. Version shown in settings is hardcoded. | `lib/features/home/presentation/screens/home_screen.dart:180` · `lib/features/settings/presentation/providers/current_user_profile_provider.dart:46` · `lib/features/settings/data/account_contact_repository.dart:50–88` · `lib/features/settings/presentation/screens/settings_screen.dart:241,300,563–567,729,794,1065` · `lib/app.dart:65–69` · `lib/core/theme/theme_provider.dart:1–4` |
| [VERIFIED] | Paywall, entitlement and scan quotas | Settings placeholders, scan, template picker | PARTIAL | Subscription read and capabilities exist. Vision owns server entitlement resolution plus ledger reservation. Paywall is empty and payment code simulates a transaction. Billing activation is unverified. | `lib/core/entitlements/entitlement_provider.dart:8–93` · `lib/features/settings/presentation/widgets/pro_paywall_modal.dart:9–12` · `lib/core/services/payment_service.dart:42–84` · `supabase/functions/gemini-vision-scan/index.ts:307–349` |
| [VERIFIED] | Friends, requests, accepted list, contact and add/search | `/friends` | PARTIAL | UI, RPCs, cache and realtime invalidation exist. Remote owner resolution requires the staging hostname even when the feature flag is true. Account/friend phone-related code remains alongside email/contact flows. | `lib/features/friends/presentation/screens/friends_leaderboard_screen.dart:20,83,316` · `lib/features/friends/presentation/widgets/add_friend_sheet.dart:33` · `lib/features/friends/presentation/providers/friends_provider.dart:20,44–50` · `lib/features/friends/data/datasources/friends_supabase_datasource.dart:115–159,199–241,275–277` |
| [VERIFIED] | Learning groups, create/join, invite, management, announcements, assignments | `/groups` via Friends | PARTIAL | Group list, create/join, group management and learning workspace are present. Group provider remote ownership is staging-only, and actual teacher approval/assignment writes remain unverified. | `lib/features/groups/presentation/groups_screen.dart:12,229,268,326` · `lib/features/groups/presentation/group_management_sheet.dart:27–64,368,437,477,751,797` · `lib/features/groups/presentation/groups_provider.dart:16,42–48` |
| [VERIFIED] | Operational inbox, direct chat, group chat, translation, album image, correction, annotation and dictionary | App-wide chat overlay; friend/group actions | PARTIAL | The overlay, SQLite relay and gateway expose these flows. Remote factory requires staging. Working-tree social group changes have dedicated widget tests whose run is blocked by the absent Flutter SDK. | `lib/app.dart:59–64,75–82` · `lib/features/chat/presentation/operational_chat_overlay.dart:552,723,1516–1711` · `lib/features/chat/presentation/operational_chat_provider.dart:96–111,160–185` · `lib/features/chat/data/operational_chat_supabase_gateway.dart:140–214,322–468,582–723` · `lib/features/chat/presentation/operational_chat_dictionary_sheet.dart:6` · `test/features/chat/operational_social_group_ui_test.dart:115–359` |
| [VERIFIED] | Solo arena lobby, battle, result | `/solo-arena` from Friends; battle and result have no normal route | STUB | Three scaffold classes exist. Lobby is reachable; battle and result lack routed callers. Match datasource is separate from the scaffold UI. | `lib/core/routes/app_router.dart:234–239` · `lib/features/friends/presentation/screens/friends_leaderboard_screen.dart:431` · `lib/features/solo_arena/presentation/screens/solo_lobby_screen.dart:9–19` · `lib/features/solo_arena/presentation/screens/solo_battle_screen.dart:9–19` · `lib/features/solo_arena/presentation/screens/solo_result_screen.dart:9–19` |
| [VERIFIED] | Pet Shop | `/pet-shop` tab | STUB | Renders a coming-soon message; datasource methods for catalogue/purchase/equip exist separately. | `lib/shared/navigation/bottom_nav_bar.dart:105` · `lib/features/pet_shop/presentation/screens/pet_shop_screen.dart:59–92` · `lib/features/pet_shop/data/datasources/shop_supabase_datasource.dart:18–87` |
| [VERIFIED] | Notification center and transient feedback | Notification center unrouted; feedback overlays inside app | STUB | Notification center and item are placeholders. There is a notification data source for list/read operations and a separate functioning transient banner. Push registration and delivery were not demonstrated. | `lib/features/notifications/presentation/screens/notification_center_screen.dart:9–17` · `lib/features/notifications/presentation/widgets/notification_item.dart:9–12` · `lib/features/notifications/data/datasources/notification_supabase_datasource.dart:11–38` · `lib/shared/widgets/top_notification.dart:128–182` |
| [VERIFIED] | Offline Library, lessons and cached account/social state | App startup/resume, Library, lessons, chat | PARTIAL | Owner-scoped SQLite/files and caches exist. Cloud backup defaults off via build flag and requires consent. Fresh scan inference requires a networked Edge call. Cross-device coverage varies by entity and remote environment. | `lib/app.dart:59–82` · `lib/features/library/presentation/providers/library_sync_provider.dart:15–36` · `lib/features/library/application/library_sync_worker.dart:55–75,314–320` · `lib/features/chat/data/operational_chat_database.dart:14–41` · `lib/core/services/gemini_vision_service.dart:64–89` |

- [VERIFIED] **UI without a connected service:** the shop placeholder, Solo scaffolds and empty paywall above have adjacent data/service code but no connected purchase/match/payment screen. The Library album UI has a local store and lacks a cloud entity contract (`lib/features/library/application/library_sync_worker.dart:314–320`).

- [VERIFIED] **Backend source without a consumer UI:** SQL scan ledger cleanup, model health, chat translation wakeup, and change-feed routines are infrastructure. The legacy notification, arena, and shop datasources have no normal UI caller in the symbol search. Teacher verification is represented in SQL; no matching administrative route surfaced (`supabase/migrations/20261013120000_add_teacher_identity_contract.sql:1`, `lib/core/routes/app_router.dart:93–270`; see route/symbol and SQL evidence appendices).

## 3. Supabase data model

- [VERIFIED] The requested project `vmxonxqxrlkssdzsucrg` matches `assets/config/client.config:1`. `supabase/.temp/project-ref:1` names another project. Production metadata commands explicitly supplied the requested ref.
- [UNKNOWN] Production schema, migration drift, enum/view/routine signatures, cron, bucket and effective grant metadata. The CLI failed during login-role setup with HTTP 403. The public OpenAPI metadata request returned HTTP 401. The full read-only catalog SQL and raw failures are below.
- [VERIFIED] The source DDL appendix provides raw table columns, types, nullability/defaults, key/constraint/index/trigger statements, enums/views, RPC signatures, policy text, and cron/bucket statements with path:line. These are historical definitions. The snapshot contains `ai_scan_requests` and `pull_library_delta` (`supabase/schema/supabase_schema_final_secure.sql:202,913`). Search found the following table declarations in migrations without matching declarations in the snapshot: `gemini_model_health`, `chat_conversations`, `daily_missions` and `learning_groups` (`supabase/migrations/20260815141623_add_gemini_model_health.sql:3`, `supabase/migrations/20260915120000_add_operational_chat_security.sql:39`, `supabase/migrations/20260928120000_add_daily_mission_contract.sql:39`, `supabase/migrations/20261013140000_add_learning_groups.sql:6`). `README.md:146` directs readers to migrations for the contract.

### Dart mapping to the source schema

The raw Dart index includes direct calls, dynamic table constants, RPC call sites and row codecs. Private tables are represented by their server contracts and projections. The live schema comparison is pending.

| Finding | SQL tables | Flutter read/write and mapping evidence |
|---|---|---|
| [VERIFIED] | `users`, `user_settings`, `user_language_profiles` | `lib/features/home/data/datasources/user_supabase_datasource.dart:13–69` reads/writes maps. Onboarding uses `OnboardingData` (`lib/features/onboarding/data/repositories/onboarding_repository.dart:33–50`); settings reads profile (`lib/features/settings/presentation/providers/current_user_profile_provider.dart:46`). Language profile read/upsert (`lib/features/language_profile/data/language_profile_repository.dart:21–38`). Placeholder `UserModel` is separate (`lib/features/auth/data/models/user_model.dart:4–15`). |
| [VERIFIED] | `lessons`, `vocabularies`, `user_vocab_progress` | `VocabRepository` raw maps and progress upserts (`lib/features/home/data/repositories/vocab_repository.dart:11–71`). |
| [VERIFIED] | `photo_notes`, `media_assets`, `scan_runs`, `vocab_detections`, `vocab_annotations` | Upserts and delta decode in `lib/features/library/data/remote/supabase_library_sync_gateway.dart:35–60,111–229,280–442`. `PhotoNote`, `MediaAsset`, `ScanRun`, `VocabDetection` and `VocabAnnotation` (`lib/features/library/domain/entities/photo_note.dart:4`, `lib/features/library/domain/entities/media_asset.dart:4`, `lib/features/library/domain/entities/scan_models.dart:5,81,126`). `StorageService` has an older note access path (`lib/core/services/storage_service.dart:112–138`). |
| [VERIFIED] | `photo_note_vocabularies`, `library_change_events` | No direct client access found for the initial join table (`supabase/migrations/20260725204011_initial_schema.sql:65–69`). Change events are consumed via `pull_library_delta` and `LibraryCloudDelta` (`supabase/migrations/20260910120000_add_library_cloud_pull_feed.sql:8–25,132`, `lib/features/library/data/remote/supabase_library_sync_gateway.dart:35–60`). |
| [VERIFIED] | `solo_arena_matches`, `pet_items`, `user_pet_inventory`, `shop_purchases`, `notifications` | Raw maps/writes in `lib/features/solo_arena/data/datasources/solo_arena_supabase_datasource.dart:12–93`, `lib/features/pet_shop/data/datasources/shop_supabase_datasource.dart:11–87`, `lib/features/notifications/data/datasources/notification_supabase_datasource.dart:11–38`. No normal UI callers surfaced. |
| [VERIFIED] | `subscriptions`, private account contact/settings history and promotion records | `lib/core/entitlements/entitlement_provider.dart:80–93` reads subscription maps; server has a separate entitlement store (`supabase/functions/gemini-vision-scan/index.ts:66–70,316–320`). Account contact RPC mapping in `lib/features/settings/data/account_contact_repository.dart:50–105`; private SQL definitions at `supabase/migrations/20260924120000_add_verified_account_contacts.sql:56–90`. |
| [VERIFIED] | `friends` and private discovery settings/events/rate limits | RPCs and Realtime subscribe in `lib/features/friends/data/datasources/friends_supabase_datasource.dart:115–159,178–241,275–277`; `FriendConnection` and `FriendDiscoverySettings` in `lib/features/friends/domain/entities/friend_entity.dart:201,273`. Chat reads `friends` directly (`lib/features/chat/presentation/operational_chat_provider.dart:480`). Private definitions at `supabase/migrations/20260922120000_add_friend_management_contract.sql:84–115`. |
| [VERIFIED] | Legacy `chat_messages`; `chat_conversations`, `chat_members`, `chat_operational_messages`, `chat_translations`, `chat_corrections`, `chat_correction_events`, `chat_slang_annotations` and private provider/social group audit tables | Operational calls and projections in `lib/features/chat/data/operational_chat_supabase_gateway.dart:322–468,560–723`. Domain types `ChatConversation`, `SocialChatMember`, `OperationalChatMessage`, `OperationalChatCorrection`, `OperationalChatAnnotation` and `OperationalChatTranslation` (`lib/features/chat/domain/operational_chat.dart:276,357,423,609,783,908`). The initial SQL `chat_messages` (`supabase/migrations/20260725204011_initial_schema.sql:112–118`) is a separate shape from the local chat outbox (`lib/features/chat/data/operational_chat_database.dart:24–41`) and from the operational remote table. |
| [VERIFIED] | `daily_missions`, `lesson_completion_receipts`, `yuzu_reward_ledger`, `lesson_streak_days`, `manual_streak_days` | Indirect access via `lib/features/home/data/remote/supabase_daily_mission_gateway.dart:18–35`, `lib/features/home/data/remote/streak_flame_gateway.dart:31–39`, `lib/features/home/data/remote/supabase_period_yuzu_leaderboard_gateway.dart:18–38` and `lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37,63`. Raw SQL appendix contains the table statements. |
| [VERIFIED] | `teacher_profiles`, `learning_groups`, `learning_group_members`, `learning_group_invites`, `learning_group_announcements` and private teacher/group state | Group RPCs and Realtime at `lib/features/groups/data/groups_supabase_gateway.dart:68–130,149–223,253–346,592–599`; projection types in `lib/features/groups/domain/group_models.dart:114,175,232,452–527`. Private teacher verification, join/rate limit, audit and assignment/share/progress tables are server-side. |
| [VERIFIED] | `ai_scan_requests`, `gemini_model_health` | Server ledger and model health bindings (`supabase/functions/gemini-vision-scan/index.ts:66–83,346–348,427`). Dart maps the scan endpoint response (`lib/core/services/gemini_vision_service.dart:64–89`) and has no direct table binding in the search. |

- [UNKNOWN] Production Dart mismatches. Source drift and the legacy/operational Chat shape distinction are documented above. Effective live nullability, defaults, constraints and RPC result shapes could not be compared.

## 4. Security

- [VERIFIED] The initial migration enables RLS on each of its listed public tables and creates `USING (true)` catalogue SELECT policies for `lessons`, `vocabularies` and `pet_items` (`supabase/migrations/20260725204011_initial_schema.sql:160–174,193–197`). The health migration scopes its unrestricted SELECT predicate to `authenticated` and assigns write policies to `service_role` (`supabase/migrations/20260815141623_add_gemini_model_health.sql:12–37`). The appendix contains the exact source policies, grants and RLS switches.

- [INFERRED] `private.chat_translation_provider_state` has a source DDL declaration with no matching RLS enable line in the source search (`supabase/migrations/20260918120000_add_chat_translation_queue_claim.sql:63`). Its effective production exposure depends on the applied catalog, schema exposure and grants.
- [VERIFIED] Source declares both `photo_notes` and `chat_album_images` private. Library uses `<owner UUID>/<media UUID>/<variant>.<extension>` with signed URLs and owner-prefix policies. Chat uses `<sender UUID>/<message UUID>/image.<extension>` with sender/member-related predicates (`lib/core/services/storage_service.dart:29–50,94–102`, `lib/features/chat/application/operational_chat_relay.dart:69–80`, `supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:283–324`, `supabase/migrations/20260929132557_add_chat_album_image_shares.sql:150–212`). Raw bucket and policy statements are below.
- [VERIFIED] `pubspec.yaml:64–69` declares `assets/config/client.config` and `lib/main.dart:24` loads it. Dart build-time overrides are `SUPABASE_URL` and `SUPABASE_ANON_KEY` (`lib/core/services/supabase_service.dart:21–28`). The prior debug APK contains `client.config` with bytes identical to the checkout and has no `.env` entry or manifest reference. `scan_feature_handoff.md:860–861` describes an earlier packaging arrangement. Current `.env` is ignored and appears in historic commits. Configuration values are omitted.
- [VERIFIED] Vision reads `GEMINI_API_KEY`, `GEMINI_BASE_URL`, `GEMINI_MODEL`, the Supabase URL/service role and public auth key variables. Translation worker reads Supabase URL/service role, `CHAT_TRANSLATION_TRIGGER_SECRET`, `CHAT_TRANSLATION_API_KEY`, `CHAT_TRANSLATION_BASE_URL` and `CHAT_TRANSLATION_PROVIDER`. Wakeup SQL reads Vault entries (`supabase/functions/gemini-vision-scan/index.ts:59–83`, `supabase/functions/gemini-vision-scan/scan_gateway.ts:13–18`, `supabase/functions/_shared/auth.ts:47–55`, `supabase/functions/chat-translation-worker/index.ts:10–20`, `supabase/migrations/20260918130000_add_chat_translation_worker_wakeup.sql:19–25`).
- [VERIFIED] Current Dart/assets/Edge pattern scan and an all-refs `git log -p` scan found no matching credential-shaped values. The history scan reported historical `.env` assignment names separately, with values omitted. The pattern check has limited coverage of custom key formats and does not establish rotation or revocation. Raw redacted output follows.
- [UNKNOWN] Effective live RLS-off tables, exact anon reads/writes, policies, storage visibility, actual secret configuration, and security/performance advisor results. The API metadata failure is scoped to that endpoint. See production command output.

## 5. Edge Functions and AI pipeline

| Finding | Function | Source contract |
|---|---|---|
| [VERIFIED] | `gemini-vision-scan` | Flutter sends HTTP POST with access token and request ID/image. Edge accepts binary JPEG or JSON `image_base64` and `request_id`, validates input and calls Supabase `/auth/v1/user` even though local gateway `verify_jwt = false`. Entitlement and reservation precede AI spend, and repeated IDs can replay a successful result. Success is words/boxes plus scan metadata. Explicit error branches cover bad input, invalid output, upstream, auth, ledger, open circuit and timeout. Client timeout `90 s`, auth `2,000 ms`, upstream attempt `35,000 ms`, attempt cap `2` are copied from named source constants. `lib/core/services/gemini_vision_service.dart:40,64–89` · `supabase/config.toml:391–395` · `supabase/functions/gemini-vision-scan/image_payload.ts:1–2,55–112` · `supabase/functions/_shared/auth.ts:29,64–121` · `supabase/functions/gemini-vision-scan/index.ts:307–389,460–653,721–840` · `supabase/functions/gemini-vision-scan/gemini_client.ts:12–15,418` |
| [VERIFIED] | `chat-translation-worker` | SQL wakeup/cron POST uses `x-chat-translation-trigger`. Its handler takes no job content from caller, claims from the server queue, returns `204` for idle or JSON for status, translation ID, attempt count, optional error code and request ID. Error response branches include `405`, `401` and `503`. Local `verify_jwt = false`. Provider timeout `15,000 ms`. `supabase/config.toml:396–400` · `supabase/migrations/20260918130000_add_chat_translation_worker_wakeup.sql:19–45,97` · `supabase/functions/chat-translation-worker/handler.ts:38–82` · `supabase/functions/chat-translation-worker/contracts.ts:3–5` |

- [VERIFIED] **Model and circuit.** Vision defaults to Vilao OpenAI-compatible `gemini-3.8-flash`, read from `GEMINI_MODEL` if set, with `fallbackModel: null`. The generic chain retries selected failures. Search did not surface the exact `MODEL_CHAIN` or `NO_FALLBACK_CODES` identifiers. Current control uses policy predicates and upstream status handling. Configured Edge health store attaches the circuit RPCs; the SQL table is `gemini_model_health`. Worker provider selection is independent and the Gemini translation model constant is `gemini-3-flash-preview` (`supabase/functions/gemini-vision-scan/scan_gateway.ts:4–32`, `supabase/functions/gemini-vision-scan/model_policy.ts:31–61`, `supabase/functions/gemini-vision-scan/gemini_client.ts:12–15,368–427,476–613`, `supabase/functions/gemini-vision-scan/index.ts:72–83,427`, `supabase/migrations/20260815141623_add_gemini_model_health.sql:3–12`, `supabase/migrations/20260829152311_add_gemini_model_circuit_breaker.sql:354–366`, `supabase/functions/chat-translation-worker/index.ts:14–33`, `supabase/functions/chat-translation-worker/contracts.ts:3`).
- [VERIFIED] **Prompt and hierarchy.** Handler uses its inline `PROMPT`; `scan_prompt.ts` defines a separate prompt with tests. Local response parser requires `schema_version: 2` and `object`, `part`, or `unknown` kinds, versus the request's `object/contained_object/component` taxonomy. The parser runs before ranking. Ranking is legacy area by default, overridden by `GEMINI_HIERARCHY_RANKING_ENABLED` or the canary pathname. `supabase/functions/gemini-vision-scan/index.ts:147–176,223–228,400–430,590–653` · `supabase/functions/gemini-vision-scan/scan_prompt.ts:1–53` · `supabase/functions/gemini-vision-scan/detection_hierarchy.ts:1–17,39–44,67–102,124–144`.
- [VERIFIED] **Image and labels.** Picker → decoded dimensions → JPEG ladder → local JPEG → Edge inference → local save and overlay. Dimensions `[1024,896,768,640,512,384]` and qualities `[85,70,55,40,25,15]` are source constants. Cap `300 × 1024 = 307,200 bytes`. Encoder sets `keepExif: false`. Native app documents store and browser Library blob store are the local variants; cloud backup is a separate path. The label solver handles boxes, geometry, connector rendering, smaller-font and overlap/edge fallbacks. Last-resort output can overlap forbidden zones or other labels (`lib/features/ai_scan/data/services/scan_image_compressor.dart:11–60`, `lib/features/ai_scan/data/services/scan_image_storage_io.dart:16,49`, `lib/features/ai_scan/data/services/scan_image_storage_web.dart:10–45`, `lib/features/ai_scan/presentation/providers/scan_provider.dart:67–104`, `lib/features/library/application/library_sync_worker.dart:214–227`, `lib/features/ai_scan/presentation/widgets/vocab_canvas_overlay.dart:348,524`, `lib/features/vocab_scan/domain/label_placement_solver.dart:39–44,217,268,308,729,761–767`).
- [VERIFIED] **Deno check.** Both local entrypoints passed `deno check index.ts` in their own working directories. Both Deno unit suites passed with type checking and without a network permission flag. Raw command results follow.
- [UNKNOWN] Actual deployed functions, live provider/model overrides, canary availability, circuit state, provider retention, image orientation normalization and boxes on representative physical devices. Source `keepExif: false` verifies the metadata option. It does not by itself establish physical output orientation.

## 6. Business logic location

| Finding | Dart decisions affecting data | Server boundary and evidence |
|---|---|---|

| [VERIFIED] | Unicode normalization, eligible/deduplicated questions, grading of order and fill, mastery, attempt storage, replay window. | Flutter sends totals, evidence, versions, IDs and timestamps; SQL validates completion and settles reward/streak. `lib/features/mini_games/domain/lesson_game.dart:23,222–270` · `lib/features/mini_games/application/lesson_source_builder.dart:139–212` · `lib/features/mini_games/application/lesson_question_builder.dart:92–136` · `lib/features/mini_games/application/lesson_session_controller.dart:343–383,422–480,683–721` · `lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37` · `supabase/migrations/20261004120000_settle_lesson_rewards.sql:109,136,204,328` |
| [VERIFIED] | Legacy review counter and caller-selected mastery / next due date. | Repository performs read-then-upsert increment; separate SRS model exists. Library cloud worker rejects SRS entity. `lib/features/home/data/repositories/vocab_repository.dart:47–71` · `lib/features/library/domain/entities/learning_models.dart:89–122` · `lib/features/library/application/library_sync_worker.dart:314–320` |
| [VERIFIED] | Scan-to-note creation, media renditions, local vocabulary matching and correction precedence, and album membership. | Edge provides detections; Dart constructs Library data and sync sends a subset. `lib/features/ai_scan/data/datasources/scan_result_local_datasource.dart:94–132` · `lib/features/library/data/local/sqlite_library_store.dart:363–399,642–716` · `lib/features/library/presentation/screens/storage_album_detail.dart:457–470` · `lib/features/library/application/library_sync_worker.dart:214–320` |
| [VERIFIED] | Trash window (`Duration(days: 30)`), restore/purge behavior, media integrity and deferred deletes. | Dart controls local timing and cloud cleanup gateway calls direct deletion operations. `lib/features/library/application/library_photo_note_deletion_service.dart:3` · `lib/features/library/application/library_sync_worker.dart:177–205` · `lib/features/library/data/remote/supabase_library_sync_gateway.dart:235–272` |
| [VERIFIED] | Library date selection, Home summary/cache projection and requested leaderboard period. | SQL owns leaderboard and streak settlement. `lib/features/library/presentation/screens/storage_album_screen.dart:257–273` · `lib/features/home/presentation/providers/home_provider.dart:126–155` · `lib/features/home/presentation/screens/home_screen.dart:34–35` · `lib/features/home/data/remote/supabase_period_yuzu_leaderboard_gateway.dart:18–38` · `lib/features/home/data/remote/streak_flame_gateway.dart:31–39` |
| [VERIFIED] | UI entitlement/template gates, mocked payment and legacy client wallet/shop writes. | Vision separately checks server entitlement and quotas. In dormant shop code balance is read and decremented before separate inventory/purchase writes. `lib/core/entitlements/entitlement_provider.dart:8–93` · `lib/features/ai_scan/presentation/widgets/note_template_selector.dart:17–35` · `lib/core/services/payment_service.dart:42–84` · `lib/features/pet_shop/data/datasources/shop_supabase_datasource.dart:32–62` · `supabase/functions/gemini-vision-scan/index.ts:316–349` |
| [VERIFIED] | Cached friend/group lists and cursor handling, group deadline calculation, chat outbox, attachments and optimistic state. | Social RPCs and Supabase permissions enforce server-side constraints for their separate paths. `lib/features/friends/data/repositories/cached_friends_repository.dart:49–88` · `lib/features/groups/presentation/group_learning_provider.dart:146` · `lib/features/chat/application/operational_chat_relay.dart:69–80` · `lib/features/chat/data/operational_chat_database.dart:24–41,254` |

## 7. Client state and sync readiness

- [VERIFIED] **Storage.** Library uses native SQLite/files and the web WASM/browser blob adapters. Lesson uses local SQLite session storage. Chat uses separate SQLite with the durable message row as the outbox. Groups and Friends have their own caches. SharedPreferences holds onboarding, language profile, templates, Home summary, daily target and legacy weekly leaderboard state (`pubspec.yaml:28–30,68–69`, `lib/features/library/data/local/library_database_factory_web.dart:2`, `lib/features/library/data/local/library_web_media_blob_store.dart:5`, `lib/features/mini_games/application/lesson_session_controller.dart:3,706–709`, `lib/features/chat/data/operational_chat_database.dart:14–41`, `lib/features/groups/data/local/groups_database.dart:48`, `lib/features/friends/data/repositories/cached_friends_repository.dart:49–88`, `lib/features/onboarding/application/onboarding_status_store.dart:37–49`, `lib/features/language_profile/application/language_profile_store.dart:37–47`, `lib/features/ai_scan/presentation/label_template_store.dart:35–88`, `lib/features/home/presentation/providers/home_provider.dart:126–155`, `lib/features/home/presentation/providers/daily_lesson_provider.dart:207–220`, `lib/features/home/data/local/weekly_yuzu_leaderboard_cache.dart:13–37`).
- [VERIFIED] **Writes and invalidation.** Library saves locally, processes outbox retries, and requires advancing pull cursors. Sync acknowledgements can compare expected `updatedAt`. Friend pagination rejects non-advancing cursors. Friends, Groups and Chat wire Realtime; Library uses the delta feed. Lesson completion has a separate sync payload. `lib/features/ai_scan/presentation/providers/scan_provider.dart:88–104` · `lib/features/library/application/library_sync_worker.dart:55–75,133–156,288–320` · `lib/features/library/application/library_cloud_pull_worker.dart:68–103` · `lib/features/library/data/local/sqlite_library_store.dart:2253` · `lib/features/friends/data/repositories/cached_friends_repository.dart:49–88` · `lib/features/friends/data/datasources/friends_supabase_datasource.dart:275–277` · `lib/features/groups/data/groups_supabase_gateway.dart:592–599` · `lib/features/chat/data/operational_chat_supabase_gateway.dart:863–875` · `lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37`.
- [VERIFIED] **IDs and soft deletes.** Dart creates scan request, album and operation UUIDs. Lesson uses injected attempt IDs and derives the replay ID. Chat attachment path embeds the message ID. The initial SQL supplies DB UUID defaults for a photo note and match, and Library sync upserts explicit client primary IDs. Note deletion writes `deleted_at` and can later use hard-delete APIs (`lib/core/utils/random_uuid.dart:4`, `lib/core/services/gemini_vision_service.dart:23`, `lib/features/library/presentation/screens/storage_album_screen.dart:988,1029,1045`, `lib/features/mini_games/application/lesson_session_controller.dart:369,427,440`, `lib/features/chat/application/operational_chat_relay.dart:69`, `supabase/migrations/20260725204011_initial_schema.sql:56–57,71–72`, `lib/features/library/data/remote/supabase_library_sync_gateway.dart:218–254`).
- [INFERRED] A separate client can diverge on grading/replay and cannot recover request objects from the existing Flutter URLs alone. Album and SRS sharing depends on a contract beyond the current worker (`lib/core/routes/app_router.dart:93–107,174–188`, `lib/features/library/application/library_sync_worker.dart:314–320`).
- [UNKNOWN] Effects of browser eviction, production consent, multi-device edit races, Realtime delivery, cross-device delete/restore and conflict resolution observed on actual accounts. The staging Library integration test is opt-in (`test/features/library/data/remote/library_sync_staging_e2e_test.dart:27–29,462–470`).

## 8. Code health

- [VERIFIED] **Dead/scaffold checks.** `scanAndNavigate()` has test-only callers, while its target screen is still referenced by the router. Solo lobby/battle/result are placeholders. Unused legacy vocabulary/notification screens, empty theme/paywall widgets and provisional photo game providers are additional scaffolds. The deprecated connector constant aliases `connectorSubtleCurveMaxLength`. `lib/core/routes/app_router.dart:217–239` · `lib/features/ai_scan/presentation/controllers/scan_flow_controller.dart:16–34` · `test/features/ai_scan/scan_flow_controller_test.dart:110` · `lib/features/ai_scan/presentation/screens/selected_vocab_screen.dart:9–17` · `lib/features/notifications/presentation/screens/notification_center_screen.dart:9–17` · `lib/features/settings/presentation/widgets/theme_toggle_button.dart:9–12` · `lib/features/settings/presentation/widgets/pro_paywall_modal.dart:9–12` · `lib/features/mini_games/photo_order_quiz/presentation/providers/photo_order_quiz_provider.dart:14` · `lib/features/mini_games/photo_letter_fill/presentation/providers/photo_letter_fill_provider.dart:14` · `lib/features/vocab_scan/domain/label_connector_geometry.dart:15–17`.
- [VERIFIED] **Errors, i18n and accessibility.** Startup prints initialization problems, Auth maps failures to `AsyncError` and scan has typed preparation and cleanup paths. Semantics and tooltips exist in navigation, auth, chat and scan. UI text includes inline Vietnamese. Source search reported no localization delegate or global Crashlytics/Sentry/error hook (`lib/main.dart:24–87`, `lib/features/auth/presentation/providers/auth_provider.dart:27,131,160`, `lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart:216–251`, `lib/shared/navigation/bottom_nav_bar.dart:134,172`, `lib/features/auth/presentation/screens/auth_screen.dart:605,671`, `lib/features/chat/presentation/operational_chat_overlay.dart:1671,1711`, `lib/app.dart:65–73`).
- [VERIFIED] **Platforms.** Android app declares Internet/network state, launcher icon and deep links. `minSdk = 24` and JVM `17` are Gradle constants; release uses debug signing (`android/app/src/main/AndroidManifest.xml:2–8,26–36`, `android/app/build.gradle.kts:9–39`). iOS source has camera/photo rationale, URL schemes and launch storyboard; AppIcon, `com.capyvocab.app` and OS target `13.0` appear in Xcode configuration (`ios/Runner/Info.plist:19–42,67`, `ios/Runner.xcodeproj/project.pbxproj:349–385,540–586`). Existing Web code has a browser camera and WASM SQLite adapter (`pubspec.yaml:28–30,68–69`, `lib/features/ai_scan/presentation/widgets/camera_capture_session_web.dart:7–8`).
- [UNKNOWN] **Fresh coverage and device status.** No eligible current LCOV was produced. Arithmetic when available is `100 × sum(LH) / sum(LF)` from `coverage/lcov.info`. Both current operands are unknown. Fresh Flutter pass/fail counts, Android rebuild, iOS build/signing, merged Android plugin permissions, actual assistive technology behavior and browser/device acceptance were not verified. Deno results are recorded below.

## 9. Docs versus reality

| Finding | Document | Source comparison |
|---|---|---|
| [VERIFIED] | `docs/scan-feature.md:116,855–863` and `scan_feature_handoff.md:112,849–861` describe root dotenv startup/packaging. `docs/huong_dan_cai_dat_api_key.md:160–214` describes a Flutter client-key option. | Current Flutter reads `client.config`. Its inspected APK contains that asset without root `.env`. `README.md:41–43` describes the current contract. `pubspec.yaml:64–69` · `lib/main.dart:24` |
| [VERIFIED] | `docs/scan-feature.md:462–465` and `scan_feature_handoff.md:458–459` give different older chains; `pubspec.yaml:17` mentions Gemini 1.5; `docs/architecture.md:98–106` diagrams a model chain. | Current gateway config uses single selected model `gemini-3.8-flash` by default; `README.md:103` and `huong_dan_cai_dat_api_key.md:28` agree. `supabase/functions/gemini-vision-scan/scan_gateway.ts:4–32` |
| [VERIFIED] | `docs/scan-feature.md:71` and `scan_feature_handoff.md:67` describe no scan-image upload/album sync. | Initial save is local. Optional consent-gated Library sync can upload images, while album membership has no cloud worker contract. `lib/features/library/application/library_sync_worker.dart:214–227,314–320` |
| [VERIFIED] | `scan_feature_handoff.md:856–861` describes a Gemini key in the Flutter dotenv example. | `.env.example:1–2` includes only the Supabase URL/public client credential names. Vision secret is read server-side (`supabase/functions/gemini-vision-scan/index.ts:59`). |
| [VERIFIED] | `docs/two_photo_games_rules_plan.md:62,93,169,178` describes persistence, pause/resume and reward as future or conditional. | Integrated controller already has durable attempts, pause/resume, sync submission and server reward settlement. The plan retains open scope questions. `lib/features/mini_games/application/lesson_session_controller.dart:509–598,683–721` · `lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37` · `supabase/migrations/20261004120000_settle_lesson_rewards.sql:204,328` |
| [VERIFIED] | Snapshot `supabase/schema/supabase_schema_final_secure.sql:202,913` and historical verification (`CURRENT_STATE.md:12`, `db_status.md:1–14`). | Snapshot misses later declarations identified in section 3. The historical test counts belong to earlier source. Settings also displays a version distinct from the package version (`lib/features/settings/presentation/screens/settings_screen.dart:563–567`, `pubspec.yaml:4`). |
| [VERIFIED] | `plan_business.md:55–57,232–237,648` describes tier-specific models and Pro fallback. | The current scan gateway sets the same selected model independently of tier and a null fallback. Entitlement and ledger checks remain in source. `supabase/functions/gemini-vision-scan/scan_gateway.ts:25–32` · `supabase/functions/gemini-vision-scan/index.ts:316–349` |
| [VERIFIED] | `docs/data/c4a_chat_translation_contract.md:52` lists the C4A model and `db_supabase_status.md:66` records Chat relay default off. | Current worker has a different Gemini model constant and a provider selector. Relay source flag defaults true and the remote path still requires the staging hostname. `supabase/functions/chat-translation-worker/contracts.ts:3` · `supabase/functions/chat-translation-worker/index.ts:14–33` · `lib/features/chat/presentation/operational_chat_provider.dart:22,96–111` |

## 10. Open questions for the owner

- [UNKNOWN] Which incomplete features count toward core completion: SRS, cross-device collections, Arena, Shop/paywall, notification center, social, or the scan/Library/lesson loop? (`lib/features/library/application/library_sync_worker.dart:314–320`, `lib/core/routes/app_router.dart:234–245`, `lib/features/notifications/presentation/screens/notification_center_screen.dart:9–17`.)
- [UNKNOWN] Which read-only access can confirm the requested project's catalog, grants, migrations, bucket configuration, advisor results and deployed code? (`supabase/.temp/project-ref:1`; production failure evidence below.)
- [UNKNOWN] Which staging-gated social flows and Library backup switches belong in production and the future web app? (`lib/features/friends/presentation/providers/friends_provider.dart:20,44–50`, `lib/features/groups/presentation/groups_provider.dart:16,42–48`, `lib/features/chat/presentation/operational_chat_provider.dart:96–111,160–185`, `lib/features/library/presentation/providers/library_sync_provider.dart:15–18`.)
- [UNKNOWN] What URL/deep-link and restoration behavior is required for scan results, selected words and lesson sessions? (`lib/core/routes/app_router.dart:93–107,174–188,217–230`.)
- [UNKNOWN] Which model, provider, hierarchy mode and rotation cases define production acceptance? (`supabase/functions/gemini-vision-scan/scan_gateway.ts:13–18`, `supabase/functions/gemini-vision-scan/index.ts:223–228`, `supabase/functions/chat-translation-worker/index.ts:14–33`.)
- [UNKNOWN] What is the intended shared contract for scoring, replay, rewards, review scheduling, dedup, album membership, consent and concurrent edits? (`lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37`, `lib/features/home/data/repositories/vocab_repository.dart:47–71`, `lib/features/library/application/library_sync_worker.dart:314–320`.)

- [UNKNOWN] What is the current verified Flutter/release environment and the evidence for email/OAuth delivery, iOS provisioning and device/browser/a11y acceptance? (`pubspec.yaml:6–7`, `android/app/build.gradle.kts:29–32`, `ios/Runner.xcodeproj/project.pbxproj:349–385`, `supabase/config.toml:219–250`.)

## 11. Summary table

“Evidence gate” means current verification is missing. “Owner scope” marks an open product requirement.

| Area | Status | Blocking core app done? | Blocking web-ready? | Evidence |
|---|---|---|---|---|
| Auth / onboarding | Source wired | Production acceptance gate | Production acceptance gate | `lib/core/routes/app_router.dart:48–75` |
| Scan / vocabulary / label overlay | Source wired; production inference unknown | Fresh end-to-end evidence gate | Live contract evidence gate | `lib/features/ai_scan/presentation/providers/scan_provider.dart:67–104` |
| Library / albums / SRS | Local flow present; cloud contract partial | Owner scope | Yes if shared albums or SRS are required | `lib/features/library/application/library_sync_worker.dart:314–320` |
| Lessons / practice / rewards | Client grades and submits; server settlement in SQL | Fresh runtime evidence gate | Shared contract and parity open | `lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart:25–37` |
| Friends / Groups / Chat | Staging host gates in source | Owner scope | Yes if offered on production | `lib/features/chat/presentation/operational_chat_provider.dart:96–111` |
| Arena / Shop / Billing / Notices | Placeholder or partial | Owner scope | Owner scope | `lib/core/routes/app_router.dart:234–245` · `lib/features/notifications/presentation/screens/notification_center_screen.dart:9–17` |
| Production catalog, RLS, Storage and functions | Unknown | Evidence gate | Evidence gate | Section 3–5 production command output |
| Tests and platform builds | Deno verified; Flutter blocked; Android debug signing configured | Evidence gate | Evidence gate for Flutter web baseline | Section 8 · `android/app/build.gradle.kts:29–32` |

## Execution evidence

### Flutter command output from the temporary copy

```text
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:2 char:1
+ flutter --version
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
 
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:3 char:1
+ flutter pub get
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
 
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:4 char:1
+ flutter analyze
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
 
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:5 char:1
+ flutter test
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
 
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:6 char:1
+ flutter test --coverage
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
 
flutter : The term 'flutter' is not recognized as the name of a cmdlet, function, script file, or operable program. 
Check the spelling of the name, or if a path was included, verify that the path is correct and try again.
At line:7 char:1
+ flutter build apk --debug
+ ~~~~~~~
    + CategoryInfo          : ObjectNotFound: (flutter:String) [], CommandNotFoundException
    + FullyQualifiedErrorId : CommandNotFoundException
```

Cached SDK discovery fields from the existing package configuration:

```text
generator        : pub
generatorVersion : 3.12.2
flutterRoot      : file:///D:/05_DevTools/flutter_sdk
flutterVersion   : 3.44.4
pubCache         : file:///C:/Users/LEGION/AppData/Local/Pub/Cache
```

### Production Supabase output

Supabase CLI version from `supabase --version`: `2.114.0`. The first two attempts omitted `--linked` and returned a CLI flag error. The subsequent commands used the required flag.

Initial CLI probe, including function listing:

```text
{"_tag":"Error","error":{"code":"LegacyDbQueryMutuallyExclusiveFlagsError","message":"--project-ref only applies when targeting the linked project; use it with --linked (not --local or --db-url)"}}
{"_tag":"Error","error":{"code":"LegacyDbAdvisorsMutuallyExclusiveFlagsError","message":"--project-ref only applies when targeting the linked project; use it with --linked (not --local or --db-url)"}}
{"_tag":"Error","error":{"code":"LegacyFunctionsListUnexpectedStatusError","message":"unexpected list functions status 403: {\"message\":\"Your account does not have the necessary privileges to access this endpoint. For more details, refer to our documentation https://supabase.com/docs/guides/platform/access-control\"}"}}
```

Output for production SQL login probe, security/performance advisors, and migration history, in command order:

```text
Initialising login role...
{"_tag":"Error","error":{"code":"LegacyDbConfigLoginRoleStatusError","message":"unexpected login role status 403: {\"message\":\"Your account does not have the necessary privileges to access this endpoint. For more details, refer to our documentation https://supabase.com/docs/guides/platform/access-control\"}"}}
Initialising login role...
{"_tag":"Error","error":{"code":"LegacyDbConfigLoginRoleStatusError","message":"unexpected login role status 403: {\"message\":\"Your account does not have the necessary privileges to access this endpoint. For more details, refer to our documentation https://supabase.com/docs/guides/platform/access-control\"}"}}
Initialising login role...
{"_tag":"Error","error":{"code":"LegacyDbConfigLoginRoleStatusError","message":"unexpected login role status 403: {\"message\":\"Your account does not have the necessary privileges to access this endpoint. For more details, refer to our documentation https://supabase.com/docs/guides/platform/access-control\"}"}}
```

Live catalog query output:

```text
Initialising login role...
{"_tag":"Error","error":{"code":"LegacyDbConfigLoginRoleStatusError","message":"unexpected login role status 403: {\"message\":\"Your account does not have the necessary privileges to access this endpoint. For more details, refer to our documentation https://supabase.com/docs/guides/platform/access-control\"}"}}
```

Exact SQL submitted with `db query --linked --project-ref vmxonxqxrlkssdzsucrg --file audit-catalog.sql`. It requests metadata only. Scheduled command bodies are omitted to avoid exposing embedded credentials.

```sql
BEGIN TRANSACTION READ ONLY;
SELECT 'column' AS kind, table_schema AS schema_name, table_name AS object_name, to_jsonb(c) AS metadata FROM information_schema.columns c WHERE table_schema IN ('public','private','auth','storage')

UNION ALL SELECT 'relation_rls', n.nspname, r.relname, jsonb_build_object('kind',r.relkind,'rls',r.relrowsecurity,'forced',r.relforcerowsecurity,'anon_select',has_table_privilege('anon',r.oid,'SELECT'),'anon_insert',has_table_privilege('anon',r.oid,'INSERT'),'anon_update',has_table_privilege('anon',r.oid,'UPDATE'),'anon_delete',has_table_privilege('anon',r.oid,'DELETE')) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage') AND r.relkind IN ('r','p','v','m','f')
UNION ALL SELECT 'constraint', n.nspname, r.relname, jsonb_build_object('name',c.conname,'type',c.contype,'definition',pg_get_constraintdef(c.oid)) FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'index',schemaname,tablename,to_jsonb(i) FROM pg_indexes i WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'policy',schemaname,tablename,to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'trigger',n.nspname,r.relname,jsonb_build_object('name',t.tgname,'enabled',t.tgenabled,'definition',pg_get_triggerdef(t.oid)) FROM pg_trigger t JOIN pg_class r ON r.oid=t.tgrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE NOT t.tgisinternal AND n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'routine',n.nspname,p.proname,jsonb_build_object('arguments',pg_get_function_arguments(p.oid),'identity',pg_get_function_identity_arguments(p.oid),'returns',pg_get_function_result(p.oid),'language',l.lanname,'security_definer',p.prosecdef,'anon_execute',has_function_privilege('anon',p.oid,'EXECUTE')) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace JOIN pg_language l ON l.oid=p.prolang WHERE n.nspname IN ('public','private','auth','storage') AND p.prokind IN ('f','p')
UNION ALL SELECT 'enum',n.nspname,t.typname,jsonb_build_object('label',e.enumlabel,'order',e.enumsortorder) FROM pg_enum e JOIN pg_type t ON t.oid=e.enumtypid JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'view',n.nspname,r.relname,jsonb_build_object('definition',pg_get_viewdef(r.oid)) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE r.relkind IN ('v','m') AND n.nspname IN ('public','private','auth','storage')
ORDER BY 1,2,3,4;
SELECT id, name, public, file_size_limit, allowed_mime_types FROM storage.buckets ORDER BY id;
SELECT jobid, jobname, schedule, active FROM cron.job ORDER BY jobid;
SELECT version, name FROM supabase_migrations.schema_migrations ORDER BY version;
ROLLBACK;
```

Public REST OpenAPI probe with the checked-in client credential, scoped to the requested host:

```text
HTTP 401
{"message":"Secret API key required","hint":"Only secret API keys can be used for this endpoint."}
```

### Deno checks and test counts

Raw Deno type check output and captured process exit statuses:

```text
deno 2.9.5 (stable, release, x86_64-pc-windows-msvc)
v8 15.0.245.2-rusty
typescript 6.0.3
deno : Check index.ts
At line:5 char:1
+ deno check index.ts 2>&1 | Tee-Object '../../../audit-vision-deno.log ...
+ ~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : NotSpecified: (Check index.ts:String) [], RemoteException
    + FullyQualifiedErrorId : NativeCommandError
 
deno : Check index.ts
At line:9 char:1
+ deno check index.ts 2>&1 | Tee-Object '../../../audit-translation-den ...
+ ~~~~~~~~~~~~~~~~~~~~~~~~
    + CategoryInfo          : NotSpecified: (Check index.ts:String) [], RemoteException
    + FullyQualifiedErrorId : NativeCommandError
 
VISION_EXIT=0 TRANSLATION_EXIT=0
```

Raw Deno test tail for each suite and exit statuses:

```text
VISION_EXIT=0
TRANSLATION_EXIT=0
running 4 tests from ./scan_ledger_test.ts
reserve uses the short database RPC and authenticated server identity ... ok (5ms)
reserve returns a completed result for idempotent replay ... ok (487Âµs)
success completion records RPD and cost telemetry without image data ... ok (574Âµs)
database failures are distinguishable and fail before duplicate work ... ok (639Âµs)
running 2 tests from ./scan_prompt_test.ts
prompt requests broad coverage without requiring a fabricated minimum ... ok (866Âµs)
prompt allows only evidence-backed same-type subtypes ... ok (95Âµs)

ok | 80 passed | 0 failed (920ms)

unknown provider exception maps to a safe network failure ... ok (142Âµs)
provider timeout aborts the request and schedules one timeout failure ... ok (11ms)
invalid provider text becomes a terminal output failure ... ok (313Âµs)
invalid provider text becomes a terminal output failure ... ok (186Âµs)
output length follows Unicode code points like PostgreSQL char_length ... ok (282Âµs)
ambiguous success persistence never writes a contradictory failure ... ok (348Âµs)
failure persistence error remains recoverable by lease expiry ... ok (197Âµs)
structured logs contain metadata but no content, token, or exception body ... ok (195Âµs)

ok | 52 passed | 0 failed (275ms)
```

### Redacted Git patch-history results

```text
git log exit: 0
Credential-shaped diff lines. Output is commit and path only:
Historical .env assignment names. Values omitted:
a0ee7a2259f02ed4bd8592e35470d282d69b4380 .env SUPABASE_ANON_KEY
f40a1fa4e913e6c6815968dc59f6ee4509dd0e08 .env SUPABASE_ANON_KEY
```

## Evidence appendix

### Repository tree

Input is git ls-files -co --exclude-standard, reduced to the first three path components. Ignored files and empty directories are outside the listing.

```text
.
├── .claude/
│   └── skills/
│       ├── flutter-build-responsive-layout/
│       ├── flutter-expert/
│       ├── frontend-design/
│       ├── mobile-design/
│       ├── ponytail/
│       ├── senior-frontend/
│       ├── ui-design-system/
│       ├── ui-ux-pro-max/
│       └── using-superpowers/
├── android/
│   ├── app/
│   │   ├── src/
│   │   └── build.gradle.kts
│   ├── gradle/
│   │   └── wrapper/
│   ├── .gitignore
│   ├── build.gradle.kts
│   ├── gradle.properties
│   ├── gradlew
│   ├── gradlew.bat
│   └── settings.gradle.kts
├── assets/
│   ├── config/
│   │   └── client.config
│   ├── fonts/
│   │   ├── Fredoka-Variable.ttf
│   │   ├── KetchupManis.otf
│   │   ├── KetchupManis.ttf
│   │   ├── Nunito-Variable.ttf
│   │   ├── OFL-Fredoka.txt
│   │   ├── OFL-Nunito.txt
│   │   ├── SweetOrange.otf
│   │   └── SweetOrange.ttf
│   ├── images/
│   │   ├── deery-email-avatar.jpg
│   │   ├── fluent_fire_3d.png
│   │   ├── fluent_fire_LICENSE.txt
│   │   ├── fluent_light_bulb_3d.png
│   │   ├── fluent_light_bulb_LICENSE.txt
│   │   ├── learning_map_forest_background.png
│   │   └── winner_laurel.png
│   ├── DeerLogin.mp4
│   └── DeerOnboarding.mp4
├── docs/
│   ├── architecture/
│   │   └── offline_ml_storage.md
│   ├── baselines/
│   │   ├── p0_20260827/
│   │   └── p6-verification-20260901.md
│   ├── data/
│   │   ├── c2_operational_chat_contract.md
│   │   ├── c3a_operational_chat_local_contract.md
│   │   ├── c3b_operational_chat_supabase_contract.md
│   │   ├── c3c_operational_chat_ui_smoke.md
│   │   ├── c4a_chat_translation_contract.md
│   │   ├── library_data_contract.md
│   │   ├── m2a_sqlite_spike.md
│   │   ├── m2b_sqlite_repository.md
│   │   ├── m2c_native_scan_persistence.md
│   │   ├── m3a_cloud_contract.md
│   │   ├── m3b_outbox_sync_worker.md
│   │   ├── m3c_runtime_sync.md
│   │   ├── m4_cloud_metadata_pull.md
│   │   ├── privacy_and_retention.md
│   │   └── production_library_rollout.md
│   ├── architecture.md
│   ├── backend_friends_library_chat_audit_2026-10-01.md
│   ├── coin_rules_plan.md
│   ├── daily_flame_checkin.md
│   ├── design-system.md
│   ├── fluent_fire_asset.md
│   ├── fluent_light_bulb_asset.md
│   ├── github-app-sync-2026-11-12.md
│   ├── github-group-sync-2026-11-03.md
│   ├── github-home-sync-2026-10-07.md
│   ├── github-vilao-sync.md
│   ├── huong_dan_cai_dat_api_key.md
│   ├── learning_map_background.md
│   ├── scan-feature.md
│   ├── two_photo_games_rules_plan.md
│   └── winner_laurel_asset.md
├── ios/
│   ├── Flutter/
│   │   ├── AppFrameworkInfo.plist
│   │   ├── Debug.xcconfig
│   │   └── Release.xcconfig
│   ├── Runner.xcodeproj/
│   │   ├── project.xcworkspace/
│   │   ├── xcshareddata/
│   │   └── project.pbxproj
│   ├── Runner.xcworkspace/
│   │   ├── xcshareddata/
│   │   └── contents.xcworkspacedata
│   ├── Runner/
│   │   ├── Assets.xcassets/
│   │   ├── Base.lproj/
│   │   ├── AppDelegate.swift
│   │   ├── Info.plist
│   │   ├── Runner-Bridging-Header.h
│   │   └── SceneDelegate.swift
│   ├── RunnerTests/
│   │   └── RunnerTests.swift
│   └── .gitignore
├── lib/
│   ├── core/
│   │   ├── constants/
│   │   ├── entitlements/
│   │   ├── routes/
│   │   ├── services/
│   │   ├── theme/
│   │   ├── utils/
│   │   └── widgets/
│   ├── features/
│   │   ├── ai_scan/
│   │   ├── auth/
│   │   ├── chat/
│   │   ├── friends/
│   │   ├── groups/
│   │   ├── home/
│   │   ├── language_profile/
│   │   ├── library/
│   │   ├── mini_games/
│   │   ├── notifications/
│   │   ├── onboarding/
│   │   ├── pet_shop/
│   │   ├── settings/
│   │   ├── solo_arena/
│   │   └── vocab_scan/
│   ├── shared/
│   │   ├── navigation/
│   │   └── widgets/
│   ├── app.dart
│   └── main.dart
├── supabase/
│   ├── functions/
│   │   ├── _shared/
│   │   ├── chat-translation-worker/
│   │   └── gemini-vision-scan/
│   ├── migrations/
│   │   ├── 20260725204011_initial_schema.sql
│   │   ├── 20260729065229_add_auto_create_public_user_trigger.sql
│   │   ├── 20260729065255_restrict_photo_notes_bucket_listing.sql
│   │   ├── 20260729074440_harden_users_arena_and_photo_notes_rls.sql
│   │   ├── 20260730074054_add_onboarding_fields_to_users.sql
│   │   ├── 20260730074241_add_onboarding_fields_to_users.sql
│   │   ├── 20260730091212_complete_onboarding_rpc.sql
│   │   ├── 20260730145012_secure_public_profile_projection.sql
│   │   ├── 20260730151830_harden_onboarding_security.sql
│   │   ├── 20260801070841_clear_duplicate_test_phone_and_add_unique.sql
│   │   ├── 20260801072258_add_username_phone_availability_rpc.sql
│   │   ├── 20260804065808_add_reset_my_onboarding_debug_rpc.sql
│   │   ├── 20260806080704_add_study_end_time_and_update_onboarding_rpc.sql
│   │   ├── 20260806081825_allow_overnight_study_time_range.sql
│   │   ├── 20260815141623_add_gemini_model_health.sql
│   │   ├── 20260827203358_harden_subscription_entitlements.sql
│   │   ├── 20260828173421_add_ai_scan_request_ledger.sql
│   │   ├── 20260828174457_restrict_ai_scan_ledger_service_role.sql
│   │   ├── 20260829152311_add_gemini_model_circuit_breaker.sql
│   │   ├── 20260903120000_add_library_cloud_storage_contract.sql
│   │   ├── 20260910120000_add_library_cloud_pull_feed.sql
│   │   ├── 20260914120000_add_chat_language_profiles.sql
│   │   ├── 20260915120000_add_operational_chat_security.sql
│   │   ├── 20260916120000_add_onboarding_language_preferences.sql
│   │   ├── 20260917120000_merge_onboarding_language_contracts.sql
│   │   ├── 20260918120000_add_chat_translation_queue_claim.sql
│   │   ├── 20260918125000_enable_chat_translation_wakeup_extensions.sql
│   │   ├── 20260918130000_add_chat_translation_worker_wakeup.sql
│   │   ├── 20260920120000_add_chat_correction_resolution_audit.sql
│   │   ├── 20260920130000_add_chat_manual_span_annotations.sql
│   │   ├── 20260921120000_add_vilao_chat_translation_v2.sql
│   │   ├── 20260922120000_add_friend_management_contract.sql
│   │   ├── 20260923120000_accept_supabase_auth_phone_format.sql
│   │   ├── 20260924120000_add_verified_account_contacts.sql
│   │   ├── 20260928120000_add_daily_mission_contract.sql
│   │   ├── 20260928130000_ensure_daily_mission.sql
│   │   ├── 20260928140000_enable_users_realtime.sql
│   │   ├── 20260929132557_add_chat_album_image_shares.sql
│   │   ├── 20260929143000_add_chat_album_image_labels.sql
│   │   ├── 20260930130000_restore_chat_label_validator_execute.sql
│   │   ├── 20260930160000_add_lesson_completion_sync.sql
│   │   ├── 20261001014150_harden_friend_client_writes.sql
│   │   ├── 20261001014152_validate_chat_image_payloads.sql
│   │   ├── 20261001014515_order_library_change_feed.sql
│   │   ├── 20261001014725_retry_chat_image_cleanup.sql
│   │   ├── 20261004120000_settle_lesson_rewards.sql
│   │   ├── 20261004130000_add_weekly_yuzu_leaderboard.sql
│   │   ├── 20261008120000_add_period_yuzu_leaderboard.sql
│   │   ├── 20261008130000_add_daily_flame_checkin.sql
│   │   ├── 20261008173000_rank_wallet_and_earned_coins.sql
│   │   ├── 20261013120000_add_teacher_identity_contract.sql
│   │   ├── 20261013130000_harden_teacher_verification_service_auth.sql
│   │   ├── 20261013140000_add_learning_groups.sql
│   │   ├── 20261017120000_add_learning_group_chat.sql
│   │   ├── 20261020120000_add_learning_group_management_reads.sql
│   │   ├── 20261020130000_add_learning_group_assignments.sql
│   │   ├── 20261021110000_add_gemini_chat_translation_v3.sql
│   │   ├── 20261021120000_add_social_group_chat.sql
│   │   └── 20261022120000_complete_social_group_beta.sql
│   ├── schema/
│   │   └── supabase_schema_final_secure.sql
│   ├── templates/
│   │   ├── confirmation.html
│   │   └── recovery.html
│   ├── tests/
│   │   ├── account_contacts_bootstrap.sql
│   │   ├── account_contacts_security.sql
│   │   ├── backend_audit_bootstrap.sql
│   │   ├── backend_audit_security.sql
│   │   ├── chat_annotation_c6d_security.sql
│   │   ├── chat_correction_c6c_security.sql
│   │   ├── chat_operational_bootstrap.sql
│   │   ├── chat_operational_security.sql
│   │   ├── chat_translation_queue_pre_migration.sql
│   │   ├── chat_translation_queue_security.sql
│   │   ├── chat_translation_v3_security.sql
│   │   ├── chat_translation_wakeup_bootstrap.sql
│   │   ├── chat_translation_wakeup_security.sql
│   │   ├── friend_f1_bootstrap.sql
│   │   ├── friend_f1_concurrency_verify.sql
│   │   ├── friend_f1_concurrent_send_a.sql
│   │   ├── friend_f1_concurrent_send_b.sql
│   │   ├── friend_f1_pre_migration.sql
│   │   ├── friend_f1_security.sql
│   │   ├── group_gt1_bootstrap.sql
│   │   ├── group_gt1_security.sql
│   │   ├── group_gt2_bootstrap.sql
│   │   ├── group_gt2_concurrency_approve.sql
│   │   ├── group_gt2_concurrency_setup.sql
│   │   ├── group_gt2_concurrency_verify.sql
│   │   ├── group_gt2_security.sql
│   │   ├── group_gt3_bootstrap.sql
│   │   ├── group_gt3_security.sql
│   │   ├── group_gt4_security.sql
│   │   ├── group_gt5_bootstrap.sql
│   │   ├── group_gt5_security.sql
│   │   ├── home_daily_flame_security.sql
│   │   ├── home_h2a_bootstrap.sql
│   │   ├── home_h2a_security.sql
│   │   ├── home_h2b_security.sql
│   │   ├── home_h4_completion_sync_security.sql
│   │   ├── home_h5_leaderboard_security.sql
│   │   ├── home_h5_reward_security.sql
│   │   ├── home_period_leaderboard_security.sql
│   │   ├── home_wallet_earned_leaderboard_security.sql
│   │   └── social_group_chat_security.sql
│   ├── .gitignore
│   ├── config.toml
│   └── DATABASE_README.txt
├── test/
│   ├── core/
│   │   ├── entitlements/
│   │   ├── routes/
│   │   ├── services/
│   │   ├── theme/
│   │   ├── app_router_onboarding_cache_test.dart
│   │   └── startup_offline_contract_test.dart
│   ├── features/
│   │   ├── ai_scan/
│   │   ├── auth/
│   │   ├── chat/
│   │   ├── friends/
│   │   ├── groups/
│   │   ├── home/
│   │   ├── language_profile/
│   │   ├── library/
│   │   ├── mini_games/
│   │   ├── onboarding/
│   │   ├── settings/
│   │   └── vocab_scan/
│   ├── shared/
│   │   ├── navigation/
│   │   └── widgets/
│   ├── supabase/
│   │   └── email_templates_test.dart
│   └── widget_test.dart
├── tool/
│   ├── audit_staging_chat_legacy.ps1
│   ├── audit_supabase_library_rollout.ps1
│   ├── backup_staging_database.ps1
│   ├── group_gt2_realtime_smoke_test.dart
│   ├── group_gt3_realtime_smoke_test.dart
│   ├── resume_staging_chat_translation_e2e.ps1
│   ├── run_bluestacks.ps1
│   ├── run_staging_chat_translation_e2e.ps1
│   ├── run_staging_device_smoke.ps1
│   ├── run_staging_friend_f6_e2e.ps1
│   ├── run_staging_group_gt1_smoke.ps1
│   ├── run_staging_group_gt2_smoke.ps1
│   ├── run_staging_group_gt3_smoke.ps1
│   ├── run_staging_group_gt4_smoke.ps1
│   ├── run_staging_group_gt5_smoke.ps1
│   ├── run_staging_home_h5_smoke.ps1
│   ├── run_staging_language_profile_smoke.ps1
│   ├── run_staging_library_sync_e2e.ps1
│   ├── run_staging_operational_chat_smoke.ps1
│   ├── test_account_contacts_schema.ps1
│   ├── test_backend_audit_schema.ps1
│   ├── test_chat_annotation_c6d.ps1
│   ├── test_chat_correction_c6c.ps1
│   ├── test_chat_operational_schema.ps1
│   ├── test_chat_translation_queue.ps1
│   ├── test_daily_flame_management.ps1
│   ├── test_friend_f1_schema.ps1
│   ├── test_group_gt1_schema.ps1
│   ├── test_group_gt2_schema.ps1
│   ├── test_group_gt3_schema.ps1
│   ├── test_group_gt4_schema.ps1
│   ├── test_group_gt5_schema.ps1
│   ├── test_home_h2a_schema.ps1
│   ├── test_social_group_chat_schema.ps1
│   ├── test_staging_chat_translation_preflight.ps1
│   └── test_wallet_earned_leaderboard_management.ps1
├── web/
│   ├── icons/
│   │   ├── Icon-192.png
│   │   ├── Icon-512.png
│   │   ├── Icon-maskable-192.png
│   │   └── Icon-maskable-512.png
│   ├── favicon.png
│   ├── index.html
│   ├── manifest.json
│   ├── sqflite_sw.js
│   └── sqlite3.wasm
├── .env.example
├── .gitignore
├── .metadata
├── AGENTS.md
├── analysis_options.yaml
├── auth.md
├── chat_DB.md
├── CLAUDE.md
├── CURRENT_STATE.md
├── db_status.md
├── db_supabase_status.md
├── deno.lock
├── friend.md
├── GEMINI.md
├── group.md
├── home.md
├── huong_dan_cai_dat_api_key.md
├── package-lock.json
├── package.json
├── plan_business.md
├── PROJECT_STATUS.md
├── pubspec.lock
├── pubspec.yaml
├── README.md
├── scan_feature_handoff.md
├── skills-lock.json
└── StyleApp.md
```

### Git branch and working changes at audit start

```powershell
git status --short --branch
```

```text
## integration/app-sync-20261112...origin/integration/app-sync-20261112
 M lib/features/chat/presentation/operational_chat_overlay.dart
 M lib/features/chat/presentation/operational_social_group_creator.dart
 M lib/features/chat/presentation/operational_social_group_sheet.dart
?? test/features/chat/operational_social_group_ui_test.dart
```

### Commit history

```powershell
git log --oneline -20
```

```text
7179ac4 feat: integrate home lessons, groups, chat and library workflows
4596ad4 feat(chat): complete bilingual correction and tagging flow
43fe000 fix(chat): bootstrap language profile for new sessions
bed4926 refactor(onboarding): merge language profile step
b7376ef feat(language): clarify communication and learning choices
c12b626 fix(auth): apply email-only contract to staging
e5014d8 feat(friends): enable staging social flow by default
6ac4744 feat(auth): make SMS verification dormant
536db74 feat(auth): require verified account contacts
bd624bb docs(auth): move verification plan to auth.md
72d04fa docs(auth): plan verified account contacts
6fbeb33 refactor(friends): make username the primary discovery flow
60607fb docs(friends): record F6 staging rerun
0a8b395 feat(friends): complete staging-verified friend management
d03c80e fix(library): increase album assignment sticker button size and exclude trashed photos from album count
bedd28e feat(scan): retire legacy models and use Vilao gemini-3.8-flash exclusively
c9a4125 fix(scan): prevent UI lock on cleanup and stabilize native Gemini gateway default
81fb4be chore(supabase): restore staging migrations and translation worker
7f575ef feat(interface): add typography assets and API configuration documentation
d22b796 feat(chat): in-box conversation dialog, album picker, draggable handle and zero-latency bubble
```

### TODO, FIXME and HACK

```powershell
rg --color never -n --no-heading \b(TODO|FIXME|HACK)\b lib supabase/functions supabase/migrations test tool android ios -g !*.lock
```

```text
android\app\build.gradle.kts:30:            // TODO: Add your own signing config for the release build.
lib\features\solo_arena\presentation\widgets\countdown_timer.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\widgets\countdown_timer.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\solo_arena\presentation\widgets\bet_slider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\widgets\bet_slider.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\solo_arena\presentation\screens\solo_result_screen.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\screens\solo_lobby_screen.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\screens\solo_battle_screen.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\providers\solo_arena_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\presentation\providers\solo_arena_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-SOLO-01, FR-SOLO-02, FR-SOLO-03
lib\features\solo_arena\domain\entities\solo_question_entity.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\solo_arena\domain\entities\solo_question_entity.dart:7:  // TODO: khai báo các field tương ứng use case FR-SOLO-02: câu hỏi 4 đáp án
lib\features\settings\presentation\widgets\theme_toggle_button.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\settings\presentation\widgets\theme_toggle_button.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\settings\presentation\widgets\pro_paywall_modal.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\settings\presentation\widgets\pro_paywall_modal.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\settings\presentation\providers\settings_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\settings\presentation\providers\settings_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-SETT-01, FR-SETT-02, UC-SETT-01
lib\features\pet_shop\presentation\widgets\shop_item_card.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\pet_shop\presentation\widgets\shop_item_card.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\pet_shop\presentation\widgets\pet_preview_card.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\pet_shop\presentation\widgets\pet_preview_card.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\pet_shop\presentation\providers\pet_shop_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\pet_shop\presentation\providers\pet_shop_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-SHOP-01, FR-SHOP-02, UC-SHOP: mua + trang bị
lib\features\pet_shop\domain\entities\shop_item_entity.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\pet_shop\domain\entities\shop_item_entity.dart:7:  // TODO: khai báo các field tương ứng use case Linh vật / Trang phục / Hình nền / Solo Item
lib\core\constants\app_strings.dart:1:// TODO: tách toàn bộ chuỗi hiển thị (alert, label...) trong FRD ra đây
lib\core\constants\app_assets.dart:1:// TODO: khai báo đường dẫn asset (mascot svg, icon linh vật, âm thanh...)
lib\features\notifications\presentation\widgets\notification_item.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\notifications\presentation\widgets\notification_item.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\core\widgets\mascot_banner.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\mascot_banner.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\notifications\presentation\screens\notification_center_screen.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\loading_overlay.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\loading_overlay.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\core\widgets\floating_points_effect.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\floating_points_effect.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\features\notifications\presentation\providers\notification_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\notifications\presentation\providers\notification_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-NOTIF-01: 4 loại thông báo + badge chưa đọc
lib\core\widgets\cute_3d_button.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\cute_3d_button.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\core\widgets\custom_confirm_dialog.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\widgets\custom_confirm_dialog.dart:12:    return const SizedBox.shrink(); // TODO: implement UI
lib\core\services\payment_service.dart:43:    // TODO: Kết nối SDK In-App Purchase / MoMo / ZaloPay
lib\features\mini_games\photo_order_quiz\presentation\providers\photo_order_quiz_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\mini_games\photo_order_quiz\presentation\providers\photo_order_quiz_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-GAME1-01, FR-GAME1-02
lib\core\services\confetti_service.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\services\confetti_service.dart:5:  // TODO: implement service methods for Canvas Confetti - pháo hoa khi hoàn thành / mua đồ
lib\core\services\audio_service.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\core\services\audio_service.dart:5:  // TODO: implement service methods for Web Audio API tương đương: beep 880Hz đúng / 220Hz sai
lib\features\mini_games\photo_letter_fill\presentation\providers\photo_letter_fill_provider.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\mini_games\photo_letter_fill\presentation\providers\photo_letter_fill_provider.dart:14:  // TODO: các action nghiệp vụ theo luồng chính trong FR-GAME2-01, FR-GAME2-02
lib\features\ai_scan\domain\entities\photo_note_entity.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\ai_scan\domain\entities\photo_note_entity.dart:7:  // TODO: khai báo các field tương ứng use case Photo Note Template + danh sách từ trích xuất
lib\features\ai_scan\domain\entities\vocab_entity.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\ai_scan\domain\entities\vocab_entity.dart:7:  // TODO: khai báo các field tương ứng use case word, phiên âm, nghĩa, câu ví dụ
lib\features\auth\domain\entities\user_entity.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\auth\domain\entities\user_entity.dart:7:  // TODO: khai báo các field tương ứng use case currentAuthUser state - FR-AUTH
lib\features\ai_scan\presentation\screens\selected_vocab_screen.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\auth\data\models\user_model.dart:2:// TODO: Sinh bởi scaffold tự động từ FRD/Use Case. Cần hiện thực hoá chi tiết.
lib\features\auth\data\models\user_model.dart:8:    // TODO: parse json
lib\features\auth\data\models\user_model.dart:13:    // TODO: serialize
```

```text
len(stdout.splitlines()) = 62
len(re.findall(r"\bTODO\b", stdout)) = 62
len(re.findall(r"\bFIXME\b", stdout)) = 0
len(re.findall(r"\bHACK\b", stdout)) = 0
```

### Direct dependency inventory

Declarations and lockfile versions with representative source hits from rg -n -m 1 package:<dependency> lib test tool -g *.dart. Plugin and tooling use can occur without a Dart import.

| Dependency | Constraint | Lockfile | Declaration | Evidence |
|---|---|---|---|---|
| flutter | Flutter SDK | 0.0.0 | pubspec.yaml:10 | `lib/shared/widgets/top_notification.dart:3`, `lib/shared/widgets/sticker_button.dart:4` Flutter SDK package. |
| supabase_flutter | ^2.8.0 | 2.17.2 | pubspec.yaml:13 | `lib/features/auth/presentation/screens/auth_screen.dart:13`, `lib/features/auth/presentation/providers/auth_provider.dart:4`  |
| flutter_dotenv | ^5.2.0 | 5.2.1 | pubspec.yaml:14 | `lib/main.dart:3`, `lib/core/services/supabase_service.dart:2`  |
| flutter_timezone | 3.0.1 | 3.0.1 | pubspec.yaml:15 | `lib/features/home/presentation/providers/daily_mission_provider.dart:2`  |
| http | ^1.2.1 | 1.6.0 | pubspec.yaml:18 | `lib/core/services/gemini_vision_service.dart:5`, `lib/features/chat/data/operational_chat_supabase_gateway.dart:4`  |
| crypto | ^3.0.7 | 3.0.7 | pubspec.yaml:19 | `lib/features/ai_scan/data/datasources/scan_result_local_datasource.dart:5`, `lib/features/mini_games/application/lesson_source_builder.dart:3`  |
| unorm_dart | ^0.3.2 | 0.3.2 | pubspec.yaml:20 | `lib/features/mini_games/domain/lesson_game.dart:3`  |
| flutter_image_compress | ^2.3.0 | 2.5.1 | pubspec.yaml:23 | `lib/features/ai_scan/data/services/scan_image_compressor.dart:5`  |
| image_picker | ^1.1.0 | 1.2.3 | pubspec.yaml:24 | `lib/features/ai_scan/presentation/widgets/camera_capture_session_web.dart:7`, `lib/features/ai_scan/presentation/widgets/camera_capture_session.dart:2`  |
| path_provider | ^2.1.0 | 2.1.6 | pubspec.yaml:25 | `lib/features/ai_scan/data/services/scan_image_storage_io.dart:4`, `lib/features/library/data/remote/library_sync_gateway_factory_io.dart:4`  |
| sqflite | ^2.3.3 | 2.4.2+1 | pubspec.yaml:28 | `lib/features/mini_games/data/local/sqlite_lesson_session_store.dart:4`, `lib/features/groups/data/local/groups_store.dart:3`  |
| sqflite_common_ffi_web | 1.1.1 | 1.1.1 | pubspec.yaml:30 | `lib/features/library/data/local/library_database_factory_web.dart:2`, `lib/features/library/data/local/library_web_media_blob_store.dart:1`  |
| flutter_riverpod | ^2.5.1 | 2.6.1 | pubspec.yaml:33 | `lib/main.dart:4`, `lib/features/auth/presentation/screens/reset_password_screen.dart:4`  |
| go_router | ^14.2.0 | 14.8.1 | pubspec.yaml:36 | `lib/shared/navigation/bottom_nav_bar.dart:2`, `lib/core/routes/app_router.dart:4`  |
| shared_preferences | ^2.2.3 | 2.5.5 | pubspec.yaml:39 | `lib/core/services/local_storage_service.dart:1`, `lib/features/language_profile/application/language_profile_store.dart:4`  |
| audioplayers | ^6.0.0 | 6.7.1 | pubspec.yaml:42 | No direct Dart import found.  |
| flutter_tts | ^4.0.2 | 4.2.5 | pubspec.yaml:45 | `lib/core/services/tts_service.dart:1`  |
| confetti | ^0.7.0 | 0.7.0 | pubspec.yaml:48 | No direct Dart import found.  |
| video_player | ^2.8.6 | 2.11.1 | pubspec.yaml:51 | `lib/features/auth/presentation/widgets/capy_video_header.dart:2`, `lib/features/onboarding/presentation/widgets/capy_onboarding_header.dart:2`  |
| video_player_win | ^3.2.2 | 3.2.2 | pubspec.yaml:52 | `lib/main.dart:5` See plugin references below. |
| web | ^1.1.1 | 1.1.1 | pubspec.yaml:53 | `lib/features/ai_scan/presentation/widgets/camera_capture_session_web.dart:8`, `lib/features/chat/data/chat_network_status_web.dart:1`  |
| flutter_test | Flutter SDK | 0.0.0 | pubspec.yaml:56 | `test/widget_test.dart:2`, `tool/group_gt3_realtime_smoke_test.dart:4` Flutter SDK test harness. |
| flutter_lints | ^4.0.0 | 4.0.0 | pubspec.yaml:58 | No direct Dart import found. Analyzer include at analysis_options.yaml:7. |
| sqflite_common_ffi | 2.4.0+3 | 2.4.0+3 | pubspec.yaml:60 | `test/features/groups/groups_store_repository_test.dart:10`, `test/features/library/presentation/storage_album_offline_integration_test.dart:15`  |

### Desktop plugin, audio and confetti references

```powershell
rg --color never -n video_player_win|audioplayers|confetti lib test tool macos pubspec.yaml pubspec.lock
```

```text
pubspec.yaml:42:  audioplayers: ^6.0.0
pubspec.yaml:48:  confetti: ^0.7.0
pubspec.yaml:52:  video_player_win: ^3.2.2
pubspec.lock:52:  audioplayers:
pubspec.lock:55:      name: audioplayers
pubspec.lock:60:  audioplayers_android:
pubspec.lock:63:      name: audioplayers_android
pubspec.lock:68:  audioplayers_darwin:
pubspec.lock:71:      name: audioplayers_darwin
pubspec.lock:76:  audioplayers_linux:
pubspec.lock:79:      name: audioplayers_linux
pubspec.lock:84:  audioplayers_platform_interface:
pubspec.lock:87:      name: audioplayers_platform_interface
pubspec.lock:92:  audioplayers_web:
pubspec.lock:95:      name: audioplayers_web
pubspec.lock:100:  audioplayers_windows:
pubspec.lock:103:      name: audioplayers_windows
pubspec.lock:148:  confetti:
pubspec.lock:151:      name: confetti
pubspec.lock:1144:  video_player_win:
pubspec.lock:1147:      name: video_player_win
lib\main.dart:5:import 'package:video_player_win/video_player_win_plugin.dart';
```

### Existing APK asset listing

Python ZipFile.namelist(), binary AssetManifest.bin byte checks and SHA-256 equality. No configuration bytes printed.

```text
build\app\outputs\flutter-apk\app-debug.apk
assets/flutter_assets/assets/config/client.config
assets/flutter_assets/AssetManifest.bin
root .env ZIP entry: False
dotenv basenames under flutter_assets: []
manifest .env markers: []
client.config listed by manifest: True
APK config matches checkout bytes: True
```

### Repository asset and template declarations

```powershell
rg --color never -n "^\s*- .*config|^\s*- .*\.env|^\s*SUPABASE_[A-Z_]+\s*=" pubspec.yaml .env.example assets/config/client.config -o
```

```text
.env.example:1:SUPABASE_URL=
.env.example:2:SUPABASE_ANON_KEY=
pubspec.yaml:65:    - assets/config/client.config
assets/config/client.config:1:SUPABASE_URL=
assets/config/client.config:2:SUPABASE_ANON_KEY=
```

### SQL table definitions in migrations and checked-in snapshot

```powershell
rg --color never --sort path -n -U -i --no-heading "(?m)^[ \t]*create\s+table\s+(?:if not exists\s+)?[^;]+;" supabase/migrations supabase/schema -g *.sql
```

```text
supabase/migrations\20260725204011_initial_schema.sql:7:create table if not exists public.users (
supabase/migrations\20260725204011_initial_schema.sql:8:  id uuid primary key references auth.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:9:  email text unique not null,
supabase/migrations\20260725204011_initial_schema.sql:10:  display_name text not null,
supabase/migrations\20260725204011_initial_schema.sql:11:  avatar_url text default '',
supabase/migrations\20260725204011_initial_schema.sql:12:  study_points int default 0 check (study_points >= 0),
supabase/migrations\20260725204011_initial_schema.sql:13:  streak_days int default 0 check (streak_days >= 0),
supabase/migrations\20260725204011_initial_schema.sql:14:  total_coins int default 100 check (total_coins >= 0),
supabase/migrations\20260725204011_initial_schema.sql:15:  user_level int default 1 check (user_level >= 1),
supabase/migrations\20260725204011_initial_schema.sql:16:  created_at timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:17:  updated_at timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:18:);
supabase/migrations\20260725204011_initial_schema.sql:20:create table if not exists public.user_settings (
supabase/migrations\20260725204011_initial_schema.sql:21:  user_id uuid primary key references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:22:  theme_mode text default 'light' check (theme_mode in ('light', 'dark')),
supabase/migrations\20260725204011_initial_schema.sql:23:  daily_target_words int default 10 check (daily_target_words > 0),
supabase/migrations\20260725204011_initial_schema.sql:24:  reminder_time text default '20:00',
supabase/migrations\20260725204011_initial_schema.sql:25:  sound_effects_enabled boolean default true
supabase/migrations\20260725204011_initial_schema.sql:26:);
supabase/migrations\20260725204011_initial_schema.sql:28:create table if not exists public.lessons (
supabase/migrations\20260725204011_initial_schema.sql:29:  id text primary key,
supabase/migrations\20260725204011_initial_schema.sql:30:  title text not null,
supabase/migrations\20260725204011_initial_schema.sql:31:  category text not null,
supabase/migrations\20260725204011_initial_schema.sql:32:  order_index int not null,
supabase/migrations\20260725204011_initial_schema.sql:33:  min_points_required int default 0
supabase/migrations\20260725204011_initial_schema.sql:34:);
supabase/migrations\20260725204011_initial_schema.sql:36:create table if not exists public.vocabularies (
supabase/migrations\20260725204011_initial_schema.sql:37:  id text primary key,
supabase/migrations\20260725204011_initial_schema.sql:38:  lesson_id text not null references public.lessons(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:39:  word text not null,
supabase/migrations\20260725204011_initial_schema.sql:40:  phonetic text,
supabase/migrations\20260725204011_initial_schema.sql:41:  meaning text not null,
supabase/migrations\20260725204011_initial_schema.sql:42:  example_sentence text,
supabase/migrations\20260725204011_initial_schema.sql:43:  audio_url text
supabase/migrations\20260725204011_initial_schema.sql:44:);
supabase/migrations\20260725204011_initial_schema.sql:46:create table if not exists public.user_vocab_progress (
supabase/migrations\20260725204011_initial_schema.sql:47:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:48:  vocab_id text not null references public.vocabularies(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:49:  mastery_level int default 0 check (mastery_level between 0 and 5),
supabase/migrations\20260725204011_initial_schema.sql:50:  review_count int default 0,
supabase/migrations\20260725204011_initial_schema.sql:51:  last_reviewed_at timestamptz,
supabase/migrations\20260725204011_initial_schema.sql:52:  next_review_at timestamptz not null,
supabase/migrations\20260725204011_initial_schema.sql:53:  primary key (user_id, vocab_id)
supabase/migrations\20260725204011_initial_schema.sql:54:);
supabase/migrations\20260725204011_initial_schema.sql:56:create table if not exists public.photo_notes (
supabase/migrations\20260725204011_initial_schema.sql:57:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:58:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:59:  image_path text not null,
supabase/migrations\20260725204011_initial_schema.sql:60:  template_id text default 'standard',
supabase/migrations\20260725204011_initial_schema.sql:61:  note_title text not null,
supabase/migrations\20260725204011_initial_schema.sql:62:  created_at timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:63:);
supabase/migrations\20260725204011_initial_schema.sql:65:create table if not exists public.photo_note_vocabularies (
supabase/migrations\20260725204011_initial_schema.sql:66:  photo_note_id uuid not null references public.photo_notes(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:67:  vocab_id text not null references public.vocabularies(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:68:  primary key (photo_note_id, vocab_id)
supabase/migrations\20260725204011_initial_schema.sql:69:);
supabase/migrations\20260725204011_initial_schema.sql:71:create table if not exists public.solo_arena_matches (
supabase/migrations\20260725204011_initial_schema.sql:72:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:73:  host_user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:74:  guest_user_id uuid references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:75:  bet_amount int not null check (bet_amount >= 0),
supabase/migrations\20260725204011_initial_schema.sql:76:  winner_id uuid references public.users(id),
supabase/migrations\20260725204011_initial_schema.sql:77:  host_score int default 0,
supabase/migrations\20260725204011_initial_schema.sql:78:  guest_score int default 0,
supabase/migrations\20260725204011_initial_schema.sql:79:  status text default 'waiting'
supabase/migrations\20260725204011_initial_schema.sql:80:    check (status in ('waiting', 'in_progress', 'completed', 'cancelled')),
supabase/migrations\20260725204011_initial_schema.sql:81:  matched_at timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:82:  created_at timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:83:  finished_at timestamptz
supabase/migrations\20260725204011_initial_schema.sql:84:);
supabase/migrations\20260725204011_initial_schema.sql:86:create table if not exists public.pet_items (
supabase/migrations\20260725204011_initial_schema.sql:87:  id text primary key,
supabase/migrations\20260725204011_initial_schema.sql:88:  item_name text not null,
supabase/migrations\20260725204011_initial_schema.sql:89:  price int not null check (price >= 0),
supabase/migrations\20260725204011_initial_schema.sql:90:  rarity text default 'common',
supabase/migrations\20260725204011_initial_schema.sql:91:  category text not null,
supabase/migrations\20260725204011_initial_schema.sql:92:  icon_url text
supabase/migrations\20260725204011_initial_schema.sql:93:);
supabase/migrations\20260725204011_initial_schema.sql:95:create table if not exists public.user_pet_inventory (
supabase/migrations\20260725204011_initial_schema.sql:96:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:97:  item_id text not null references public.pet_items(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:98:  purchased_at timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:99:  is_equipped boolean default false,
supabase/migrations\20260725204011_initial_schema.sql:100:  primary key (user_id, item_id)
supabase/migrations\20260725204011_initial_schema.sql:101:);
supabase/migrations\20260725204011_initial_schema.sql:103:create table if not exists public.friends (
supabase/migrations\20260725204011_initial_schema.sql:104:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:105:  friend_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:106:  status text default 'pending'
supabase/migrations\20260725204011_initial_schema.sql:107:    check (status in ('pending', 'accepted', 'rejected')),
supabase/migrations\20260725204011_initial_schema.sql:108:  created_at timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:109:  primary key (user_id, friend_id)
supabase/migrations\20260725204011_initial_schema.sql:110:);
supabase/migrations\20260725204011_initial_schema.sql:112:create table if not exists public.chat_messages (
supabase/migrations\20260725204011_initial_schema.sql:113:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:114:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:115:  message text not null,
supabase/migrations\20260725204011_initial_schema.sql:116:  is_ai_response boolean default false,
supabase/migrations\20260725204011_initial_schema.sql:117:  timestamp timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:118:);
supabase/migrations\20260725204011_initial_schema.sql:120:create table if not exists public.shop_purchases (
supabase/migrations\20260725204011_initial_schema.sql:121:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:122:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:123:  item_id text not null references public.pet_items(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:124:  amount int not null check (amount >= 0),
supabase/migrations\20260725204011_initial_schema.sql:125:  payment_method text not null,
supabase/migrations\20260725204011_initial_schema.sql:126:  transaction_id text not null,
supabase/migrations\20260725204011_initial_schema.sql:127:  created_at timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:128:);
supabase/migrations\20260725204011_initial_schema.sql:130:create table if not exists public.subscriptions (
supabase/migrations\20260725204011_initial_schema.sql:131:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:132:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:133:  plan_type text not null,
supabase/migrations\20260725204011_initial_schema.sql:134:  status text default 'active'
supabase/migrations\20260725204011_initial_schema.sql:135:    check (status in ('active', 'expired', 'cancelled')),
supabase/migrations\20260725204011_initial_schema.sql:136:  start_date timestamptz default now(),
supabase/migrations\20260725204011_initial_schema.sql:137:  end_date timestamptz not null,
supabase/migrations\20260725204011_initial_schema.sql:138:  created_at timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:139:);
supabase/migrations\20260725204011_initial_schema.sql:141:create table if not exists public.notifications (
supabase/migrations\20260725204011_initial_schema.sql:142:  id uuid primary key default gen_random_uuid(),
supabase/migrations\20260725204011_initial_schema.sql:143:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260725204011_initial_schema.sql:144:  title text not null,
supabase/migrations\20260725204011_initial_schema.sql:145:  body text not null,
supabase/migrations\20260725204011_initial_schema.sql:146:  type text default 'info',
supabase/migrations\20260725204011_initial_schema.sql:147:  is_read boolean default false,
supabase/migrations\20260725204011_initial_schema.sql:148:  created_at timestamptz default now()
supabase/migrations\20260725204011_initial_schema.sql:149:);
supabase/migrations\20260815141623_add_gemini_model_health.sql:3:CREATE TABLE public.gemini_model_health (
supabase/migrations\20260815141623_add_gemini_model_health.sql:4:    model_name TEXT PRIMARY KEY,
supabase/migrations\20260815141623_add_gemini_model_health.sql:5:    is_healthy BOOLEAN NOT NULL DEFAULT TRUE,
supabase/migrations\20260815141623_add_gemini_model_health.sql:6:    consecutive_failures INT NOT NULL DEFAULT 0,
supabase/migrations\20260815141623_add_gemini_model_health.sql:7:    last_success_at TIMESTAMPTZ,
supabase/migrations\20260815141623_add_gemini_model_health.sql:8:    CONSTRAINT gemini_model_health_consecutive_failures_nonnegative
supabase/migrations\20260815141623_add_gemini_model_health.sql:9:        CHECK (consecutive_failures >= 0)
supabase/migrations\20260815141623_add_gemini_model_health.sql:10:);
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:3:CREATE TABLE public.ai_scan_requests (
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:4:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:5:    client_request_id UUID NOT NULL,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:6:    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:7:    service_tier TEXT NOT NULL
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:8:        CHECK (service_tier IN ('free', 'pro')),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:9:    status TEXT NOT NULL DEFAULT 'processing'
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:10:        CHECK (status IN ('processing', 'succeeded', 'failed')),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:11:    model_used TEXT,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:12:    attempt_count INTEGER NOT NULL DEFAULT 0
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:13:        CHECK (attempt_count >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:14:    input_token_count BIGINT NOT NULL DEFAULT 0
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:15:        CHECK (input_token_count >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:16:    output_token_count BIGINT NOT NULL DEFAULT 0
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:17:        CHECK (output_token_count >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:18:    total_token_count BIGINT NOT NULL DEFAULT 0
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:19:        CHECK (total_token_count >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:20:    latency_ms BIGINT CHECK (latency_ms >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:21:    word_count INTEGER CHECK (word_count >= 0),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:22:    error_code TEXT,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:23:    result_json JSONB,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:24:    result_expires_at TIMESTAMPTZ,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:25:    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:26:    completed_at TIMESTAMPTZ,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:27:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:28:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:29:    CONSTRAINT ai_scan_requests_user_client_request_key
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:30:        UNIQUE (user_id, client_request_id),
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:31:    CONSTRAINT ai_scan_requests_result_has_no_image
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:32:        CHECK (result_json IS NULL OR NOT (result_json ? 'image_base64'))
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:33:);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:7:create table if not exists public.media_assets (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:8:  id uuid primary key,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:9:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:10:  content_hash_sha256 text not null check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:11:    content_hash_sha256 ~ '^[0-9a-f]{64}$'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:12:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:13:  original_object_path text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:14:  display_object_path text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:15:  model_input_object_path text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:16:  mime_type text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:17:  width integer not null check (width > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:18:  height integer not null check (height > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:19:  orientation integer not null default 0 check (orientation >= 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:20:  byte_size_original bigint check (byte_size_original >= 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:21:  byte_size_display bigint not null check (byte_size_display >= 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:22:  preprocessing_version text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:23:  capture_source text not null check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:24:    capture_source in ('camera', 'gallery', 'imported', 'migration')
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:25:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:26:  captured_at timestamptz,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:27:  created_at timestamptz not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:28:  updated_at timestamptz not null default now(),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:29:  deleted_at timestamptz,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:30:  sync_version bigint not null default 1 check (sync_version > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:31:  unique (id, user_id),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:32:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:33:    split_part(display_object_path, '/', 1) = user_id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:34:    and split_part(display_object_path, '/', 2) = id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:35:    and split_part(display_object_path, '/', 3)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:36:      ~ '^display\.(jpg|jpeg|png|webp|heic)$'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:37:    and array_length(string_to_array(display_object_path, '/'), 1) = 3
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:38:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:39:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:40:    original_object_path is null or (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:41:      split_part(original_object_path, '/', 1) = user_id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:42:      and split_part(original_object_path, '/', 2) = id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:43:      and split_part(original_object_path, '/', 3)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:44:        ~ '^original\.(jpg|jpeg|png|webp|heic)$'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:45:      and array_length(string_to_array(original_object_path, '/'), 1) = 3
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:46:    )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:47:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:48:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:49:    model_input_object_path is null or (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:50:      split_part(model_input_object_path, '/', 1) = user_id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:51:      and split_part(model_input_object_path, '/', 2) = id::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:52:      and split_part(model_input_object_path, '/', 3)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:53:        ~ '^model_input\.(jpg|jpeg|png|webp|heic)$'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:54:      and array_length(string_to_array(model_input_object_path, '/'), 1) = 3
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:55:    )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:56:  )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:57:);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:59:create table if not exists public.scan_runs (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:60:  id uuid primary key,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:61:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:62:  media_asset_id uuid not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:63:  request_id text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:64:  provider text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:65:  model_name text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:66:  model_version text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:67:  service_tier text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:68:  prompt_version text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:69:  response_schema_version text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:70:  preprocessing_version text not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:71:  raw_response_json jsonb,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:72:  response_hash_sha256 text check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:73:    response_hash_sha256 is null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:74:    or response_hash_sha256 ~ '^[0-9a-f]{64}$'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:75:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:76:  status text not null check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:77:    status in ('pending', 'succeeded', 'failed', 'quarantined')
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:78:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:79:  error_code text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:80:  started_at timestamptz not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:81:  completed_at timestamptz,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:82:  created_at timestamptz not null default now(),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:83:  updated_at timestamptz not null default now(),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:84:  sync_version bigint not null default 1 check (sync_version > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:85:  unique (id, user_id),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:86:  unique (user_id, request_id),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:87:  check (completed_at is null or completed_at >= started_at),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:88:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:89:    status <> 'succeeded'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:90:    or (raw_response_json is not null and response_hash_sha256 is not null)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:91:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:92:  foreign key (media_asset_id, user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:93:    references public.media_assets(id, user_id) on delete cascade
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:94:);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:96:create table if not exists public.vocab_detections (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:97:  id uuid primary key,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:98:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:99:  scan_run_id uuid not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:100:  word_raw text not null check (length(btrim(word_raw)) > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:101:  word_normalized text not null check (length(btrim(word_normalized)) > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:102:  phonetic text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:103:  meaning_vi text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:104:  part_of_speech text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:105:  example_en text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:106:  example_vi text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:107:  bbox_x double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:108:  bbox_y double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:109:  bbox_width double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:110:  bbox_height double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:111:  confidence double precision check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:112:    confidence is null or confidence between 0.0 and 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:113:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:114:  display_order integer not null check (display_order >= 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:115:  created_at timestamptz not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:116:  unique (id, user_id),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:117:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:118:    (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:119:      bbox_x is null and bbox_y is null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:120:      and bbox_width is null and bbox_height is null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:121:    ) or (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:122:      bbox_x between 0.0 and 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:123:      and bbox_y between 0.0 and 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:124:      and bbox_width > 0.0 and bbox_height > 0.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:125:      and bbox_x + bbox_width <= 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:126:      and bbox_y + bbox_height <= 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:127:    )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:128:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:129:  foreign key (scan_run_id, user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:130:    references public.scan_runs(id, user_id) on delete cascade
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:131:);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:133:create table if not exists public.vocab_annotations (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:134:  id uuid primary key,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:135:  user_id uuid not null references public.users(id) on delete cascade,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:136:  detection_id uuid not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:137:  source text not null check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:138:    source in ('user_confirmed', 'user_corrected', 'imported')
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:139:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:140:  quality_status text not null check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:141:    quality_status in ('accepted', 'corrected', 'rejected')
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:142:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:143:  corrected_word text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:144:  corrected_phonetic text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:145:  corrected_meaning_vi text,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:146:  corrected_bbox_x double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:147:  corrected_bbox_y double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:148:  corrected_bbox_width double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:149:  corrected_bbox_height double precision,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:150:  revision integer not null check (revision > 0),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:151:  created_at timestamptz not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:152:  updated_at timestamptz not null,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:153:  deleted_at timestamptz,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:154:  unique (id, user_id),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:155:  unique (detection_id, revision),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:156:  check (updated_at >= created_at),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:157:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:158:    (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:159:      corrected_bbox_x is null and corrected_bbox_y is null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:160:      and corrected_bbox_width is null and corrected_bbox_height is null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:161:    ) or (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:162:      corrected_bbox_x between 0.0 and 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:163:      and corrected_bbox_y between 0.0 and 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:164:      and corrected_bbox_width > 0.0 and corrected_bbox_height > 0.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:165:      and corrected_bbox_x + corrected_bbox_width <= 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:166:      and corrected_bbox_y + corrected_bbox_height <= 1.0
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:167:    )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:168:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:169:  check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:170:    source <> 'user_corrected'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:171:    or corrected_word is not null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:172:    or corrected_phonetic is not null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:173:    or corrected_meaning_vi is not null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:174:    or corrected_bbox_x is not null
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:175:  ),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:176:  foreign key (detection_id, user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:177:    references public.vocab_detections(id, user_id) on delete cascade
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:178:);
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:8:create table if not exists public.library_change_events (
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:9:  sequence bigint generated always as identity primary key,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:10:  user_id uuid not null,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:11:  entity_type text not null check (entity_type in (
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:12:    'media_asset', 'scan_run', 'vocab_detection',
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:13:    'vocab_annotation', 'photo_note'
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:14:  )),
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:15:  entity_id uuid not null,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:16:  media_asset_id uuid,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:17:  photo_note_id uuid,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:18:  operation text not null check (operation in ('upsert', 'delete')),
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:19:  changed_at timestamptz not null default now()
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:20:);
supabase/migrations\20260914120000_add_chat_language_profiles.sql:4:CREATE TABLE public.user_language_profiles (
supabase/migrations\20260914120000_add_chat_language_profiles.sql:5:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:6:    native_language_code TEXT NOT NULL
supabase/migrations\20260914120000_add_chat_language_profiles.sql:7:        CHECK (native_language_code IN ('vi', 'en')),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:8:    learning_language_code TEXT NOT NULL
supabase/migrations\20260914120000_add_chat_language_profiles.sql:9:        CHECK (learning_language_code IN ('vi', 'en')),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:10:    proficiency_level TEXT NOT NULL DEFAULT 'beginner'
supabase/migrations\20260914120000_add_chat_language_profiles.sql:11:        CHECK (proficiency_level IN ('beginner', 'intermediate', 'advanced')),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:12:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:13:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:14:    CHECK (native_language_code <> learning_language_code),
supabase/migrations\20260914120000_add_chat_language_profiles.sql:15:    CHECK (updated_at >= created_at)
supabase/migrations\20260914120000_add_chat_language_profiles.sql:16:);
supabase/migrations\20260915120000_add_operational_chat_security.sql:39:CREATE TABLE public.chat_conversations (
supabase/migrations\20260915120000_add_operational_chat_security.sql:40:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:41:    kind TEXT NOT NULL DEFAULT 'direct' CHECK (kind = 'direct'),
supabase/migrations\20260915120000_add_operational_chat_security.sql:42:    participant_low UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:43:    participant_high UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:44:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:45:    last_message_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:46:    CHECK (participant_low < participant_high),
supabase/migrations\20260915120000_add_operational_chat_security.sql:47:    UNIQUE (participant_low, participant_high)
supabase/migrations\20260915120000_add_operational_chat_security.sql:48:);
supabase/migrations\20260915120000_add_operational_chat_security.sql:49:CREATE TABLE public.chat_members (
supabase/migrations\20260915120000_add_operational_chat_security.sql:50:    conversation_id UUID NOT NULL REFERENCES public.chat_conversations(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:51:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:52:    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:53:    left_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:54:    PRIMARY KEY (conversation_id, user_id),
supabase/migrations\20260915120000_add_operational_chat_security.sql:55:    CHECK (left_at IS NULL OR left_at >= joined_at)
supabase/migrations\20260915120000_add_operational_chat_security.sql:56:);
supabase/migrations\20260915120000_add_operational_chat_security.sql:57:CREATE TABLE public.chat_operational_messages (
supabase/migrations\20260915120000_add_operational_chat_security.sql:58:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:59:    conversation_id UUID NOT NULL REFERENCES public.chat_conversations(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:60:    sender_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:61:    raw_text TEXT NOT NULL CHECK (char_length(raw_text) BETWEEN 1 AND 4000 AND raw_text ~ '[^[:space:]]'),
supabase/migrations\20260915120000_add_operational_chat_security.sql:62:    source_language_code TEXT NOT NULL CHECK (source_language_code IN ('vi', 'en')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:63:    client_generated_id UUID NOT NULL,
supabase/migrations\20260915120000_add_operational_chat_security.sql:64:    client_created_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20260915120000_add_operational_chat_security.sql:65:    sent_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:66:    deleted_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:67:    moderation_state TEXT NOT NULL DEFAULT 'visible' CHECK (moderation_state IN ('visible', 'held', 'removed')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:68:    FOREIGN KEY (conversation_id, sender_id) REFERENCES public.chat_members(conversation_id, user_id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:69:    UNIQUE (sender_id, client_generated_id)
supabase/migrations\20260915120000_add_operational_chat_security.sql:70:);
supabase/migrations\20260915120000_add_operational_chat_security.sql:71:CREATE TABLE public.chat_translations (
supabase/migrations\20260915120000_add_operational_chat_security.sql:72:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:73:    message_id UUID NOT NULL REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:74:    target_language_code TEXT NOT NULL CHECK (target_language_code IN ('vi', 'en')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:75:    translator_version TEXT NOT NULL CHECK (char_length(translator_version) BETWEEN 1 AND 80),
supabase/migrations\20260915120000_add_operational_chat_security.sql:76:    translated_text TEXT,
supabase/migrations\20260915120000_add_operational_chat_security.sql:77:    provider TEXT NOT NULL DEFAULT 'gemini' CHECK (provider = 'gemini'),
supabase/migrations\20260915120000_add_operational_chat_security.sql:78:    model TEXT,
supabase/migrations\20260915120000_add_operational_chat_security.sql:79:    prompt_version TEXT,
supabase/migrations\20260915120000_add_operational_chat_security.sql:80:    status TEXT NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'processing', 'succeeded', 'failed')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:81:    attempt_count INT NOT NULL DEFAULT 0 CHECK (attempt_count BETWEEN 0 AND 10),
supabase/migrations\20260915120000_add_operational_chat_security.sql:82:    next_attempt_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:83:    error_code TEXT CHECK (error_code IS NULL OR error_code ~ '^[A-Z0-9_]{1,64}$'),
supabase/migrations\20260915120000_add_operational_chat_security.sql:84:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:85:    completed_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:86:    UNIQUE (message_id, target_language_code, translator_version),
supabase/migrations\20260915120000_add_operational_chat_security.sql:87:    CHECK ((status = 'succeeded' AND translated_text IS NOT NULL
supabase/migrations\20260915120000_add_operational_chat_security.sql:88:            AND char_length(translated_text) BETWEEN 1 AND 16000 AND translated_text ~ '[^[:space:]]'
supabase/migrations\20260915120000_add_operational_chat_security.sql:89:            AND model IS NOT NULL AND prompt_version IS NOT NULL AND completed_at IS NOT NULL)
supabase/migrations\20260915120000_add_operational_chat_security.sql:90:           OR (status <> 'succeeded' AND translated_text IS NULL))
supabase/migrations\20260915120000_add_operational_chat_security.sql:91:);
supabase/migrations\20260915120000_add_operational_chat_security.sql:92:CREATE TABLE public.chat_corrections (
supabase/migrations\20260915120000_add_operational_chat_security.sql:93:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:94:    message_id UUID NOT NULL REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:95:    author_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:96:    target_language_code TEXT NOT NULL CHECK (target_language_code IN ('vi', 'en')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:97:    proposed_text TEXT NOT NULL CHECK (char_length(proposed_text) BETWEEN 1 AND 4000 AND proposed_text ~ '[^[:space:]]'),
supabase/migrations\20260915120000_add_operational_chat_security.sql:98:    status TEXT NOT NULL DEFAULT 'proposed' CHECK (status IN ('proposed', 'accepted', 'rejected')),
supabase/migrations\20260915120000_add_operational_chat_security.sql:99:    accepted_by UUID REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:100:    accepted_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:101:    rejected_by UUID REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260915120000_add_operational_chat_security.sql:102:    rejected_at TIMESTAMPTZ,
supabase/migrations\20260915120000_add_operational_chat_security.sql:103:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260915120000_add_operational_chat_security.sql:104:    CHECK ((status = 'proposed' AND accepted_by IS NULL AND accepted_at IS NULL AND rejected_by IS NULL AND rejected_at IS NULL)
supabase/migrations\20260915120000_add_operational_chat_security.sql:105:        OR (status = 'accepted' AND accepted_by IS NOT NULL AND accepted_at IS NOT NULL AND rejected_by IS NULL AND rejected_at IS NULL)
supabase/migrations\20260915120000_add_operational_chat_security.sql:106:        OR (status = 'rejected' AND rejected_by IS NOT NULL AND rejected_at IS NOT NULL AND accepted_by IS NULL AND accepted_at IS NULL))
supabase/migrations\20260915120000_add_operational_chat_security.sql:107:);
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:63:CREATE TABLE private.chat_translation_provider_state (
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:64:    translator_version TEXT PRIMARY KEY
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:65:        CHECK (char_length(translator_version) BETWEEN 1 AND 80),
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:66:    consecutive_failure_count INTEGER NOT NULL DEFAULT 0
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:67:        CHECK (consecutive_failure_count >= 0),
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:68:    open_until TIMESTAMPTZ,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:69:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:70:);
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:12:CREATE TABLE public.chat_correction_events (
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:13:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:14:    correction_id UUID NOT NULL
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:15:        REFERENCES public.chat_corrections(id) ON DELETE CASCADE,
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:16:    actor_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:17:    action TEXT NOT NULL CHECK (action IN ('proposed', 'accepted', 'rejected')),
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:18:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:19:    UNIQUE (correction_id, action)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:20:);
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:3:CREATE TABLE public.chat_slang_annotations (
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:4:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:5:    message_id UUID NOT NULL
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:6:        REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:7:    correction_id UUID NOT NULL
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:8:        REFERENCES public.chat_corrections(id) ON DELETE CASCADE,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:9:    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:10:    span_text TEXT NOT NULL
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:11:        CHECK (char_length(span_text) BETWEEN 1 AND 4000
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:12:               AND span_text ~ '[^[:space:]]'),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:13:    -- Zero-based, half-open Unicode code-point offsets into raw_text.
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:14:    span_start INTEGER NOT NULL CHECK (span_start >= 0),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:15:    span_end INTEGER NOT NULL CHECK (span_end > span_start),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:16:    tag_type TEXT NOT NULL CHECK (tag_type IN (
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:17:        'slang',
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:18:        'abbreviation',
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:19:        'informal_address',
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:20:        'idiom',
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:21:        'typo_or_phonetic_spelling',
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:22:        'other'
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:23:    )),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:24:    normalized_source TEXT NOT NULL
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:25:        CHECK (char_length(normalized_source) BETWEEN 1 AND 4000
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:26:               AND normalized_source ~ '[^[:space:]]'),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:27:    annotator_role TEXT NOT NULL DEFAULT 'source_speaker'
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:28:        CHECK (annotator_role = 'source_speaker'),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:29:    status TEXT NOT NULL DEFAULT 'active' CHECK (status = 'active'),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:30:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:31:    UNIQUE (correction_id, created_by, span_start, span_end, tag_type,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:32:            normalized_source)
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:33:);
supabase/migrations\20260922120000_add_friend_management_contract.sql:84:CREATE TABLE IF NOT EXISTS private.friend_discovery_settings (
supabase/migrations\20260922120000_add_friend_management_contract.sql:85:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260922120000_add_friend_management_contract.sql:86:    discoverable_by_email BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20260922120000_add_friend_management_contract.sql:87:    discoverable_by_phone BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20260922120000_add_friend_management_contract.sql:88:    phone_verified_at TIMESTAMPTZ,
supabase/migrations\20260922120000_add_friend_management_contract.sql:89:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:90:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20260922120000_add_friend_management_contract.sql:91:);
supabase/migrations\20260922120000_add_friend_management_contract.sql:93:CREATE TABLE IF NOT EXISTS private.friend_discovery_events (
supabase/migrations\20260922120000_add_friend_management_contract.sql:94:    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
supabase/migrations\20260922120000_add_friend_management_contract.sql:95:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260922120000_add_friend_management_contract.sql:96:    method TEXT NOT NULL CHECK (method IN ('email', 'phone')),
supabase/migrations\20260922120000_add_friend_management_contract.sql:97:    old_value BOOLEAN NOT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:98:    new_value BOOLEAN NOT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:99:    reason TEXT NOT NULL CHECK (reason IN ('owner_update', 'contact_changed')),
supabase/migrations\20260922120000_add_friend_management_contract.sql:100:    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:101:    CHECK (old_value IS DISTINCT FROM new_value)
supabase/migrations\20260922120000_add_friend_management_contract.sql:102:);
supabase/migrations\20260922120000_add_friend_management_contract.sql:107:CREATE TABLE IF NOT EXISTS private.friend_search_rate_limits (
supabase/migrations\20260922120000_add_friend_management_contract.sql:108:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260922120000_add_friend_management_contract.sql:109:    window_started_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:110:    attempt_count INTEGER NOT NULL CHECK (attempt_count >= 1)
supabase/migrations\20260922120000_add_friend_management_contract.sql:111:);
supabase/migrations\20260924120000_add_verified_account_contacts.sql:56:CREATE TABLE IF NOT EXISTS private.account_contact_settings (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:57:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:58:    show_email_to_friends BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:59:    show_phone_to_friends BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:60:    phone_verified_at TIMESTAMPTZ,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:61:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:62:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:63:);
supabase/migrations\20260924120000_add_verified_account_contacts.sql:65:CREATE TABLE IF NOT EXISTS private.account_contact_history (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:66:    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:67:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:68:    contact_type TEXT NOT NULL CHECK (contact_type IN ('email', 'phone')),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:69:    contact_value TEXT NOT NULL,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:70:    verified_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:71:    replaced_at TIMESTAMPTZ,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:72:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:73:    UNIQUE (user_id, contact_type, contact_value)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:74:);
supabase/migrations\20260924120000_add_verified_account_contacts.sql:79:CREATE TABLE IF NOT EXISTS private.subscription_contact_snapshots (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:80:    subscription_id UUID PRIMARY KEY
supabase/migrations\20260924120000_add_verified_account_contacts.sql:81:        REFERENCES public.subscriptions(id) ON DELETE CASCADE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:82:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:83:    verified_email TEXT NOT NULL
supabase/migrations\20260924120000_add_verified_account_contacts.sql:84:        CHECK (verified_email = LOWER(BTRIM(verified_email))),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:85:    verified_phone TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:86:        CHECK (verified_phone IS NULL OR verified_phone ~ '^\+[1-9][0-9]{6,14}$'),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:87:    captured_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:88:);
supabase/migrations\20260924120000_add_verified_account_contacts.sql:90:CREATE TABLE IF NOT EXISTS private.promotion_redemptions (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:91:    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:92:    promotion_key TEXT NOT NULL
supabase/migrations\20260924120000_add_verified_account_contacts.sql:93:        CHECK (BTRIM(promotion_key) <> '' AND promotion_key = BTRIM(promotion_key)),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:94:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:95:    verified_email TEXT NOT NULL
supabase/migrations\20260924120000_add_verified_account_contacts.sql:96:        CHECK (verified_email = LOWER(BTRIM(verified_email))),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:97:    verified_phone TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:98:        CHECK (verified_phone IS NULL OR verified_phone ~ '^\+[1-9][0-9]{6,14}$'),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:99:    redeemed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:100:    manual_review_required BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:101:    UNIQUE (promotion_key, user_id),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:102:    UNIQUE (promotion_key, verified_email),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:103:    UNIQUE (promotion_key, verified_phone)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:104:);
supabase/migrations\20260928120000_add_daily_mission_contract.sql:39:CREATE TABLE public.daily_missions (
supabase/migrations\20260928120000_add_daily_mission_contract.sql:40:    user_id UUID NOT NULL
supabase/migrations\20260928120000_add_daily_mission_contract.sql:41:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260928120000_add_daily_mission_contract.sql:42:    mission_date DATE NOT NULL,
supabase/migrations\20260928120000_add_daily_mission_contract.sql:43:    time_zone TEXT NOT NULL,
supabase/migrations\20260928120000_add_daily_mission_contract.sql:44:    target_words INTEGER NOT NULL CHECK (target_words > 0),
supabase/migrations\20260928120000_add_daily_mission_contract.sql:45:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20260928120000_add_daily_mission_contract.sql:46:    PRIMARY KEY (user_id, mission_date),
supabase/migrations\20260928120000_add_daily_mission_contract.sql:47:    CONSTRAINT daily_missions_time_zone_iana_check
supabase/migrations\20260928120000_add_daily_mission_contract.sql:48:        CHECK (private.is_supported_iana_time_zone(time_zone))
supabase/migrations\20260928120000_add_daily_mission_contract.sql:49:);
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:6:CREATE TABLE public.lesson_completion_receipts (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:7:    result_id TEXT PRIMARY KEY,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:8:    session_id TEXT NOT NULL,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:9:    user_id UUID NOT NULL
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:10:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:11:    mission_date DATE NOT NULL,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:12:    total_items INTEGER NOT NULL CHECK (total_items > 0),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:13:    completed_items INTEGER NOT NULL CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:14:        completed_items = total_items
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:15:    ),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:16:    source_revision_hash TEXT NOT NULL CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:17:        length(source_revision_hash) BETWEEN 16 AND 128
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:18:    ),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:19:    rule_version TEXT NOT NULL CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:20:        length(rule_version) BETWEEN 1 AND 64
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:21:    ),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:22:    normalizer_version TEXT NOT NULL CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:23:        length(normalizer_version) BETWEEN 1 AND 64
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:24:    ),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:25:    evidence JSONB NOT NULL CHECK (jsonb_typeof(evidence) = 'object'),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:26:    completed_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:27:    accepted_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:28:    reward_status TEXT NOT NULL DEFAULT 'pending' CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:29:        reward_status IN ('pending', 'awarded', 'rejected')
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:30:    ),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:31:    reward_yuzu INTEGER CHECK (reward_yuzu IS NULL OR reward_yuzu >= 0),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:32:    rewarded_at TIMESTAMPTZ,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:33:    UNIQUE (user_id, session_id),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:34:    UNIQUE (user_id, mission_date),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:35:    FOREIGN KEY (user_id, mission_date)
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:36:        REFERENCES public.daily_missions(user_id, mission_date),
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:37:    CHECK (
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:38:        (reward_status = 'pending'
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:39:            AND reward_yuzu IS NULL
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:40:            AND rewarded_at IS NULL)
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:41:        OR
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:42:        (reward_status = 'awarded'
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:43:            AND reward_yuzu IS NOT NULL
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:44:            AND rewarded_at IS NOT NULL)
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:45:        OR
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:46:        (reward_status = 'rejected'
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:47:            AND reward_yuzu IS NULL
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:48:            AND rewarded_at IS NULL)
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:49:    )
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:50:);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:29:CREATE TABLE public.yuzu_reward_ledger (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:30:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:31:    receipt_id TEXT NOT NULL UNIQUE
supabase/migrations\20261004120000_settle_lesson_rewards.sql:32:        REFERENCES public.lesson_completion_receipts(result_id)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:33:        ON DELETE CASCADE,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:34:    user_id UUID NOT NULL
supabase/migrations\20261004120000_settle_lesson_rewards.sql:35:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:36:    mission_date DATE NOT NULL,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:37:    completion_ordinal INTEGER NOT NULL CHECK (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:38:        completion_ordinal BETWEEN 1 AND 3
supabase/migrations\20261004120000_settle_lesson_rewards.sql:39:    ),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:40:    reward_timing TEXT NOT NULL CHECK (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:41:        reward_timing IN ('on_time', 'late', 'expired')
supabase/migrations\20261004120000_settle_lesson_rewards.sql:42:    ),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:43:    wallet_yuzu INTEGER NOT NULL CHECK (wallet_yuzu >= 0),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:44:    weekly_yuzu INTEGER NOT NULL CHECK (weekly_yuzu >= 0),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:45:    week_start DATE NOT NULL,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:46:    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:47:    UNIQUE (user_id, mission_date, completion_ordinal),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:48:    CHECK (completion_ordinal = 1 OR weekly_yuzu = 0)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:49:);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:57:CREATE TABLE public.lesson_streak_days (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:58:    user_id UUID NOT NULL
supabase/migrations\20261004120000_settle_lesson_rewards.sql:59:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:60:    mission_date DATE NOT NULL,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:61:    receipt_id TEXT NOT NULL UNIQUE
supabase/migrations\20261004120000_settle_lesson_rewards.sql:62:        REFERENCES public.lesson_completion_receipts(result_id)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:63:        ON DELETE CASCADE,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:64:    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:65:    PRIMARY KEY (user_id, mission_date)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:66:);
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:4:CREATE TABLE public.manual_streak_days (
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:5:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:6:    mission_date DATE NOT NULL,
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:7:    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:8:    PRIMARY KEY (user_id, mission_date)
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:9:);
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:14:CREATE TABLE public.teacher_profiles (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:15:    user_id UUID PRIMARY KEY
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:16:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:17:    verification_status TEXT NOT NULL DEFAULT 'pending'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:18:        CHECK (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:19:            verification_status IN (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:20:                'pending', 'verified', 'suspended', 'rejected'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:21:            )
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:22:        ),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:23:    requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:24:    reviewed_at TIMESTAMPTZ,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:25:    reviewed_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:26:    decision_reason_code TEXT
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:27:        CHECK (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:28:            decision_reason_code IS NULL
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:29:            OR decision_reason_code ~ '^[a-z0-9_]{1,64}$'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:30:        ),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:31:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:32:);
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:51:CREATE TABLE private.teacher_verification_events (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:52:    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:53:    teacher_user_id UUID NOT NULL
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:54:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:55:    actor_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:56:    actor_role TEXT NOT NULL,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:57:    old_status TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:58:    new_status TEXT NOT NULL,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:59:    reason_code TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:60:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:61:    CHECK (old_status IS NULL OR old_status IN (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:62:        'pending', 'verified', 'suspended', 'rejected'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:63:    )),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:64:    CHECK (new_status IN (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:65:        'pending', 'verified', 'suspended', 'rejected'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:66:    )),
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:67:    CHECK (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:68:        reason_code IS NULL
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:69:        OR reason_code ~ '^[a-z0-9_]{1,64}$'
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:70:    )
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:71:);
supabase/migrations\20261013140000_add_learning_groups.sql:6:CREATE TABLE public.learning_groups (
supabase/migrations\20261013140000_add_learning_groups.sql:7:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261013140000_add_learning_groups.sql:8:    owner_teacher_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:9:    title TEXT NOT NULL CHECK (CHAR_LENGTH(BTRIM(title)) BETWEEN 1 AND 80),
supabase/migrations\20261013140000_add_learning_groups.sql:10:    description TEXT NOT NULL DEFAULT '' CHECK (CHAR_LENGTH(description) <= 500),
supabase/migrations\20261013140000_add_learning_groups.sql:11:    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
supabase/migrations\20261013140000_add_learning_groups.sql:12:    creation_request_id UUID NOT NULL,
supabase/migrations\20261013140000_add_learning_groups.sql:13:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:14:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:15:    archived_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:16:    UNIQUE (owner_teacher_id, creation_request_id),
supabase/migrations\20261013140000_add_learning_groups.sql:17:    CHECK ((status = 'archived') = (archived_at IS NOT NULL))
supabase/migrations\20261013140000_add_learning_groups.sql:18:);
supabase/migrations\20261013140000_add_learning_groups.sql:20:CREATE TABLE public.learning_group_members (
supabase/migrations\20261013140000_add_learning_groups.sql:21:    group_id UUID NOT NULL REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:22:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:23:    role TEXT NOT NULL CHECK (role IN ('owner_teacher', 'student')),
supabase/migrations\20261013140000_add_learning_groups.sql:24:    status TEXT NOT NULL CHECK (
supabase/migrations\20261013140000_add_learning_groups.sql:25:        status IN ('pending', 'active', 'rejected', 'left', 'removed')
supabase/migrations\20261013140000_add_learning_groups.sql:26:    ),
supabase/migrations\20261013140000_add_learning_groups.sql:27:    is_muted BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20261013140000_add_learning_groups.sql:28:    last_request_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:29:    requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:30:    joined_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:31:    ended_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:32:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:33:    PRIMARY KEY (group_id, user_id),
supabase/migrations\20261013140000_add_learning_groups.sql:34:    CHECK (
supabase/migrations\20261013140000_add_learning_groups.sql:35:        role <> 'owner_teacher'
supabase/migrations\20261013140000_add_learning_groups.sql:36:        OR (status = 'active' AND NOT is_muted AND joined_at IS NOT NULL)
supabase/migrations\20261013140000_add_learning_groups.sql:37:    )
supabase/migrations\20261013140000_add_learning_groups.sql:38:);
supabase/migrations\20261013140000_add_learning_groups.sql:50:CREATE TABLE public.learning_group_invites (
supabase/migrations\20261013140000_add_learning_groups.sql:51:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261013140000_add_learning_groups.sql:52:    group_id UUID NOT NULL REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:53:    token_hash TEXT NOT NULL UNIQUE CHECK (token_hash ~ '^[0-9a-f]{64}$'),
supabase/migrations\20261013140000_add_learning_groups.sql:54:    expires_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20261013140000_add_learning_groups.sql:55:    revoked_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:56:    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
supabase/migrations\20261013140000_add_learning_groups.sql:57:    request_id UUID NOT NULL,
supabase/migrations\20261013140000_add_learning_groups.sql:58:    use_count INT NOT NULL DEFAULT 0 CHECK (use_count >= 0),
supabase/migrations\20261013140000_add_learning_groups.sql:59:    last_used_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:60:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:61:    UNIQUE (group_id, request_id),
supabase/migrations\20261013140000_add_learning_groups.sql:62:    CHECK (expires_at > created_at)
supabase/migrations\20261013140000_add_learning_groups.sql:63:);
supabase/migrations\20261013140000_add_learning_groups.sql:69:CREATE TABLE public.learning_group_announcements (
supabase/migrations\20261013140000_add_learning_groups.sql:70:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261013140000_add_learning_groups.sql:71:    group_id UUID NOT NULL REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:72:    author_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
supabase/migrations\20261013140000_add_learning_groups.sql:73:    body TEXT NOT NULL CHECK (CHAR_LENGTH(BTRIM(body)) BETWEEN 1 AND 2000),
supabase/migrations\20261013140000_add_learning_groups.sql:74:    is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20261013140000_add_learning_groups.sql:75:    request_id UUID NOT NULL,
supabase/migrations\20261013140000_add_learning_groups.sql:76:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:77:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261013140000_add_learning_groups.sql:78:    UNIQUE (group_id, request_id)
supabase/migrations\20261013140000_add_learning_groups.sql:79:);
supabase/migrations\20261013140000_add_learning_groups.sql:86:CREATE TABLE private.learning_group_moderation_events (
supabase/migrations\20261013140000_add_learning_groups.sql:87:    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
supabase/migrations\20261013140000_add_learning_groups.sql:88:    group_id UUID NOT NULL REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:89:    actor_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
supabase/migrations\20261013140000_add_learning_groups.sql:90:    target_user_id UUID REFERENCES public.users(id) ON DELETE RESTRICT,
supabase/migrations\20261013140000_add_learning_groups.sql:91:    action TEXT NOT NULL CHECK (action IN (
supabase/migrations\20261013140000_add_learning_groups.sql:92:        'group_created', 'group_updated', 'group_archived',
supabase/migrations\20261013140000_add_learning_groups.sql:93:        'invite_rotated', 'invite_revoked', 'join_requested',
supabase/migrations\20261013140000_add_learning_groups.sql:94:        'join_approved', 'join_rejected', 'member_left',
supabase/migrations\20261013140000_add_learning_groups.sql:95:        'member_removed', 'member_muted', 'member_unmuted',
supabase/migrations\20261013140000_add_learning_groups.sql:96:        'announcement_created', 'announcement_pinned',
supabase/migrations\20261013140000_add_learning_groups.sql:97:        'announcement_unpinned'
supabase/migrations\20261013140000_add_learning_groups.sql:98:    )),
supabase/migrations\20261013140000_add_learning_groups.sql:99:    reason_code TEXT CHECK (
supabase/migrations\20261013140000_add_learning_groups.sql:100:        reason_code IS NULL OR reason_code ~ '^[a-z0-9_]{1,64}$'
supabase/migrations\20261013140000_add_learning_groups.sql:101:    ),
supabase/migrations\20261013140000_add_learning_groups.sql:102:    request_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:103:    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/migrations\20261013140000_add_learning_groups.sql:104:);
supabase/migrations\20261013140000_add_learning_groups.sql:113:CREATE TABLE private.learning_group_join_rate_limits (
supabase/migrations\20261013140000_add_learning_groups.sql:114:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261013140000_add_learning_groups.sql:115:    window_started_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20261013140000_add_learning_groups.sql:116:    attempt_count INT NOT NULL CHECK (attempt_count >= 1)
supabase/migrations\20261013140000_add_learning_groups.sql:117:);
supabase/migrations\20261020130000_add_learning_group_assignments.sql:3:CREATE TABLE private.learning_group_system_tasks (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:4:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:5:    group_id UUID NOT NULL REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:6:    created_by UUID NOT NULL REFERENCES public.users(id) ON DELETE RESTRICT,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:7:    title TEXT NOT NULL CHECK (CHAR_LENGTH(BTRIM(title)) BETWEEN 1 AND 120),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:8:    target_word_count INTEGER NOT NULL CHECK (target_word_count BETWEEN 1 AND 100),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:9:    due_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:10:    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'closed')),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:11:    request_id UUID NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:12:    closed_request_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:13:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:14:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:15:    closed_at TIMESTAMPTZ,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:16:    UNIQUE (group_id, request_id),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:17:    CHECK (due_at > created_at),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:18:    CHECK ((status = 'closed') = (closed_at IS NOT NULL))
supabase/migrations\20261020130000_add_learning_group_assignments.sql:19:);
supabase/migrations\20261020130000_add_learning_group_assignments.sql:24:CREATE TABLE private.learning_group_vocabulary_shares (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:25:    group_id UUID NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:26:    student_user_id UUID NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:27:    enabled BOOLEAN NOT NULL DEFAULT FALSE,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:28:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:29:    PRIMARY KEY (group_id, student_user_id),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:30:    FOREIGN KEY (group_id, student_user_id)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:31:        REFERENCES public.learning_group_members(group_id, user_id)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:32:        ON DELETE CASCADE
supabase/migrations\20261020130000_add_learning_group_assignments.sql:33:);
supabase/migrations\20261020130000_add_learning_group_assignments.sql:35:CREATE TABLE private.learning_group_vocabulary_progress (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:36:    group_id UUID NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:37:    student_user_id UUID NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:38:    word_key TEXT NOT NULL CHECK (CHAR_LENGTH(word_key) BETWEEN 1 AND 120),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:39:    word TEXT NOT NULL CHECK (CHAR_LENGTH(BTRIM(word)) BETWEEN 1 AND 120),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:40:    source_receipt_id TEXT NOT NULL
supabase/migrations\20261020130000_add_learning_group_assignments.sql:41:        REFERENCES public.lesson_completion_receipts(result_id) ON DELETE CASCADE,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:42:    source_item_id TEXT NOT NULL CHECK (CHAR_LENGTH(BTRIM(source_item_id)) BETWEEN 1 AND 160),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:43:    first_learned_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:44:    last_learned_at TIMESTAMPTZ NOT NULL,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:45:    shared_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:46:    PRIMARY KEY (group_id, student_user_id, word_key),
supabase/migrations\20261020130000_add_learning_group_assignments.sql:47:    FOREIGN KEY (group_id, student_user_id)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:48:        REFERENCES private.learning_group_vocabulary_shares(group_id, student_user_id)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:49:        ON DELETE CASCADE,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:50:    CHECK (last_learned_at >= first_learned_at)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:51:);
supabase/migrations\20261022120000_complete_social_group_beta.sql:45:CREATE TABLE private.social_chat_group_audit (
supabase/migrations\20261022120000_complete_social_group_beta.sql:46:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/migrations\20261022120000_complete_social_group_beta.sql:47:    conversation_id UUID NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:48:        REFERENCES public.chat_conversations(id) ON DELETE CASCADE,
supabase/migrations\20261022120000_complete_social_group_beta.sql:49:    actor_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261022120000_complete_social_group_beta.sql:50:    action TEXT NOT NULL CHECK (action IN ('rename', 'close', 'leave')),
supabase/migrations\20261022120000_complete_social_group_beta.sql:51:    previous_value TEXT,
supabase/migrations\20261022120000_complete_social_group_beta.sql:52:    next_value TEXT,
supabase/migrations\20261022120000_complete_social_group_beta.sql:53:    created_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
supabase/migrations\20261022120000_complete_social_group_beta.sql:54:);
supabase/schema\supabase_schema_final_secure.sql:20:CREATE TABLE IF NOT EXISTS public.users (
supabase/schema\supabase_schema_final_secure.sql:21:    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:22:    email TEXT UNIQUE NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:23:    display_name TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:24:    avatar_url TEXT DEFAULT '',
supabase/schema\supabase_schema_final_secure.sql:25:    study_points INT DEFAULT 0 CHECK (study_points >= 0),
supabase/schema\supabase_schema_final_secure.sql:26:    streak_days INT DEFAULT 0 CHECK (streak_days >= 0),
supabase/schema\supabase_schema_final_secure.sql:27:    total_coins INT DEFAULT 100 CHECK (total_coins >= 0),
supabase/schema\supabase_schema_final_secure.sql:28:    user_level INT DEFAULT 1 CHECK (user_level >= 1),
supabase/schema\supabase_schema_final_secure.sql:29:    created_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:30:    updated_at TIMESTAMPTZ DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:31:);
supabase/schema\supabase_schema_final_secure.sql:36:CREATE TABLE IF NOT EXISTS public.user_settings (
supabase/schema\supabase_schema_final_secure.sql:37:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:38:    theme_mode TEXT DEFAULT 'light' CHECK (theme_mode IN ('light', 'dark')),
supabase/schema\supabase_schema_final_secure.sql:39:    daily_target_words INT DEFAULT 10 CHECK (daily_target_words > 0),
supabase/schema\supabase_schema_final_secure.sql:40:    reminder_time TEXT DEFAULT '20:00',
supabase/schema\supabase_schema_final_secure.sql:41:    sound_effects_enabled BOOLEAN DEFAULT TRUE
supabase/schema\supabase_schema_final_secure.sql:42:);
supabase/schema\supabase_schema_final_secure.sql:47:CREATE TABLE IF NOT EXISTS public.lessons (
supabase/schema\supabase_schema_final_secure.sql:48:    id TEXT PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:49:    title TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:50:    category TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:51:    order_index INT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:52:    min_points_required INT DEFAULT 0
supabase/schema\supabase_schema_final_secure.sql:53:);
supabase/schema\supabase_schema_final_secure.sql:58:CREATE TABLE IF NOT EXISTS public.vocabularies (
supabase/schema\supabase_schema_final_secure.sql:59:    id TEXT PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:60:    lesson_id TEXT NOT NULL REFERENCES public.lessons(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:61:    word TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:62:    phonetic TEXT,
supabase/schema\supabase_schema_final_secure.sql:63:    meaning TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:64:    example_sentence TEXT,
supabase/schema\supabase_schema_final_secure.sql:65:    audio_url TEXT
supabase/schema\supabase_schema_final_secure.sql:66:);
supabase/schema\supabase_schema_final_secure.sql:71:CREATE TABLE IF NOT EXISTS public.user_vocab_progress (
supabase/schema\supabase_schema_final_secure.sql:72:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:73:    vocab_id TEXT NOT NULL REFERENCES public.vocabularies(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:74:    mastery_level INT DEFAULT 0 CHECK (mastery_level BETWEEN 0 AND 5),
supabase/schema\supabase_schema_final_secure.sql:75:    review_count INT DEFAULT 0,
supabase/schema\supabase_schema_final_secure.sql:76:    last_reviewed_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:77:    next_review_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:78:    PRIMARY KEY (user_id, vocab_id)
supabase/schema\supabase_schema_final_secure.sql:79:);
supabase/schema\supabase_schema_final_secure.sql:84:CREATE TABLE IF NOT EXISTS public.photo_notes (
supabase/schema\supabase_schema_final_secure.sql:85:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:86:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:87:    image_path TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:88:    media_asset_id UUID,
supabase/schema\supabase_schema_final_secure.sql:89:    primary_scan_run_id UUID,
supabase/schema\supabase_schema_final_secure.sql:90:    template_id TEXT DEFAULT 'standard',
supabase/schema\supabase_schema_final_secure.sql:91:    note_title TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:92:    emoji TEXT,
supabase/schema\supabase_schema_final_secure.sql:93:    created_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:94:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:95:    deleted_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:96:    sync_version BIGINT NOT NULL DEFAULT 1 CHECK (sync_version > 0)
supabase/schema\supabase_schema_final_secure.sql:97:);
supabase/schema\supabase_schema_final_secure.sql:102:CREATE TABLE IF NOT EXISTS public.photo_note_vocabularies (
supabase/schema\supabase_schema_final_secure.sql:103:    photo_note_id UUID NOT NULL REFERENCES public.photo_notes(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:104:    vocab_id TEXT NOT NULL REFERENCES public.vocabularies(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:105:    PRIMARY KEY (photo_note_id, vocab_id)
supabase/schema\supabase_schema_final_secure.sql:106:);
supabase/schema\supabase_schema_final_secure.sql:111:CREATE TABLE IF NOT EXISTS public.solo_arena_matches (
supabase/schema\supabase_schema_final_secure.sql:112:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:113:    host_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:114:    guest_user_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:115:    bet_amount INT NOT NULL CHECK (bet_amount >= 0),
supabase/schema\supabase_schema_final_secure.sql:116:    winner_id UUID REFERENCES public.users(id),
supabase/schema\supabase_schema_final_secure.sql:117:    host_score INT DEFAULT 0,
supabase/schema\supabase_schema_final_secure.sql:118:    guest_score INT DEFAULT 0,
supabase/schema\supabase_schema_final_secure.sql:119:    status TEXT DEFAULT 'waiting' CHECK (status IN ('waiting', 'in_progress', 'completed', 'cancelled')),
supabase/schema\supabase_schema_final_secure.sql:120:    matched_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:121:    created_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:122:    finished_at TIMESTAMPTZ
supabase/schema\supabase_schema_final_secure.sql:123:);
supabase/schema\supabase_schema_final_secure.sql:128:CREATE TABLE IF NOT EXISTS public.pet_items (
supabase/schema\supabase_schema_final_secure.sql:129:    id TEXT PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:130:    item_name TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:131:    price INT NOT NULL CHECK (price >= 0),
supabase/schema\supabase_schema_final_secure.sql:132:    rarity TEXT DEFAULT 'common',
supabase/schema\supabase_schema_final_secure.sql:133:    category TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:134:    icon_url TEXT
supabase/schema\supabase_schema_final_secure.sql:135:);
supabase/schema\supabase_schema_final_secure.sql:140:CREATE TABLE IF NOT EXISTS public.user_pet_inventory (
supabase/schema\supabase_schema_final_secure.sql:141:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:142:    item_id TEXT NOT NULL REFERENCES public.pet_items(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:143:    purchased_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:144:    is_equipped BOOLEAN DEFAULT FALSE,
supabase/schema\supabase_schema_final_secure.sql:145:    PRIMARY KEY (user_id, item_id)
supabase/schema\supabase_schema_final_secure.sql:146:);
supabase/schema\supabase_schema_final_secure.sql:151:CREATE TABLE IF NOT EXISTS public.friends (
supabase/schema\supabase_schema_final_secure.sql:152:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:153:    friend_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:154:    status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected')),
supabase/schema\supabase_schema_final_secure.sql:155:    created_at TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:156:    PRIMARY KEY (user_id, friend_id)
supabase/schema\supabase_schema_final_secure.sql:157:);
supabase/schema\supabase_schema_final_secure.sql:162:CREATE TABLE IF NOT EXISTS public.chat_messages (
supabase/schema\supabase_schema_final_secure.sql:163:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:164:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:165:    message TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:166:    is_ai_response BOOLEAN DEFAULT FALSE,
supabase/schema\supabase_schema_final_secure.sql:167:    timestamp TIMESTAMPTZ DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:168:);
supabase/schema\supabase_schema_final_secure.sql:173:CREATE TABLE IF NOT EXISTS public.shop_purchases (
supabase/schema\supabase_schema_final_secure.sql:174:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:175:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:176:    item_id TEXT NOT NULL REFERENCES public.pet_items(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:177:    amount INT NOT NULL CHECK (amount >= 0),
supabase/schema\supabase_schema_final_secure.sql:178:    payment_method TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:179:    transaction_id TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:180:    created_at TIMESTAMPTZ DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:181:);
supabase/schema\supabase_schema_final_secure.sql:186:CREATE TABLE IF NOT EXISTS public.subscriptions (
supabase/schema\supabase_schema_final_secure.sql:187:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:188:    user_id UUID NOT NULL UNIQUE REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:189:    plan_type TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:190:    status TEXT DEFAULT 'active' CHECK (status IN ('active', 'expired', 'cancelled')),
supabase/schema\supabase_schema_final_secure.sql:191:    start_date TIMESTAMPTZ DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:192:    end_date TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:193:    created_at TIMESTAMPTZ DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:194:);
supabase/schema\supabase_schema_final_secure.sql:202:CREATE TABLE IF NOT EXISTS public.ai_scan_requests (
supabase/schema\supabase_schema_final_secure.sql:203:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:204:    client_request_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:205:    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:206:    service_tier TEXT NOT NULL CHECK (service_tier IN ('free', 'pro')),
supabase/schema\supabase_schema_final_secure.sql:207:    status TEXT NOT NULL DEFAULT 'processing'
supabase/schema\supabase_schema_final_secure.sql:208:        CHECK (status IN ('processing', 'succeeded', 'failed')),
supabase/schema\supabase_schema_final_secure.sql:209:    model_used TEXT,
supabase/schema\supabase_schema_final_secure.sql:210:    attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
supabase/schema\supabase_schema_final_secure.sql:211:    input_token_count BIGINT NOT NULL DEFAULT 0 CHECK (input_token_count >= 0),
supabase/schema\supabase_schema_final_secure.sql:212:    output_token_count BIGINT NOT NULL DEFAULT 0 CHECK (output_token_count >= 0),
supabase/schema\supabase_schema_final_secure.sql:213:    total_token_count BIGINT NOT NULL DEFAULT 0 CHECK (total_token_count >= 0),
supabase/schema\supabase_schema_final_secure.sql:214:    latency_ms BIGINT CHECK (latency_ms >= 0),
supabase/schema\supabase_schema_final_secure.sql:215:    word_count INTEGER CHECK (word_count >= 0),
supabase/schema\supabase_schema_final_secure.sql:216:    error_code TEXT,
supabase/schema\supabase_schema_final_secure.sql:217:    result_json JSONB,
supabase/schema\supabase_schema_final_secure.sql:218:    result_expires_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:219:    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:220:    completed_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:221:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:222:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:223:    CONSTRAINT ai_scan_requests_user_client_request_key
supabase/schema\supabase_schema_final_secure.sql:224:        UNIQUE (user_id, client_request_id),
supabase/schema\supabase_schema_final_secure.sql:225:    CONSTRAINT ai_scan_requests_result_has_no_image
supabase/schema\supabase_schema_final_secure.sql:226:        CHECK (result_json IS NULL OR NOT (result_json ? 'image_base64'))
supabase/schema\supabase_schema_final_secure.sql:227:);
supabase/schema\supabase_schema_final_secure.sql:358:CREATE TABLE IF NOT EXISTS public.notifications (
supabase/schema\supabase_schema_final_secure.sql:359:    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
supabase/schema\supabase_schema_final_secure.sql:360:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:361:    title TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:362:    body TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:363:    type TEXT DEFAULT 'info',
supabase/schema\supabase_schema_final_secure.sql:364:    is_read BOOLEAN DEFAULT FALSE,
supabase/schema\supabase_schema_final_secure.sql:365:    created_at TIMESTAMPTZ DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:366:);
supabase/schema\supabase_schema_final_secure.sql:371:CREATE TABLE IF NOT EXISTS public.media_assets (
supabase/schema\supabase_schema_final_secure.sql:372:    id UUID PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:373:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:374:    content_hash_sha256 TEXT NOT NULL CHECK (content_hash_sha256 ~ '^[0-9a-f]{64}$'),
supabase/schema\supabase_schema_final_secure.sql:375:    original_object_path TEXT,
supabase/schema\supabase_schema_final_secure.sql:376:    display_object_path TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:377:    model_input_object_path TEXT,
supabase/schema\supabase_schema_final_secure.sql:378:    mime_type TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:379:    width INTEGER NOT NULL CHECK (width > 0),
supabase/schema\supabase_schema_final_secure.sql:380:    height INTEGER NOT NULL CHECK (height > 0),
supabase/schema\supabase_schema_final_secure.sql:381:    orientation INTEGER NOT NULL DEFAULT 0 CHECK (orientation >= 0),
supabase/schema\supabase_schema_final_secure.sql:382:    byte_size_original BIGINT CHECK (byte_size_original >= 0),
supabase/schema\supabase_schema_final_secure.sql:383:    byte_size_display BIGINT NOT NULL CHECK (byte_size_display >= 0),
supabase/schema\supabase_schema_final_secure.sql:384:    preprocessing_version TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:385:    capture_source TEXT NOT NULL CHECK (
supabase/schema\supabase_schema_final_secure.sql:386:        capture_source IN ('camera', 'gallery', 'imported', 'migration')
supabase/schema\supabase_schema_final_secure.sql:387:    ),
supabase/schema\supabase_schema_final_secure.sql:388:    captured_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:389:    created_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:390:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:391:    deleted_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:392:    sync_version BIGINT NOT NULL DEFAULT 1 CHECK (sync_version > 0),
supabase/schema\supabase_schema_final_secure.sql:393:    UNIQUE (id, user_id),
supabase/schema\supabase_schema_final_secure.sql:394:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:395:        split_part(display_object_path, '/', 1) = user_id::text
supabase/schema\supabase_schema_final_secure.sql:396:        AND split_part(display_object_path, '/', 2) = id::text
supabase/schema\supabase_schema_final_secure.sql:397:        AND split_part(display_object_path, '/', 3)
supabase/schema\supabase_schema_final_secure.sql:398:            ~ '^display\.(jpg|jpeg|png|webp|heic)$'
supabase/schema\supabase_schema_final_secure.sql:399:        AND array_length(string_to_array(display_object_path, '/'), 1) = 3
supabase/schema\supabase_schema_final_secure.sql:400:    ),
supabase/schema\supabase_schema_final_secure.sql:401:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:402:        original_object_path IS NULL OR (
supabase/schema\supabase_schema_final_secure.sql:403:            split_part(original_object_path, '/', 1) = user_id::text
supabase/schema\supabase_schema_final_secure.sql:404:            AND split_part(original_object_path, '/', 2) = id::text
supabase/schema\supabase_schema_final_secure.sql:405:            AND split_part(original_object_path, '/', 3)
supabase/schema\supabase_schema_final_secure.sql:406:                ~ '^original\.(jpg|jpeg|png|webp|heic)$'
supabase/schema\supabase_schema_final_secure.sql:407:            AND array_length(string_to_array(original_object_path, '/'), 1) = 3
supabase/schema\supabase_schema_final_secure.sql:408:        )
supabase/schema\supabase_schema_final_secure.sql:409:    ),
supabase/schema\supabase_schema_final_secure.sql:410:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:411:        model_input_object_path IS NULL OR (
supabase/schema\supabase_schema_final_secure.sql:412:            split_part(model_input_object_path, '/', 1) = user_id::text
supabase/schema\supabase_schema_final_secure.sql:413:            AND split_part(model_input_object_path, '/', 2) = id::text
supabase/schema\supabase_schema_final_secure.sql:414:            AND split_part(model_input_object_path, '/', 3)
supabase/schema\supabase_schema_final_secure.sql:415:                ~ '^model_input\.(jpg|jpeg|png|webp|heic)$'
supabase/schema\supabase_schema_final_secure.sql:416:            AND array_length(string_to_array(model_input_object_path, '/'), 1) = 3
supabase/schema\supabase_schema_final_secure.sql:417:        )
supabase/schema\supabase_schema_final_secure.sql:418:    )
supabase/schema\supabase_schema_final_secure.sql:419:);
supabase/schema\supabase_schema_final_secure.sql:421:CREATE TABLE IF NOT EXISTS public.scan_runs (
supabase/schema\supabase_schema_final_secure.sql:422:    id UUID PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:423:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:424:    media_asset_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:425:    request_id TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:426:    provider TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:427:    model_name TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:428:    model_version TEXT,
supabase/schema\supabase_schema_final_secure.sql:429:    service_tier TEXT,
supabase/schema\supabase_schema_final_secure.sql:430:    prompt_version TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:431:    response_schema_version TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:432:    preprocessing_version TEXT NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:433:    raw_response_json JSONB,
supabase/schema\supabase_schema_final_secure.sql:434:    response_hash_sha256 TEXT CHECK (
supabase/schema\supabase_schema_final_secure.sql:435:        response_hash_sha256 IS NULL OR response_hash_sha256 ~ '^[0-9a-f]{64}$'
supabase/schema\supabase_schema_final_secure.sql:436:    ),
supabase/schema\supabase_schema_final_secure.sql:437:    status TEXT NOT NULL CHECK (
supabase/schema\supabase_schema_final_secure.sql:438:        status IN ('pending', 'succeeded', 'failed', 'quarantined')
supabase/schema\supabase_schema_final_secure.sql:439:    ),
supabase/schema\supabase_schema_final_secure.sql:440:    error_code TEXT,
supabase/schema\supabase_schema_final_secure.sql:441:    started_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:442:    completed_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:443:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:444:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:445:    sync_version BIGINT NOT NULL DEFAULT 1 CHECK (sync_version > 0),
supabase/schema\supabase_schema_final_secure.sql:446:    UNIQUE (id, user_id),
supabase/schema\supabase_schema_final_secure.sql:447:    UNIQUE (user_id, request_id),
supabase/schema\supabase_schema_final_secure.sql:448:    CHECK (completed_at IS NULL OR completed_at >= started_at),
supabase/schema\supabase_schema_final_secure.sql:449:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:450:        status <> 'succeeded'
supabase/schema\supabase_schema_final_secure.sql:451:        OR (raw_response_json IS NOT NULL AND response_hash_sha256 IS NOT NULL)
supabase/schema\supabase_schema_final_secure.sql:452:    ),
supabase/schema\supabase_schema_final_secure.sql:453:    FOREIGN KEY (media_asset_id, user_id)
supabase/schema\supabase_schema_final_secure.sql:454:        REFERENCES public.media_assets(id, user_id) ON DELETE CASCADE
supabase/schema\supabase_schema_final_secure.sql:455:);
supabase/schema\supabase_schema_final_secure.sql:457:CREATE TABLE IF NOT EXISTS public.vocab_detections (
supabase/schema\supabase_schema_final_secure.sql:458:    id UUID PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:459:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:460:    scan_run_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:461:    word_raw TEXT NOT NULL CHECK (length(btrim(word_raw)) > 0),
supabase/schema\supabase_schema_final_secure.sql:462:    word_normalized TEXT NOT NULL CHECK (length(btrim(word_normalized)) > 0),
supabase/schema\supabase_schema_final_secure.sql:463:    phonetic TEXT,
supabase/schema\supabase_schema_final_secure.sql:464:    meaning_vi TEXT,
supabase/schema\supabase_schema_final_secure.sql:465:    part_of_speech TEXT,
supabase/schema\supabase_schema_final_secure.sql:466:    example_en TEXT,
supabase/schema\supabase_schema_final_secure.sql:467:    example_vi TEXT,
supabase/schema\supabase_schema_final_secure.sql:468:    bbox_x DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:469:    bbox_y DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:470:    bbox_width DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:471:    bbox_height DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:472:    confidence DOUBLE PRECISION CHECK (
supabase/schema\supabase_schema_final_secure.sql:473:        confidence IS NULL OR confidence BETWEEN 0.0 AND 1.0
supabase/schema\supabase_schema_final_secure.sql:474:    ),
supabase/schema\supabase_schema_final_secure.sql:475:    display_order INTEGER NOT NULL CHECK (display_order >= 0),
supabase/schema\supabase_schema_final_secure.sql:476:    created_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:477:    UNIQUE (id, user_id),
supabase/schema\supabase_schema_final_secure.sql:478:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:479:        (
supabase/schema\supabase_schema_final_secure.sql:480:            bbox_x IS NULL AND bbox_y IS NULL
supabase/schema\supabase_schema_final_secure.sql:481:            AND bbox_width IS NULL AND bbox_height IS NULL
supabase/schema\supabase_schema_final_secure.sql:482:        ) OR (
supabase/schema\supabase_schema_final_secure.sql:483:            bbox_x BETWEEN 0.0 AND 1.0
supabase/schema\supabase_schema_final_secure.sql:484:            AND bbox_y BETWEEN 0.0 AND 1.0
supabase/schema\supabase_schema_final_secure.sql:485:            AND bbox_width > 0.0 AND bbox_height > 0.0
supabase/schema\supabase_schema_final_secure.sql:486:            AND bbox_x + bbox_width <= 1.0
supabase/schema\supabase_schema_final_secure.sql:487:            AND bbox_y + bbox_height <= 1.0
supabase/schema\supabase_schema_final_secure.sql:488:        )
supabase/schema\supabase_schema_final_secure.sql:489:    ),
supabase/schema\supabase_schema_final_secure.sql:490:    FOREIGN KEY (scan_run_id, user_id)
supabase/schema\supabase_schema_final_secure.sql:491:        REFERENCES public.scan_runs(id, user_id) ON DELETE CASCADE
supabase/schema\supabase_schema_final_secure.sql:492:);
supabase/schema\supabase_schema_final_secure.sql:494:CREATE TABLE IF NOT EXISTS public.vocab_annotations (
supabase/schema\supabase_schema_final_secure.sql:495:    id UUID PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:496:    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:497:    detection_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:498:    source TEXT NOT NULL CHECK (
supabase/schema\supabase_schema_final_secure.sql:499:        source IN ('user_confirmed', 'user_corrected', 'imported')
supabase/schema\supabase_schema_final_secure.sql:500:    ),
supabase/schema\supabase_schema_final_secure.sql:501:    quality_status TEXT NOT NULL CHECK (
supabase/schema\supabase_schema_final_secure.sql:502:        quality_status IN ('accepted', 'corrected', 'rejected')
supabase/schema\supabase_schema_final_secure.sql:503:    ),
supabase/schema\supabase_schema_final_secure.sql:504:    corrected_word TEXT,
supabase/schema\supabase_schema_final_secure.sql:505:    corrected_phonetic TEXT,
supabase/schema\supabase_schema_final_secure.sql:506:    corrected_meaning_vi TEXT,
supabase/schema\supabase_schema_final_secure.sql:507:    corrected_bbox_x DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:508:    corrected_bbox_y DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:509:    corrected_bbox_width DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:510:    corrected_bbox_height DOUBLE PRECISION,
supabase/schema\supabase_schema_final_secure.sql:511:    revision INTEGER NOT NULL CHECK (revision > 0),
supabase/schema\supabase_schema_final_secure.sql:512:    created_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:513:    updated_at TIMESTAMPTZ NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:514:    deleted_at TIMESTAMPTZ,
supabase/schema\supabase_schema_final_secure.sql:515:    UNIQUE (id, user_id),
supabase/schema\supabase_schema_final_secure.sql:516:    UNIQUE (detection_id, revision),
supabase/schema\supabase_schema_final_secure.sql:517:    CHECK (updated_at >= created_at),
supabase/schema\supabase_schema_final_secure.sql:518:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:519:        (
supabase/schema\supabase_schema_final_secure.sql:520:            corrected_bbox_x IS NULL AND corrected_bbox_y IS NULL
supabase/schema\supabase_schema_final_secure.sql:521:            AND corrected_bbox_width IS NULL AND corrected_bbox_height IS NULL
supabase/schema\supabase_schema_final_secure.sql:522:        ) OR (
supabase/schema\supabase_schema_final_secure.sql:523:            corrected_bbox_x BETWEEN 0.0 AND 1.0
supabase/schema\supabase_schema_final_secure.sql:524:            AND corrected_bbox_y BETWEEN 0.0 AND 1.0
supabase/schema\supabase_schema_final_secure.sql:525:            AND corrected_bbox_width > 0.0 AND corrected_bbox_height > 0.0
supabase/schema\supabase_schema_final_secure.sql:526:            AND corrected_bbox_x + corrected_bbox_width <= 1.0
supabase/schema\supabase_schema_final_secure.sql:527:            AND corrected_bbox_y + corrected_bbox_height <= 1.0
supabase/schema\supabase_schema_final_secure.sql:528:        )
supabase/schema\supabase_schema_final_secure.sql:529:    ),
supabase/schema\supabase_schema_final_secure.sql:530:    CHECK (
supabase/schema\supabase_schema_final_secure.sql:531:        source <> 'user_corrected'
supabase/schema\supabase_schema_final_secure.sql:532:        OR corrected_word IS NOT NULL
supabase/schema\supabase_schema_final_secure.sql:533:        OR corrected_phonetic IS NOT NULL
supabase/schema\supabase_schema_final_secure.sql:534:        OR corrected_meaning_vi IS NOT NULL
supabase/schema\supabase_schema_final_secure.sql:535:        OR corrected_bbox_x IS NOT NULL
supabase/schema\supabase_schema_final_secure.sql:536:    ),
supabase/schema\supabase_schema_final_secure.sql:537:    FOREIGN KEY (detection_id, user_id)
supabase/schema\supabase_schema_final_secure.sql:538:        REFERENCES public.vocab_detections(id, user_id) ON DELETE CASCADE
supabase/schema\supabase_schema_final_secure.sql:539:);
supabase/schema\supabase_schema_final_secure.sql:544:CREATE TABLE IF NOT EXISTS public.user_language_profiles (
supabase/schema\supabase_schema_final_secure.sql:545:    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
supabase/schema\supabase_schema_final_secure.sql:546:    native_language_code TEXT NOT NULL
supabase/schema\supabase_schema_final_secure.sql:547:        CHECK (native_language_code IN ('vi', 'en')),
supabase/schema\supabase_schema_final_secure.sql:548:    learning_language_code TEXT NOT NULL
supabase/schema\supabase_schema_final_secure.sql:549:        CHECK (learning_language_code IN ('vi', 'en')),
supabase/schema\supabase_schema_final_secure.sql:550:    proficiency_level TEXT NOT NULL DEFAULT 'beginner'
supabase/schema\supabase_schema_final_secure.sql:551:        CHECK (proficiency_level IN ('beginner', 'intermediate', 'advanced')),
supabase/schema\supabase_schema_final_secure.sql:552:    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:553:    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
supabase/schema\supabase_schema_final_secure.sql:554:    CHECK (native_language_code <> learning_language_code),
supabase/schema\supabase_schema_final_secure.sql:555:    CHECK (updated_at >= created_at)
supabase/schema\supabase_schema_final_secure.sql:556:);
supabase/schema\supabase_schema_final_secure.sql:816:CREATE TABLE IF NOT EXISTS public.library_change_events (
supabase/schema\supabase_schema_final_secure.sql:817:    sequence BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
supabase/schema\supabase_schema_final_secure.sql:818:    user_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:819:    entity_type TEXT NOT NULL CHECK (entity_type IN (
supabase/schema\supabase_schema_final_secure.sql:820:        'media_asset', 'scan_run', 'vocab_detection',
supabase/schema\supabase_schema_final_secure.sql:821:        'vocab_annotation', 'photo_note'
supabase/schema\supabase_schema_final_secure.sql:822:    )),
supabase/schema\supabase_schema_final_secure.sql:823:    entity_id UUID NOT NULL,
supabase/schema\supabase_schema_final_secure.sql:824:    media_asset_id UUID,
supabase/schema\supabase_schema_final_secure.sql:825:    photo_note_id UUID,
supabase/schema\supabase_schema_final_secure.sql:826:    operation TEXT NOT NULL CHECK (operation IN ('upsert', 'delete')),
supabase/schema\supabase_schema_final_secure.sql:827:    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
supabase/schema\supabase_schema_final_secure.sql:828:);
```

### SQL column and constraint changes, indexes, RLS switches and triggers

```powershell
rg --color never --sort path -n -U -i --no-heading "(?m)^[ \t]*(?:alter\s+table\s+[^;]+|create\s+(?:unique\s+)?index\s+[^;]+|create\s+(?:constraint\s+)?trigger\s+[^;]+|drop\s+(?:index|trigger|table)\s+[^;]+);" supabase/migrations supabase/schema -g *.sql
```

```text
supabase/migrations\20260725204011_initial_schema.sql:151:create index if not exists idx_users_leaderboard
supabase/migrations\20260725204011_initial_schema.sql:152:  on public.users (study_points desc, streak_days desc);
supabase/migrations\20260725204011_initial_schema.sql:153:create index if not exists idx_vocab_srs_due
supabase/migrations\20260725204011_initial_schema.sql:154:  on public.user_vocab_progress (user_id, next_review_at asc);
supabase/migrations\20260725204011_initial_schema.sql:155:create index if not exists idx_photo_notes_user
supabase/migrations\20260725204011_initial_schema.sql:156:  on public.photo_notes (user_id, created_at desc);
supabase/migrations\20260725204011_initial_schema.sql:157:create index if not exists idx_chat_messages_user
supabase/migrations\20260725204011_initial_schema.sql:158:  on public.chat_messages (user_id, timestamp asc);
supabase/migrations\20260725204011_initial_schema.sql:160:alter table public.users enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:161:alter table public.user_settings enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:162:alter table public.lessons enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:163:alter table public.vocabularies enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:164:alter table public.user_vocab_progress enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:165:alter table public.photo_notes enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:166:alter table public.photo_note_vocabularies enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:167:alter table public.solo_arena_matches enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:168:alter table public.pet_items enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:169:alter table public.user_pet_inventory enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:170:alter table public.friends enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:171:alter table public.chat_messages enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:172:alter table public.shop_purchases enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:173:alter table public.subscriptions enable row level security;
supabase/migrations\20260725204011_initial_schema.sql:174:alter table public.notifications enable row level security;
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql:14:create trigger on_auth_user_created
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql:15:  after insert on auth.users
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql:16:  for each row execute function public.handle_new_user();;
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:1:ALTER TABLE public.users
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:2:  ADD COLUMN username TEXT UNIQUE,
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:3:  ADD COLUMN age INT CHECK (age IS NULL OR (age >= 1 AND age <= 120)),
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:4:  ADD COLUMN phone TEXT CHECK (phone IS NULL OR phone ~ '^0[0-9]{9}$'),
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:5:  ADD COLUMN account_role TEXT CHECK (account_role IS NULL OR account_role IN ('personal', 'parent')),
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql:6:  ADD COLUMN onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE;;
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:1:ALTER TABLE public.users
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:2:  ADD COLUMN IF NOT EXISTS username TEXT UNIQUE,
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:3:  ADD COLUMN IF NOT EXISTS age INT CHECK (age IS NULL OR (age BETWEEN 1 AND 120)),
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:4:  ADD COLUMN IF NOT EXISTS phone TEXT,
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:5:  ADD COLUMN IF NOT EXISTS account_role TEXT CHECK (account_role IS NULL OR account_role IN ('personal', 'parent')),
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:6:  ADD COLUMN IF NOT EXISTS onboarding_completed BOOLEAN NOT NULL DEFAULT FALSE;
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:9:ALTER TABLE public.users
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:10:  ADD CONSTRAINT users_phone_format_check
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql:11:  CHECK (phone IS NULL OR phone ~ '^0[0-9]{9}$');;
supabase/migrations\20260730151830_harden_onboarding_security.sql:5:ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260730151830_harden_onboarding_security.sql:6:ALTER TABLE public.user_settings ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260730151830_harden_onboarding_security.sql:358:ALTER TABLE public.users
supabase/migrations\20260730151830_harden_onboarding_security.sql:359:DROP CONSTRAINT IF EXISTS users_phone_check;;
supabase/migrations\20260801070841_clear_duplicate_test_phone_and_add_unique.sql:3:ALTER TABLE public.users
supabase/migrations\20260801070841_clear_duplicate_test_phone_and_add_unique.sql:4:  ADD CONSTRAINT users_phone_key UNIQUE (phone);;
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:2:ALTER TABLE public.user_settings
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:3:  ADD COLUMN IF NOT EXISTS study_end_time TEXT DEFAULT '21:00';
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:5:ALTER TABLE public.user_settings
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:6:  ADD CONSTRAINT user_settings_study_end_time_format_check
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:7:  CHECK (study_end_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$');
supabase/migrations\20260815141623_add_gemini_model_health.sql:12:ALTER TABLE public.gemini_model_health ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:28:        ALTER TABLE public.subscriptions
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:29:            ADD CONSTRAINT subscriptions_user_id_key UNIQUE (user_id);
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:34:CREATE INDEX IF NOT EXISTS subscriptions_user_status_end_date_idx
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:35:ON public.subscriptions (user_id, status, end_date DESC);
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:37:ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:35:CREATE INDEX ai_scan_requests_result_expiry_idx
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:36:ON public.ai_scan_requests (result_expires_at)
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:37:WHERE result_json IS NOT NULL;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:39:ALTER TABLE public.ai_scan_requests ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:3:ALTER TABLE public.gemini_model_health
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:4:    ADD COLUMN circuit_state TEXT NOT NULL DEFAULT 'healthy',
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:5:    ADD COLUMN opened_at TIMESTAMPTZ,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:6:    ADD COLUMN cooldown_until TIMESTAMPTZ,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:7:    ADD COLUMN half_open_probe_token UUID,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:8:    ADD COLUMN half_open_lease_until TIMESTAMPTZ,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:9:    ADD COLUMN last_system_failure_at TIMESTAMPTZ,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:10:    ADD COLUMN system_failure_count BIGINT NOT NULL DEFAULT 0,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:11:    ADD COLUMN quota_rpm_error_count BIGINT NOT NULL DEFAULT 0,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:12:    ADD COLUMN quota_tpm_error_count BIGINT NOT NULL DEFAULT 0,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:13:    ADD COLUMN quota_rpd_error_count BIGINT NOT NULL DEFAULT 0,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:14:    ADD COLUMN quota_unknown_error_count BIGINT NOT NULL DEFAULT 0,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:15:    ADD COLUMN last_quota_error_at TIMESTAMPTZ,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:16:    ADD COLUMN last_quota_kind TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:17:    ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT now();
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:30:ALTER TABLE public.gemini_model_health
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:31:    ADD CONSTRAINT gemini_model_health_circuit_state_valid
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:32:        CHECK (circuit_state IN ('healthy', 'degraded', 'open', 'half_open')),
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:33:    ADD CONSTRAINT gemini_model_health_legacy_health_consistent
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:34:        CHECK (is_healthy = (circuit_state IN ('healthy', 'degraded'))),
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:35:    ADD CONSTRAINT gemini_model_health_half_open_lease_consistent
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:36:        CHECK (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:37:            (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:38:                circuit_state = 'half_open'
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:39:                AND half_open_probe_token IS NOT NULL
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:40:                AND half_open_lease_until IS NOT NULL
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:41:            )
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:42:            OR (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:43:                circuit_state <> 'half_open'
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:44:                AND half_open_probe_token IS NULL
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:45:                AND half_open_lease_until IS NULL
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:46:            )
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:47:        ),
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:48:    ADD CONSTRAINT gemini_model_health_open_cooldown_present
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:49:        CHECK (circuit_state <> 'open' OR cooldown_until IS NOT NULL),
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:50:    ADD CONSTRAINT gemini_model_health_counters_nonnegative
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:51:        CHECK (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:52:            system_failure_count >= 0
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:53:            AND quota_rpm_error_count >= 0
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:54:            AND quota_tpm_error_count >= 0
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:55:            AND quota_rpd_error_count >= 0
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:56:            AND quota_unknown_error_count >= 0
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:57:        ),
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:58:    ADD CONSTRAINT gemini_model_health_quota_kind_valid
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:59:        CHECK (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:60:            last_quota_kind IS NULL
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:61:            OR last_quota_kind IN ('rpm', 'tpm', 'rpd', 'unknown')
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:62:        );
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:180:alter table public.photo_notes
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:181:  add column if not exists media_asset_id uuid,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:182:  add column if not exists primary_scan_run_id uuid,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:183:  add column if not exists updated_at timestamptz not null default now(),
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:184:  add column if not exists deleted_at timestamptz,
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:185:  add column if not exists sync_version bigint not null default 1;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:194:    alter table public.photo_notes
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:195:      add constraint photo_notes_media_asset_owner_fkey
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:196:      foreign key (media_asset_id, user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:197:      references public.media_assets(id, user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:204:    alter table public.photo_notes
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:205:      add constraint photo_notes_primary_scan_owner_fkey
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:206:      foreign key (primary_scan_run_id, user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:207:      references public.scan_runs(id, user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:214:    alter table public.photo_notes
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:215:      add constraint photo_notes_sync_version_positive
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:216:      check (sync_version > 0);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:221:create index if not exists idx_media_assets_user_created
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:222:  on public.media_assets (user_id, deleted_at, created_at desc);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:223:create index if not exists idx_scan_runs_user_media
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:224:  on public.scan_runs (user_id, media_asset_id, started_at desc);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:225:create index if not exists idx_vocab_detections_user_scan
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:226:  on public.vocab_detections (user_id, scan_run_id, display_order);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:227:create index if not exists idx_vocab_annotations_user_detection
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:228:  on public.vocab_annotations (user_id, detection_id, revision desc);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:229:create index if not exists idx_photo_notes_user_updated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:230:  on public.photo_notes (user_id, deleted_at, updated_at desc);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:232:alter table public.media_assets enable row level security;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:233:alter table public.scan_runs enable row level security;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:234:alter table public.vocab_detections enable row level security;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:235:alter table public.vocab_annotations enable row level security;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:236:alter table public.photo_notes enable row level security;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:5:alter table public.photo_notes
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:6:  add column if not exists emoji text;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:22:create index if not exists idx_library_change_events_owner_sequence
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:23:  on public.library_change_events (user_id, sequence);
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:25:alter table public.library_change_events enable row level security;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:95:drop trigger if exists trg_media_assets_library_change on public.media_assets;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:96:create trigger trg_media_assets_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:97:after insert or update or delete on public.media_assets
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:98:for each row execute function public.capture_library_change_event();
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:100:drop trigger if exists trg_scan_runs_library_change on public.scan_runs;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:101:create trigger trg_scan_runs_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:102:after insert or update or delete on public.scan_runs
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:103:for each row execute function public.capture_library_change_event();
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:105:drop trigger if exists trg_vocab_detections_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:106:  on public.vocab_detections;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:107:create trigger trg_vocab_detections_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:108:after insert or update or delete on public.vocab_detections
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:109:for each row execute function public.capture_library_change_event();
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:111:drop trigger if exists trg_vocab_annotations_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:112:  on public.vocab_annotations;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:113:create trigger trg_vocab_annotations_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:114:after insert or update or delete on public.vocab_annotations
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:115:for each row execute function public.capture_library_change_event();
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:117:drop trigger if exists trg_photo_notes_library_change on public.photo_notes;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:118:create trigger trg_photo_notes_library_change
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:119:after insert or update or delete on public.photo_notes
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:120:for each row execute function public.capture_library_change_event();
supabase/migrations\20260914120000_add_chat_language_profiles.sql:32:CREATE TRIGGER touch_user_language_profile_updated_at
supabase/migrations\20260914120000_add_chat_language_profiles.sql:33:BEFORE UPDATE ON public.user_language_profiles
supabase/migrations\20260914120000_add_chat_language_profiles.sql:34:FOR EACH ROW
supabase/migrations\20260914120000_add_chat_language_profiles.sql:35:EXECUTE FUNCTION private.touch_user_language_profile_updated_at();
supabase/migrations\20260914120000_add_chat_language_profiles.sql:37:ALTER TABLE public.user_language_profiles ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260915120000_add_operational_chat_security.sql:36:CREATE TRIGGER guard_chat_friend_acceptance BEFORE INSERT OR UPDATE ON public.friends
supabase/migrations\20260915120000_add_operational_chat_security.sql:37:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_friend_acceptance();
supabase/migrations\20260915120000_add_operational_chat_security.sql:109:CREATE INDEX chat_members_active_owner ON public.chat_members(user_id, conversation_id) WHERE left_at IS NULL;
supabase/migrations\20260915120000_add_operational_chat_security.sql:110:CREATE INDEX chat_messages_conversation_order ON public.chat_operational_messages(conversation_id, sent_at, id);
supabase/migrations\20260915120000_add_operational_chat_security.sql:111:CREATE INDEX chat_translations_retry ON public.chat_translations(status, next_attempt_at) WHERE status IN ('queued', 'failed');
supabase/migrations\20260915120000_add_operational_chat_security.sql:112:CREATE INDEX chat_corrections_message_order ON public.chat_corrections(message_id, created_at, id);
supabase/migrations\20260915120000_add_operational_chat_security.sql:128:CREATE TRIGGER guard_chat_member BEFORE INSERT OR UPDATE ON public.chat_members
supabase/migrations\20260915120000_add_operational_chat_security.sql:129:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_member();
supabase/migrations\20260915120000_add_operational_chat_security.sql:146:CREATE TRIGGER guard_chat_raw_message BEFORE INSERT OR UPDATE ON public.chat_operational_messages
supabase/migrations\20260915120000_add_operational_chat_security.sql:147:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_raw_message();
supabase/migrations\20260915120000_add_operational_chat_security.sql:255:CREATE TRIGGER validate_chat_translation BEFORE INSERT OR UPDATE ON public.chat_translations
supabase/migrations\20260915120000_add_operational_chat_security.sql:256:FOR EACH ROW EXECUTE FUNCTION private.validate_chat_derived_record();
supabase/migrations\20260915120000_add_operational_chat_security.sql:257:CREATE TRIGGER validate_chat_correction BEFORE INSERT OR UPDATE ON public.chat_corrections
supabase/migrations\20260915120000_add_operational_chat_security.sql:258:FOR EACH ROW EXECUTE FUNCTION private.validate_chat_derived_record();
supabase/migrations\20260915120000_add_operational_chat_security.sql:268:CREATE TRIGGER touch_chat_conversation AFTER INSERT ON public.chat_operational_messages
supabase/migrations\20260915120000_add_operational_chat_security.sql:269:FOR EACH ROW EXECUTE FUNCTION private.touch_chat_conversation();
supabase/migrations\20260915120000_add_operational_chat_security.sql:271:ALTER TABLE public.chat_conversations ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260915120000_add_operational_chat_security.sql:272:ALTER TABLE public.chat_members ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260915120000_add_operational_chat_security.sql:273:ALTER TABLE public.chat_operational_messages ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260915120000_add_operational_chat_security.sql:274:ALTER TABLE public.chat_translations ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260915120000_add_operational_chat_security.sql:275:ALTER TABLE public.chat_corrections ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:1:ALTER TABLE public.user_settings
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:2:  ADD COLUMN IF NOT EXISTS interface_locale text NOT NULL DEFAULT 'vi-VN',
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:3:  ADD COLUMN IF NOT EXISTS learning_locale text NOT NULL DEFAULT 'en-US';
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:5:ALTER TABLE public.user_settings
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:6:  DROP CONSTRAINT IF EXISTS user_settings_interface_locale_format_check,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:7:  DROP CONSTRAINT IF EXISTS user_settings_learning_locale_format_check;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:9:ALTER TABLE public.user_settings
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:10:  ADD CONSTRAINT user_settings_interface_locale_format_check
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:11:    CHECK (interface_locale ~ '^[a-z]{2,3}-[A-Z]{2}$'),
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:12:  ADD CONSTRAINT user_settings_learning_locale_format_check
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:13:    CHECK (learning_locale ~ '^[a-z]{2,3}-[A-Z]{2}$');
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:4:ALTER TABLE public.chat_translations
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:5:    ADD COLUMN claim_token UUID,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:6:    ADD COLUMN lease_expires_at TIMESTAMPTZ,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:7:    ADD COLUMN last_attempt_at TIMESTAMPTZ,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:8:    ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:10:ALTER TABLE public.chat_translations
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:11:    DROP CONSTRAINT IF EXISTS chat_translations_attempt_count_check,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:12:    DROP CONSTRAINT IF EXISTS chat_translations_error_code_check,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:13:    ADD CONSTRAINT chat_translations_attempt_count_check
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:14:        CHECK (attempt_count BETWEEN 0 AND 4),
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:15:    ADD CONSTRAINT chat_translations_error_code_check
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:16:        CHECK (error_code IS NULL OR error_code IN (
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:17:            'MESSAGE_INELIGIBLE',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:18:            'UNSUPPORTED_LANGUAGE',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:19:            'POLICY_MISMATCH',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:20:            'PROVIDER_AUTH_DENIED',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:21:            'PROVIDER_REQUEST_REJECTED',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:22:            'PROVIDER_RATE_LIMITED',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:23:            'PROVIDER_TIMEOUT',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:24:            'PROVIDER_NETWORK',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:25:            'PROVIDER_UNAVAILABLE',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:26:            'MALFORMED_RESPONSE',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:27:            'OUTPUT_INVALID',
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:28:            'RETRY_EXHAUSTED'
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:29:        )),
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:30:    ADD CONSTRAINT chat_translations_queue_state_check CHECK (
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:31:        (status = 'queued'
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:32:            AND attempt_count = 0
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:33:            AND claim_token IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:34:            AND lease_expires_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:35:            AND next_attempt_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:36:            AND error_code IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:37:            AND completed_at IS NULL)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:38:        OR (status = 'processing'
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:39:            AND claim_token IS NOT NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:40:            AND lease_expires_at IS NOT NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:41:            AND last_attempt_at IS NOT NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:42:            AND next_attempt_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:43:            AND error_code IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:44:            AND completed_at IS NULL)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:45:        OR (status = 'succeeded'
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:46:            AND claim_token IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:47:            AND lease_expires_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:48:            AND next_attempt_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:49:            AND error_code IS NULL)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:50:        OR (status = 'failed'
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:51:            AND claim_token IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:52:            AND lease_expires_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:53:            AND completed_at IS NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:54:            AND (attempt_count < 4 OR next_attempt_at IS NULL))
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:55:    ),
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:56:    ADD CONSTRAINT chat_translations_updated_at_check
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:57:        CHECK (updated_at >= created_at);
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:59:CREATE INDEX chat_translations_processing_lease
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:60:ON public.chat_translations(lease_expires_at, id)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:61:WHERE status = 'processing';
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:160:CREATE TRIGGER guard_chat_translation_mutation
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:161:BEFORE INSERT OR UPDATE OR DELETE ON public.chat_translations
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:162:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_translation_mutation();
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:193:CREATE TRIGGER enqueue_chat_translation_v1
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:194:AFTER INSERT ON public.chat_operational_messages
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:195:FOR EACH ROW EXECUTE FUNCTION private.enqueue_chat_translation_v1();
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:74:CREATE TRIGGER wake_chat_translation_worker_v1
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:75:AFTER INSERT ON public.chat_translations
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:76:FOR EACH ROW
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:77:WHEN (
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:78:    NEW.status = 'queued'
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:79:    AND NEW.translator_version = 'chat-translate-v1'
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:80:)
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:81:EXECUTE FUNCTION private.wake_chat_translation_worker_v1();
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:2:ALTER TABLE public.chat_corrections
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:3:ADD COLUMN updated_at TIMESTAMPTZ;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:6:ALTER TABLE public.chat_corrections
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:7:ALTER COLUMN updated_at SET DEFAULT NOW(),
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:8:ALTER COLUMN updated_at SET NOT NULL;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:9:CREATE UNIQUE INDEX chat_corrections_one_proposed_per_author
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:10:ON public.chat_corrections(message_id, author_id)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:11:WHERE status = 'proposed';
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:21:CREATE INDEX chat_correction_events_order
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:22:ON public.chat_correction_events(correction_id, created_at, id);
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:57:CREATE TRIGGER zz_stamp_chat_correction_updated_at
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:58:BEFORE INSERT OR UPDATE ON public.chat_corrections
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:59:FOR EACH ROW EXECUTE FUNCTION private.stamp_chat_correction_updated_at();
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:92:CREATE TRIGGER guard_chat_correction_event_mutation
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:93:BEFORE INSERT OR UPDATE OR DELETE ON public.chat_correction_events
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:94:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_correction_event_mutation();
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:123:CREATE TRIGGER audit_chat_correction
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:124:AFTER INSERT OR UPDATE ON public.chat_corrections
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:125:FOR EACH ROW EXECUTE FUNCTION private.audit_chat_correction();
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:139:ALTER TABLE public.chat_correction_events ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:35:CREATE INDEX chat_slang_annotations_message_order
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:36:ON public.chat_slang_annotations(message_id, created_at, id);
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:114:CREATE TRIGGER guard_chat_slang_annotation
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:115:BEFORE INSERT OR UPDATE ON public.chat_slang_annotations
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:116:FOR EACH ROW EXECUTE FUNCTION private.guard_chat_slang_annotation();
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:118:ALTER TABLE public.chat_slang_annotations ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:4:ALTER TABLE public.chat_translations
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:5:    DROP CONSTRAINT IF EXISTS chat_translations_provider_check,
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:6:    ADD CONSTRAINT chat_translations_provider_check
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:7:        CHECK (provider IN ('gemini', 'vilao'));
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:9:DROP TRIGGER IF EXISTS enqueue_chat_translation_v1
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:10:ON public.chat_operational_messages;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:11:DROP TRIGGER IF EXISTS wake_chat_translation_worker_v1
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:12:ON public.chat_translations;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:40:CREATE TRIGGER enqueue_chat_translation_v2
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:41:AFTER INSERT ON public.chat_operational_messages
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:42:FOR EACH ROW EXECUTE FUNCTION private.enqueue_chat_translation_v2();
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:199:CREATE TRIGGER wake_chat_translation_worker_v2
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:200:AFTER INSERT ON public.chat_translations
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:201:FOR EACH ROW
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:202:WHEN (
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:203:    NEW.status = 'queued'
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:204:    AND NEW.translator_version = 'chat-translate-v2'
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:205:)
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:206:EXECUTE FUNCTION private.wake_chat_translation_worker_v2();
supabase/migrations\20260922120000_add_friend_management_contract.sql:19:ALTER TABLE public.friends
supabase/migrations\20260922120000_add_friend_management_contract.sql:20:    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ,
supabase/migrations\20260922120000_add_friend_management_contract.sql:21:    ADD COLUMN IF NOT EXISTS responded_at TIMESTAMPTZ;
supabase/migrations\20260922120000_add_friend_management_contract.sql:31:ALTER TABLE public.friends
supabase/migrations\20260922120000_add_friend_management_contract.sql:32:    ALTER COLUMN updated_at SET DEFAULT NOW(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:33:    ALTER COLUMN updated_at SET NOT NULL;
supabase/migrations\20260922120000_add_friend_management_contract.sql:35:ALTER TABLE public.friends
supabase/migrations\20260922120000_add_friend_management_contract.sql:36:    DROP CONSTRAINT IF EXISTS friends_response_timestamps_check;
supabase/migrations\20260922120000_add_friend_management_contract.sql:37:ALTER TABLE public.friends
supabase/migrations\20260922120000_add_friend_management_contract.sql:38:    ADD CONSTRAINT friends_response_timestamps_check
supabase/migrations\20260922120000_add_friend_management_contract.sql:39:    CHECK (
supabase/migrations\20260922120000_add_friend_management_contract.sql:40:        (status = 'pending' AND responded_at IS NULL)
supabase/migrations\20260922120000_add_friend_management_contract.sql:41:        OR (status IN ('accepted', 'rejected') AND responded_at IS NOT NULL)
supabase/migrations\20260922120000_add_friend_management_contract.sql:42:    ) NOT VALID;
supabase/migrations\20260922120000_add_friend_management_contract.sql:43:ALTER TABLE public.friends VALIDATE CONSTRAINT friends_response_timestamps_check;
supabase/migrations\20260922120000_add_friend_management_contract.sql:45:CREATE INDEX IF NOT EXISTS friends_owner_status_page_idx
supabase/migrations\20260922120000_add_friend_management_contract.sql:46:    ON public.friends (user_id, status, updated_at DESC, friend_id);
supabase/migrations\20260922120000_add_friend_management_contract.sql:47:CREATE INDEX IF NOT EXISTS friends_recipient_status_page_idx
supabase/migrations\20260922120000_add_friend_management_contract.sql:48:    ON public.friends (friend_id, status, updated_at DESC, user_id);
supabase/migrations\20260922120000_add_friend_management_contract.sql:49:CREATE INDEX IF NOT EXISTS users_friend_email_lookup_idx
supabase/migrations\20260922120000_add_friend_management_contract.sql:50:    ON public.users ((LOWER(BTRIM(email))));
supabase/migrations\20260922120000_add_friend_management_contract.sql:79:DROP TRIGGER IF EXISTS set_friend_server_timestamps ON public.friends;
supabase/migrations\20260922120000_add_friend_management_contract.sql:80:CREATE TRIGGER set_friend_server_timestamps
supabase/migrations\20260922120000_add_friend_management_contract.sql:81:BEFORE INSERT OR UPDATE ON public.friends
supabase/migrations\20260922120000_add_friend_management_contract.sql:82:FOR EACH ROW EXECUTE FUNCTION private.set_friend_server_timestamps();
supabase/migrations\20260922120000_add_friend_management_contract.sql:104:CREATE INDEX IF NOT EXISTS friend_discovery_events_owner_time_idx
supabase/migrations\20260922120000_add_friend_management_contract.sql:105:    ON private.friend_discovery_events (user_id, occurred_at DESC, id DESC);
supabase/migrations\20260922120000_add_friend_management_contract.sql:113:ALTER TABLE private.friend_discovery_settings ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260922120000_add_friend_management_contract.sql:114:ALTER TABLE private.friend_discovery_events ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260922120000_add_friend_management_contract.sql:115:ALTER TABLE private.friend_search_rate_limits ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260922120000_add_friend_management_contract.sql:275:DROP TRIGGER IF EXISTS reset_friend_contact_discovery ON public.users;
supabase/migrations\20260922120000_add_friend_management_contract.sql:276:CREATE TRIGGER reset_friend_contact_discovery
supabase/migrations\20260922120000_add_friend_management_contract.sql:277:AFTER UPDATE OF email, phone ON public.users
supabase/migrations\20260922120000_add_friend_management_contract.sql:278:FOR EACH ROW
supabase/migrations\20260922120000_add_friend_management_contract.sql:279:WHEN (OLD.email IS DISTINCT FROM NEW.email OR OLD.phone IS DISTINCT FROM NEW.phone)
supabase/migrations\20260922120000_add_friend_management_contract.sql:280:EXECUTE FUNCTION private.reset_friend_contact_discovery();
supabase/migrations\20260924120000_add_verified_account_contacts.sql:5:ALTER TABLE public.users
supabase/migrations\20260924120000_add_verified_account_contacts.sql:6:    DROP CONSTRAINT IF EXISTS users_phone_format_check;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:7:ALTER TABLE public.users
supabase/migrations\20260924120000_add_verified_account_contacts.sql:8:    DROP CONSTRAINT IF EXISTS users_phone_check;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:9:ALTER TABLE public.users
supabase/migrations\20260924120000_add_verified_account_contacts.sql:10:    DROP CONSTRAINT IF EXISTS users_phone_e164_check;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:30:ALTER TABLE public.users
supabase/migrations\20260924120000_add_verified_account_contacts.sql:31:    ADD CONSTRAINT users_phone_e164_check
supabase/migrations\20260924120000_add_verified_account_contacts.sql:32:    CHECK (phone IS NULL OR phone ~ '^\+[1-9][0-9]{6,14}$');
supabase/migrations\20260924120000_add_verified_account_contacts.sql:76:CREATE INDEX IF NOT EXISTS account_contact_history_value_idx
supabase/migrations\20260924120000_add_verified_account_contacts.sql:77:ON private.account_contact_history (contact_type, contact_value);
supabase/migrations\20260924120000_add_verified_account_contacts.sql:106:ALTER TABLE private.account_contact_settings ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:107:ALTER TABLE private.account_contact_history ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:108:ALTER TABLE private.subscription_contact_snapshots ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:109:ALTER TABLE private.promotion_redemptions ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:252:DROP TRIGGER IF EXISTS record_account_contact_change ON public.users;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:253:CREATE TRIGGER record_account_contact_change
supabase/migrations\20260924120000_add_verified_account_contacts.sql:254:AFTER UPDATE OF email, phone ON public.users
supabase/migrations\20260924120000_add_verified_account_contacts.sql:255:FOR EACH ROW
supabase/migrations\20260924120000_add_verified_account_contacts.sql:256:WHEN (OLD.email IS DISTINCT FROM NEW.email OR OLD.phone IS DISTINCT FROM NEW.phone)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:257:EXECUTE FUNCTION private.record_account_contact_change();
supabase/migrations\20260924120000_add_verified_account_contacts.sql:512:DROP TRIGGER IF EXISTS capture_subscription_contacts ON public.subscriptions;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:513:CREATE TRIGGER capture_subscription_contacts
supabase/migrations\20260924120000_add_verified_account_contacts.sql:514:AFTER INSERT OR UPDATE OF start_date, end_date ON public.subscriptions
supabase/migrations\20260924120000_add_verified_account_contacts.sql:515:FOR EACH ROW EXECUTE FUNCTION private.capture_subscription_contacts();
supabase/migrations\20260928120000_add_daily_mission_contract.sql:26:ALTER TABLE public.user_settings
supabase/migrations\20260928120000_add_daily_mission_contract.sql:27:    ADD COLUMN IF NOT EXISTS time_zone TEXT;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:28:ALTER TABLE public.user_settings
supabase/migrations\20260928120000_add_daily_mission_contract.sql:29:    DROP CONSTRAINT IF EXISTS user_settings_time_zone_iana_check;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:30:ALTER TABLE public.user_settings
supabase/migrations\20260928120000_add_daily_mission_contract.sql:31:    ADD CONSTRAINT user_settings_time_zone_iana_check
supabase/migrations\20260928120000_add_daily_mission_contract.sql:32:    CHECK (
supabase/migrations\20260928120000_add_daily_mission_contract.sql:33:        time_zone IS NULL
supabase/migrations\20260928120000_add_daily_mission_contract.sql:34:        OR private.is_supported_iana_time_zone(time_zone)
supabase/migrations\20260928120000_add_daily_mission_contract.sql:35:    );
supabase/migrations\20260928120000_add_daily_mission_contract.sql:66:CREATE TRIGGER trg_daily_missions_immutable
supabase/migrations\20260928120000_add_daily_mission_contract.sql:67:BEFORE UPDATE ON public.daily_missions
supabase/migrations\20260928120000_add_daily_mission_contract.sql:68:FOR EACH ROW EXECUTE FUNCTION private.reject_daily_mission_update();
supabase/migrations\20260928120000_add_daily_mission_contract.sql:70:ALTER TABLE public.daily_missions ENABLE ROW LEVEL SECURITY;
supabase/migrations\20260928130000_ensure_daily_mission.sql:4:ALTER TABLE public.daily_missions
supabase/migrations\20260928130000_ensure_daily_mission.sql:5:    ADD COLUMN starts_at TIMESTAMPTZ,
supabase/migrations\20260928130000_ensure_daily_mission.sql:6:    ADD COLUMN ends_at TIMESTAMPTZ,
supabase/migrations\20260928130000_ensure_daily_mission.sql:7:    ADD COLUMN next_day_ends_at TIMESTAMPTZ;
supabase/migrations\20260928130000_ensure_daily_mission.sql:8:ALTER TABLE public.daily_missions
supabase/migrations\20260928130000_ensure_daily_mission.sql:9:    DISABLE TRIGGER trg_daily_missions_immutable;
supabase/migrations\20260928130000_ensure_daily_mission.sql:15:ALTER TABLE public.daily_missions
supabase/migrations\20260928130000_ensure_daily_mission.sql:16:    ENABLE TRIGGER trg_daily_missions_immutable;
supabase/migrations\20260928130000_ensure_daily_mission.sql:17:ALTER TABLE public.daily_missions
supabase/migrations\20260928130000_ensure_daily_mission.sql:18:    ALTER COLUMN starts_at SET NOT NULL,
supabase/migrations\20260928130000_ensure_daily_mission.sql:19:    ALTER COLUMN ends_at SET NOT NULL,
supabase/migrations\20260928130000_ensure_daily_mission.sql:20:    ALTER COLUMN next_day_ends_at SET NOT NULL,
supabase/migrations\20260928130000_ensure_daily_mission.sql:21:    ADD CONSTRAINT daily_missions_boundary_order_check CHECK (
supabase/migrations\20260928130000_ensure_daily_mission.sql:22:        starts_at < ends_at AND ends_at < next_day_ends_at
supabase/migrations\20260928130000_ensure_daily_mission.sql:23:    );
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:5:alter table public.chat_operational_messages
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:6:  add column attachment_kind text not null default 'none',
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:7:  add column attachment_source_photo_note_id uuid,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:8:  add column attachment_object_path text,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:9:  add column attachment_mime_type text,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:10:  add column attachment_byte_size integer,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:11:  add column attachment_available boolean not null default true,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:12:  add constraint chat_operational_messages_attachment_kind_check
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:13:    check (attachment_kind in ('none', 'album_image')),
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:14:  add constraint chat_operational_messages_attachment_shape_check check (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:15:    (attachment_kind = 'none'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:16:      and attachment_source_photo_note_id is null
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:17:      and attachment_object_path is null
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:18:      and attachment_mime_type is null
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:19:      and attachment_byte_size is null)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:20:    or
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:21:    (attachment_kind = 'album_image'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:22:      and attachment_source_photo_note_id is not null
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:23:      and attachment_object_path is not null
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:24:      and attachment_mime_type in
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:25:        ('image/jpeg', 'image/png', 'image/webp', 'image/heic')
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:26:      and attachment_byte_size between 1 and 8388608)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:27:  );
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:29:create index chat_album_image_source
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:30:  on public.chat_operational_messages(sender_id, attachment_source_photo_note_id)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:31:  where attachment_kind = 'album_image' and attachment_available;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:150:create trigger invalidate_chat_album_images_after_photo_note_delete
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:151:after update of deleted_at or delete on public.photo_notes
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:152:for each row execute function
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:153:  private.invalidate_chat_album_images_from_photo_note();
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:4:alter table public.chat_operational_messages
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:5:  add column attachment_labels jsonb not null default '[]'::jsonb;
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:67:alter table public.chat_operational_messages
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:68:  drop constraint chat_operational_messages_attachment_shape_check,
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:69:  add constraint chat_operational_messages_attachment_shape_check check (
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:70:    (attachment_kind = 'none'
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:71:      and attachment_source_photo_note_id is null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:72:      and attachment_object_path is null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:73:      and attachment_mime_type is null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:74:      and attachment_byte_size is null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:75:      and attachment_labels = '[]'::jsonb)
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:76:    or
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:77:    (attachment_kind = 'album_image'
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:78:      and attachment_source_photo_note_id is not null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:79:      and attachment_object_path is not null
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:80:      and attachment_mime_type in
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:81:        ('image/jpeg', 'image/png', 'image/webp', 'image/heic')
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:82:      and attachment_byte_size between 1 and 8388608
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:83:      and private.valid_chat_album_image_labels(attachment_labels))
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:84:  );
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:55:CREATE INDEX idx_lesson_completion_receipts_owner_accepted
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:56:ON public.lesson_completion_receipts(user_id, accepted_at DESC);
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:73:CREATE TRIGGER trg_lesson_completion_receipt_payload_immutable
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:74:BEFORE UPDATE OF
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:75:    result_id,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:76:    session_id,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:77:    user_id,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:78:    mission_date,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:79:    total_items,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:80:    completed_items,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:81:    source_revision_hash,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:82:    rule_version,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:83:    normalizer_version,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:84:    evidence,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:85:    completed_at,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:86:    accepted_at
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:87:ON public.lesson_completion_receipts
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:88:FOR EACH ROW EXECUTE FUNCTION private.reject_lesson_receipt_payload_update();
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:90:ALTER TABLE public.lesson_completion_receipts ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:62:alter table public.chat_operational_messages
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:63:  drop constraint chat_operational_messages_attachment_shape_check,
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:64:  add constraint chat_operational_messages_attachment_shape_check check (
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:65:    (attachment_kind = 'none'
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:66:      and attachment_source_photo_note_id is null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:67:      and attachment_object_path is null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:68:      and attachment_mime_type is null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:69:      and attachment_byte_size is null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:70:      and attachment_labels = '[]'::jsonb)
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:71:    or
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:72:    (attachment_kind = 'album_image'
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:73:      and attachment_source_photo_note_id is not null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:74:      and attachment_object_path is not null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:75:      and attachment_mime_type is not null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:76:      and attachment_byte_size is not null
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:77:      and attachment_mime_type in
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:78:        ('image/jpeg', 'image/png', 'image/webp', 'image/heic')
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:79:      and attachment_byte_size between 1 and 8388608
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:80:      and private.valid_chat_album_image_labels(attachment_labels))
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:81:  );
supabase/migrations\20261004120000_settle_lesson_rewards.sql:5:ALTER TABLE public.lesson_completion_receipts
supabase/migrations\20261004120000_settle_lesson_rewards.sql:6:    DROP CONSTRAINT IF EXISTS lesson_completion_receipts_user_id_mission_date_key;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:8:ALTER TABLE public.lesson_completion_receipts
supabase/migrations\20261004120000_settle_lesson_rewards.sql:9:    ADD COLUMN completion_ordinal INTEGER,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:10:    ADD COLUMN reward_timing TEXT CHECK (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:11:        reward_timing IN ('on_time', 'late', 'expired')
supabase/migrations\20261004120000_settle_lesson_rewards.sql:12:    ),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:13:    ADD COLUMN weekly_yuzu INTEGER CHECK (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:14:        weekly_yuzu IS NULL OR weekly_yuzu >= 0
supabase/migrations\20261004120000_settle_lesson_rewards.sql:15:    );
supabase/migrations\20261004120000_settle_lesson_rewards.sql:21:ALTER TABLE public.lesson_completion_receipts
supabase/migrations\20261004120000_settle_lesson_rewards.sql:22:    ALTER COLUMN completion_ordinal SET NOT NULL,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:23:    ADD CONSTRAINT lesson_completion_receipts_ordinal_check CHECK (
supabase/migrations\20261004120000_settle_lesson_rewards.sql:24:        completion_ordinal BETWEEN 1 AND 3
supabase/migrations\20261004120000_settle_lesson_rewards.sql:25:    ),
supabase/migrations\20261004120000_settle_lesson_rewards.sql:26:    ADD CONSTRAINT lesson_completion_receipts_owner_day_ordinal_key
supabase/migrations\20261004120000_settle_lesson_rewards.sql:27:        UNIQUE (user_id, mission_date, completion_ordinal);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:54:CREATE INDEX idx_yuzu_reward_ledger_week_rank
supabase/migrations\20261004120000_settle_lesson_rewards.sql:55:ON public.yuzu_reward_ledger(week_start, weekly_yuzu DESC, user_id);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:83:CREATE TRIGGER trg_yuzu_reward_ledger_immutable
supabase/migrations\20261004120000_settle_lesson_rewards.sql:84:BEFORE UPDATE ON public.yuzu_reward_ledger
supabase/migrations\20261004120000_settle_lesson_rewards.sql:85:FOR EACH ROW EXECUTE FUNCTION private.reject_reward_ledger_mutation();
supabase/migrations\20261004120000_settle_lesson_rewards.sql:87:CREATE TRIGGER trg_lesson_streak_days_immutable
supabase/migrations\20261004120000_settle_lesson_rewards.sql:88:BEFORE UPDATE ON public.lesson_streak_days
supabase/migrations\20261004120000_settle_lesson_rewards.sql:89:FOR EACH ROW EXECUTE FUNCTION private.reject_reward_ledger_mutation();
supabase/migrations\20261004120000_settle_lesson_rewards.sql:91:ALTER TABLE public.yuzu_reward_ledger ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:92:ALTER TABLE public.lesson_streak_days ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:200:CREATE TRIGGER trg_refresh_lesson_streak_on_new_mission
supabase/migrations\20261004120000_settle_lesson_rewards.sql:201:AFTER INSERT ON public.daily_missions
supabase/migrations\20261004120000_settle_lesson_rewards.sql:202:FOR EACH ROW EXECUTE FUNCTION private.refresh_lesson_streak_on_new_mission();
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:10:ALTER TABLE public.manual_streak_days ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:3:ALTER TABLE public.users
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:4:    DROP CONSTRAINT IF EXISTS users_account_role_check;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:5:ALTER TABLE public.users
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:6:    ADD CONSTRAINT users_account_role_check
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:7:    CHECK (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:8:        account_role IS NULL
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:9:        OR account_role IN ('personal', 'parent', 'teacher')
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:10:    ) NOT VALID;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:11:ALTER TABLE public.users
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:12:    VALIDATE CONSTRAINT users_account_role_check;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:37:ALTER TABLE public.teacher_profiles ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:39:CREATE INDEX teacher_profiles_verification_status_idx
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:40:ON public.teacher_profiles (verification_status, requested_at);
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:73:ALTER TABLE private.teacher_verification_events ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:134:CREATE TRIGGER record_teacher_verification_event
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:135:AFTER INSERT OR UPDATE OF verification_status
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:136:ON public.teacher_profiles
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:137:FOR EACH ROW
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:138:EXECUTE FUNCTION private.record_teacher_verification_event();
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:159:CREATE TRIGGER sync_teacher_profile_from_role
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:160:AFTER INSERT OR UPDATE OF account_role
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:161:ON public.users
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:162:FOR EACH ROW
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:163:WHEN (NEW.account_role = 'teacher')
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:164:EXECUTE FUNCTION private.sync_teacher_profile_from_role();
supabase/migrations\20261013140000_add_learning_groups.sql:40:CREATE UNIQUE INDEX learning_group_single_owner
supabase/migrations\20261013140000_add_learning_groups.sql:41:ON public.learning_group_members (group_id)
supabase/migrations\20261013140000_add_learning_groups.sql:42:WHERE role = 'owner_teacher';
supabase/migrations\20261013140000_add_learning_groups.sql:44:CREATE INDEX learning_group_members_user_list
supabase/migrations\20261013140000_add_learning_groups.sql:45:ON public.learning_group_members (user_id, status, updated_at DESC);
supabase/migrations\20261013140000_add_learning_groups.sql:47:CREATE INDEX learning_group_members_group_queue
supabase/migrations\20261013140000_add_learning_groups.sql:48:ON public.learning_group_members (group_id, status, updated_at DESC);
supabase/migrations\20261013140000_add_learning_groups.sql:65:CREATE UNIQUE INDEX learning_group_one_live_invite
supabase/migrations\20261013140000_add_learning_groups.sql:66:ON public.learning_group_invites (group_id)
supabase/migrations\20261013140000_add_learning_groups.sql:67:WHERE revoked_at IS NULL;
supabase/migrations\20261013140000_add_learning_groups.sql:81:CREATE INDEX learning_group_announcements_list
supabase/migrations\20261013140000_add_learning_groups.sql:82:ON public.learning_group_announcements (
supabase/migrations\20261013140000_add_learning_groups.sql:83:    group_id, is_pinned DESC, created_at DESC, id DESC
supabase/migrations\20261013140000_add_learning_groups.sql:84:);
supabase/migrations\20261013140000_add_learning_groups.sql:106:CREATE UNIQUE INDEX learning_group_event_request_once
supabase/migrations\20261013140000_add_learning_groups.sql:107:ON private.learning_group_moderation_events (actor_user_id, request_id)
supabase/migrations\20261013140000_add_learning_groups.sql:108:WHERE request_id IS NOT NULL;
supabase/migrations\20261013140000_add_learning_groups.sql:110:CREATE INDEX learning_group_events_group_time
supabase/migrations\20261013140000_add_learning_groups.sql:111:ON private.learning_group_moderation_events (group_id, occurred_at DESC, id DESC);
supabase/migrations\20261013140000_add_learning_groups.sql:119:ALTER TABLE public.learning_groups ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013140000_add_learning_groups.sql:120:ALTER TABLE public.learning_group_members ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013140000_add_learning_groups.sql:121:ALTER TABLE public.learning_group_invites ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013140000_add_learning_groups.sql:122:ALTER TABLE public.learning_group_announcements ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013140000_add_learning_groups.sql:123:ALTER TABLE private.learning_group_moderation_events ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261013140000_add_learning_groups.sql:124:ALTER TABLE private.learning_group_join_rate_limits ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261017120000_add_learning_group_chat.sql:3:ALTER TABLE public.chat_conversations
supabase/migrations\20261017120000_add_learning_group_chat.sql:4:    DROP CONSTRAINT chat_conversations_kind_check,
supabase/migrations\20261017120000_add_learning_group_chat.sql:5:    DROP CONSTRAINT chat_conversations_check;
supabase/migrations\20261017120000_add_learning_group_chat.sql:7:ALTER TABLE public.chat_conversations
supabase/migrations\20261017120000_add_learning_group_chat.sql:8:    ALTER COLUMN participant_low DROP NOT NULL,
supabase/migrations\20261017120000_add_learning_group_chat.sql:9:    ALTER COLUMN participant_high DROP NOT NULL,
supabase/migrations\20261017120000_add_learning_group_chat.sql:10:    ADD COLUMN learning_group_id UUID
supabase/migrations\20261017120000_add_learning_group_chat.sql:11:        REFERENCES public.learning_groups(id) ON DELETE CASCADE,
supabase/migrations\20261017120000_add_learning_group_chat.sql:12:    ADD CONSTRAINT chat_conversations_kind_check
supabase/migrations\20261017120000_add_learning_group_chat.sql:13:        CHECK (kind IN ('direct', 'group')),
supabase/migrations\20261017120000_add_learning_group_chat.sql:14:    ADD CONSTRAINT chat_conversations_shape_check CHECK (
supabase/migrations\20261017120000_add_learning_group_chat.sql:15:        (kind = 'direct'
supabase/migrations\20261017120000_add_learning_group_chat.sql:16:         AND learning_group_id IS NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:17:         AND participant_low IS NOT NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:18:         AND participant_high IS NOT NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:19:         AND participant_low < participant_high)
supabase/migrations\20261017120000_add_learning_group_chat.sql:20:        OR
supabase/migrations\20261017120000_add_learning_group_chat.sql:21:        (kind = 'group'
supabase/migrations\20261017120000_add_learning_group_chat.sql:22:         AND learning_group_id IS NOT NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:23:         AND participant_low IS NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:24:         AND participant_high IS NULL)
supabase/migrations\20261017120000_add_learning_group_chat.sql:25:    ),
supabase/migrations\20261017120000_add_learning_group_chat.sql:26:    ADD CONSTRAINT chat_conversations_learning_group_key
supabase/migrations\20261017120000_add_learning_group_chat.sql:27:        UNIQUE (learning_group_id);
supabase/migrations\20261017120000_add_learning_group_chat.sql:103:CREATE TRIGGER create_learning_group_chat
supabase/migrations\20261017120000_add_learning_group_chat.sql:104:AFTER INSERT ON public.learning_groups
supabase/migrations\20261017120000_add_learning_group_chat.sql:105:FOR EACH ROW EXECUTE FUNCTION private.create_learning_group_chat();
supabase/migrations\20261017120000_add_learning_group_chat.sql:149:CREATE TRIGGER sync_learning_group_chat_member
supabase/migrations\20261017120000_add_learning_group_chat.sql:150:AFTER INSERT OR UPDATE OF status, joined_at, ended_at
supabase/migrations\20261017120000_add_learning_group_chat.sql:151:ON public.learning_group_members
supabase/migrations\20261017120000_add_learning_group_chat.sql:152:FOR EACH ROW EXECUTE FUNCTION private.sync_learning_group_chat_member();
supabase/migrations\20261017120000_add_learning_group_chat.sql:433:CREATE TRIGGER aa_guard_direct_chat_correction
supabase/migrations\20261017120000_add_learning_group_chat.sql:434:BEFORE INSERT OR UPDATE ON public.chat_corrections
supabase/migrations\20261017120000_add_learning_group_chat.sql:435:FOR EACH ROW EXECUTE FUNCTION private.guard_direct_chat_learning_feature();
supabase/migrations\20261017120000_add_learning_group_chat.sql:436:CREATE TRIGGER aa_guard_direct_chat_annotation
supabase/migrations\20261017120000_add_learning_group_chat.sql:437:BEFORE INSERT OR UPDATE ON public.chat_slang_annotations
supabase/migrations\20261017120000_add_learning_group_chat.sql:438:FOR EACH ROW EXECUTE FUNCTION private.guard_direct_chat_learning_feature();
supabase/migrations\20261017120000_add_learning_group_chat.sql:509:ALTER TABLE private.learning_group_moderation_events
supabase/migrations\20261017120000_add_learning_group_chat.sql:510:    DROP CONSTRAINT learning_group_moderation_events_action_check,
supabase/migrations\20261017120000_add_learning_group_chat.sql:511:    ADD CONSTRAINT learning_group_moderation_events_action_check CHECK (
supabase/migrations\20261017120000_add_learning_group_chat.sql:512:        action IN (
supabase/migrations\20261017120000_add_learning_group_chat.sql:513:            'group_created', 'group_updated', 'group_archived',
supabase/migrations\20261017120000_add_learning_group_chat.sql:514:            'invite_rotated', 'invite_revoked', 'join_requested',
supabase/migrations\20261017120000_add_learning_group_chat.sql:515:            'join_approved', 'join_rejected', 'member_left',
supabase/migrations\20261017120000_add_learning_group_chat.sql:516:            'member_removed', 'member_muted', 'member_unmuted',
supabase/migrations\20261017120000_add_learning_group_chat.sql:517:            'announcement_created', 'announcement_pinned',
supabase/migrations\20261017120000_add_learning_group_chat.sql:518:            'announcement_unpinned', 'message_hidden', 'message_restored'
supabase/migrations\20261017120000_add_learning_group_chat.sql:519:        )
supabase/migrations\20261017120000_add_learning_group_chat.sql:520:    );
supabase/migrations\20261017120000_add_learning_group_chat.sql:522:ALTER TABLE private.learning_group_moderation_events
supabase/migrations\20261017120000_add_learning_group_chat.sql:523:    ADD COLUMN target_message_id UUID
supabase/migrations\20261017120000_add_learning_group_chat.sql:524:        REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
supabase/migrations\20261017120000_add_learning_group_chat.sql:525:    ADD CONSTRAINT learning_group_moderation_target_message_check CHECK (
supabase/migrations\20261017120000_add_learning_group_chat.sql:526:        (action IN ('message_hidden', 'message_restored'))
supabase/migrations\20261017120000_add_learning_group_chat.sql:527:        = (target_message_id IS NOT NULL)
supabase/migrations\20261017120000_add_learning_group_chat.sql:528:    );
supabase/migrations\20261020130000_add_learning_group_assignments.sql:21:CREATE INDEX learning_group_system_tasks_list
supabase/migrations\20261020130000_add_learning_group_assignments.sql:22:ON private.learning_group_system_tasks(group_id, status, due_at, created_at DESC);
supabase/migrations\20261020130000_add_learning_group_assignments.sql:53:CREATE INDEX learning_group_vocabulary_progress_overview
supabase/migrations\20261020130000_add_learning_group_assignments.sql:54:ON private.learning_group_vocabulary_progress(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:55:    group_id, student_user_id, first_learned_at DESC
supabase/migrations\20261020130000_add_learning_group_assignments.sql:56:);
supabase/migrations\20261020130000_add_learning_group_assignments.sql:58:ALTER TABLE private.learning_group_system_tasks ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:59:ALTER TABLE private.learning_group_vocabulary_shares ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:60:ALTER TABLE private.learning_group_vocabulary_progress ENABLE ROW LEVEL SECURITY;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:67:ALTER TABLE private.learning_group_moderation_events
supabase/migrations\20261020130000_add_learning_group_assignments.sql:68:DROP CONSTRAINT learning_group_moderation_events_action_check;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:70:ALTER TABLE private.learning_group_moderation_events
supabase/migrations\20261020130000_add_learning_group_assignments.sql:71:ADD CONSTRAINT learning_group_moderation_events_action_check CHECK (action IN (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:72:    'group_created', 'group_updated', 'group_archived',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:73:    'invite_rotated', 'invite_revoked', 'join_requested',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:74:    'join_approved', 'join_rejected', 'member_left',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:75:    'member_removed', 'member_muted', 'member_unmuted',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:76:    'announcement_created', 'announcement_pinned',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:77:    'announcement_unpinned', 'message_hidden', 'message_restored',
supabase/migrations\20261020130000_add_learning_group_assignments.sql:78:    'system_task_created', 'system_task_closed'
supabase/migrations\20261020130000_add_learning_group_assignments.sql:79:));
supabase/migrations\20261020130000_add_learning_group_assignments.sql:188:CREATE TRIGGER project_lesson_receipt_to_learning_groups
supabase/migrations\20261020130000_add_learning_group_assignments.sql:189:AFTER INSERT ON public.lesson_completion_receipts
supabase/migrations\20261020130000_add_learning_group_assignments.sql:190:FOR EACH ROW EXECUTE FUNCTION private.project_new_lesson_receipt_to_learning_groups();
supabase/migrations\20261020130000_add_learning_group_assignments.sql:215:CREATE TRIGGER revoke_learning_group_vocabulary_on_membership_end
supabase/migrations\20261020130000_add_learning_group_assignments.sql:216:AFTER UPDATE OF status OR DELETE ON public.learning_group_members
supabase/migrations\20261020130000_add_learning_group_assignments.sql:217:FOR EACH ROW EXECUTE FUNCTION private.revoke_learning_group_vocabulary_on_membership_end();
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:6:DROP TRIGGER IF EXISTS enqueue_chat_translation_v2
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:7:ON public.chat_operational_messages;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:8:DROP TRIGGER IF EXISTS wake_chat_translation_worker_v2
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:9:ON public.chat_translations;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:44:CREATE TRIGGER enqueue_chat_translation_v3
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:45:AFTER INSERT ON public.chat_operational_messages
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:46:FOR EACH ROW EXECUTE FUNCTION private.enqueue_chat_translation_v3();
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:205:CREATE TRIGGER wake_chat_translation_worker_v3
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:206:AFTER INSERT ON public.chat_translations
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:207:FOR EACH ROW
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:208:WHEN (
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:209:    NEW.status = 'queued'
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:210:    AND NEW.translator_version = 'chat-translate-v3'
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:211:)
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:212:EXECUTE FUNCTION private.wake_chat_translation_worker_v3();
supabase/migrations\20261021120000_add_social_group_chat.sql:3:ALTER TABLE public.chat_conversations
supabase/migrations\20261021120000_add_social_group_chat.sql:4:    DROP CONSTRAINT chat_conversations_kind_check,
supabase/migrations\20261021120000_add_social_group_chat.sql:5:    DROP CONSTRAINT chat_conversations_shape_check;
supabase/migrations\20261021120000_add_social_group_chat.sql:7:ALTER TABLE public.chat_conversations
supabase/migrations\20261021120000_add_social_group_chat.sql:8:    ADD COLUMN social_owner_id UUID
supabase/migrations\20261021120000_add_social_group_chat.sql:9:        REFERENCES public.users(id) ON DELETE CASCADE,
supabase/migrations\20261021120000_add_social_group_chat.sql:10:    ADD COLUMN social_title TEXT,
supabase/migrations\20261021120000_add_social_group_chat.sql:11:    ADD COLUMN social_creation_request_id UUID,
supabase/migrations\20261021120000_add_social_group_chat.sql:12:    ADD CONSTRAINT chat_conversations_kind_check
supabase/migrations\20261021120000_add_social_group_chat.sql:13:        CHECK (kind IN ('direct', 'group', 'social')),
supabase/migrations\20261021120000_add_social_group_chat.sql:14:    ADD CONSTRAINT chat_conversations_social_title_check CHECK (
supabase/migrations\20261021120000_add_social_group_chat.sql:15:        social_title IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:16:        OR (
supabase/migrations\20261021120000_add_social_group_chat.sql:17:            CHAR_LENGTH(BTRIM(social_title)) BETWEEN 1 AND 80
supabase/migrations\20261021120000_add_social_group_chat.sql:18:            AND social_title = BTRIM(social_title)
supabase/migrations\20261021120000_add_social_group_chat.sql:19:        )
supabase/migrations\20261021120000_add_social_group_chat.sql:20:    ),
supabase/migrations\20261021120000_add_social_group_chat.sql:21:    ADD CONSTRAINT chat_conversations_shape_check CHECK (
supabase/migrations\20261021120000_add_social_group_chat.sql:22:        (kind = 'direct'
supabase/migrations\20261021120000_add_social_group_chat.sql:23:         AND learning_group_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:24:         AND social_owner_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:25:         AND social_title IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:26:         AND social_creation_request_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:27:         AND participant_low IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:28:         AND participant_high IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:29:         AND participant_low < participant_high)
supabase/migrations\20261021120000_add_social_group_chat.sql:30:        OR
supabase/migrations\20261021120000_add_social_group_chat.sql:31:        (kind = 'group'
supabase/migrations\20261021120000_add_social_group_chat.sql:32:         AND learning_group_id IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:33:         AND social_owner_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:34:         AND social_title IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:35:         AND social_creation_request_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:36:         AND participant_low IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:37:         AND participant_high IS NULL)
supabase/migrations\20261021120000_add_social_group_chat.sql:38:        OR
supabase/migrations\20261021120000_add_social_group_chat.sql:39:        (kind = 'social'
supabase/migrations\20261021120000_add_social_group_chat.sql:40:         AND learning_group_id IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:41:         AND social_owner_id IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:42:         AND social_title IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:43:         AND social_creation_request_id IS NOT NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:44:         AND participant_low IS NULL
supabase/migrations\20261021120000_add_social_group_chat.sql:45:         AND participant_high IS NULL)
supabase/migrations\20261021120000_add_social_group_chat.sql:46:    );
supabase/migrations\20261021120000_add_social_group_chat.sql:48:CREATE UNIQUE INDEX chat_conversations_social_request_key
supabase/migrations\20261021120000_add_social_group_chat.sql:49:ON public.chat_conversations(social_owner_id, social_creation_request_id)
supabase/migrations\20261021120000_add_social_group_chat.sql:50:WHERE kind = 'social';
supabase/migrations\20261022120000_complete_social_group_beta.sql:3:ALTER TABLE public.chat_conversations
supabase/migrations\20261022120000_complete_social_group_beta.sql:4:    ADD COLUMN social_status TEXT;
supabase/migrations\20261022120000_complete_social_group_beta.sql:10:ALTER TABLE public.chat_conversations
supabase/migrations\20261022120000_complete_social_group_beta.sql:11:    ADD CONSTRAINT chat_conversations_social_status_check CHECK (
supabase/migrations\20261022120000_complete_social_group_beta.sql:12:        social_status IS NULL OR social_status IN ('active', 'closed')
supabase/migrations\20261022120000_complete_social_group_beta.sql:13:    ),
supabase/migrations\20261022120000_complete_social_group_beta.sql:14:    DROP CONSTRAINT chat_conversations_shape_check,
supabase/migrations\20261022120000_complete_social_group_beta.sql:15:    ADD CONSTRAINT chat_conversations_shape_check CHECK (
supabase/migrations\20261022120000_complete_social_group_beta.sql:16:        (kind = 'direct'
supabase/migrations\20261022120000_complete_social_group_beta.sql:17:         AND learning_group_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:18:         AND social_owner_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:19:         AND social_title IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:20:         AND social_creation_request_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:21:         AND social_status IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:22:         AND participant_low IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:23:         AND participant_high IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:24:         AND participant_low < participant_high)
supabase/migrations\20261022120000_complete_social_group_beta.sql:25:        OR
supabase/migrations\20261022120000_complete_social_group_beta.sql:26:        (kind = 'group'
supabase/migrations\20261022120000_complete_social_group_beta.sql:27:         AND learning_group_id IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:28:         AND social_owner_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:29:         AND social_title IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:30:         AND social_creation_request_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:31:         AND social_status IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:32:         AND participant_low IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:33:         AND participant_high IS NULL)
supabase/migrations\20261022120000_complete_social_group_beta.sql:34:        OR
supabase/migrations\20261022120000_complete_social_group_beta.sql:35:        (kind = 'social'
supabase/migrations\20261022120000_complete_social_group_beta.sql:36:         AND learning_group_id IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:37:         AND social_owner_id IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:38:         AND social_title IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:39:         AND social_creation_request_id IS NOT NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:40:         AND social_status IN ('active', 'closed')
supabase/migrations\20261022120000_complete_social_group_beta.sql:41:         AND participant_low IS NULL
supabase/migrations\20261022120000_complete_social_group_beta.sql:42:         AND participant_high IS NULL)
supabase/migrations\20261022120000_complete_social_group_beta.sql:43:    );
supabase/migrations\20261022120000_complete_social_group_beta.sql:56:CREATE INDEX social_chat_group_audit_conversation_created
supabase/migrations\20261022120000_complete_social_group_beta.sql:57:ON private.social_chat_group_audit(conversation_id, created_at DESC, id DESC);
supabase/schema\supabase_schema_final_secure.sql:196:CREATE INDEX IF NOT EXISTS subscriptions_user_status_end_date_idx
supabase/schema\supabase_schema_final_secure.sql:197:ON public.subscriptions (user_id, status, end_date DESC);
supabase/schema\supabase_schema_final_secure.sql:229:CREATE INDEX IF NOT EXISTS ai_scan_requests_result_expiry_idx
supabase/schema\supabase_schema_final_secure.sql:230:ON public.ai_scan_requests (result_expires_at)
supabase/schema\supabase_schema_final_secure.sql:231:WHERE result_json IS NOT NULL;
supabase/schema\supabase_schema_final_secure.sql:572:DROP TRIGGER IF EXISTS touch_user_language_profile_updated_at
supabase/schema\supabase_schema_final_secure.sql:573:ON public.user_language_profiles;
supabase/schema\supabase_schema_final_secure.sql:574:CREATE TRIGGER touch_user_language_profile_updated_at
supabase/schema\supabase_schema_final_secure.sql:575:BEFORE UPDATE ON public.user_language_profiles
supabase/schema\supabase_schema_final_secure.sql:576:FOR EACH ROW
supabase/schema\supabase_schema_final_secure.sql:577:EXECUTE FUNCTION private.touch_user_language_profile_updated_at();
supabase/schema\supabase_schema_final_secure.sql:586:        ALTER TABLE public.photo_notes
supabase/schema\supabase_schema_final_secure.sql:587:            ADD CONSTRAINT photo_notes_media_asset_owner_fkey
supabase/schema\supabase_schema_final_secure.sql:588:            FOREIGN KEY (media_asset_id, user_id)
supabase/schema\supabase_schema_final_secure.sql:589:            REFERENCES public.media_assets(id, user_id);
supabase/schema\supabase_schema_final_secure.sql:596:        ALTER TABLE public.photo_notes
supabase/schema\supabase_schema_final_secure.sql:597:            ADD CONSTRAINT photo_notes_primary_scan_owner_fkey
supabase/schema\supabase_schema_final_secure.sql:598:            FOREIGN KEY (primary_scan_run_id, user_id)
supabase/schema\supabase_schema_final_secure.sql:599:            REFERENCES public.scan_runs(id, user_id);
supabase/schema\supabase_schema_final_secure.sql:607:CREATE INDEX IF NOT EXISTS idx_users_leaderboard ON public.users (study_points DESC, streak_days DESC);
supabase/schema\supabase_schema_final_secure.sql:608:CREATE INDEX IF NOT EXISTS idx_vocab_srs_due ON public.user_vocab_progress (user_id, next_review_at ASC);
supabase/schema\supabase_schema_final_secure.sql:609:CREATE INDEX IF NOT EXISTS idx_photo_notes_user ON public.photo_notes (user_id, created_at DESC);
supabase/schema\supabase_schema_final_secure.sql:610:CREATE INDEX IF NOT EXISTS idx_chat_messages_user ON public.chat_messages (user_id, timestamp ASC);
supabase/schema\supabase_schema_final_secure.sql:611:CREATE INDEX IF NOT EXISTS idx_media_assets_user_created ON public.media_assets (user_id, deleted_at, created_at DESC);
supabase/schema\supabase_schema_final_secure.sql:612:CREATE INDEX IF NOT EXISTS idx_scan_runs_user_media ON public.scan_runs (user_id, media_asset_id, started_at DESC);
supabase/schema\supabase_schema_final_secure.sql:613:CREATE INDEX IF NOT EXISTS idx_vocab_detections_user_scan ON public.vocab_detections (user_id, scan_run_id, display_order);
supabase/schema\supabase_schema_final_secure.sql:614:CREATE INDEX IF NOT EXISTS idx_vocab_annotations_user_detection ON public.vocab_annotations (user_id, detection_id, revision DESC);
supabase/schema\supabase_schema_final_secure.sql:615:CREATE INDEX IF NOT EXISTS idx_photo_notes_user_updated ON public.photo_notes (user_id, deleted_at, updated_at DESC);
supabase/schema\supabase_schema_final_secure.sql:622:ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:623:ALTER TABLE public.user_settings ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:624:ALTER TABLE public.lessons ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:625:ALTER TABLE public.vocabularies ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:626:ALTER TABLE public.user_vocab_progress ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:627:ALTER TABLE public.photo_notes ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:628:ALTER TABLE public.photo_note_vocabularies ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:629:ALTER TABLE public.solo_arena_matches ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:630:ALTER TABLE public.pet_items ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:631:ALTER TABLE public.user_pet_inventory ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:632:ALTER TABLE public.friends ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:633:ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:634:ALTER TABLE public.shop_purchases ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:635:ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:636:ALTER TABLE public.ai_scan_requests ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:637:ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:638:ALTER TABLE public.media_assets ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:639:ALTER TABLE public.scan_runs ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:640:ALTER TABLE public.vocab_detections ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:641:ALTER TABLE public.vocab_annotations ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:642:ALTER TABLE public.user_language_profiles ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:830:CREATE INDEX IF NOT EXISTS idx_library_change_events_owner_sequence
supabase/schema\supabase_schema_final_secure.sql:831:ON public.library_change_events (user_id, sequence);
supabase/schema\supabase_schema_final_secure.sql:833:ALTER TABLE public.library_change_events ENABLE ROW LEVEL SECURITY;
supabase/schema\supabase_schema_final_secure.sql:897:CREATE TRIGGER trg_media_assets_library_change
supabase/schema\supabase_schema_final_secure.sql:898:AFTER INSERT OR UPDATE OR DELETE ON public.media_assets
supabase/schema\supabase_schema_final_secure.sql:899:FOR EACH ROW EXECUTE FUNCTION public.capture_library_change_event();
supabase/schema\supabase_schema_final_secure.sql:900:CREATE TRIGGER trg_scan_runs_library_change
supabase/schema\supabase_schema_final_secure.sql:901:AFTER INSERT OR UPDATE OR DELETE ON public.scan_runs
supabase/schema\supabase_schema_final_secure.sql:902:FOR EACH ROW EXECUTE FUNCTION public.capture_library_change_event();
supabase/schema\supabase_schema_final_secure.sql:903:CREATE TRIGGER trg_vocab_detections_library_change
supabase/schema\supabase_schema_final_secure.sql:904:AFTER INSERT OR UPDATE OR DELETE ON public.vocab_detections
supabase/schema\supabase_schema_final_secure.sql:905:FOR EACH ROW EXECUTE FUNCTION public.capture_library_change_event();
supabase/schema\supabase_schema_final_secure.sql:906:CREATE TRIGGER trg_vocab_annotations_library_change
supabase/schema\supabase_schema_final_secure.sql:907:AFTER INSERT OR UPDATE OR DELETE ON public.vocab_annotations
supabase/schema\supabase_schema_final_secure.sql:908:FOR EACH ROW EXECUTE FUNCTION public.capture_library_change_event();
supabase/schema\supabase_schema_final_secure.sql:909:CREATE TRIGGER trg_photo_notes_library_change
supabase/schema\supabase_schema_final_secure.sql:910:AFTER INSERT OR UPDATE OR DELETE ON public.photo_notes
supabase/schema\supabase_schema_final_secure.sql:911:FOR EACH ROW EXECUTE FUNCTION public.capture_library_change_event();
```

### SQL policy definitions and role grants

```powershell
rg --color never --sort path -n -U -i --no-heading "(?m)^[ \t]*(?:(?:create|drop|alter)\s+policy\s+[^;]+|(?:grant|revoke)\s+[^;]+);" supabase/migrations supabase/schema -g *.sql
```

```text
supabase/migrations\20260725204011_initial_schema.sql:176:create policy "Public profiles are viewable by authenticated users"
supabase/migrations\20260725204011_initial_schema.sql:177:  on public.users for select
supabase/migrations\20260725204011_initial_schema.sql:178:  using (auth.role() = 'authenticated');
supabase/migrations\20260725204011_initial_schema.sql:180:create policy "Users can insert their own profile"
supabase/migrations\20260725204011_initial_schema.sql:181:  on public.users for insert
supabase/migrations\20260725204011_initial_schema.sql:182:  with check (auth.uid() = id);
supabase/migrations\20260725204011_initial_schema.sql:184:create policy "Users can update their own profile"
supabase/migrations\20260725204011_initial_schema.sql:185:  on public.users for update
supabase/migrations\20260725204011_initial_schema.sql:186:  using (auth.uid() = id);
supabase/migrations\20260725204011_initial_schema.sql:188:create policy "Users manage their own settings"
supabase/migrations\20260725204011_initial_schema.sql:189:  on public.user_settings for all
supabase/migrations\20260725204011_initial_schema.sql:190:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:192:create policy "Lessons are viewable by all"
supabase/migrations\20260725204011_initial_schema.sql:193:  on public.lessons for select using (true);
supabase/migrations\20260725204011_initial_schema.sql:194:create policy "Vocabularies are viewable by all"
supabase/migrations\20260725204011_initial_schema.sql:195:  on public.vocabularies for select using (true);
supabase/migrations\20260725204011_initial_schema.sql:196:create policy "Pet items are viewable by all"
supabase/migrations\20260725204011_initial_schema.sql:197:  on public.pet_items for select using (true);
supabase/migrations\20260725204011_initial_schema.sql:199:create policy "Users manage their own SRS progress"
supabase/migrations\20260725204011_initial_schema.sql:200:  on public.user_vocab_progress for all
supabase/migrations\20260725204011_initial_schema.sql:201:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:203:create policy "Users manage their own photo notes"
supabase/migrations\20260725204011_initial_schema.sql:204:  on public.photo_notes for all
supabase/migrations\20260725204011_initial_schema.sql:205:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:207:create policy "Users manage photo note vocabs"
supabase/migrations\20260725204011_initial_schema.sql:208:  on public.photo_note_vocabularies for all
supabase/migrations\20260725204011_initial_schema.sql:209:  using (
supabase/migrations\20260725204011_initial_schema.sql:210:    exists (
supabase/migrations\20260725204011_initial_schema.sql:211:      select 1
supabase/migrations\20260725204011_initial_schema.sql:212:      from public.photo_notes
supabase/migrations\20260725204011_initial_schema.sql:213:      where id = photo_note_id and user_id = auth.uid()
supabase/migrations\20260725204011_initial_schema.sql:214:    )
supabase/migrations\20260725204011_initial_schema.sql:215:  );
supabase/migrations\20260725204011_initial_schema.sql:217:create policy "Match players can view match"
supabase/migrations\20260725204011_initial_schema.sql:218:  on public.solo_arena_matches for select
supabase/migrations\20260725204011_initial_schema.sql:219:  using (
supabase/migrations\20260725204011_initial_schema.sql:220:    auth.uid() = host_user_id
supabase/migrations\20260725204011_initial_schema.sql:221:    or auth.uid() = guest_user_id
supabase/migrations\20260725204011_initial_schema.sql:222:    or status = 'waiting'
supabase/migrations\20260725204011_initial_schema.sql:223:  );
supabase/migrations\20260725204011_initial_schema.sql:225:create policy "Authenticated users can create match"
supabase/migrations\20260725204011_initial_schema.sql:226:  on public.solo_arena_matches for insert
supabase/migrations\20260725204011_initial_schema.sql:227:  with check (auth.uid() = host_user_id);
supabase/migrations\20260725204011_initial_schema.sql:229:create policy "Players can update their match"
supabase/migrations\20260725204011_initial_schema.sql:230:  on public.solo_arena_matches for update
supabase/migrations\20260725204011_initial_schema.sql:231:  using (auth.uid() = host_user_id or auth.uid() = guest_user_id);
supabase/migrations\20260725204011_initial_schema.sql:233:create policy "Users manage their pet inventory"
supabase/migrations\20260725204011_initial_schema.sql:234:  on public.user_pet_inventory for all
supabase/migrations\20260725204011_initial_schema.sql:235:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:237:create policy "Users view their purchases"
supabase/migrations\20260725204011_initial_schema.sql:238:  on public.shop_purchases for all
supabase/migrations\20260725204011_initial_schema.sql:239:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:241:create policy "Users view their friend connections"
supabase/migrations\20260725204011_initial_schema.sql:242:  on public.friends for select
supabase/migrations\20260725204011_initial_schema.sql:243:  using (auth.uid() = user_id or auth.uid() = friend_id);
supabase/migrations\20260725204011_initial_schema.sql:245:create policy "Users manage friend requests"
supabase/migrations\20260725204011_initial_schema.sql:246:  on public.friends for all
supabase/migrations\20260725204011_initial_schema.sql:247:  using (auth.uid() = user_id or auth.uid() = friend_id);
supabase/migrations\20260725204011_initial_schema.sql:249:create policy "Users manage their chat messages"
supabase/migrations\20260725204011_initial_schema.sql:250:  on public.chat_messages for all
supabase/migrations\20260725204011_initial_schema.sql:251:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:253:create policy "Users view their subscriptions"
supabase/migrations\20260725204011_initial_schema.sql:254:  on public.subscriptions for select
supabase/migrations\20260725204011_initial_schema.sql:255:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:257:create policy "Users manage their notifications"
supabase/migrations\20260725204011_initial_schema.sql:258:  on public.notifications for all
supabase/migrations\20260725204011_initial_schema.sql:259:  using (auth.uid() = user_id);
supabase/migrations\20260725204011_initial_schema.sql:269:create policy "Public Access Photo Notes"
supabase/migrations\20260725204011_initial_schema.sql:270:  on storage.objects for select
supabase/migrations\20260725204011_initial_schema.sql:271:  using (bucket_id = 'photo_notes');
supabase/migrations\20260725204011_initial_schema.sql:273:create policy "User Upload Photo Notes"
supabase/migrations\20260725204011_initial_schema.sql:274:  on storage.objects for insert
supabase/migrations\20260725204011_initial_schema.sql:275:  with check (
supabase/migrations\20260725204011_initial_schema.sql:276:    bucket_id = 'photo_notes'
supabase/migrations\20260725204011_initial_schema.sql:277:    and auth.role() = 'authenticated'
supabase/migrations\20260725204011_initial_schema.sql:278:  );
supabase/migrations\20260729065255_restrict_photo_notes_bucket_listing.sql:6:drop policy if exists "Public Access Photo Notes" on storage.objects;;
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:1:drop policy if exists "Public profiles are viewable by authenticated users" on public.users;
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:2:create policy "Public profiles are viewable by authenticated users"
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:3:on public.users
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:4:for select
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:5:to authenticated
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:6:using (true);
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:8:drop policy if exists "Users can update their own profile" on public.users;
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:9:create policy "Users can update their own profile"
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:10:on public.users
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:11:for update
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:12:to authenticated
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:13:using ((select auth.uid()) = id)
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:14:with check ((select auth.uid()) = id);
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:16:drop policy if exists "Players can update their match" on public.solo_arena_matches;
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:17:create policy "Players can update their match"
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:18:on public.solo_arena_matches
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:19:for update
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:20:to authenticated
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:21:using (
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:22:  (select auth.uid()) = host_user_id
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:23:  or (select auth.uid()) = guest_user_id
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:24:)
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:25:with check (
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:26:  (select auth.uid()) = host_user_id
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:27:  or (select auth.uid()) = guest_user_id
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:28:);
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:30:drop policy if exists "User Upload Photo Notes" on storage.objects;
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:31:create policy "User Upload Photo Notes"
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:32:on storage.objects
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:33:for insert
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:34:to authenticated
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:35:with check (
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:36:  bucket_id = 'photo_notes'
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:37:  and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql:38:);;
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:102:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:103:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:104:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:105:    INT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:106:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:107:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:108:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:109:    INT
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:110:) FROM PUBLIC, anon;
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:112:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:113:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:114:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:115:    INT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:116:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:117:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:118:    TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:119:    INT
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:120:) TO authenticated;;
supabase/migrations\20260730145012_secure_public_profile_projection.sql:4:DROP POLICY IF EXISTS "Public profiles are viewable by authenticated users"
supabase/migrations\20260730145012_secure_public_profile_projection.sql:5:ON public.users;
supabase/migrations\20260730145012_secure_public_profile_projection.sql:7:DROP POLICY IF EXISTS "Users view own profile"
supabase/migrations\20260730145012_secure_public_profile_projection.sql:8:ON public.users;
supabase/migrations\20260730145012_secure_public_profile_projection.sql:10:CREATE POLICY "Users view own profile"
supabase/migrations\20260730145012_secure_public_profile_projection.sql:11:ON public.users
supabase/migrations\20260730145012_secure_public_profile_projection.sql:12:FOR SELECT
supabase/migrations\20260730145012_secure_public_profile_projection.sql:13:TO authenticated
supabase/migrations\20260730145012_secure_public_profile_projection.sql:14:USING ((SELECT auth.uid()) = id);
supabase/migrations\20260730145012_secure_public_profile_projection.sql:44:REVOKE ALL ON FUNCTION public.get_public_profiles(UUID[]) FROM PUBLIC;
supabase/migrations\20260730145012_secure_public_profile_projection.sql:45:GRANT EXECUTE ON FUNCTION public.get_public_profiles(UUID[]) TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:2:REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
supabase/migrations\20260730151830_harden_onboarding_security.sql:3:GRANT USAGE ON SCHEMA private TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:8:DROP POLICY IF EXISTS "Public profiles are viewable by authenticated users"
supabase/migrations\20260730151830_harden_onboarding_security.sql:9:ON public.users;
supabase/migrations\20260730151830_harden_onboarding_security.sql:10:DROP POLICY IF EXISTS "Users can insert their own profile" ON public.users;
supabase/migrations\20260730151830_harden_onboarding_security.sql:11:DROP POLICY IF EXISTS "Users can update their own profile" ON public.users;
supabase/migrations\20260730151830_harden_onboarding_security.sql:12:DROP POLICY IF EXISTS "Users view own profile" ON public.users;
supabase/migrations\20260730151830_harden_onboarding_security.sql:13:DROP POLICY IF EXISTS "Users update own profile" ON public.users;
supabase/migrations\20260730151830_harden_onboarding_security.sql:15:CREATE POLICY "Users view own profile"
supabase/migrations\20260730151830_harden_onboarding_security.sql:16:ON public.users
supabase/migrations\20260730151830_harden_onboarding_security.sql:17:FOR SELECT
supabase/migrations\20260730151830_harden_onboarding_security.sql:18:TO authenticated
supabase/migrations\20260730151830_harden_onboarding_security.sql:19:USING ((SELECT auth.uid()) = id);
supabase/migrations\20260730151830_harden_onboarding_security.sql:21:CREATE POLICY "Users update own profile"
supabase/migrations\20260730151830_harden_onboarding_security.sql:22:ON public.users
supabase/migrations\20260730151830_harden_onboarding_security.sql:23:FOR UPDATE
supabase/migrations\20260730151830_harden_onboarding_security.sql:24:TO authenticated
supabase/migrations\20260730151830_harden_onboarding_security.sql:25:USING ((SELECT auth.uid()) = id)
supabase/migrations\20260730151830_harden_onboarding_security.sql:26:WITH CHECK ((SELECT auth.uid()) = id);
supabase/migrations\20260730151830_harden_onboarding_security.sql:28:REVOKE INSERT, DELETE, UPDATE ON public.users FROM authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:29:GRANT SELECT ON public.users TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:30:GRANT UPDATE (
supabase/migrations\20260730151830_harden_onboarding_security.sql:31:    display_name,
supabase/migrations\20260730151830_harden_onboarding_security.sql:32:    avatar_url,
supabase/migrations\20260730151830_harden_onboarding_security.sql:33:    username,
supabase/migrations\20260730151830_harden_onboarding_security.sql:34:    age,
supabase/migrations\20260730151830_harden_onboarding_security.sql:35:    phone,
supabase/migrations\20260730151830_harden_onboarding_security.sql:36:    account_role,
supabase/migrations\20260730151830_harden_onboarding_security.sql:37:    updated_at
supabase/migrations\20260730151830_harden_onboarding_security.sql:38:) ON public.users TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:40:DROP POLICY IF EXISTS "Users manage their own settings"
supabase/migrations\20260730151830_harden_onboarding_security.sql:41:ON public.user_settings;
supabase/migrations\20260730151830_harden_onboarding_security.sql:43:CREATE POLICY "Users manage their own settings"
supabase/migrations\20260730151830_harden_onboarding_security.sql:44:ON public.user_settings
supabase/migrations\20260730151830_harden_onboarding_security.sql:45:FOR ALL
supabase/migrations\20260730151830_harden_onboarding_security.sql:46:TO authenticated
supabase/migrations\20260730151830_harden_onboarding_security.sql:47:USING ((SELECT auth.uid()) = user_id)
supabase/migrations\20260730151830_harden_onboarding_security.sql:48:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/migrations\20260730151830_harden_onboarding_security.sql:50:REVOKE ALL ON public.user_settings FROM anon;
supabase/migrations\20260730151830_harden_onboarding_security.sql:51:GRANT SELECT, INSERT, UPDATE, DELETE
supabase/migrations\20260730151830_harden_onboarding_security.sql:52:ON public.user_settings TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:86:REVOKE ALL ON FUNCTION private.is_username_available(TEXT)
supabase/migrations\20260730151830_harden_onboarding_security.sql:87:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:88:GRANT EXECUTE ON FUNCTION private.is_username_available(TEXT)
supabase/migrations\20260730151830_harden_onboarding_security.sql:89:TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:103:REVOKE ALL ON FUNCTION public.is_username_available(TEXT)
supabase/migrations\20260730151830_harden_onboarding_security.sql:104:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:105:GRANT EXECUTE ON FUNCTION public.is_username_available(TEXT)
supabase/migrations\20260730151830_harden_onboarding_security.sql:106:TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:138:REVOKE ALL ON FUNCTION private.get_public_profiles(UUID[])
supabase/migrations\20260730151830_harden_onboarding_security.sql:139:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:140:GRANT EXECUTE ON FUNCTION private.get_public_profiles(UUID[])
supabase/migrations\20260730151830_harden_onboarding_security.sql:141:TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:164:REVOKE ALL ON FUNCTION public.get_public_profiles(UUID[])
supabase/migrations\20260730151830_harden_onboarding_security.sql:165:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:166:GRANT EXECUTE ON FUNCTION public.get_public_profiles(UUID[])
supabase/migrations\20260730151830_harden_onboarding_security.sql:167:TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:270:REVOKE ALL ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260730151830_harden_onboarding_security.sql:271:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:272:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:273:    INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:274:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:275:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:276:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:277:    INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:278:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:280:GRANT EXECUTE ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260730151830_harden_onboarding_security.sql:281:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:282:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:283:    INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:284:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:285:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:286:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:287:    INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:288:) TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:315:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260730151830_harden_onboarding_security.sql:316:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:317:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:318:    INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:319:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:320:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:321:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:322:    INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:323:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:325:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260730151830_harden_onboarding_security.sql:326:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:327:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:328:    INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:329:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:330:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:331:    TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:332:    INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:333:) TO authenticated;
supabase/migrations\20260730151830_harden_onboarding_security.sql:355:REVOKE ALL ON FUNCTION public.handle_new_user()
supabase/migrations\20260730151830_harden_onboarding_security.sql:356:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:25:REVOKE ALL ON FUNCTION public.check_username_available(TEXT) FROM PUBLIC, anon;
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:26:REVOKE ALL ON FUNCTION public.check_phone_available(TEXT) FROM PUBLIC, anon;
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:27:GRANT EXECUTE ON FUNCTION public.check_username_available(TEXT) TO authenticated;
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:28:GRANT EXECUTE ON FUNCTION public.check_phone_available(TEXT) TO authenticated;;
supabase/migrations\20260804065808_add_reset_my_onboarding_debug_rpc.sql:15:REVOKE ALL ON FUNCTION public.reset_my_onboarding() FROM PUBLIC, anon;
supabase/migrations\20260804065808_add_reset_my_onboarding_debug_rpc.sql:16:GRANT EXECUTE ON FUNCTION public.reset_my_onboarding() TO authenticated;;
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:156:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:157:  text, text, integer, text, text, text, text, integer
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:158:) FROM PUBLIC, anon;
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:159:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:160:  text, text, integer, text, text, text, text, integer
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:161:) TO authenticated;;
supabase/migrations\20260815141623_add_gemini_model_health.sql:14:REVOKE ALL ON TABLE public.gemini_model_health FROM PUBLIC, anon, authenticated;
supabase/migrations\20260815141623_add_gemini_model_health.sql:15:GRANT SELECT ON TABLE public.gemini_model_health TO authenticated;
supabase/migrations\20260815141623_add_gemini_model_health.sql:16:GRANT SELECT, INSERT, UPDATE ON TABLE public.gemini_model_health TO service_role;
supabase/migrations\20260815141623_add_gemini_model_health.sql:18:CREATE POLICY "Authenticated users can read Gemini model health"
supabase/migrations\20260815141623_add_gemini_model_health.sql:19:ON public.gemini_model_health
supabase/migrations\20260815141623_add_gemini_model_health.sql:20:FOR SELECT
supabase/migrations\20260815141623_add_gemini_model_health.sql:21:TO authenticated
supabase/migrations\20260815141623_add_gemini_model_health.sql:22:USING (TRUE);
supabase/migrations\20260815141623_add_gemini_model_health.sql:26:CREATE POLICY "Service role can insert Gemini model health"
supabase/migrations\20260815141623_add_gemini_model_health.sql:27:ON public.gemini_model_health
supabase/migrations\20260815141623_add_gemini_model_health.sql:28:FOR INSERT
supabase/migrations\20260815141623_add_gemini_model_health.sql:29:TO service_role
supabase/migrations\20260815141623_add_gemini_model_health.sql:30:WITH CHECK (TRUE);
supabase/migrations\20260815141623_add_gemini_model_health.sql:32:CREATE POLICY "Service role can update Gemini model health"
supabase/migrations\20260815141623_add_gemini_model_health.sql:33:ON public.gemini_model_health
supabase/migrations\20260815141623_add_gemini_model_health.sql:34:FOR UPDATE
supabase/migrations\20260815141623_add_gemini_model_health.sql:35:TO service_role
supabase/migrations\20260815141623_add_gemini_model_health.sql:36:USING (TRUE)
supabase/migrations\20260815141623_add_gemini_model_health.sql:37:WITH CHECK (TRUE);
supabase/migrations\20260815141623_add_gemini_model_health.sql:86:REVOKE ALL ON FUNCTION public.record_gemini_model_health(TEXT, TEXT)
supabase/migrations\20260815141623_add_gemini_model_health.sql:87:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260815141623_add_gemini_model_health.sql:88:GRANT EXECUTE ON FUNCTION public.record_gemini_model_health(TEXT, TEXT)
supabase/migrations\20260815141623_add_gemini_model_health.sql:89:TO service_role;
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:39:DROP POLICY IF EXISTS "Users view their subscriptions"
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:40:ON public.subscriptions;
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:42:CREATE POLICY "Users view their subscriptions"
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:43:ON public.subscriptions
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:44:FOR SELECT
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:45:TO authenticated
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:46:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:48:REVOKE ALL ON TABLE public.subscriptions FROM PUBLIC, anon, authenticated;
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:49:GRANT SELECT ON TABLE public.subscriptions TO authenticated;
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:50:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscriptions
supabase/migrations\20260827203358_harden_subscription_entitlements.sql:51:TO service_role;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:41:REVOKE ALL ON TABLE public.ai_scan_requests
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:42:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:43:GRANT SELECT, INSERT, UPDATE ON TABLE public.ai_scan_requests
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:44:TO service_role;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:168:REVOKE ALL ON FUNCTION public.reserve_ai_scan_request(UUID, UUID, TEXT)
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:169:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:170:GRANT EXECUTE ON FUNCTION public.reserve_ai_scan_request(UUID, UUID, TEXT)
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:171:TO service_role;
supabase/migrations\20260828174457_restrict_ai_scan_ledger_service_role.sql:5:REVOKE ALL ON TABLE public.ai_scan_requests FROM service_role;
supabase/migrations\20260828174457_restrict_ai_scan_ledger_service_role.sql:6:GRANT SELECT, INSERT, UPDATE ON TABLE public.ai_scan_requests TO service_role;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:64:DROP POLICY IF EXISTS "Authenticated users can read Gemini model health"
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:65:ON public.gemini_model_health;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:66:REVOKE ALL ON TABLE public.gemini_model_health
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:67:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:68:GRANT SELECT, INSERT, UPDATE ON TABLE public.gemini_model_health
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:69:TO service_role;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:340:REVOKE ALL ON FUNCTION public.acquire_gemini_model_attempt(TEXT, INTEGER)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:341:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:342:REVOKE ALL ON FUNCTION public.record_gemini_model_outcome(
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:343:    TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:344:    TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:345:    INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:346:    INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:347:    UUID,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:348:    TEXT
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:349:)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:350:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:351:REVOKE ALL ON FUNCTION public.record_gemini_model_health(TEXT, TEXT)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:352:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:354:GRANT EXECUTE ON FUNCTION public.acquire_gemini_model_attempt(TEXT, INTEGER)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:355:TO service_role;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:356:GRANT EXECUTE ON FUNCTION public.record_gemini_model_outcome(
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:357:    TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:358:    TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:359:    INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:360:    INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:361:    UUID,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:362:    TEXT
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:363:)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:364:TO service_role;
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:365:GRANT EXECUTE ON FUNCTION public.record_gemini_model_health(TEXT, TEXT)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:366:TO service_role;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:238:revoke all on public.media_assets from public, anon;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:239:revoke all on public.scan_runs from public, anon;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:240:revoke all on public.vocab_detections from public, anon;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:241:revoke all on public.vocab_annotations from public, anon;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:243:grant select, insert, update, delete on public.media_assets to authenticated;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:244:grant select, insert, update, delete on public.scan_runs to authenticated;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:245:grant select, insert, update, delete on public.vocab_detections to authenticated;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:246:grant select, insert, update, delete on public.vocab_annotations to authenticated;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:248:drop policy if exists "Users manage their own media assets"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:249:  on public.media_assets;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:250:create policy "Users manage their own media assets"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:251:  on public.media_assets for all to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:252:  using ((select auth.uid()) = user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:253:  with check ((select auth.uid()) = user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:255:drop policy if exists "Users manage their own scan runs"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:256:  on public.scan_runs;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:257:create policy "Users manage their own scan runs"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:258:  on public.scan_runs for all to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:259:  using ((select auth.uid()) = user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:260:  with check ((select auth.uid()) = user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:262:drop policy if exists "Users manage their own vocab detections"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:263:  on public.vocab_detections;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:264:create policy "Users manage their own vocab detections"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:265:  on public.vocab_detections for all to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:266:  using ((select auth.uid()) = user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:267:  with check ((select auth.uid()) = user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:269:drop policy if exists "Users manage their own vocab annotations"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:270:  on public.vocab_annotations;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:271:create policy "Users manage their own vocab annotations"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:272:  on public.vocab_annotations for all to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:273:  using ((select auth.uid()) = user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:274:  with check ((select auth.uid()) = user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:276:drop policy if exists "Users manage their own photo notes"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:277:  on public.photo_notes;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:278:create policy "Users manage their own photo notes"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:279:  on public.photo_notes for all to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:280:  using ((select auth.uid()) = user_id)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:281:  with check ((select auth.uid()) = user_id);
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:287:drop policy if exists "Public Access Photo Notes" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:288:drop policy if exists "User Upload Photo Notes" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:289:drop policy if exists "Users read their own photo note media" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:290:drop policy if exists "Users upload their own photo note media" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:291:drop policy if exists "Users update their own photo note media" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:292:drop policy if exists "Users delete their own photo note media" on storage.objects;
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:294:create policy "Users read their own photo note media"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:295:  on storage.objects for select to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:296:  using (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:297:    bucket_id = 'photo_notes'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:298:    and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:299:  );
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:301:create policy "Users upload their own photo note media"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:302:  on storage.objects for insert to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:303:  with check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:304:    bucket_id = 'photo_notes'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:305:    and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:306:  );
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:308:create policy "Users update their own photo note media"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:309:  on storage.objects for update to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:310:  using (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:311:    bucket_id = 'photo_notes'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:312:    and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:313:  )
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:314:  with check (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:315:    bucket_id = 'photo_notes'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:316:    and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:317:  );
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:319:create policy "Users delete their own photo note media"
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:320:  on storage.objects for delete to authenticated
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:321:  using (
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:322:    bucket_id = 'photo_notes'
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:323:    and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:324:  );
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:26:revoke all on public.library_change_events from public, anon, authenticated;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:27:grant select on public.library_change_events to authenticated;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:29:drop policy if exists "Users read their own library change feed"
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:30:  on public.library_change_events;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:31:create policy "Users read their own library change feed"
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:32:  on public.library_change_events for select to authenticated
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:33:  using ((select auth.uid()) = user_id);
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:93:revoke all on function public.capture_library_change_event() from public;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:228:revoke all on function public.pull_library_delta(bigint, integer)
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:229:  from public, anon;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:230:grant execute on function public.pull_library_delta(bigint, integer)
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:231:  to authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:29:REVOKE ALL ON FUNCTION private.touch_user_language_profile_updated_at()
supabase/migrations\20260914120000_add_chat_language_profiles.sql:30:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:39:REVOKE ALL ON public.user_language_profiles FROM PUBLIC, anon;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:40:GRANT SELECT, INSERT, UPDATE, DELETE
supabase/migrations\20260914120000_add_chat_language_profiles.sql:41:ON public.user_language_profiles TO authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:43:CREATE POLICY "Users manage their own language profile"
supabase/migrations\20260914120000_add_chat_language_profiles.sql:44:ON public.user_language_profiles
supabase/migrations\20260914120000_add_chat_language_profiles.sql:45:FOR ALL
supabase/migrations\20260914120000_add_chat_language_profiles.sql:46:TO authenticated
supabase/migrations\20260914120000_add_chat_language_profiles.sql:47:USING ((SELECT auth.uid()) = user_id)
supabase/migrations\20260914120000_add_chat_language_profiles.sql:48:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/migrations\20260914120000_add_chat_language_profiles.sql:166:REVOKE ALL ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:167:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:168:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:169:GRANT EXECUTE ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:170:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:171:) TO authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:196:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:197:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:198:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260914120000_add_chat_language_profiles.sql:199:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:200:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:201:) TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:35:REVOKE ALL ON FUNCTION private.guard_chat_friend_acceptance() FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:127:REVOKE ALL ON FUNCTION private.guard_chat_member() FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:145:REVOKE ALL ON FUNCTION private.guard_chat_raw_message() FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:177:REVOKE ALL ON FUNCTION private.is_active_chat_member(UUID), private.can_read_chat_message(UUID),
supabase/migrations\20260915120000_add_operational_chat_security.sql:178:    private.can_insert_chat_message(UUID, TEXT), private.can_propose_chat_correction(UUID, TEXT)
supabase/migrations\20260915120000_add_operational_chat_security.sql:179:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:180:GRANT EXECUTE ON FUNCTION private.is_active_chat_member(UUID), private.can_read_chat_message(UUID),
supabase/migrations\20260915120000_add_operational_chat_security.sql:181:    private.can_insert_chat_message(UUID, TEXT), private.can_propose_chat_correction(UUID, TEXT)
supabase/migrations\20260915120000_add_operational_chat_security.sql:182:TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:214:REVOKE ALL ON FUNCTION private.open_direct_chat(UUID), public.open_direct_chat(UUID) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:215:GRANT EXECUTE ON FUNCTION private.open_direct_chat(UUID), public.open_direct_chat(UUID) TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:254:REVOKE ALL ON FUNCTION private.validate_chat_derived_record() FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:267:REVOKE ALL ON FUNCTION private.touch_chat_conversation() FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:276:REVOKE ALL ON public.chat_conversations, public.chat_members, public.chat_operational_messages,
supabase/migrations\20260915120000_add_operational_chat_security.sql:277:    public.chat_translations, public.chat_corrections FROM PUBLIC, anon, authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:278:GRANT SELECT ON public.chat_conversations, public.chat_members, public.chat_operational_messages,
supabase/migrations\20260915120000_add_operational_chat_security.sql:279:    public.chat_translations, public.chat_corrections TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:280:GRANT INSERT (id, conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at)
supabase/migrations\20260915120000_add_operational_chat_security.sql:281:ON public.chat_operational_messages TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:282:GRANT INSERT (id, message_id, author_id, target_language_code, proposed_text) ON public.chat_corrections TO authenticated;
supabase/migrations\20260915120000_add_operational_chat_security.sql:283:GRANT SELECT, INSERT, UPDATE, DELETE ON public.chat_conversations, public.chat_members, public.chat_operational_messages,
supabase/migrations\20260915120000_add_operational_chat_security.sql:284:    public.chat_translations, public.chat_corrections TO service_role;
supabase/migrations\20260915120000_add_operational_chat_security.sql:286:CREATE POLICY chat_conversation_member_read ON public.chat_conversations FOR SELECT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:287:USING (private.is_active_chat_member(id));
supabase/migrations\20260915120000_add_operational_chat_security.sql:288:CREATE POLICY chat_members_member_read ON public.chat_members FOR SELECT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:289:USING (private.is_active_chat_member(conversation_id));
supabase/migrations\20260915120000_add_operational_chat_security.sql:290:CREATE POLICY chat_message_member_read ON public.chat_operational_messages FOR SELECT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:291:USING (deleted_at IS NULL AND moderation_state = 'visible' AND private.is_active_chat_member(conversation_id));
supabase/migrations\20260915120000_add_operational_chat_security.sql:292:CREATE POLICY chat_message_sender_insert ON public.chat_operational_messages FOR INSERT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:293:WITH CHECK (sender_id = (SELECT auth.uid()) AND private.can_insert_chat_message(conversation_id, source_language_code));
supabase/migrations\20260915120000_add_operational_chat_security.sql:294:CREATE POLICY chat_translation_member_read ON public.chat_translations FOR SELECT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:295:USING (private.can_read_chat_message(message_id));
supabase/migrations\20260915120000_add_operational_chat_security.sql:296:CREATE POLICY chat_correction_member_read ON public.chat_corrections FOR SELECT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:297:USING (private.can_read_chat_message(message_id));
supabase/migrations\20260915120000_add_operational_chat_security.sql:298:CREATE POLICY chat_correction_other_member_insert ON public.chat_corrections FOR INSERT TO authenticated
supabase/migrations\20260915120000_add_operational_chat_security.sql:299:WITH CHECK (author_id = (SELECT auth.uid()) AND private.can_propose_chat_correction(message_id, target_language_code));
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:133:REVOKE ALL ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:134:  text, text, integer, text, text, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:135:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:136:GRANT EXECUTE ON FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:137:  text, text, integer, text, text, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:138:) TO authenticated;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:162:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:163:  text, text, integer, text, text, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:164:) FROM PUBLIC, anon;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:165:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:166:  text, text, integer, text, text, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:167:) TO authenticated;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:193:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:194:  text, text, integer, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:195:) FROM PUBLIC, anon;
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:196:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:197:  text, text, integer, text, text, text, text, integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:198:) TO authenticated;
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:58:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:59:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:60:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:61:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:62:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:63:) TO authenticated;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:72:REVOKE ALL ON private.chat_translation_provider_state
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:73:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:157:REVOKE ALL ON FUNCTION private.guard_chat_translation_mutation()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:158:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:190:REVOKE ALL ON FUNCTION private.enqueue_chat_translation_v1()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:191:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:507:REVOKE ALL ON FUNCTION public.claim_chat_translation(TEXT)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:508:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:510:REVOKE ALL ON FUNCTION public.complete_chat_translation(UUID, UUID, TEXT)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:511:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:513:REVOKE ALL ON FUNCTION public.fail_chat_translation(UUID, UUID, TEXT, INTEGER)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:514:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:516:GRANT EXECUTE ON FUNCTION public.claim_chat_translation(TEXT) TO service_role;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:518:GRANT EXECUTE ON FUNCTION public.complete_chat_translation(UUID, UUID, TEXT)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:519:TO service_role;
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:521:GRANT EXECUTE ON FUNCTION public.fail_chat_translation(UUID, UUID, TEXT, INTEGER)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:522:TO service_role;
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:54:REVOKE ALL ON FUNCTION private.request_chat_translation_worker()
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:55:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:71:REVOKE ALL ON FUNCTION private.wake_chat_translation_worker_v1()
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:72:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:53:REVOKE ALL ON FUNCTION private.stamp_chat_correction_updated_at()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:54:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:90:REVOKE ALL ON FUNCTION private.guard_chat_correction_event_mutation()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:91:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:121:REVOKE ALL ON FUNCTION private.audit_chat_correction()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:122:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:135:REVOKE ALL ON FUNCTION private.can_read_chat_correction_event(UUID)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:136:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:137:GRANT EXECUTE ON FUNCTION private.can_read_chat_correction_event(UUID)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:138:TO authenticated;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:140:REVOKE ALL ON public.chat_correction_events
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:141:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:142:GRANT SELECT ON public.chat_correction_events TO authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:143:CREATE POLICY chat_correction_event_member_read
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:144:ON public.chat_correction_events FOR SELECT TO authenticated
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:145:USING (private.can_read_chat_correction_event(correction_id));
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:208:REVOKE ALL ON FUNCTION public.resolve_chat_correction(UUID, TEXT)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:209:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:210:GRANT EXECUTE ON FUNCTION public.resolve_chat_correction(UUID, TEXT)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:211:TO authenticated;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:60:REVOKE ALL ON FUNCTION private.can_create_chat_slang_annotation(UUID, UUID)
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:61:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:62:GRANT EXECUTE ON FUNCTION private.can_create_chat_slang_annotation(UUID, UUID)
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:63:TO authenticated;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:112:REVOKE ALL ON FUNCTION private.guard_chat_slang_annotation()
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:113:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:119:REVOKE ALL ON public.chat_slang_annotations
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:120:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:121:GRANT SELECT ON public.chat_slang_annotations TO authenticated, service_role;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:122:GRANT INSERT (
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:123:    id, message_id, correction_id, created_by, span_text, span_start,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:124:    span_end, tag_type, normalized_source
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:125:) ON public.chat_slang_annotations TO authenticated;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:126:GRANT INSERT, UPDATE, DELETE ON public.chat_slang_annotations TO service_role;
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:128:CREATE POLICY chat_slang_annotation_member_read
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:129:ON public.chat_slang_annotations FOR SELECT TO authenticated
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:130:USING (private.can_read_chat_message(message_id));
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:132:CREATE POLICY chat_slang_annotation_source_insert
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:133:ON public.chat_slang_annotations FOR INSERT TO authenticated
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:134:WITH CHECK (
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:135:    created_by = (SELECT auth.uid())
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:136:    AND private.can_create_chat_slang_annotation(message_id, correction_id)
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:137:);
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:38:REVOKE ALL ON FUNCTION private.enqueue_chat_translation_v2()
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:39:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:179:REVOKE ALL ON FUNCTION public.claim_chat_translation(TEXT)
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:180:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:181:GRANT EXECUTE ON FUNCTION public.claim_chat_translation(TEXT) TO service_role;
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:196:REVOKE ALL ON FUNCTION private.wake_chat_translation_worker_v2()
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:197:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20260922120000_add_friend_management_contract.sql:76:REVOKE ALL ON FUNCTION private.set_friend_server_timestamps()
supabase/migrations\20260922120000_add_friend_management_contract.sql:77:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260922120000_add_friend_management_contract.sql:117:REVOKE ALL ON TABLE private.friend_discovery_settings,
supabase/migrations\20260922120000_add_friend_management_contract.sql:118:    private.friend_discovery_events,
supabase/migrations\20260922120000_add_friend_management_contract.sql:119:    private.friend_search_rate_limits
supabase/migrations\20260922120000_add_friend_management_contract.sql:120:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260922120000_add_friend_management_contract.sql:182:REVOKE ALL ON FUNCTION private.normalize_friend_username(TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:183:    private.normalize_friend_email(TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:184:    private.normalize_friend_phone(TEXT)
supabase/migrations\20260922120000_add_friend_management_contract.sql:185:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260922120000_add_friend_management_contract.sql:226:REVOKE ALL ON FUNCTION private.consume_friend_search_budget(UUID)
supabase/migrations\20260922120000_add_friend_management_contract.sql:227:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260922120000_add_friend_management_contract.sql:272:REVOKE ALL ON FUNCTION private.reset_friend_contact_discovery()
supabase/migrations\20260922120000_add_friend_management_contract.sql:273:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260922120000_add_friend_management_contract.sql:901:REVOKE ALL ON FUNCTION public.get_my_friend_discovery_settings(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:902:    public.sync_my_verified_friend_phone(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:903:    public.update_my_friend_discovery_settings(BOOLEAN, BOOLEAN),
supabase/migrations\20260922120000_add_friend_management_contract.sql:904:    public.search_friend(TEXT, TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:905:    public.send_friend_request(UUID),
supabase/migrations\20260922120000_add_friend_management_contract.sql:906:    public.respond_friend_request(UUID, TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:907:    public.list_friend_requests(TEXT, TIMESTAMPTZ, UUID, INTEGER),
supabase/migrations\20260922120000_add_friend_management_contract.sql:908:    public.list_accepted_friends(TIMESTAMPTZ, UUID, INTEGER),
supabase/migrations\20260922120000_add_friend_management_contract.sql:909:    public.check_phone_available(TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:910:    public.get_public_profiles(UUID[])
supabase/migrations\20260922120000_add_friend_management_contract.sql:911:FROM PUBLIC, anon;
supabase/migrations\20260922120000_add_friend_management_contract.sql:913:GRANT EXECUTE ON FUNCTION public.get_my_friend_discovery_settings(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:914:    public.sync_my_verified_friend_phone(),
supabase/migrations\20260922120000_add_friend_management_contract.sql:915:    public.update_my_friend_discovery_settings(BOOLEAN, BOOLEAN),
supabase/migrations\20260922120000_add_friend_management_contract.sql:916:    public.search_friend(TEXT, TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:917:    public.send_friend_request(UUID),
supabase/migrations\20260922120000_add_friend_management_contract.sql:918:    public.respond_friend_request(UUID, TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:919:    public.list_friend_requests(TEXT, TIMESTAMPTZ, UUID, INTEGER),
supabase/migrations\20260922120000_add_friend_management_contract.sql:920:    public.list_accepted_friends(TIMESTAMPTZ, UUID, INTEGER),
supabase/migrations\20260922120000_add_friend_management_contract.sql:921:    public.check_phone_available(TEXT),
supabase/migrations\20260922120000_add_friend_management_contract.sql:922:    public.get_public_profiles(UUID[])
supabase/migrations\20260922120000_add_friend_management_contract.sql:923:TO authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:53:REVOKE ALL ON FUNCTION private.normalize_account_phone(TEXT)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:54:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:111:REVOKE ALL ON TABLE private.account_contact_settings,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:112:    private.account_contact_history,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:113:    private.subscription_contact_snapshots,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:114:    private.promotion_redemptions
supabase/migrations\20260924120000_add_verified_account_contacts.sql:115:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:117:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
supabase/migrations\20260924120000_add_verified_account_contacts.sql:118:    private.account_contact_settings,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:119:    private.account_contact_history,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:120:    private.subscription_contact_snapshots,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:121:    private.promotion_redemptions
supabase/migrations\20260924120000_add_verified_account_contacts.sql:122:TO service_role;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:124:REVOKE ALL ON SEQUENCE private.account_contact_history_id_seq,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:125:    private.promotion_redemptions_id_seq
supabase/migrations\20260924120000_add_verified_account_contacts.sql:126:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:127:GRANT USAGE, SELECT ON SEQUENCE private.account_contact_history_id_seq,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:128:    private.promotion_redemptions_id_seq
supabase/migrations\20260924120000_add_verified_account_contacts.sql:129:TO service_role;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:249:REVOKE ALL ON FUNCTION private.record_account_contact_change()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:250:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:509:REVOKE ALL ON FUNCTION private.capture_subscription_contacts()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:510:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:684:REVOKE ALL ON FUNCTION private.complete_verified_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:685:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:686:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:767:REVOKE ALL ON FUNCTION public.sync_my_verified_email(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:768:    public.sync_my_verified_phone(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:769:    public.get_my_account_contact_settings(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:770:    public.update_my_account_contact_visibility(BOOLEAN, BOOLEAN),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:771:    public.get_accepted_friend_contact(UUID)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:772:FROM PUBLIC, anon;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:773:GRANT EXECUTE ON FUNCTION public.sync_my_verified_email(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:774:    public.sync_my_verified_phone(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:775:    public.get_my_account_contact_settings(),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:776:    public.update_my_account_contact_visibility(BOOLEAN, BOOLEAN),
supabase/migrations\20260924120000_add_verified_account_contacts.sql:777:    public.get_accepted_friend_contact(UUID)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:778:TO authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:780:REVOKE ALL ON FUNCTION public.search_friend(TEXT, TEXT) FROM PUBLIC, anon;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:781:GRANT EXECUTE ON FUNCTION public.search_friend(TEXT, TEXT) TO authenticated;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:783:REVOKE ALL ON FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:784:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,INT,TEXT,TEXT,TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:785:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:786:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:787:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:788:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,INT,TEXT,TEXT,TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:789:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:790:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:791:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:792:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:793:) FROM PUBLIC, anon;
supabase/migrations\20260924120000_add_verified_account_contacts.sql:794:GRANT EXECUTE ON FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:795:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,INT,TEXT,TEXT,TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:796:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:797:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:798:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:799:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,INT,TEXT,TEXT,TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:800:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:801:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:802:), public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:803:    TEXT,TEXT,INT,TEXT,TEXT,TEXT,INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:804:) TO authenticated;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:21:REVOKE ALL ON FUNCTION private.is_supported_iana_time_zone(TEXT)
supabase/migrations\20260928120000_add_daily_mission_contract.sql:22:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:23:GRANT EXECUTE ON FUNCTION private.is_supported_iana_time_zone(TEXT)
supabase/migrations\20260928120000_add_daily_mission_contract.sql:24:TO authenticated, service_role;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:64:REVOKE ALL ON FUNCTION private.reject_daily_mission_update()
supabase/migrations\20260928120000_add_daily_mission_contract.sql:65:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:71:CREATE POLICY "Users read their own daily missions"
supabase/migrations\20260928120000_add_daily_mission_contract.sql:72:ON public.daily_missions
supabase/migrations\20260928120000_add_daily_mission_contract.sql:73:FOR SELECT
supabase/migrations\20260928120000_add_daily_mission_contract.sql:74:TO authenticated
supabase/migrations\20260928120000_add_daily_mission_contract.sql:75:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20260928120000_add_daily_mission_contract.sql:76:REVOKE ALL ON public.daily_missions FROM PUBLIC, anon, authenticated;
supabase/migrations\20260928120000_add_daily_mission_contract.sql:77:GRANT SELECT ON public.daily_missions TO authenticated;
supabase/migrations\20260928130000_ensure_daily_mission.sql:105:REVOKE ALL ON FUNCTION private.ensure_daily_mission_for_current_user(
supabase/migrations\20260928130000_ensure_daily_mission.sql:106:    TEXT, TIMESTAMPTZ
supabase/migrations\20260928130000_ensure_daily_mission.sql:107:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260928130000_ensure_daily_mission.sql:123:REVOKE ALL ON FUNCTION public.ensure_daily_mission(TEXT)
supabase/migrations\20260928130000_ensure_daily_mission.sql:124:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260928130000_ensure_daily_mission.sql:125:GRANT EXECUTE ON FUNCTION public.ensure_daily_mission(TEXT)
supabase/migrations\20260928130000_ensure_daily_mission.sql:126:TO authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:33:grant insert (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:34:  attachment_kind,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:35:  attachment_source_photo_note_id,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:36:  attachment_object_path,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:37:  attachment_mime_type,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:38:  attachment_byte_size
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:39:) on public.chat_operational_messages to authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:77:revoke all on function private.guard_chat_raw_message()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:78:  from public, anon, authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:99:revoke all on function private.enqueue_chat_translation_v2()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:100:  from public, anon, authenticated, service_role;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:121:revoke all on function public.invalidate_my_chat_album_images(uuid)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:122:  from public, anon, authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:123:grant execute on function public.invalidate_my_chat_album_images(uuid)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:124:  to authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:147:revoke all on function private.invalidate_chat_album_images_from_photo_note()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:148:  from public, anon, authenticated;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:166:drop policy if exists "Chat senders upload Album images" on storage.objects;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:167:drop policy if exists "Chat members read Album images" on storage.objects;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:168:drop policy if exists "Chat senders update Album images" on storage.objects;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:169:drop policy if exists "Chat senders delete Album images" on storage.objects;
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:171:create policy "Chat senders upload Album images"
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:172:on storage.objects for insert to authenticated
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:173:with check (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:174:  bucket_id = 'chat_album_images'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:175:  and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:176:  and array_length(storage.foldername(name), 1) = 2
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:177:);
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:179:create policy "Chat members read Album images"
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:180:on storage.objects for select to authenticated
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:181:using (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:182:  bucket_id = 'chat_album_images' and (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:183:    (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:184:    or exists (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:185:      select 1 from public.chat_operational_messages m
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:186:      where m.attachment_kind = 'album_image'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:187:        and m.attachment_available
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:188:        and m.attachment_object_path = storage.objects.name
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:189:        and private.is_active_chat_member(m.conversation_id)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:190:    )
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:191:  )
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:192:);
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:194:create policy "Chat senders update Album images"
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:195:on storage.objects for update to authenticated
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:196:using (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:197:  bucket_id = 'chat_album_images'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:198:  and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:199:)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:200:with check (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:201:  bucket_id = 'chat_album_images'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:202:  and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:203:);
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:205:create policy "Chat senders delete Album images"
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:206:on storage.objects for delete to authenticated
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:207:using (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:208:  bucket_id = 'chat_album_images'
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:209:  and (storage.foldername(name))[1] = (select auth.uid())::text
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:210:);
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:64:revoke all on function private.valid_chat_album_image_labels(jsonb)
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:65:  from public, anon, authenticated;
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:86:grant insert (attachment_labels)
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:87:  on public.chat_operational_messages to authenticated;
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:127:revoke all on function private.guard_chat_raw_message()
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:128:  from public, anon, authenticated;
supabase/migrations\20260930130000_restore_chat_label_validator_execute.sql:6:grant execute on function private.valid_chat_album_image_labels(jsonb)
supabase/migrations\20260930130000_restore_chat_label_validator_execute.sql:7:  to authenticated, service_role;
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:70:REVOKE ALL ON FUNCTION private.reject_lesson_receipt_payload_update()
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:71:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:92:CREATE POLICY "Users read their own lesson completion receipts"
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:93:ON public.lesson_completion_receipts
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:94:FOR SELECT
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:95:TO authenticated
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:96:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:98:REVOKE ALL ON public.lesson_completion_receipts
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:99:FROM PUBLIC, anon, authenticated;
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:100:GRANT SELECT ON public.lesson_completion_receipts TO authenticated;
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:291:REVOKE ALL ON FUNCTION public.sync_lesson_completion(
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:292:    TEXT, TEXT, DATE, INTEGER, INTEGER, TEXT, TEXT, TEXT, JSONB, TIMESTAMPTZ
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:293:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:294:GRANT EXECUTE ON FUNCTION public.sync_lesson_completion(
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:295:    TEXT, TEXT, DATE, INTEGER, INTEGER, TEXT, TEXT, TEXT, JSONB, TIMESTAMPTZ
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:296:) TO authenticated;
supabase/migrations\20261001014150_harden_friend_client_writes.sql:3:revoke insert, update, delete, truncate, references, trigger
supabase/migrations\20261001014150_harden_friend_client_writes.sql:4:  on public.friends from public, anon, authenticated;
supabase/migrations\20261001014150_harden_friend_client_writes.sql:23:drop policy if exists "Users manage friend requests" on public.friends;
supabase/migrations\20261001014150_harden_friend_client_writes.sql:24:drop policy if exists "Users view their friend connections" on public.friends;
supabase/migrations\20261001014150_harden_friend_client_writes.sql:25:create policy "Users view their friend connections"
supabase/migrations\20261001014150_harden_friend_client_writes.sql:26:  on public.friends for select to authenticated
supabase/migrations\20261001014150_harden_friend_client_writes.sql:27:  using ((select auth.uid()) = user_id or (select auth.uid()) = friend_id);
supabase/migrations\20261001014150_harden_friend_client_writes.sql:28:grant select on public.friends to authenticated;
supabase/migrations\20261001014150_harden_friend_client_writes.sql:30:revoke all on function public.capture_library_change_event()
supabase/migrations\20261001014150_harden_friend_client_writes.sql:31:  from public, anon, authenticated;
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:59:revoke all on function private.valid_chat_album_image_labels(jsonb)
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:60:  from public, anon;
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:84:grant execute on function private.valid_chat_album_image_labels(jsonb)
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:85:  to authenticated, service_role;
supabase/migrations\20261001014515_order_library_change_feed.sql:67:revoke all on function public.capture_library_change_event() from public, anon, authenticated;
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:27:revoke all on function public.invalidate_my_chat_album_images(uuid)
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:28:  from public, anon;
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:29:grant execute on function public.invalidate_my_chat_album_images(uuid)
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:30:  to authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:80:REVOKE ALL ON FUNCTION private.reject_reward_ledger_mutation()
supabase/migrations\20261004120000_settle_lesson_rewards.sql:81:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:94:CREATE POLICY "Users read their own Yuzu reward ledger"
supabase/migrations\20261004120000_settle_lesson_rewards.sql:95:ON public.yuzu_reward_ledger
supabase/migrations\20261004120000_settle_lesson_rewards.sql:96:FOR SELECT TO authenticated
supabase/migrations\20261004120000_settle_lesson_rewards.sql:97:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:99:CREATE POLICY "Users read their own lesson streak days"
supabase/migrations\20261004120000_settle_lesson_rewards.sql:100:ON public.lesson_streak_days
supabase/migrations\20261004120000_settle_lesson_rewards.sql:101:FOR SELECT TO authenticated
supabase/migrations\20261004120000_settle_lesson_rewards.sql:102:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20261004120000_settle_lesson_rewards.sql:104:REVOKE ALL ON public.yuzu_reward_ledger, public.lesson_streak_days
supabase/migrations\20261004120000_settle_lesson_rewards.sql:105:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:106:GRANT SELECT ON public.yuzu_reward_ledger, public.lesson_streak_days
supabase/migrations\20261004120000_settle_lesson_rewards.sql:107:TO authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:132:REVOKE ALL ON FUNCTION private.daily_lesson_reward_yuzu(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:133:    INTEGER, INTEGER, TEXT
supabase/migrations\20261004120000_settle_lesson_rewards.sql:134:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:170:REVOKE ALL ON FUNCTION private.recompute_lesson_streak(UUID)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:171:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:197:REVOKE ALL ON FUNCTION private.refresh_lesson_streak_on_new_mission()
supabase/migrations\20261004120000_settle_lesson_rewards.sql:198:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:325:REVOKE ALL ON FUNCTION private.settle_lesson_completion(TEXT)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:326:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:493:REVOKE ALL ON FUNCTION public.sync_lesson_completion(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:494:    TEXT, TEXT, DATE, INTEGER, INTEGER, TEXT, TEXT, TEXT, JSONB, TIMESTAMPTZ
supabase/migrations\20261004120000_settle_lesson_rewards.sql:495:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004120000_settle_lesson_rewards.sql:496:GRANT EXECUTE ON FUNCTION public.sync_lesson_completion(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:497:    TEXT, TEXT, DATE, INTEGER, INTEGER, TEXT, TEXT, TEXT, JSONB, TIMESTAMPTZ
supabase/migrations\20261004120000_settle_lesson_rewards.sql:498:) TO authenticated;
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:90:REVOKE ALL ON FUNCTION public.list_weekly_yuzu_leaderboard(DATE)
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:91:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:92:GRANT EXECUTE ON FUNCTION public.list_weekly_yuzu_leaderboard(DATE)
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:93:TO authenticated;
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:94:REVOKE ALL ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:95:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:96:GRANT EXECUTE ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:97:TO authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:11:CREATE POLICY "Users read their own manual streak days"
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:12:ON public.manual_streak_days FOR SELECT TO authenticated
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:13:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:14:REVOKE ALL ON public.manual_streak_days FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:15:GRANT SELECT ON public.manual_streak_days TO authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:31:REVOKE ALL ON private.streak_activity_days FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:68:REVOKE ALL ON FUNCTION private.recompute_lesson_streak(UUID)
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:69:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:96:REVOKE ALL ON FUNCTION private.refresh_lesson_streak_on_new_mission()
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:97:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:135:REVOKE ALL ON FUNCTION public.light_streak_flame() FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:136:GRANT EXECUTE ON FUNCTION public.light_streak_flame() TO authenticated;
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:79:REVOKE ALL ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:80:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:81:GRANT EXECUTE ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:82:TO authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:42:CREATE POLICY teacher_profiles_owner_read
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:43:ON public.teacher_profiles
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:44:FOR SELECT
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:45:TO authenticated
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:46:USING ((SELECT auth.uid()) = user_id);
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:48:REVOKE ALL ON TABLE public.teacher_profiles FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:49:GRANT SELECT ON TABLE public.teacher_profiles TO authenticated, service_role;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:74:GRANT USAGE ON SCHEMA private TO service_role;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:75:REVOKE ALL ON TABLE private.teacher_verification_events
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:76:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:77:GRANT SELECT ON TABLE private.teacher_verification_events TO service_role;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:78:REVOKE ALL ON SEQUENCE private.teacher_verification_events_id_seq
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:79:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:131:REVOKE ALL ON FUNCTION private.record_teacher_verification_event()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:132:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:156:REVOKE ALL ON FUNCTION private.sync_teacher_profile_from_role()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:157:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:189:REVOKE ALL ON FUNCTION private.is_verified_teacher(UUID)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:190:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:209:REVOKE ALL ON FUNCTION public.is_current_user_verified_teacher()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:210:FROM PUBLIC, anon;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:211:GRANT EXECUTE ON FUNCTION public.is_current_user_verified_teacher()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:212:TO authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:291:REVOKE ALL ON FUNCTION public.set_teacher_verification(UUID, TEXT, TEXT)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:292:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:293:GRANT EXECUTE ON FUNCTION public.set_teacher_verification(UUID, TEXT, TEXT)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:294:TO service_role;
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:392:REVOKE ALL ON FUNCTION private.complete_verified_onboarding(
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:393:    TEXT, TEXT, INT, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INT, TEXT, TEXT, TEXT
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:394:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:6:REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:7:ON TABLE public.teacher_profiles
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:8:FROM service_role;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:9:GRANT SELECT ON TABLE public.teacher_profiles TO service_role;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:11:REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:12:ON TABLE private.teacher_verification_events
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:13:FROM service_role;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:14:GRANT SELECT ON TABLE private.teacher_verification_events TO service_role;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:15:REVOKE ALL ON SEQUENCE private.teacher_verification_events_id_seq
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:16:FROM service_role;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:101:REVOKE ALL ON FUNCTION public.set_teacher_verification(UUID, TEXT, TEXT)
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:102:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:103:GRANT EXECUTE ON FUNCTION public.set_teacher_verification(UUID, TEXT, TEXT)
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:104:TO service_role;
supabase/migrations\20261013140000_add_learning_groups.sql:184:REVOKE ALL ON FUNCTION private.is_learning_group_active_member(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:185:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:186:REVOKE ALL ON FUNCTION private.is_learning_group_visible_to_user(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:187:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:188:REVOKE ALL ON FUNCTION private.is_learning_group_owner_member(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:189:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:245:REVOKE ALL ON FUNCTION private.current_user_can_see_learning_group(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:246:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:247:REVOKE ALL ON FUNCTION private.current_user_is_active_learning_group_member(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:248:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:249:REVOKE ALL ON FUNCTION private.current_user_can_read_learning_group_member(UUID, UUID, TEXT)
supabase/migrations\20261013140000_add_learning_groups.sql:250:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:251:GRANT EXECUTE ON FUNCTION private.current_user_can_see_learning_group(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:252:TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:253:GRANT EXECUTE ON FUNCTION private.current_user_is_active_learning_group_member(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:254:TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:255:GRANT EXECUTE ON FUNCTION private.current_user_can_read_learning_group_member(UUID, UUID, TEXT)
supabase/migrations\20261013140000_add_learning_groups.sql:256:TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:258:CREATE POLICY learning_groups_member_read
supabase/migrations\20261013140000_add_learning_groups.sql:259:ON public.learning_groups FOR SELECT TO authenticated
supabase/migrations\20261013140000_add_learning_groups.sql:260:USING (private.current_user_can_see_learning_group(id));
supabase/migrations\20261013140000_add_learning_groups.sql:262:CREATE POLICY learning_group_members_member_read
supabase/migrations\20261013140000_add_learning_groups.sql:263:ON public.learning_group_members FOR SELECT TO authenticated
supabase/migrations\20261013140000_add_learning_groups.sql:264:USING (
supabase/migrations\20261013140000_add_learning_groups.sql:265:    private.current_user_can_read_learning_group_member(
supabase/migrations\20261013140000_add_learning_groups.sql:266:        group_id, user_id, status
supabase/migrations\20261013140000_add_learning_groups.sql:267:    )
supabase/migrations\20261013140000_add_learning_groups.sql:268:);
supabase/migrations\20261013140000_add_learning_groups.sql:270:CREATE POLICY learning_group_announcements_member_read
supabase/migrations\20261013140000_add_learning_groups.sql:271:ON public.learning_group_announcements FOR SELECT TO authenticated
supabase/migrations\20261013140000_add_learning_groups.sql:272:USING (private.current_user_is_active_learning_group_member(group_id));
supabase/migrations\20261013140000_add_learning_groups.sql:274:GRANT SELECT ON public.learning_groups TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:275:GRANT SELECT ON public.learning_group_members TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:276:GRANT SELECT ON public.learning_group_announcements TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:277:REVOKE ALL ON public.learning_group_invites FROM PUBLIC, anon, authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:278:REVOKE ALL ON private.learning_group_moderation_events
supabase/migrations\20261013140000_add_learning_groups.sql:279:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261013140000_add_learning_groups.sql:280:REVOKE ALL ON private.learning_group_join_rate_limits
supabase/migrations\20261013140000_add_learning_groups.sql:281:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261013140000_add_learning_groups.sql:1036:REVOKE ALL ON FUNCTION public.get_my_learning_group_capabilities()
supabase/migrations\20261013140000_add_learning_groups.sql:1037:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1038:REVOKE ALL ON FUNCTION public.list_my_learning_groups()
supabase/migrations\20261013140000_add_learning_groups.sql:1039:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1040:REVOKE ALL ON FUNCTION public.create_learning_group(TEXT, TEXT, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1041:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1042:REVOKE ALL ON FUNCTION public.update_learning_group(UUID, TEXT, TEXT, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1043:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1044:REVOKE ALL ON FUNCTION public.archive_learning_group(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1045:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1046:REVOKE ALL ON FUNCTION public.rotate_learning_group_invite(UUID, TIMESTAMPTZ, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1047:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1048:REVOKE ALL ON FUNCTION public.revoke_learning_group_invite(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1049:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1050:REVOKE ALL ON FUNCTION public.request_learning_group_join(TEXT, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1051:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1052:REVOKE ALL ON FUNCTION public.respond_learning_group_join(UUID, UUID, TEXT, UUID, TEXT)
supabase/migrations\20261013140000_add_learning_groups.sql:1053:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1054:REVOKE ALL ON FUNCTION public.set_learning_group_member_mute(UUID, UUID, BOOLEAN, UUID, TEXT)
supabase/migrations\20261013140000_add_learning_groups.sql:1055:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1056:REVOKE ALL ON FUNCTION public.remove_learning_group_member(UUID, UUID, UUID, TEXT)
supabase/migrations\20261013140000_add_learning_groups.sql:1057:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1058:REVOKE ALL ON FUNCTION public.leave_learning_group(UUID, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1059:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1060:REVOKE ALL ON FUNCTION public.list_learning_group_members(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1061:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1062:REVOKE ALL ON FUNCTION public.create_learning_group_announcement(UUID, TEXT, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1063:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1064:REVOKE ALL ON FUNCTION public.set_learning_group_announcement_pinned(UUID, UUID, BOOLEAN, UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1065:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1066:REVOKE ALL ON FUNCTION public.list_learning_group_announcements(UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:1067:FROM PUBLIC, anon;
supabase/migrations\20261013140000_add_learning_groups.sql:1069:GRANT EXECUTE ON FUNCTION public.get_my_learning_group_capabilities() TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1070:GRANT EXECUTE ON FUNCTION public.list_my_learning_groups() TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1071:GRANT EXECUTE ON FUNCTION public.create_learning_group(TEXT, TEXT, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1072:GRANT EXECUTE ON FUNCTION public.update_learning_group(UUID, TEXT, TEXT, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1073:GRANT EXECUTE ON FUNCTION public.archive_learning_group(UUID, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1074:GRANT EXECUTE ON FUNCTION public.rotate_learning_group_invite(UUID, TIMESTAMPTZ, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1075:GRANT EXECUTE ON FUNCTION public.revoke_learning_group_invite(UUID, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1076:GRANT EXECUTE ON FUNCTION public.request_learning_group_join(TEXT, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1077:GRANT EXECUTE ON FUNCTION public.respond_learning_group_join(UUID, UUID, TEXT, UUID, TEXT) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1078:GRANT EXECUTE ON FUNCTION public.set_learning_group_member_mute(UUID, UUID, BOOLEAN, UUID, TEXT) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1079:GRANT EXECUTE ON FUNCTION public.remove_learning_group_member(UUID, UUID, UUID, TEXT) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1080:GRANT EXECUTE ON FUNCTION public.leave_learning_group(UUID, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1081:GRANT EXECUTE ON FUNCTION public.list_learning_group_members(UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1082:GRANT EXECUTE ON FUNCTION public.create_learning_group_announcement(UUID, TEXT, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1083:GRANT EXECUTE ON FUNCTION public.set_learning_group_announcement_pinned(UUID, UUID, BOOLEAN, UUID) TO authenticated;
supabase/migrations\20261013140000_add_learning_groups.sql:1084:GRANT EXECUTE ON FUNCTION public.list_learning_group_announcements(UUID) TO authenticated;
supabase/migrations\20261017120000_add_learning_group_chat.sql:101:REVOKE ALL ON FUNCTION private.create_learning_group_chat()
supabase/migrations\20261017120000_add_learning_group_chat.sql:102:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261017120000_add_learning_group_chat.sql:147:REVOKE ALL ON FUNCTION private.sync_learning_group_chat_member()
supabase/migrations\20261017120000_add_learning_group_chat.sql:148:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261017120000_add_learning_group_chat.sql:431:REVOKE ALL ON FUNCTION private.guard_direct_chat_learning_feature()
supabase/migrations\20261017120000_add_learning_group_chat.sql:432:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261017120000_add_learning_group_chat.sql:614:REVOKE ALL ON FUNCTION public.moderate_learning_group_message(
supabase/migrations\20261017120000_add_learning_group_chat.sql:615:    UUID, UUID, TEXT, UUID, TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:616:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20261017120000_add_learning_group_chat.sql:617:GRANT EXECUTE ON FUNCTION public.moderate_learning_group_message(
supabase/migrations\20261017120000_add_learning_group_chat.sql:618:    UUID, UUID, TEXT, UUID, TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:619:) TO authenticated;
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:91:REVOKE ALL ON FUNCTION public.get_learning_group_invite_status(UUID)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:92:FROM PUBLIC, anon;
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:93:REVOKE ALL ON FUNCTION public.list_learning_group_moderation_events(UUID, INTEGER)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:94:FROM PUBLIC, anon;
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:96:GRANT EXECUTE ON FUNCTION public.get_learning_group_invite_status(UUID)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:97:TO authenticated;
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:98:GRANT EXECUTE ON FUNCTION public.list_learning_group_moderation_events(UUID, INTEGER)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:99:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:62:REVOKE ALL ON private.learning_group_system_tasks,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:63:    private.learning_group_vocabulary_shares,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:64:    private.learning_group_vocabulary_progress
supabase/migrations\20261020130000_add_learning_group_assignments.sql:65:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:159:REVOKE ALL ON FUNCTION private.project_learning_group_vocabulary_receipt(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:160:    UUID, UUID, TEXT
supabase/migrations\20261020130000_add_learning_group_assignments.sql:161:) FROM PUBLIC, anon, authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:185:REVOKE ALL ON FUNCTION private.project_new_lesson_receipt_to_learning_groups()
supabase/migrations\20261020130000_add_learning_group_assignments.sql:186:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:212:REVOKE ALL ON FUNCTION private.revoke_learning_group_vocabulary_on_membership_end()
supabase/migrations\20261020130000_add_learning_group_assignments.sql:213:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:595:REVOKE ALL ON FUNCTION public.set_learning_group_vocabulary_sharing(UUID, BOOLEAN)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:596:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:597:REVOKE ALL ON FUNCTION public.get_my_learning_group_vocabulary_sharing(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:598:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:599:REVOKE ALL ON FUNCTION public.create_learning_group_system_task(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:600:    UUID, TEXT, INTEGER, TIMESTAMPTZ, UUID
supabase/migrations\20261020130000_add_learning_group_assignments.sql:601:) FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:602:REVOKE ALL ON FUNCTION public.close_learning_group_system_task(UUID, UUID, UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:603:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:604:REVOKE ALL ON FUNCTION public.list_learning_group_system_tasks(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:605:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:606:REVOKE ALL ON FUNCTION public.list_learning_group_learning_overview(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:607:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:608:REVOKE ALL ON FUNCTION public.list_learning_group_student_vocabulary(UUID, UUID, INTEGER)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:609:FROM PUBLIC, anon;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:611:GRANT EXECUTE ON FUNCTION public.set_learning_group_vocabulary_sharing(UUID, BOOLEAN)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:612:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:613:GRANT EXECUTE ON FUNCTION public.get_my_learning_group_vocabulary_sharing(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:614:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:615:GRANT EXECUTE ON FUNCTION public.create_learning_group_system_task(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:616:    UUID, TEXT, INTEGER, TIMESTAMPTZ, UUID
supabase/migrations\20261020130000_add_learning_group_assignments.sql:617:) TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:618:GRANT EXECUTE ON FUNCTION public.close_learning_group_system_task(UUID, UUID, UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:619:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:620:GRANT EXECUTE ON FUNCTION public.list_learning_group_system_tasks(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:621:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:622:GRANT EXECUTE ON FUNCTION public.list_learning_group_learning_overview(UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:623:TO authenticated;
supabase/migrations\20261020130000_add_learning_group_assignments.sql:624:GRANT EXECUTE ON FUNCTION public.list_learning_group_student_vocabulary(UUID, UUID, INTEGER)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:625:TO authenticated;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:41:REVOKE ALL ON FUNCTION private.enqueue_chat_translation_v3()
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:42:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:184:REVOKE ALL ON FUNCTION public.claim_chat_translation(TEXT)
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:185:FROM PUBLIC, anon, authenticated;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:186:GRANT EXECUTE ON FUNCTION public.claim_chat_translation(TEXT) TO service_role;
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:202:REVOKE ALL ON FUNCTION private.wake_chat_translation_worker_v3()
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:203:FROM PUBLIC, anon, authenticated, service_role;
supabase/migrations\20261021120000_add_social_group_chat.sql:477:REVOKE ALL ON FUNCTION public.create_social_chat_group(TEXT, UUID[], UUID)
supabase/migrations\20261021120000_add_social_group_chat.sql:478:FROM PUBLIC, anon;
supabase/migrations\20261021120000_add_social_group_chat.sql:479:REVOKE ALL ON FUNCTION public.list_my_social_chat_groups()
supabase/migrations\20261021120000_add_social_group_chat.sql:480:FROM PUBLIC, anon;
supabase/migrations\20261021120000_add_social_group_chat.sql:481:GRANT EXECUTE ON FUNCTION public.create_social_chat_group(TEXT, UUID[], UUID),
supabase/migrations\20261021120000_add_social_group_chat.sql:482:    public.list_my_social_chat_groups()
supabase/migrations\20261021120000_add_social_group_chat.sql:483:TO authenticated;
supabase/migrations\20261022120000_complete_social_group_beta.sql:59:REVOKE ALL ON TABLE private.social_chat_group_audit FROM PUBLIC, anon, authenticated;
supabase/migrations\20261022120000_complete_social_group_beta.sql:439:REVOKE ALL ON FUNCTION public.create_social_chat_group(TEXT, UUID[], UUID),
supabase/migrations\20261022120000_complete_social_group_beta.sql:440:    public.list_my_social_chat_groups(),
supabase/migrations\20261022120000_complete_social_group_beta.sql:441:    public.list_social_chat_group_members(UUID[]),
supabase/migrations\20261022120000_complete_social_group_beta.sql:442:    public.rename_social_chat_group(UUID, TEXT),
supabase/migrations\20261022120000_complete_social_group_beta.sql:443:    public.close_social_chat_group(UUID),
supabase/migrations\20261022120000_complete_social_group_beta.sql:444:    public.leave_social_chat_group(UUID)
supabase/migrations\20261022120000_complete_social_group_beta.sql:445:FROM PUBLIC, anon;
supabase/migrations\20261022120000_complete_social_group_beta.sql:447:GRANT EXECUTE ON FUNCTION public.create_social_chat_group(TEXT, UUID[], UUID),
supabase/migrations\20261022120000_complete_social_group_beta.sql:448:    public.list_my_social_chat_groups(),
supabase/migrations\20261022120000_complete_social_group_beta.sql:449:    public.list_social_chat_group_members(UUID[]),
supabase/migrations\20261022120000_complete_social_group_beta.sql:450:    public.rename_social_chat_group(UUID, TEXT),
supabase/migrations\20261022120000_complete_social_group_beta.sql:451:    public.close_social_chat_group(UUID),
supabase/migrations\20261022120000_complete_social_group_beta.sql:452:    public.leave_social_chat_group(UUID)
supabase/migrations\20261022120000_complete_social_group_beta.sql:453:TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:324:REVOKE ALL ON FUNCTION public.reserve_ai_scan_request(UUID, UUID, TEXT)
supabase/schema\supabase_schema_final_secure.sql:325:FROM PUBLIC, anon, authenticated;
supabase/schema\supabase_schema_final_secure.sql:326:GRANT EXECUTE ON FUNCTION public.reserve_ai_scan_request(UUID, UUID, TEXT)
supabase/schema\supabase_schema_final_secure.sql:327:TO service_role;
supabase/schema\supabase_schema_final_secure.sql:569:REVOKE ALL ON FUNCTION private.touch_user_language_profile_updated_at()
supabase/schema\supabase_schema_final_secure.sql:570:FROM PUBLIC, anon, authenticated;
supabase/schema\supabase_schema_final_secure.sql:644:REVOKE ALL ON TABLE public.subscriptions FROM PUBLIC, anon, authenticated;
supabase/schema\supabase_schema_final_secure.sql:645:GRANT SELECT ON TABLE public.subscriptions TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:646:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscriptions
supabase/schema\supabase_schema_final_secure.sql:647:TO service_role;
supabase/schema\supabase_schema_final_secure.sql:649:REVOKE ALL ON TABLE public.ai_scan_requests
supabase/schema\supabase_schema_final_secure.sql:650:FROM PUBLIC, anon, authenticated, service_role;
supabase/schema\supabase_schema_final_secure.sql:651:GRANT SELECT, INSERT, UPDATE ON TABLE public.ai_scan_requests
supabase/schema\supabase_schema_final_secure.sql:652:TO service_role;
supabase/schema\supabase_schema_final_secure.sql:654:REVOKE ALL ON TABLE public.media_assets FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:655:REVOKE ALL ON TABLE public.scan_runs FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:656:REVOKE ALL ON TABLE public.vocab_detections FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:657:REVOKE ALL ON TABLE public.vocab_annotations FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:658:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.media_assets TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:659:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.scan_runs TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:660:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vocab_detections TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:661:GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vocab_annotations TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:662:REVOKE ALL ON TABLE public.user_language_profiles FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:663:GRANT SELECT, INSERT, UPDATE, DELETE
supabase/schema\supabase_schema_final_secure.sql:664:ON TABLE public.user_language_profiles TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:667:CREATE POLICY "Public profiles are viewable by authenticated users"
supabase/schema\supabase_schema_final_secure.sql:668:ON public.users FOR SELECT USING (auth.role() = 'authenticated');
supabase/schema\supabase_schema_final_secure.sql:670:CREATE POLICY "Users can insert their own profile"
supabase/schema\supabase_schema_final_secure.sql:671:ON public.users FOR INSERT WITH CHECK (auth.uid() = id);
supabase/schema\supabase_schema_final_secure.sql:673:CREATE POLICY "Users can update their own profile"
supabase/schema\supabase_schema_final_secure.sql:674:ON public.users FOR UPDATE USING (auth.uid() = id);
supabase/schema\supabase_schema_final_secure.sql:677:CREATE POLICY "Users manage their own settings"
supabase/schema\supabase_schema_final_secure.sql:678:ON public.user_settings FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:681:CREATE POLICY "Lessons are viewable by all" ON public.lessons FOR SELECT USING (true);
supabase/schema\supabase_schema_final_secure.sql:682:CREATE POLICY "Vocabularies are viewable by all" ON public.vocabularies FOR SELECT USING (true);
supabase/schema\supabase_schema_final_secure.sql:683:CREATE POLICY "Pet items are viewable by all" ON public.pet_items FOR SELECT USING (true);
supabase/schema\supabase_schema_final_secure.sql:686:CREATE POLICY "Users manage their own SRS progress"
supabase/schema\supabase_schema_final_secure.sql:687:ON public.user_vocab_progress FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:690:CREATE POLICY "Users manage their own photo notes"
supabase/schema\supabase_schema_final_secure.sql:691:ON public.photo_notes FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:692:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:693:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:695:CREATE POLICY "Users manage their own media assets"
supabase/schema\supabase_schema_final_secure.sql:696:ON public.media_assets FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:697:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:698:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:700:CREATE POLICY "Users manage their own scan runs"
supabase/schema\supabase_schema_final_secure.sql:701:ON public.scan_runs FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:702:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:703:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:705:CREATE POLICY "Users manage their own vocab detections"
supabase/schema\supabase_schema_final_secure.sql:706:ON public.vocab_detections FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:707:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:708:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:710:CREATE POLICY "Users manage their own vocab annotations"
supabase/schema\supabase_schema_final_secure.sql:711:ON public.vocab_annotations FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:712:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:713:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:715:CREATE POLICY "Users manage their own language profile"
supabase/schema\supabase_schema_final_secure.sql:716:ON public.user_language_profiles FOR ALL TO authenticated
supabase/schema\supabase_schema_final_secure.sql:717:USING ((SELECT auth.uid()) = user_id)
supabase/schema\supabase_schema_final_secure.sql:718:WITH CHECK ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:720:CREATE POLICY "Users manage photo note vocabs"
supabase/schema\supabase_schema_final_secure.sql:721:ON public.photo_note_vocabularies FOR ALL USING (
supabase/schema\supabase_schema_final_secure.sql:722:    EXISTS (SELECT 1 FROM public.photo_notes WHERE id = photo_note_id AND user_id = auth.uid())
supabase/schema\supabase_schema_final_secure.sql:723:);
supabase/schema\supabase_schema_final_secure.sql:726:CREATE POLICY "Match players can view match"
supabase/schema\supabase_schema_final_secure.sql:727:ON public.solo_arena_matches FOR SELECT USING (
supabase/schema\supabase_schema_final_secure.sql:728:    auth.uid() = host_user_id OR auth.uid() = guest_user_id OR status = 'waiting'
supabase/schema\supabase_schema_final_secure.sql:729:);
supabase/schema\supabase_schema_final_secure.sql:731:CREATE POLICY "Authenticated users can create match"
supabase/schema\supabase_schema_final_secure.sql:732:ON public.solo_arena_matches FOR INSERT WITH CHECK (auth.uid() = host_user_id);
supabase/schema\supabase_schema_final_secure.sql:734:CREATE POLICY "Players can update their match"
supabase/schema\supabase_schema_final_secure.sql:735:ON public.solo_arena_matches FOR UPDATE USING (
supabase/schema\supabase_schema_final_secure.sql:736:    auth.uid() = host_user_id OR auth.uid() = guest_user_id
supabase/schema\supabase_schema_final_secure.sql:737:);
supabase/schema\supabase_schema_final_secure.sql:740:CREATE POLICY "Users manage their pet inventory"
supabase/schema\supabase_schema_final_secure.sql:741:ON public.user_pet_inventory FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:743:CREATE POLICY "Users view their purchases"
supabase/schema\supabase_schema_final_secure.sql:744:ON public.shop_purchases FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:747:CREATE POLICY "Users view their friend connections"
supabase/schema\supabase_schema_final_secure.sql:748:ON public.friends FOR SELECT USING (auth.uid() = user_id OR auth.uid() = friend_id);
supabase/schema\supabase_schema_final_secure.sql:750:CREATE POLICY "Users manage friend requests"
supabase/schema\supabase_schema_final_secure.sql:751:ON public.friends FOR ALL USING (auth.uid() = user_id OR auth.uid() = friend_id);
supabase/schema\supabase_schema_final_secure.sql:754:CREATE POLICY "Users manage their chat messages"
supabase/schema\supabase_schema_final_secure.sql:755:ON public.chat_messages FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:758:CREATE POLICY "Users view their subscriptions"
supabase/schema\supabase_schema_final_secure.sql:759:ON public.subscriptions
supabase/schema\supabase_schema_final_secure.sql:760:FOR SELECT
supabase/schema\supabase_schema_final_secure.sql:761:TO authenticated
supabase/schema\supabase_schema_final_secure.sql:762:USING ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:764:CREATE POLICY "Users manage their notifications"
supabase/schema\supabase_schema_final_secure.sql:765:ON public.notifications FOR ALL USING (auth.uid() = user_id);
supabase/schema\supabase_schema_final_secure.sql:781:CREATE POLICY "Users read their own photo note media"
supabase/schema\supabase_schema_final_secure.sql:782:ON storage.objects FOR SELECT TO authenticated
supabase/schema\supabase_schema_final_secure.sql:783:USING (
supabase/schema\supabase_schema_final_secure.sql:784:    bucket_id = 'photo_notes'
supabase/schema\supabase_schema_final_secure.sql:785:    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
supabase/schema\supabase_schema_final_secure.sql:786:);
supabase/schema\supabase_schema_final_secure.sql:788:CREATE POLICY "Users upload their own photo note media"
supabase/schema\supabase_schema_final_secure.sql:789:ON storage.objects FOR INSERT TO authenticated
supabase/schema\supabase_schema_final_secure.sql:790:WITH CHECK (
supabase/schema\supabase_schema_final_secure.sql:791:    bucket_id = 'photo_notes'
supabase/schema\supabase_schema_final_secure.sql:792:    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
supabase/schema\supabase_schema_final_secure.sql:793:);
supabase/schema\supabase_schema_final_secure.sql:795:CREATE POLICY "Users update their own photo note media"
supabase/schema\supabase_schema_final_secure.sql:796:ON storage.objects FOR UPDATE TO authenticated
supabase/schema\supabase_schema_final_secure.sql:797:USING (
supabase/schema\supabase_schema_final_secure.sql:798:    bucket_id = 'photo_notes'
supabase/schema\supabase_schema_final_secure.sql:799:    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
supabase/schema\supabase_schema_final_secure.sql:800:)
supabase/schema\supabase_schema_final_secure.sql:801:WITH CHECK (
supabase/schema\supabase_schema_final_secure.sql:802:    bucket_id = 'photo_notes'
supabase/schema\supabase_schema_final_secure.sql:803:    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
supabase/schema\supabase_schema_final_secure.sql:804:);
supabase/schema\supabase_schema_final_secure.sql:806:CREATE POLICY "Users delete their own photo note media"
supabase/schema\supabase_schema_final_secure.sql:807:ON storage.objects FOR DELETE TO authenticated
supabase/schema\supabase_schema_final_secure.sql:808:USING (
supabase/schema\supabase_schema_final_secure.sql:809:    bucket_id = 'photo_notes'
supabase/schema\supabase_schema_final_secure.sql:810:    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
supabase/schema\supabase_schema_final_secure.sql:811:);
supabase/schema\supabase_schema_final_secure.sql:834:REVOKE ALL ON public.library_change_events FROM PUBLIC, anon, authenticated;
supabase/schema\supabase_schema_final_secure.sql:835:GRANT SELECT ON public.library_change_events TO authenticated;
supabase/schema\supabase_schema_final_secure.sql:837:CREATE POLICY "Users read their own library change feed"
supabase/schema\supabase_schema_final_secure.sql:838:ON public.library_change_events FOR SELECT TO authenticated
supabase/schema\supabase_schema_final_secure.sql:839:USING ((SELECT auth.uid()) = user_id);
supabase/schema\supabase_schema_final_secure.sql:895:REVOKE ALL ON FUNCTION public.capture_library_change_event() FROM PUBLIC;
supabase/schema\supabase_schema_final_secure.sql:1004:REVOKE ALL ON FUNCTION public.pull_library_delta(BIGINT, INTEGER)
supabase/schema\supabase_schema_final_secure.sql:1005:FROM PUBLIC, anon;
supabase/schema\supabase_schema_final_secure.sql:1006:GRANT EXECUTE ON FUNCTION public.pull_library_delta(BIGINT, INTEGER)
supabase/schema\supabase_schema_final_secure.sql:1007:TO authenticated;
```

### SQL routine signatures, enum and view definitions, cron and bucket references

```powershell
rg --color never --sort path -n -U -i --no-heading "(?m)^[ \t]*(?:create\s+(?:or\s+replace\s+)?(?:function|procedure)\s+[\s\S]*?\breturns\b[^\n]*|create\s+(?:or\s+replace\s+)?(?:(?:materialized\s+)?view|type)\s+[^;]+;|(?:perform|select)\s+cron\.(?:schedule|unschedule)\b[^;]+;|insert\s+into\s+storage\.buckets\b[^;]+;)" supabase/migrations supabase/schema -g *.sql
```

```text
supabase/migrations\20260725204011_initial_schema.sql:265:insert into storage.buckets (id, name, public)
supabase/migrations\20260725204011_initial_schema.sql:266:values ('photo_notes', 'photo_notes', true)
supabase/migrations\20260725204011_initial_schema.sql:267:on conflict (id) do nothing;
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql:1:create or replace function public.handle_new_user()
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql:2:returns trigger as $$
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:1:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:2:    p_display_name TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:3:    p_username TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:4:    p_age INT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:5:    p_phone TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:6:    p_account_role TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:7:    p_reminder_time TEXT,
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:8:    p_daily_target_words INT
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:9:)
supabase/migrations\20260730091212_complete_onboarding_rpc.sql:10:RETURNS BOOLEAN
supabase/migrations\20260730145012_secure_public_profile_projection.sql:16:CREATE OR REPLACE FUNCTION public.get_public_profiles(profile_ids UUID[] DEFAULT NULL)
supabase/migrations\20260730145012_secure_public_profile_projection.sql:17:RETURNS TABLE (
supabase/migrations\20260730151830_harden_onboarding_security.sql:54:CREATE OR REPLACE FUNCTION private.is_username_available(
supabase/migrations\20260730151830_harden_onboarding_security.sql:55:    p_username TEXT
supabase/migrations\20260730151830_harden_onboarding_security.sql:56:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:57:RETURNS BOOLEAN
supabase/migrations\20260730151830_harden_onboarding_security.sql:91:CREATE OR REPLACE FUNCTION public.is_username_available(
supabase/migrations\20260730151830_harden_onboarding_security.sql:92:    p_username TEXT
supabase/migrations\20260730151830_harden_onboarding_security.sql:93:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:94:RETURNS BOOLEAN
supabase/migrations\20260730151830_harden_onboarding_security.sql:108:CREATE OR REPLACE FUNCTION private.get_public_profiles(
supabase/migrations\20260730151830_harden_onboarding_security.sql:109:    p_profile_ids UUID[] DEFAULT NULL
supabase/migrations\20260730151830_harden_onboarding_security.sql:110:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:111:RETURNS TABLE (
supabase/migrations\20260730151830_harden_onboarding_security.sql:143:CREATE OR REPLACE FUNCTION public.get_public_profiles(
supabase/migrations\20260730151830_harden_onboarding_security.sql:144:    profile_ids UUID[] DEFAULT NULL
supabase/migrations\20260730151830_harden_onboarding_security.sql:145:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:146:RETURNS TABLE (
supabase/migrations\20260730151830_harden_onboarding_security.sql:169:CREATE OR REPLACE FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260730151830_harden_onboarding_security.sql:170:    p_display_name TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:171:    p_username TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:172:    p_age INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:173:    p_phone TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:174:    p_account_role TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:175:    p_reminder_time TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:176:    p_daily_target_words INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:177:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:178:RETURNS BOOLEAN
supabase/migrations\20260730151830_harden_onboarding_security.sql:290:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260730151830_harden_onboarding_security.sql:291:    p_display_name TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:292:    p_username TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:293:    p_age INT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:294:    p_phone TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:295:    p_account_role TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:296:    p_reminder_time TEXT,
supabase/migrations\20260730151830_harden_onboarding_security.sql:297:    p_daily_target_words INT
supabase/migrations\20260730151830_harden_onboarding_security.sql:298:)
supabase/migrations\20260730151830_harden_onboarding_security.sql:299:RETURNS BOOLEAN
supabase/migrations\20260730151830_harden_onboarding_security.sql:335:CREATE OR REPLACE FUNCTION public.handle_new_user()
supabase/migrations\20260730151830_harden_onboarding_security.sql:336:RETURNS TRIGGER
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:3:CREATE OR REPLACE FUNCTION public.check_username_available(p_username TEXT)
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:4:RETURNS BOOLEAN
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:14:CREATE OR REPLACE FUNCTION public.check_phone_available(p_phone TEXT)
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql:15:RETURNS BOOLEAN
supabase/migrations\20260804065808_add_reset_my_onboarding_debug_rpc.sql:4:CREATE OR REPLACE FUNCTION public.reset_my_onboarding()
supabase/migrations\20260804065808_add_reset_my_onboarding_debug_rpc.sql:5:RETURNS void
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:19:CREATE FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:20:  p_display_name text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:21:  p_username text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:22:  p_age integer,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:23:  p_phone text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:24:  p_account_role text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:25:  p_reminder_time text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:26:  p_study_end_time text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:27:  p_daily_target_words integer
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:28:)
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:29:RETURNS boolean
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:137:CREATE FUNCTION public.complete_onboarding(
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:138:  p_display_name text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:139:  p_username text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:140:  p_age integer,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:141:  p_phone text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:142:  p_account_role text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:143:  p_reminder_time text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:144:  p_study_end_time text,
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:145:  p_daily_target_words integer
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:146:)
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql:147:RETURNS boolean
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:1:CREATE OR REPLACE FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:2:  p_display_name text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:3:  p_username text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:4:  p_age integer,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:5:  p_phone text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:6:  p_account_role text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:7:  p_reminder_time text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:8:  p_study_end_time text,
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:9:  p_daily_target_words integer
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:10:)
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql:11:RETURNS boolean
supabase/migrations\20260815141623_add_gemini_model_health.sql:39:CREATE OR REPLACE FUNCTION public.record_gemini_model_health(
supabase/migrations\20260815141623_add_gemini_model_health.sql:40:    p_model_name TEXT,
supabase/migrations\20260815141623_add_gemini_model_health.sql:41:    p_outcome TEXT
supabase/migrations\20260815141623_add_gemini_model_health.sql:42:)
supabase/migrations\20260815141623_add_gemini_model_health.sql:43:RETURNS VOID
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:46:CREATE OR REPLACE FUNCTION public.reserve_ai_scan_request(
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:47:    p_user_id UUID,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:48:    p_client_request_id UUID,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:49:    p_service_tier TEXT
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:50:)
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:51:RETURNS TABLE (
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:185:        PERFORM cron.unschedule(existing_job_id);
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:188:    PERFORM cron.schedule(
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:189:        'purge-ai-scan-result-json-hourly',
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:190:        '17 * * * *',
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:191:        $command$
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:192:            UPDATE public.ai_scan_requests
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:193:            SET result_json = NULL,
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:194:                updated_at = NOW()
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:195:            WHERE result_json IS NOT NULL
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql:196:              AND result_expires_at <= NOW();
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:71:CREATE OR REPLACE FUNCTION public.acquire_gemini_model_attempt(
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:72:    p_model_name TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:73:    p_half_open_lease_seconds INTEGER
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:74:)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:75:RETURNS TABLE (
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:161:CREATE OR REPLACE FUNCTION public.record_gemini_model_outcome(
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:162:    p_model_name TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:163:    p_outcome TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:164:    p_failure_threshold INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:165:    p_cooldown_seconds INTEGER,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:166:    p_probe_token UUID,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:167:    p_quota_kind TEXT
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:168:)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:169:RETURNS VOID
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:319:CREATE OR REPLACE FUNCTION public.record_gemini_model_health(
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:320:    p_model_name TEXT,
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:321:    p_outcome TEXT
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:322:)
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql:323:RETURNS VOID
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:283:insert into storage.buckets (id, name, public)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:284:values ('photo_notes', 'photo_notes', false)
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql:285:on conflict (id) do update set public = false;
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:35:create or replace function public.capture_library_change_event()
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:36:returns trigger
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:132:create or replace function public.pull_library_delta(
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:133:  p_after_sequence bigint default 0,
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:134:  p_limit integer default 100
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:135:)
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql:136:returns jsonb
supabase/migrations\20260914120000_add_chat_language_profiles.sql:18:CREATE FUNCTION private.touch_user_language_profile_updated_at()
supabase/migrations\20260914120000_add_chat_language_profiles.sql:19:RETURNS TRIGGER
supabase/migrations\20260914120000_add_chat_language_profiles.sql:53:CREATE FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:54:    p_display_name TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:55:    p_username TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:56:    p_age INT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:57:    p_phone TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:58:    p_account_role TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:59:    p_reminder_time TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:60:    p_study_end_time TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:61:    p_daily_target_words INT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:62:    p_native_language_code TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:63:    p_learning_language_code TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:64:    p_proficiency_level TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:65:)
supabase/migrations\20260914120000_add_chat_language_profiles.sql:66:RETURNS BOOLEAN
supabase/migrations\20260914120000_add_chat_language_profiles.sql:173:CREATE FUNCTION public.complete_onboarding(
supabase/migrations\20260914120000_add_chat_language_profiles.sql:174:    p_display_name TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:175:    p_username TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:176:    p_age INT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:177:    p_phone TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:178:    p_account_role TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:179:    p_reminder_time TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:180:    p_study_end_time TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:181:    p_daily_target_words INT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:182:    p_native_language_code TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:183:    p_learning_language_code TEXT,
supabase/migrations\20260914120000_add_chat_language_profiles.sql:184:    p_proficiency_level TEXT
supabase/migrations\20260914120000_add_chat_language_profiles.sql:185:)
supabase/migrations\20260914120000_add_chat_language_profiles.sql:186:RETURNS BOOLEAN
supabase/migrations\20260915120000_add_operational_chat_security.sql:4:CREATE FUNCTION private.guard_chat_friend_acceptance()
supabase/migrations\20260915120000_add_operational_chat_security.sql:5:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:114:CREATE FUNCTION private.guard_chat_member()
supabase/migrations\20260915120000_add_operational_chat_security.sql:115:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:131:CREATE FUNCTION private.guard_chat_raw_message()
supabase/migrations\20260915120000_add_operational_chat_security.sql:132:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:151:CREATE FUNCTION private.is_active_chat_member(p_conversation UUID)
supabase/migrations\20260915120000_add_operational_chat_security.sql:152:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:156:CREATE FUNCTION private.can_read_chat_message(p_message UUID)
supabase/migrations\20260915120000_add_operational_chat_security.sql:157:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:162:CREATE FUNCTION private.can_insert_chat_message(p_conversation UUID, p_source TEXT)
supabase/migrations\20260915120000_add_operational_chat_security.sql:163:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:169:CREATE FUNCTION private.can_propose_chat_correction(p_message UUID, p_target TEXT)
supabase/migrations\20260915120000_add_operational_chat_security.sql:170:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:184:CREATE FUNCTION private.open_direct_chat(p_peer UUID)
supabase/migrations\20260915120000_add_operational_chat_security.sql:185:RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:210:CREATE FUNCTION public.open_direct_chat(p_peer_id UUID)
supabase/migrations\20260915120000_add_operational_chat_security.sql:211:RETURNS UUID LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:217:CREATE FUNCTION private.validate_chat_derived_record()
supabase/migrations\20260915120000_add_operational_chat_security.sql:218:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260915120000_add_operational_chat_security.sql:260:CREATE FUNCTION private.touch_chat_conversation()
supabase/migrations\20260915120000_add_operational_chat_security.sql:261:RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:22:CREATE FUNCTION private.complete_onboarding_for_current_user(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:23:  p_display_name text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:24:  p_username text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:25:  p_age integer,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:26:  p_phone text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:27:  p_account_role text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:28:  p_interface_locale text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:29:  p_learning_locale text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:30:  p_reminder_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:31:  p_study_end_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:32:  p_daily_target_words integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:33:)
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:34:RETURNS boolean
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:140:CREATE FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:141:  p_display_name text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:142:  p_username text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:143:  p_age integer,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:144:  p_phone text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:145:  p_account_role text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:146:  p_interface_locale text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:147:  p_learning_locale text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:148:  p_reminder_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:149:  p_study_end_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:150:  p_daily_target_words integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:151:)
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:152:RETURNS boolean
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:171:CREATE FUNCTION public.complete_onboarding(
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:172:  p_display_name text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:173:  p_username text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:174:  p_age integer,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:175:  p_phone text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:176:  p_account_role text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:177:  p_reminder_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:178:  p_study_end_time text,
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:179:  p_daily_target_words integer
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:180:)
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql:181:RETURNS boolean
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:3:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:4:    p_display_name TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:5:    p_username TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:6:    p_age INT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:7:    p_phone TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:8:    p_account_role TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:9:    p_interface_locale TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:10:    p_learning_locale TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:11:    p_reminder_time TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:12:    p_study_end_time TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:13:    p_daily_target_words INT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:14:    p_native_language_code TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:15:    p_learning_language_code TEXT,
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:16:    p_proficiency_level TEXT
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:17:)
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql:18:RETURNS BOOLEAN
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:76:CREATE OR REPLACE FUNCTION private.validate_chat_derived_record()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:77:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:139:CREATE FUNCTION private.guard_chat_translation_mutation()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:140:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:164:CREATE FUNCTION private.enqueue_chat_translation_v1()
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:165:RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:197:CREATE FUNCTION public.claim_chat_translation(p_translator_version TEXT)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:198:RETURNS TABLE (
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:333:CREATE FUNCTION public.complete_chat_translation(
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:334:    p_translation_id UUID,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:335:    p_claim_token UUID,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:336:    p_translated_text TEXT
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:337:)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:338:RETURNS BOOLEAN
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:384:CREATE FUNCTION public.fail_chat_translation(
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:385:    p_translation_id UUID,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:386:    p_claim_token UUID,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:387:    p_error_code TEXT,
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:388:    p_provider_retry_after_seconds INTEGER DEFAULT NULL
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:389:)
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql:390:RETURNS BOOLEAN
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:7:CREATE FUNCTION private.request_chat_translation_worker()
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:8:RETURNS BIGINT
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:57:CREATE FUNCTION private.wake_chat_translation_worker_v1()
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:58:RETURNS TRIGGER
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:94:        PERFORM cron.unschedule(v_existing_job_id);
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:97:    PERFORM cron.schedule(
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:98:        'chat-translation-worker-recovery',
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:99:        '* * * * *',
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql:100:        'SELECT private.request_chat_translation_worker();'
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:39:CREATE FUNCTION private.stamp_chat_correction_updated_at()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:40:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:60:CREATE FUNCTION private.guard_chat_correction_event_mutation()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:61:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:95:CREATE FUNCTION private.audit_chat_correction()
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:96:RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:126:CREATE FUNCTION private.can_read_chat_correction_event(p_correction UUID)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:127:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:146:CREATE FUNCTION public.resolve_chat_correction(
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:147:    p_correction_id UUID,
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:148:    p_decision TEXT
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:149:)
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql:150:RETURNS public.chat_corrections
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:38:CREATE FUNCTION private.can_create_chat_slang_annotation(
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:39:    p_message UUID,
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:40:    p_correction UUID
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:41:)
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:42:RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:65:CREATE FUNCTION private.guard_chat_slang_annotation()
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql:66:RETURNS TRIGGER LANGUAGE plpgsql SET search_path = '' AS $$
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:13:CREATE FUNCTION private.enqueue_chat_translation_v2()
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:14:RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:43:CREATE OR REPLACE FUNCTION public.claim_chat_translation(p_translator_version TEXT)
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:44:RETURNS TABLE (
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:183:CREATE OR REPLACE FUNCTION private.wake_chat_translation_worker_v2()
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql:184:RETURNS TRIGGER
supabase/migrations\20260922120000_add_friend_management_contract.sql:52:CREATE OR REPLACE FUNCTION private.set_friend_server_timestamps()
supabase/migrations\20260922120000_add_friend_management_contract.sql:53:RETURNS TRIGGER
supabase/migrations\20260922120000_add_friend_management_contract.sql:122:CREATE OR REPLACE FUNCTION private.normalize_friend_username(p_value TEXT)
supabase/migrations\20260922120000_add_friend_management_contract.sql:123:RETURNS TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:139:CREATE OR REPLACE FUNCTION private.normalize_friend_email(p_value TEXT)
supabase/migrations\20260922120000_add_friend_management_contract.sql:140:RETURNS TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:157:CREATE OR REPLACE FUNCTION private.normalize_friend_phone(p_value TEXT)
supabase/migrations\20260922120000_add_friend_management_contract.sql:158:RETURNS TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:187:CREATE OR REPLACE FUNCTION private.consume_friend_search_budget(p_user UUID)
supabase/migrations\20260922120000_add_friend_management_contract.sql:188:RETURNS VOID
supabase/migrations\20260922120000_add_friend_management_contract.sql:229:CREATE OR REPLACE FUNCTION private.reset_friend_contact_discovery()
supabase/migrations\20260922120000_add_friend_management_contract.sql:230:RETURNS TRIGGER
supabase/migrations\20260922120000_add_friend_management_contract.sql:282:CREATE OR REPLACE FUNCTION public.get_my_friend_discovery_settings()
supabase/migrations\20260922120000_add_friend_management_contract.sql:283:RETURNS TABLE (
supabase/migrations\20260922120000_add_friend_management_contract.sql:329:CREATE OR REPLACE FUNCTION public.sync_my_verified_friend_phone()
supabase/migrations\20260922120000_add_friend_management_contract.sql:330:RETURNS BOOLEAN
supabase/migrations\20260922120000_add_friend_management_contract.sql:376:CREATE OR REPLACE FUNCTION public.update_my_friend_discovery_settings(
supabase/migrations\20260922120000_add_friend_management_contract.sql:377:    p_discoverable_by_email BOOLEAN,
supabase/migrations\20260922120000_add_friend_management_contract.sql:378:    p_discoverable_by_phone BOOLEAN
supabase/migrations\20260922120000_add_friend_management_contract.sql:379:)
supabase/migrations\20260922120000_add_friend_management_contract.sql:380:RETURNS TABLE (
supabase/migrations\20260922120000_add_friend_management_contract.sql:468:CREATE OR REPLACE FUNCTION public.search_friend(
supabase/migrations\20260922120000_add_friend_management_contract.sql:469:    p_method TEXT,
supabase/migrations\20260922120000_add_friend_management_contract.sql:470:    p_query TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:471:)
supabase/migrations\20260922120000_add_friend_management_contract.sql:472:RETURNS TABLE (
supabase/migrations\20260922120000_add_friend_management_contract.sql:584:CREATE OR REPLACE FUNCTION public.send_friend_request(p_target_user_id UUID)
supabase/migrations\20260922120000_add_friend_management_contract.sql:585:RETURNS TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:644:CREATE OR REPLACE FUNCTION public.respond_friend_request(
supabase/migrations\20260922120000_add_friend_management_contract.sql:645:    p_requester_id UUID,
supabase/migrations\20260922120000_add_friend_management_contract.sql:646:    p_decision TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:647:)
supabase/migrations\20260922120000_add_friend_management_contract.sql:648:RETURNS TEXT
supabase/migrations\20260922120000_add_friend_management_contract.sql:716:CREATE OR REPLACE FUNCTION public.list_friend_requests(
supabase/migrations\20260922120000_add_friend_management_contract.sql:717:    p_direction TEXT,
supabase/migrations\20260922120000_add_friend_management_contract.sql:718:    p_cursor_updated_at TIMESTAMPTZ DEFAULT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:719:    p_cursor_peer_id UUID DEFAULT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:720:    p_limit INTEGER DEFAULT 30
supabase/migrations\20260922120000_add_friend_management_contract.sql:721:)
supabase/migrations\20260922120000_add_friend_management_contract.sql:722:RETURNS TABLE (
supabase/migrations\20260922120000_add_friend_management_contract.sql:787:CREATE OR REPLACE FUNCTION public.list_accepted_friends(
supabase/migrations\20260922120000_add_friend_management_contract.sql:788:    p_cursor_updated_at TIMESTAMPTZ DEFAULT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:789:    p_cursor_peer_id UUID DEFAULT NULL,
supabase/migrations\20260922120000_add_friend_management_contract.sql:790:    p_limit INTEGER DEFAULT 30
supabase/migrations\20260922120000_add_friend_management_contract.sql:791:)
supabase/migrations\20260922120000_add_friend_management_contract.sql:792:RETURNS TABLE (
supabase/migrations\20260922120000_add_friend_management_contract.sql:854:CREATE OR REPLACE FUNCTION public.check_phone_available(p_phone TEXT)
supabase/migrations\20260922120000_add_friend_management_contract.sql:855:RETURNS BOOLEAN
supabase/migrations\20260922120000_add_friend_management_contract.sql:872:CREATE OR REPLACE FUNCTION public.get_public_profiles(profile_ids UUID[] DEFAULT NULL)
supabase/migrations\20260922120000_add_friend_management_contract.sql:873:RETURNS TABLE (
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:5:CREATE OR REPLACE FUNCTION public.get_my_friend_discovery_settings()
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:6:RETURNS TABLE (
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:52:CREATE OR REPLACE FUNCTION public.sync_my_verified_friend_phone()
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:53:RETURNS BOOLEAN
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:99:CREATE OR REPLACE FUNCTION public.update_my_friend_discovery_settings(
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:100:    p_discoverable_by_email BOOLEAN,
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:101:    p_discoverable_by_phone BOOLEAN
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:102:)
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:103:RETURNS TABLE (
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:191:CREATE OR REPLACE FUNCTION public.search_friend(
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:192:    p_method TEXT,
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:193:    p_query TEXT
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:194:)
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql:195:RETURNS TABLE (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:34:CREATE OR REPLACE FUNCTION private.normalize_account_phone(p_value TEXT)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:35:RETURNS TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:186:CREATE OR REPLACE FUNCTION private.record_account_contact_change()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:187:RETURNS TRIGGER
supabase/migrations\20260924120000_add_verified_account_contacts.sql:259:CREATE OR REPLACE FUNCTION public.sync_my_verified_email()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:260:RETURNS BOOLEAN
supabase/migrations\20260924120000_add_verified_account_contacts.sql:294:CREATE OR REPLACE FUNCTION public.sync_my_verified_phone()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:295:RETURNS BOOLEAN
supabase/migrations\20260924120000_add_verified_account_contacts.sql:333:CREATE OR REPLACE FUNCTION public.get_my_account_contact_settings()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:334:RETURNS TABLE (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:373:CREATE OR REPLACE FUNCTION public.update_my_account_contact_visibility(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:374:    p_show_email BOOLEAN,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:375:    p_show_phone BOOLEAN
supabase/migrations\20260924120000_add_verified_account_contacts.sql:376:)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:377:RETURNS TABLE (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:421:CREATE OR REPLACE FUNCTION public.get_accepted_friend_contact(p_friend_id UUID)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:422:RETURNS TABLE (email TEXT, phone TEXT)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:472:CREATE OR REPLACE FUNCTION private.capture_subscription_contacts()
supabase/migrations\20260924120000_add_verified_account_contacts.sql:473:RETURNS TRIGGER
supabase/migrations\20260924120000_add_verified_account_contacts.sql:519:CREATE OR REPLACE FUNCTION public.search_friend(p_method TEXT, p_query TEXT)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:520:RETURNS TABLE (
supabase/migrations\20260924120000_add_verified_account_contacts.sql:590:CREATE OR REPLACE FUNCTION private.complete_verified_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:591:    p_display_name TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:592:    p_username TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:593:    p_age INT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:594:    p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:595:    p_account_role TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:596:    p_interface_locale TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:597:    p_learning_locale TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:598:    p_reminder_time TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:599:    p_study_end_time TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:600:    p_daily_target_words INT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:601:    p_native_language_code TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:602:    p_learning_language_code TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:603:    p_proficiency_level TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:604:)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:605:RETURNS BOOLEAN
supabase/migrations\20260924120000_add_verified_account_contacts.sql:688:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:689:    p_display_name TEXT, p_username TEXT, p_age INT, p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:690:    p_account_role TEXT, p_interface_locale TEXT, p_learning_locale TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:691:    p_reminder_time TEXT, p_study_end_time TEXT, p_daily_target_words INT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:692:    p_native_language_code TEXT, p_learning_language_code TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:693:    p_proficiency_level TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:694:) RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260924120000_add_verified_account_contacts.sql:700:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:701:    p_display_name TEXT, p_username TEXT, p_age INT, p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:702:    p_account_role TEXT, p_interface_locale TEXT, p_learning_locale TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:703:    p_reminder_time TEXT, p_study_end_time TEXT, p_daily_target_words INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:704:) RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260924120000_add_verified_account_contacts.sql:710:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:711:    p_display_name TEXT, p_username TEXT, p_age INT, p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:712:    p_account_role TEXT, p_reminder_time TEXT, p_study_end_time TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:713:    p_daily_target_words INT, p_native_language_code TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:714:    p_learning_language_code TEXT, p_proficiency_level TEXT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:715:) RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260924120000_add_verified_account_contacts.sql:721:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:722:    p_display_name TEXT, p_username TEXT, p_age INT, p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:723:    p_account_role TEXT, p_reminder_time TEXT, p_study_end_time TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:724:    p_daily_target_words INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:725:) RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260924120000_add_verified_account_contacts.sql:731:CREATE OR REPLACE FUNCTION public.complete_onboarding(
supabase/migrations\20260924120000_add_verified_account_contacts.sql:732:    p_display_name TEXT, p_username TEXT, p_age INT, p_phone TEXT,
supabase/migrations\20260924120000_add_verified_account_contacts.sql:733:    p_account_role TEXT, p_reminder_time TEXT, p_daily_target_words INT
supabase/migrations\20260924120000_add_verified_account_contacts.sql:734:) RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
supabase/migrations\20260924120000_add_verified_account_contacts.sql:806:CREATE OR REPLACE FUNCTION public.check_phone_available(p_phone TEXT)
supabase/migrations\20260924120000_add_verified_account_contacts.sql:807:RETURNS BOOLEAN
supabase/migrations\20260928120000_add_daily_mission_contract.sql:4:CREATE OR REPLACE FUNCTION private.is_supported_iana_time_zone(p_name TEXT)
supabase/migrations\20260928120000_add_daily_mission_contract.sql:5:RETURNS BOOLEAN
supabase/migrations\20260928120000_add_daily_mission_contract.sql:53:CREATE OR REPLACE FUNCTION private.reject_daily_mission_update()
supabase/migrations\20260928120000_add_daily_mission_contract.sql:54:RETURNS TRIGGER
supabase/migrations\20260928130000_ensure_daily_mission.sql:25:CREATE OR REPLACE FUNCTION private.ensure_daily_mission_for_current_user(
supabase/migrations\20260928130000_ensure_daily_mission.sql:26:    p_detected_time_zone TEXT,
supabase/migrations\20260928130000_ensure_daily_mission.sql:27:    p_now TIMESTAMPTZ
supabase/migrations\20260928130000_ensure_daily_mission.sql:28:)
supabase/migrations\20260928130000_ensure_daily_mission.sql:29:RETURNS public.daily_missions
supabase/migrations\20260928130000_ensure_daily_mission.sql:109:CREATE OR REPLACE FUNCTION public.ensure_daily_mission(
supabase/migrations\20260928130000_ensure_daily_mission.sql:110:    p_detected_time_zone TEXT DEFAULT NULL
supabase/migrations\20260928130000_ensure_daily_mission.sql:111:)
supabase/migrations\20260928130000_ensure_daily_mission.sql:112:RETURNS public.daily_missions
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:41:create or replace function private.guard_chat_raw_message()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:42:returns trigger language plpgsql set search_path = '' as $$
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:80:create or replace function private.enqueue_chat_translation_v2()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:81:returns trigger language plpgsql security definer set search_path = '' as $$
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:102:create or replace function public.invalidate_my_chat_album_images(
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:103:  p_source_photo_note_id uuid
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:104:)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:105:returns table (object_path text)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:126:create or replace function private.invalidate_chat_album_images_from_photo_note()
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:127:returns trigger language plpgsql security definer set search_path = '' as $$
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:155:insert into storage.buckets (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:156:  id, name, public, file_size_limit, allowed_mime_types
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:157:) values (
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:158:  'chat_album_images', 'chat_album_images', false, 8388608,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:159:  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:160:)
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:161:on conflict (id) do update set
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:162:  public = false,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:163:  file_size_limit = excluded.file_size_limit,
supabase/migrations\20260929132557_add_chat_album_image_shares.sql:164:  allowed_mime_types = excluded.allowed_mime_types;
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:7:create or replace function private.valid_chat_album_image_labels(labels jsonb)
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:8:returns boolean
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:89:create or replace function private.guard_chat_raw_message()
supabase/migrations\20260929143000_add_chat_album_image_labels.sql:90:returns trigger language plpgsql set search_path = '' as $$
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:58:CREATE OR REPLACE FUNCTION private.reject_lesson_receipt_payload_update()
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:59:RETURNS TRIGGER
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:102:CREATE OR REPLACE FUNCTION public.sync_lesson_completion(
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:103:    p_result_id TEXT,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:104:    p_session_id TEXT,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:105:    p_mission_date DATE,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:106:    p_total_items INTEGER,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:107:    p_completed_items INTEGER,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:108:    p_source_revision_hash TEXT,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:109:    p_rule_version TEXT,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:110:    p_normalizer_version TEXT,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:111:    p_evidence JSONB,
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:112:    p_completed_at TIMESTAMPTZ
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:113:)
supabase/migrations\20260930160000_add_lesson_completion_sync.sql:114:RETURNS public.lesson_completion_receipts
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:2:create or replace function private.valid_chat_album_image_labels(labels jsonb)
supabase/migrations\20261001014152_validate_chat_image_payloads.sql:3:returns boolean
supabase/migrations\20261001014515_order_library_change_feed.sql:2:create or replace function public.capture_library_change_event()
supabase/migrations\20261001014515_order_library_change_feed.sql:3:returns trigger
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:3:create or replace function public.invalidate_my_chat_album_images(
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:4:  p_source_photo_note_id uuid
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:5:)
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql:6:returns table (object_path text)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:68:CREATE OR REPLACE FUNCTION private.reject_reward_ledger_mutation()
supabase/migrations\20261004120000_settle_lesson_rewards.sql:69:RETURNS TRIGGER
supabase/migrations\20261004120000_settle_lesson_rewards.sql:109:CREATE OR REPLACE FUNCTION private.daily_lesson_reward_yuzu(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:110:    p_total_items INTEGER,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:111:    p_target_words INTEGER,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:112:    p_timing TEXT
supabase/migrations\20261004120000_settle_lesson_rewards.sql:113:)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:114:RETURNS INTEGER
supabase/migrations\20261004120000_settle_lesson_rewards.sql:136:CREATE OR REPLACE FUNCTION private.recompute_lesson_streak(p_user_id UUID)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:137:RETURNS INTEGER
supabase/migrations\20261004120000_settle_lesson_rewards.sql:173:CREATE OR REPLACE FUNCTION private.refresh_lesson_streak_on_new_mission()
supabase/migrations\20261004120000_settle_lesson_rewards.sql:174:RETURNS TRIGGER
supabase/migrations\20261004120000_settle_lesson_rewards.sql:204:CREATE OR REPLACE FUNCTION private.settle_lesson_completion(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:205:    p_result_id TEXT
supabase/migrations\20261004120000_settle_lesson_rewards.sql:206:)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:207:RETURNS public.lesson_completion_receipts
supabase/migrations\20261004120000_settle_lesson_rewards.sql:328:CREATE OR REPLACE FUNCTION public.sync_lesson_completion(
supabase/migrations\20261004120000_settle_lesson_rewards.sql:329:    p_result_id TEXT,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:330:    p_session_id TEXT,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:331:    p_mission_date DATE,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:332:    p_total_items INTEGER,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:333:    p_completed_items INTEGER,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:334:    p_source_revision_hash TEXT,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:335:    p_rule_version TEXT,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:336:    p_normalizer_version TEXT,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:337:    p_evidence JSONB,
supabase/migrations\20261004120000_settle_lesson_rewards.sql:338:    p_completed_at TIMESTAMPTZ
supabase/migrations\20261004120000_settle_lesson_rewards.sql:339:)
supabase/migrations\20261004120000_settle_lesson_rewards.sql:340:RETURNS public.lesson_completion_receipts
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:3:CREATE OR REPLACE FUNCTION public.list_weekly_yuzu_leaderboard(
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:4:    p_week_start DATE DEFAULT NULL
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:5:)
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql:6:RETURNS TABLE (
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:3:CREATE OR REPLACE FUNCTION public.list_period_yuzu_leaderboard(
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:4:    p_period TEXT, p_day DATE DEFAULT NULL
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:5:)
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql:6:RETURNS TABLE (
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:33:CREATE OR REPLACE FUNCTION private.recompute_lesson_streak(p_user_id UUID)
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:34:RETURNS INTEGER
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:71:CREATE OR REPLACE FUNCTION private.refresh_lesson_streak_on_new_mission()
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:72:RETURNS TRIGGER
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:100:CREATE FUNCTION public.light_streak_flame()
supabase/migrations\20261008130000_add_daily_flame_checkin.sql:101:RETURNS TABLE (user_id UUID, streak_days INTEGER, incremented BOOLEAN, updated_at TIMESTAMPTZ)
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:3:CREATE OR REPLACE FUNCTION public.list_period_yuzu_leaderboard(
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:4:    p_period TEXT, p_day DATE DEFAULT NULL
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:5:)
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql:6:RETURNS TABLE (
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:81:CREATE OR REPLACE FUNCTION private.record_teacher_verification_event()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:82:RETURNS TRIGGER
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:140:CREATE OR REPLACE FUNCTION private.sync_teacher_profile_from_role()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:141:RETURNS TRIGGER
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:172:CREATE OR REPLACE FUNCTION private.is_verified_teacher(p_user_id UUID)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:173:RETURNS BOOLEAN
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:192:CREATE OR REPLACE FUNCTION public.is_current_user_verified_teacher()
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:193:RETURNS BOOLEAN
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:214:CREATE OR REPLACE FUNCTION public.set_teacher_verification(
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:215:    p_teacher_user_id UUID,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:216:    p_status TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:217:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:218:)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:219:RETURNS BOOLEAN
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:297:CREATE OR REPLACE FUNCTION private.complete_verified_onboarding(
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:298:    p_display_name TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:299:    p_username TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:300:    p_age INT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:301:    p_phone TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:302:    p_account_role TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:303:    p_interface_locale TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:304:    p_learning_locale TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:305:    p_reminder_time TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:306:    p_study_end_time TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:307:    p_daily_target_words INT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:308:    p_native_language_code TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:309:    p_learning_language_code TEXT,
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:310:    p_proficiency_level TEXT
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:311:)
supabase/migrations\20261013120000_add_teacher_identity_contract.sql:312:RETURNS BOOLEAN
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:18:CREATE OR REPLACE FUNCTION public.set_teacher_verification(
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:19:    p_teacher_user_id UUID,
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:20:    p_status TEXT,
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:21:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:22:)
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql:23:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:126:CREATE OR REPLACE FUNCTION private.is_learning_group_active_member(
supabase/migrations\20261013140000_add_learning_groups.sql:127:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:128:    p_user_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:129:)
supabase/migrations\20261013140000_add_learning_groups.sql:130:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:145:CREATE OR REPLACE FUNCTION private.is_learning_group_visible_to_user(
supabase/migrations\20261013140000_add_learning_groups.sql:146:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:147:    p_user_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:148:)
supabase/migrations\20261013140000_add_learning_groups.sql:149:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:164:CREATE OR REPLACE FUNCTION private.is_learning_group_owner_member(
supabase/migrations\20261013140000_add_learning_groups.sql:165:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:166:    p_user_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:167:)
supabase/migrations\20261013140000_add_learning_groups.sql:168:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:191:CREATE OR REPLACE FUNCTION private.current_user_can_see_learning_group(
supabase/migrations\20261013140000_add_learning_groups.sql:192:    p_group_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:193:)
supabase/migrations\20261013140000_add_learning_groups.sql:194:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:205:CREATE OR REPLACE FUNCTION private.current_user_is_active_learning_group_member(
supabase/migrations\20261013140000_add_learning_groups.sql:206:    p_group_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:207:)
supabase/migrations\20261013140000_add_learning_groups.sql:208:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:219:CREATE OR REPLACE FUNCTION private.current_user_can_read_learning_group_member(
supabase/migrations\20261013140000_add_learning_groups.sql:220:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:221:    p_row_user_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:222:    p_row_status TEXT
supabase/migrations\20261013140000_add_learning_groups.sql:223:)
supabase/migrations\20261013140000_add_learning_groups.sql:224:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:283:CREATE OR REPLACE FUNCTION public.get_my_learning_group_capabilities()
supabase/migrations\20261013140000_add_learning_groups.sql:284:RETURNS TABLE (
supabase/migrations\20261013140000_add_learning_groups.sql:310:CREATE OR REPLACE FUNCTION public.list_my_learning_groups()
supabase/migrations\20261013140000_add_learning_groups.sql:311:RETURNS TABLE (
supabase/migrations\20261013140000_add_learning_groups.sql:354:CREATE OR REPLACE FUNCTION public.create_learning_group(
supabase/migrations\20261013140000_add_learning_groups.sql:355:    p_title TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:356:    p_description TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:357:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:358:)
supabase/migrations\20261013140000_add_learning_groups.sql:359:RETURNS UUID
supabase/migrations\20261013140000_add_learning_groups.sql:399:CREATE OR REPLACE FUNCTION public.update_learning_group(
supabase/migrations\20261013140000_add_learning_groups.sql:400:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:401:    p_title TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:402:    p_description TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:403:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:404:)
supabase/migrations\20261013140000_add_learning_groups.sql:405:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:443:CREATE OR REPLACE FUNCTION public.archive_learning_group(
supabase/migrations\20261013140000_add_learning_groups.sql:444:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:445:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:446:)
supabase/migrations\20261013140000_add_learning_groups.sql:447:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:485:CREATE OR REPLACE FUNCTION public.rotate_learning_group_invite(
supabase/migrations\20261013140000_add_learning_groups.sql:486:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:487:    p_expires_at TIMESTAMPTZ,
supabase/migrations\20261013140000_add_learning_groups.sql:488:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:489:)
supabase/migrations\20261013140000_add_learning_groups.sql:490:RETURNS TEXT
supabase/migrations\20261013140000_add_learning_groups.sql:537:CREATE OR REPLACE FUNCTION public.revoke_learning_group_invite(
supabase/migrations\20261013140000_add_learning_groups.sql:538:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:539:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:540:)
supabase/migrations\20261013140000_add_learning_groups.sql:541:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:574:CREATE OR REPLACE FUNCTION public.request_learning_group_join(
supabase/migrations\20261013140000_add_learning_groups.sql:575:    p_invite_token TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:576:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:577:)
supabase/migrations\20261013140000_add_learning_groups.sql:578:RETURNS UUID
supabase/migrations\20261013140000_add_learning_groups.sql:666:CREATE OR REPLACE FUNCTION public.respond_learning_group_join(
supabase/migrations\20261013140000_add_learning_groups.sql:667:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:668:    p_student_user_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:669:    p_decision TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:670:    p_request_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:671:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261013140000_add_learning_groups.sql:672:)
supabase/migrations\20261013140000_add_learning_groups.sql:673:RETURNS TEXT
supabase/migrations\20261013140000_add_learning_groups.sql:732:CREATE OR REPLACE FUNCTION public.set_learning_group_member_mute(
supabase/migrations\20261013140000_add_learning_groups.sql:733:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:734:    p_student_user_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:735:    p_is_muted BOOLEAN,
supabase/migrations\20261013140000_add_learning_groups.sql:736:    p_request_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:737:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261013140000_add_learning_groups.sql:738:)
supabase/migrations\20261013140000_add_learning_groups.sql:739:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:782:CREATE OR REPLACE FUNCTION public.remove_learning_group_member(
supabase/migrations\20261013140000_add_learning_groups.sql:783:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:784:    p_student_user_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:785:    p_request_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:786:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261013140000_add_learning_groups.sql:787:)
supabase/migrations\20261013140000_add_learning_groups.sql:788:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:831:CREATE OR REPLACE FUNCTION public.leave_learning_group(
supabase/migrations\20261013140000_add_learning_groups.sql:832:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:833:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:834:)
supabase/migrations\20261013140000_add_learning_groups.sql:835:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:868:CREATE OR REPLACE FUNCTION public.list_learning_group_members(p_group_id UUID)
supabase/migrations\20261013140000_add_learning_groups.sql:869:RETURNS TABLE (
supabase/migrations\20261013140000_add_learning_groups.sql:913:CREATE OR REPLACE FUNCTION public.create_learning_group_announcement(
supabase/migrations\20261013140000_add_learning_groups.sql:914:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:915:    p_body TEXT,
supabase/migrations\20261013140000_add_learning_groups.sql:916:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:917:)
supabase/migrations\20261013140000_add_learning_groups.sql:918:RETURNS UUID
supabase/migrations\20261013140000_add_learning_groups.sql:955:CREATE OR REPLACE FUNCTION public.set_learning_group_announcement_pinned(
supabase/migrations\20261013140000_add_learning_groups.sql:956:    p_group_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:957:    p_announcement_id UUID,
supabase/migrations\20261013140000_add_learning_groups.sql:958:    p_is_pinned BOOLEAN,
supabase/migrations\20261013140000_add_learning_groups.sql:959:    p_request_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:960:)
supabase/migrations\20261013140000_add_learning_groups.sql:961:RETURNS BOOLEAN
supabase/migrations\20261013140000_add_learning_groups.sql:1002:CREATE OR REPLACE FUNCTION public.list_learning_group_announcements(
supabase/migrations\20261013140000_add_learning_groups.sql:1003:    p_group_id UUID
supabase/migrations\20261013140000_add_learning_groups.sql:1004:)
supabase/migrations\20261013140000_add_learning_groups.sql:1005:RETURNS TABLE (
supabase/migrations\20261017120000_add_learning_group_chat.sql:29:CREATE OR REPLACE FUNCTION private.guard_chat_member()
supabase/migrations\20261017120000_add_learning_group_chat.sql:30:RETURNS TRIGGER
supabase/migrations\20261017120000_add_learning_group_chat.sql:88:CREATE FUNCTION private.create_learning_group_chat()
supabase/migrations\20261017120000_add_learning_group_chat.sql:89:RETURNS TRIGGER
supabase/migrations\20261017120000_add_learning_group_chat.sql:107:CREATE FUNCTION private.sync_learning_group_chat_member()
supabase/migrations\20261017120000_add_learning_group_chat.sql:108:RETURNS TRIGGER
supabase/migrations\20261017120000_add_learning_group_chat.sql:154:CREATE OR REPLACE FUNCTION private.is_active_chat_member(p_conversation UUID)
supabase/migrations\20261017120000_add_learning_group_chat.sql:155:RETURNS BOOLEAN
supabase/migrations\20261017120000_add_learning_group_chat.sql:182:CREATE OR REPLACE FUNCTION private.can_insert_chat_message(
supabase/migrations\20261017120000_add_learning_group_chat.sql:183:    p_conversation UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:184:    p_source TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:185:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:186:RETURNS BOOLEAN
supabase/migrations\20261017120000_add_learning_group_chat.sql:222:CREATE OR REPLACE FUNCTION private.can_propose_chat_correction(
supabase/migrations\20261017120000_add_learning_group_chat.sql:223:    p_message UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:224:    p_target TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:225:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:226:RETURNS BOOLEAN
supabase/migrations\20261017120000_add_learning_group_chat.sql:247:CREATE OR REPLACE FUNCTION public.claim_chat_translation(
supabase/migrations\20261017120000_add_learning_group_chat.sql:248:    p_translator_version TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:249:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:250:RETURNS TABLE (
supabase/migrations\20261017120000_add_learning_group_chat.sql:383:CREATE OR REPLACE FUNCTION private.can_create_chat_slang_annotation(
supabase/migrations\20261017120000_add_learning_group_chat.sql:384:    p_message UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:385:    p_correction UUID
supabase/migrations\20261017120000_add_learning_group_chat.sql:386:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:387:RETURNS BOOLEAN
supabase/migrations\20261017120000_add_learning_group_chat.sql:413:CREATE FUNCTION private.guard_direct_chat_learning_feature()
supabase/migrations\20261017120000_add_learning_group_chat.sql:414:RETURNS TRIGGER
supabase/migrations\20261017120000_add_learning_group_chat.sql:440:CREATE OR REPLACE FUNCTION public.resolve_chat_correction(
supabase/migrations\20261017120000_add_learning_group_chat.sql:441:    p_correction_id UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:442:    p_decision TEXT
supabase/migrations\20261017120000_add_learning_group_chat.sql:443:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:444:RETURNS public.chat_corrections
supabase/migrations\20261017120000_add_learning_group_chat.sql:530:CREATE FUNCTION public.moderate_learning_group_message(
supabase/migrations\20261017120000_add_learning_group_chat.sql:531:    p_group_id UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:532:    p_message_id UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:533:    p_visibility TEXT,
supabase/migrations\20261017120000_add_learning_group_chat.sql:534:    p_request_id UUID,
supabase/migrations\20261017120000_add_learning_group_chat.sql:535:    p_reason_code TEXT DEFAULT NULL
supabase/migrations\20261017120000_add_learning_group_chat.sql:536:)
supabase/migrations\20261017120000_add_learning_group_chat.sql:537:RETURNS BOOLEAN
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:3:CREATE FUNCTION public.get_learning_group_invite_status(p_group_id UUID)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:4:RETURNS TABLE (
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:45:CREATE FUNCTION public.list_learning_group_moderation_events(
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:46:    p_group_id UUID,
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:47:    p_limit INTEGER DEFAULT 100
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:48:)
supabase/migrations\20261020120000_add_learning_group_management_reads.sql:49:RETURNS TABLE (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:81:CREATE FUNCTION private.project_learning_group_vocabulary_receipt(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:82:    p_group_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:83:    p_user_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:84:    p_receipt_id TEXT
supabase/migrations\20261020130000_add_learning_group_assignments.sql:85:)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:86:RETURNS INTEGER
supabase/migrations\20261020130000_add_learning_group_assignments.sql:163:CREATE FUNCTION private.project_new_lesson_receipt_to_learning_groups()
supabase/migrations\20261020130000_add_learning_group_assignments.sql:164:RETURNS TRIGGER
supabase/migrations\20261020130000_add_learning_group_assignments.sql:192:CREATE FUNCTION private.revoke_learning_group_vocabulary_on_membership_end()
supabase/migrations\20261020130000_add_learning_group_assignments.sql:193:RETURNS TRIGGER
supabase/migrations\20261020130000_add_learning_group_assignments.sql:219:CREATE FUNCTION public.set_learning_group_vocabulary_sharing(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:220:    p_group_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:221:    p_enabled BOOLEAN
supabase/migrations\20261020130000_add_learning_group_assignments.sql:222:)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:223:RETURNS BOOLEAN
supabase/migrations\20261020130000_add_learning_group_assignments.sql:280:CREATE FUNCTION public.create_learning_group_system_task(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:281:    p_group_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:282:    p_title TEXT,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:283:    p_target_word_count INTEGER,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:284:    p_due_at TIMESTAMPTZ,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:285:    p_request_id UUID
supabase/migrations\20261020130000_add_learning_group_assignments.sql:286:)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:287:RETURNS UUID
supabase/migrations\20261020130000_add_learning_group_assignments.sql:341:CREATE FUNCTION public.get_my_learning_group_vocabulary_sharing(p_group_id UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:342:RETURNS BOOLEAN
supabase/migrations\20261020130000_add_learning_group_assignments.sql:367:CREATE FUNCTION public.close_learning_group_system_task(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:368:    p_group_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:369:    p_task_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:370:    p_request_id UUID
supabase/migrations\20261020130000_add_learning_group_assignments.sql:371:)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:372:RETURNS BOOLEAN
supabase/migrations\20261020130000_add_learning_group_assignments.sql:410:CREATE FUNCTION public.list_learning_group_system_tasks(p_group_id UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:411:RETURNS TABLE (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:485:CREATE FUNCTION public.list_learning_group_learning_overview(p_group_id UUID)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:486:RETURNS TABLE (
supabase/migrations\20261020130000_add_learning_group_assignments.sql:550:CREATE FUNCTION public.list_learning_group_student_vocabulary(
supabase/migrations\20261020130000_add_learning_group_assignments.sql:551:    p_group_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:552:    p_student_user_id UUID,
supabase/migrations\20261020130000_add_learning_group_assignments.sql:553:    p_limit INTEGER DEFAULT 200
supabase/migrations\20261020130000_add_learning_group_assignments.sql:554:)
supabase/migrations\20261020130000_add_learning_group_assignments.sql:555:RETURNS TABLE (
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:11:CREATE FUNCTION private.enqueue_chat_translation_v3()
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:12:RETURNS TRIGGER
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:48:CREATE OR REPLACE FUNCTION public.claim_chat_translation(
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:49:    p_translator_version TEXT
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:50:)
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:51:RETURNS TABLE (
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:188:CREATE FUNCTION private.wake_chat_translation_worker_v3()
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql:189:RETURNS TRIGGER
supabase/migrations\20261021120000_add_social_group_chat.sql:52:CREATE OR REPLACE FUNCTION private.guard_chat_member()
supabase/migrations\20261021120000_add_social_group_chat.sql:53:RETURNS TRIGGER
supabase/migrations\20261021120000_add_social_group_chat.sql:118:CREATE OR REPLACE FUNCTION private.is_active_chat_member(p_conversation UUID)
supabase/migrations\20261021120000_add_social_group_chat.sql:119:RETURNS BOOLEAN
supabase/migrations\20261021120000_add_social_group_chat.sql:152:CREATE OR REPLACE FUNCTION private.can_insert_chat_message(
supabase/migrations\20261021120000_add_social_group_chat.sql:153:    p_conversation UUID,
supabase/migrations\20261021120000_add_social_group_chat.sql:154:    p_source TEXT
supabase/migrations\20261021120000_add_social_group_chat.sql:155:)
supabase/migrations\20261021120000_add_social_group_chat.sql:156:RETURNS BOOLEAN
supabase/migrations\20261021120000_add_social_group_chat.sql:197:CREATE FUNCTION public.create_social_chat_group(
supabase/migrations\20261021120000_add_social_group_chat.sql:198:    p_title TEXT,
supabase/migrations\20261021120000_add_social_group_chat.sql:199:    p_member_ids UUID[],
supabase/migrations\20261021120000_add_social_group_chat.sql:200:    p_request_id UUID
supabase/migrations\20261021120000_add_social_group_chat.sql:201:)
supabase/migrations\20261021120000_add_social_group_chat.sql:202:RETURNS UUID
supabase/migrations\20261021120000_add_social_group_chat.sql:307:CREATE FUNCTION public.list_my_social_chat_groups()
supabase/migrations\20261021120000_add_social_group_chat.sql:308:RETURNS TABLE (
supabase/migrations\20261021120000_add_social_group_chat.sql:341:CREATE OR REPLACE FUNCTION public.claim_chat_translation(
supabase/migrations\20261021120000_add_social_group_chat.sql:342:    p_translator_version TEXT
supabase/migrations\20261021120000_add_social_group_chat.sql:343:)
supabase/migrations\20261021120000_add_social_group_chat.sql:344:RETURNS TABLE (
supabase/migrations\20261022120000_complete_social_group_beta.sql:61:CREATE OR REPLACE FUNCTION private.can_insert_chat_message(
supabase/migrations\20261022120000_complete_social_group_beta.sql:62:    p_conversation UUID,
supabase/migrations\20261022120000_complete_social_group_beta.sql:63:    p_source TEXT
supabase/migrations\20261022120000_complete_social_group_beta.sql:64:)
supabase/migrations\20261022120000_complete_social_group_beta.sql:65:RETURNS BOOLEAN
supabase/migrations\20261022120000_complete_social_group_beta.sql:107:CREATE OR REPLACE FUNCTION public.create_social_chat_group(
supabase/migrations\20261022120000_complete_social_group_beta.sql:108:    p_title TEXT,
supabase/migrations\20261022120000_complete_social_group_beta.sql:109:    p_member_ids UUID[],
supabase/migrations\20261022120000_complete_social_group_beta.sql:110:    p_request_id UUID
supabase/migrations\20261022120000_complete_social_group_beta.sql:111:)
supabase/migrations\20261022120000_complete_social_group_beta.sql:112:RETURNS UUID
supabase/migrations\20261022120000_complete_social_group_beta.sql:219:CREATE FUNCTION public.list_my_social_chat_groups()
supabase/migrations\20261022120000_complete_social_group_beta.sql:220:RETURNS TABLE (
supabase/migrations\20261022120000_complete_social_group_beta.sql:254:CREATE FUNCTION public.list_social_chat_group_members(
supabase/migrations\20261022120000_complete_social_group_beta.sql:255:    p_conversation_ids UUID[]
supabase/migrations\20261022120000_complete_social_group_beta.sql:256:)
supabase/migrations\20261022120000_complete_social_group_beta.sql:257:RETURNS TABLE (
supabase/migrations\20261022120000_complete_social_group_beta.sql:310:CREATE FUNCTION public.rename_social_chat_group(
supabase/migrations\20261022120000_complete_social_group_beta.sql:311:    p_conversation_id UUID,
supabase/migrations\20261022120000_complete_social_group_beta.sql:312:    p_title TEXT
supabase/migrations\20261022120000_complete_social_group_beta.sql:313:)
supabase/migrations\20261022120000_complete_social_group_beta.sql:314:RETURNS UUID
supabase/migrations\20261022120000_complete_social_group_beta.sql:357:CREATE FUNCTION public.close_social_chat_group(p_conversation_id UUID)
supabase/migrations\20261022120000_complete_social_group_beta.sql:358:RETURNS UUID
supabase/migrations\20261022120000_complete_social_group_beta.sql:393:CREATE FUNCTION public.leave_social_chat_group(p_conversation_id UUID)
supabase/migrations\20261022120000_complete_social_group_beta.sql:394:RETURNS UUID
supabase/schema\supabase_schema_final_secure.sql:233:CREATE OR REPLACE FUNCTION public.reserve_ai_scan_request(
supabase/schema\supabase_schema_final_secure.sql:234:    p_user_id UUID,
supabase/schema\supabase_schema_final_secure.sql:235:    p_client_request_id UUID,
supabase/schema\supabase_schema_final_secure.sql:236:    p_service_tier TEXT
supabase/schema\supabase_schema_final_secure.sql:237:)
supabase/schema\supabase_schema_final_secure.sql:238:RETURNS TABLE (
supabase/schema\supabase_schema_final_secure.sql:340:        PERFORM cron.unschedule(existing_job_id);
supabase/schema\supabase_schema_final_secure.sql:342:    PERFORM cron.schedule(
supabase/schema\supabase_schema_final_secure.sql:343:        'purge-ai-scan-result-json-hourly',
supabase/schema\supabase_schema_final_secure.sql:344:        '17 * * * *',
supabase/schema\supabase_schema_final_secure.sql:345:        $command$
supabase/schema\supabase_schema_final_secure.sql:346:            UPDATE public.ai_scan_requests
supabase/schema\supabase_schema_final_secure.sql:347:            SET result_json = NULL, updated_at = NOW()
supabase/schema\supabase_schema_final_secure.sql:348:            WHERE result_json IS NOT NULL
supabase/schema\supabase_schema_final_secure.sql:349:              AND result_expires_at <= NOW();
supabase/schema\supabase_schema_final_secure.sql:558:CREATE OR REPLACE FUNCTION private.touch_user_language_profile_updated_at()
supabase/schema\supabase_schema_final_secure.sql:559:RETURNS TRIGGER
supabase/schema\supabase_schema_final_secure.sql:777:INSERT INTO storage.buckets (id, name, public)
supabase/schema\supabase_schema_final_secure.sql:778:VALUES ('photo_notes', 'photo_notes', false)
supabase/schema\supabase_schema_final_secure.sql:779:ON CONFLICT (id) DO UPDATE SET public = false;
supabase/schema\supabase_schema_final_secure.sql:841:CREATE OR REPLACE FUNCTION public.capture_library_change_event()
supabase/schema\supabase_schema_final_secure.sql:842:RETURNS TRIGGER
supabase/schema\supabase_schema_final_secure.sql:913:CREATE OR REPLACE FUNCTION public.pull_library_delta(
supabase/schema\supabase_schema_final_secure.sql:914:    p_after_sequence BIGINT DEFAULT 0,
supabase/schema\supabase_schema_final_secure.sql:915:    p_limit INTEGER DEFAULT 100
supabase/schema\supabase_schema_final_secure.sql:916:)
supabase/schema\supabase_schema_final_secure.sql:917:RETURNS JSONB
```

### SQL source file history

```powershell
rg --files --sort path supabase/migrations supabase/schema -g *.sql
```

```text
supabase/migrations\20260725204011_initial_schema.sql
supabase/migrations\20260729065229_add_auto_create_public_user_trigger.sql
supabase/migrations\20260729065255_restrict_photo_notes_bucket_listing.sql
supabase/migrations\20260729074440_harden_users_arena_and_photo_notes_rls.sql
supabase/migrations\20260730074054_add_onboarding_fields_to_users.sql
supabase/migrations\20260730074241_add_onboarding_fields_to_users.sql
supabase/migrations\20260730091212_complete_onboarding_rpc.sql
supabase/migrations\20260730145012_secure_public_profile_projection.sql
supabase/migrations\20260730151830_harden_onboarding_security.sql
supabase/migrations\20260801070841_clear_duplicate_test_phone_and_add_unique.sql
supabase/migrations\20260801072258_add_username_phone_availability_rpc.sql
supabase/migrations\20260804065808_add_reset_my_onboarding_debug_rpc.sql
supabase/migrations\20260806080704_add_study_end_time_and_update_onboarding_rpc.sql
supabase/migrations\20260806081825_allow_overnight_study_time_range.sql
supabase/migrations\20260815141623_add_gemini_model_health.sql
supabase/migrations\20260827203358_harden_subscription_entitlements.sql
supabase/migrations\20260828173421_add_ai_scan_request_ledger.sql
supabase/migrations\20260828174457_restrict_ai_scan_ledger_service_role.sql
supabase/migrations\20260829152311_add_gemini_model_circuit_breaker.sql
supabase/migrations\20260903120000_add_library_cloud_storage_contract.sql
supabase/migrations\20260910120000_add_library_cloud_pull_feed.sql
supabase/migrations\20260914120000_add_chat_language_profiles.sql
supabase/migrations\20260915120000_add_operational_chat_security.sql
supabase/migrations\20260916120000_add_onboarding_language_preferences.sql
supabase/migrations\20260917120000_merge_onboarding_language_contracts.sql
supabase/migrations\20260918120000_add_chat_translation_queue_claim.sql
supabase/migrations\20260918125000_enable_chat_translation_wakeup_extensions.sql
supabase/migrations\20260918130000_add_chat_translation_worker_wakeup.sql
supabase/migrations\20260920120000_add_chat_correction_resolution_audit.sql
supabase/migrations\20260920130000_add_chat_manual_span_annotations.sql
supabase/migrations\20260921120000_add_vilao_chat_translation_v2.sql
supabase/migrations\20260922120000_add_friend_management_contract.sql
supabase/migrations\20260923120000_accept_supabase_auth_phone_format.sql
supabase/migrations\20260924120000_add_verified_account_contacts.sql
supabase/migrations\20260928120000_add_daily_mission_contract.sql
supabase/migrations\20260928130000_ensure_daily_mission.sql
supabase/migrations\20260928140000_enable_users_realtime.sql
supabase/migrations\20260929132557_add_chat_album_image_shares.sql
supabase/migrations\20260929143000_add_chat_album_image_labels.sql
supabase/migrations\20260930130000_restore_chat_label_validator_execute.sql
supabase/migrations\20260930160000_add_lesson_completion_sync.sql
supabase/migrations\20261001014150_harden_friend_client_writes.sql
supabase/migrations\20261001014152_validate_chat_image_payloads.sql
supabase/migrations\20261001014515_order_library_change_feed.sql
supabase/migrations\20261001014725_retry_chat_image_cleanup.sql
supabase/migrations\20261004120000_settle_lesson_rewards.sql
supabase/migrations\20261004130000_add_weekly_yuzu_leaderboard.sql
supabase/migrations\20261008120000_add_period_yuzu_leaderboard.sql
supabase/migrations\20261008130000_add_daily_flame_checkin.sql
supabase/migrations\20261008173000_rank_wallet_and_earned_coins.sql
supabase/migrations\20261013120000_add_teacher_identity_contract.sql
supabase/migrations\20261013130000_harden_teacher_verification_service_auth.sql
supabase/migrations\20261013140000_add_learning_groups.sql
supabase/migrations\20261017120000_add_learning_group_chat.sql
supabase/migrations\20261020120000_add_learning_group_management_reads.sql
supabase/migrations\20261020130000_add_learning_group_assignments.sql
supabase/migrations\20261021110000_add_gemini_chat_translation_v3.sql
supabase/migrations\20261021120000_add_social_group_chat.sql
supabase/migrations\20261022120000_complete_social_group_beta.sql
supabase/schema\supabase_schema_final_secure.sql
```

### Dart data access, table constants and row codecs

```powershell
rg --color never -n -U --no-heading \.from\((?:'[^']+'|_[A-Za-z]\w*|bucketName)\)|\.rpc\(\s*'[^']+'|onPostgresChanges\(|(?:[Tt]able|ucketName)\s*=\s*'[^']+'|\.fromRemote\(|\w+From(?:Remote|Rpc|Cloud)\( lib -g *.dart
```

```text
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:11:  static const String _notificationsTable = 'notifications';
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:16:        .from(_notificationsTable)
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:27:        .from(_notificationsTable)
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:35:        .from(_notificationsTable)
lib\features\language_profile\data\language_profile_repository.dart:21:        .from('user_language_profiles')
lib\features\language_profile\data\language_profile_repository.dart:38:    await _client.from('user_language_profiles').upsert(
lib\features\groups\domain\group_models.dart:81:  factory GroupCapabilities.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:127:  factory LearningGroupSummary.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:184:  factory LearningGroupMember.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:245:  factory LearningGroupAnnouncement.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:317:  factory LearningGroupInviteStatus.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:380:  factory LearningGroupModerationEvent.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:483:  factory LearningGroupSystemTask.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:562:  factory LearningGroupStudentOverview.fromRemote(Map<String, dynamic> row) {
lib\features\groups\domain\group_models.dart:615:  factory LearningGroupSharedVocabulary.fromRemote(Map<String, dynamic> row) {
lib\core\entitlements\entitlement_provider.dart:87:      .from('subscriptions')
lib\features\chat\presentation\operational_chat_provider.dart:385:    final response = await client.rpc('get_public_profiles', params: {
lib\features\chat\presentation\operational_chat_provider.dart:396:          ChatPeerProfile.fromRemote(Map<String, dynamic>.from(value));
lib\features\chat\presentation\operational_chat_provider.dart:480:          .from('friends')
lib\core\services\supabase_service.dart:48:      await client.from('vocabularies').select().limit(1);
lib\features\library\presentation\screens\storage_album_detail.dart:1078:                  ? () => _restoreFromCloud(restoreService)
lib\features\library\presentation\screens\storage_album_detail.dart:1111:  Future<void> _restoreFromCloud(
lib\features\groups\data\groups_supabase_gateway.dart:68:          await _client.rpc('get_my_learning_group_capabilities'),
lib\features\groups\data\groups_supabase_gateway.dart:73:        return GroupCapabilities.fromRemote(rows.single);
lib\features\groups\data\groups_supabase_gateway.dart:78:        final rows = _rows(await _client.rpc('list_my_learning_groups'));
lib\features\groups\data\groups_supabase_gateway.dart:104:      final value = await _client.rpc('create_learning_group', params: {
lib\features\groups\data\groups_supabase_gateway.dart:130:      final value = await _client.rpc('request_learning_group_join', params: {
lib\features\groups\data\groups_supabase_gateway.dart:151:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:152:        'list_learning_group_members',
lib\features\groups\data\groups_supabase_gateway.dart:167:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:168:        'list_learning_group_announcements',
lib\features\groups\data\groups_supabase_gateway.dart:183:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:184:        'get_learning_group_invite_status',
lib\features\groups\data\groups_supabase_gateway.dart:190:      return LearningGroupInviteStatus.fromRemote(rows.single);
lib\features\groups\data\groups_supabase_gateway.dart:207:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:208:        'list_learning_group_moderation_events',
lib\features\groups\data\groups_supabase_gateway.dart:223:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:224:        'list_learning_group_system_tasks',
lib\features\groups\data\groups_supabase_gateway.dart:253:        final value = await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:254:          'set_learning_group_vocabulary_sharing',
lib\features\groups\data\groups_supabase_gateway.dart:286:      final value = await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:287:        'create_learning_group_system_task',
lib\features\groups\data\groups_supabase_gateway.dart:321:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:322:        'list_learning_group_learning_overview',
lib\features\groups\data\groups_supabase_gateway.dart:346:      final rows = _rows(await _client.rpc(
lib\features\groups\data\groups_supabase_gateway.dart:347:        'list_learning_group_student_vocabulary',
lib\features\groups\data\groups_supabase_gateway.dart:506:          .from('chat_conversations')
lib\features\groups\data\groups_supabase_gateway.dart:599:        channel.onPostgresChanges(
lib\core\services\storage_service.dart:13:  static const String bucketName = 'photo_notes';
lib\core\services\storage_service.dart:14:  static const String _photoNotesTable = 'photo_notes';
lib\core\services\storage_service.dart:68:      await _supabaseClient.storage.from(bucketName).upload(
lib\core\services\storage_service.dart:101:        .from(bucketName)
lib\core\services\storage_service.dart:115:        .from(_photoNotesTable)
lib\core\services\storage_service.dart:133:        .from(_photoNotesTable)
lib\features\chat\domain\operational_chat.dart:370:  factory SocialChatMember.fromRemote(Map<String, dynamic> row) {
lib\features\chat\domain\operational_chat.dart:379:      profile: ChatPeerProfile.fromRemote({...row, 'id': userId}),
lib\features\chat\domain\operational_chat.dart:408:  factory ChatPeerProfile.fromRemote(Map<String, dynamic> row) {
lib\features\chat\domain\operational_chat.dart:486:  factory OperationalChatMessage.fromRemote(Map<String, dynamic> row) {
lib\features\chat\domain\operational_chat.dart:723:  factory OperationalChatCorrection.fromRemote(Map<String, dynamic> row) {
lib\features\chat\domain\operational_chat.dart:854:  factory OperationalChatAnnotation.fromRemote(Map<String, dynamic> row) {
lib\features\chat\domain\operational_chat.dart:978:  factory OperationalChatTranslation.fromRemote(Map<String, dynamic> row) {
lib\features\mini_games\data\remote\supabase_lesson_completion_sync_gateway.dart:25:      final response = await _client.rpc(
lib\features\mini_games\data\remote\supabase_lesson_completion_sync_gateway.dart:26:        'sync_lesson_completion',
lib\features\friends\presentation\providers\friend_contact_provider.dart:14:    final response = await client.rpc(
lib\features\friends\presentation\providers\friend_contact_provider.dart:15:      'get_accepted_friend_contact',
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:12:  static const String _matchesTable = 'solo_arena_matches';
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:20:        .from(_matchesTable)
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:43:    await _supabaseClient.from(_matchesTable).update({
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:57:    await _supabaseClient.from(_matchesTable).update({
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:67:    await _supabaseClient.from(_matchesTable).update({
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:80:        .from(_matchesTable)
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:93:        .onPostgresChanges(
lib\features\chat\data\operational_chat_supabase_gateway.dart:140:        await _client.storage.from('chat_album_images').uploadBinary(
lib\features\chat\data\operational_chat_supabase_gateway.dart:153:            .from('chat_operational_messages')
lib\features\chat\data\operational_chat_supabase_gateway.dart:162:            .from('chat_operational_messages')
lib\features\chat\data\operational_chat_supabase_gateway.dart:171:      final ack = OperationalChatMessage.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:186:          _client.storage.from('chat_album_images').download(image.objectPath),
lib\features\chat\data\operational_chat_supabase_gateway.dart:194:      final response = await _client.rpc(
lib\features\chat\data\operational_chat_supabase_gateway.dart:195:        'invalidate_my_chat_album_images',
lib\features\chat\data\operational_chat_supabase_gateway.dart:214:        await _client.storage.from('chat_album_images').remove(paths);
lib\features\chat\data\operational_chat_supabase_gateway.dart:322:          await _client.rpc('open_direct_chat', params: {'p_peer_id': peerId});
lib\features\chat\data\operational_chat_supabase_gateway.dart:328:          .from('chat_conversations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:359:      final id = await _client.rpc('create_social_chat_group', params: {
lib\features\chat\data\operational_chat_supabase_gateway.dart:371:            .from('chat_conversations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:390:          .from('chat_conversations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:407:    final result = await _request(() => _client.rpc(
lib\features\chat\data\operational_chat_supabase_gateway.dart:408:          'rename_social_chat_group',
lib\features\chat\data\operational_chat_supabase_gateway.dart:423:    final result = await _request(() => _client.rpc(
lib\features\chat\data\operational_chat_supabase_gateway.dart:424:          'close_social_chat_group',
lib\features\chat\data\operational_chat_supabase_gateway.dart:436:    final result = await _request(() => _client.rpc(
lib\features\chat\data\operational_chat_supabase_gateway.dart:437:          'leave_social_chat_group',
lib\features\chat\data\operational_chat_supabase_gateway.dart:454:    final response = await _request(() => _client.rpc(
lib\features\chat\data\operational_chat_supabase_gateway.dart:455:          'list_social_chat_group_members',
lib\features\chat\data\operational_chat_supabase_gateway.dart:468:          SocialChatMember.fromRemote(Map<String, dynamic>.from(value));
lib\features\chat\data\operational_chat_supabase_gateway.dart:484:          _client.from('chat_conversations').select(_conversationColumns);
lib\features\chat\data\operational_chat_supabase_gateway.dart:496:          await _request(() => _client.rpc('list_my_learning_groups'));
lib\features\chat\data\operational_chat_supabase_gateway.dart:533:        await _request(() => _client.rpc('list_my_social_chat_groups'));
lib\features\chat\data\operational_chat_supabase_gateway.dart:560:          .from('chat_operational_messages')
lib\features\chat\data\operational_chat_supabase_gateway.dart:582:          .from('chat_translations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:595:      return OperationalChatTranslation.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:610:            .from('chat_corrections')
lib\features\chat\data\operational_chat_supabase_gateway.dart:618:            .from('chat_corrections')
lib\features\chat\data\operational_chat_supabase_gateway.dart:626:      final ack = OperationalChatCorrection.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:639:      final raw = await _client.rpc('resolve_chat_correction', params: {
lib\features\chat\data\operational_chat_supabase_gateway.dart:653:      final result = OperationalChatCorrection.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:667:          .from('chat_corrections')
lib\features\chat\data\operational_chat_supabase_gateway.dart:678:      return OperationalChatCorrection.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:693:            .from('chat_slang_annotations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:701:            .from('chat_slang_annotations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:709:      final ack = OperationalChatAnnotation.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:723:          .from('chat_slang_annotations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:734:      return OperationalChatAnnotation.fromRemote(row);
lib\features\chat\data\operational_chat_supabase_gateway.dart:754:            .from('chat_operational_messages')
lib\features\chat\data\operational_chat_supabase_gateway.dart:787:            .from('chat_conversations')
lib\features\chat\data\operational_chat_supabase_gateway.dart:875:        channel.onPostgresChanges(
lib\features\home\data\repositories\vocab_repository.dart:11:  static const String _lessonsTable = 'lessons';
lib\features\home\data\repositories\vocab_repository.dart:12:  static const String _vocabulariesTable = 'vocabularies';
lib\features\home\data\repositories\vocab_repository.dart:13:  static const String _progressTable = 'user_vocab_progress';
lib\features\home\data\repositories\vocab_repository.dart:18:        .from(_lessonsTable)
lib\features\home\data\repositories\vocab_repository.dart:30:        .from(_vocabulariesTable)
lib\features\home\data\repositories\vocab_repository.dart:40:        .from(_progressTable)
lib\features\home\data\repositories\vocab_repository.dart:55:        .from(_progressTable)
lib\features\home\data\repositories\vocab_repository.dart:64:    await _supabaseClient.from(_progressTable).upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:46:    final raw = await _client.rpc('pull_library_delta', params: {
lib\features\library\data\remote\supabase_library_sync_gateway.dart:115:    await _client.from('media_assets').upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:140:    await _client.from('scan_runs').upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:170:    await _client.from('vocab_detections').upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:193:    await _client.from('vocab_annotations').upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:218:    await _client.from('photo_notes').upsert({
lib\features\library\data\remote\supabase_library_sync_gateway.dart:239:        .from('photo_notes')
lib\features\library\data\remote\supabase_library_sync_gateway.dart:245:        .from('photo_notes')
lib\features\library\data\remote\supabase_library_sync_gateway.dart:253:        .from('media_assets')
lib\features\friends\domain\entities\friend_entity.dart:177:  factory FriendPublicProfile.fromRemote(
lib\features\friends\domain\entities\friend_entity.dart:210:      profile: FriendPublicProfile.fromRemote(row),
lib\features\friends\domain\entities\friend_entity.dart:226:      profile: FriendPublicProfile.fromRemote(row, idKey: 'peer_id'),
lib\features\friends\domain\entities\friend_entity.dart:236:      profile: FriendPublicProfile.fromRemote(row, idKey: 'peer_id'),
lib\features\friends\domain\entities\friend_entity.dart:281:  factory FriendDiscoverySettings.fromRemote(Map<String, dynamic> row) {
lib\features\library\data\remote\library_sync_gateway_factory_io.dart:45:    return _client.storage.from('photo_notes').download(objectPath);
lib\features\home\data\remote\supabase_daily_mission_gateway.dart:18:    final response = await _client.rpc(
lib\features\home\data\remote\supabase_daily_mission_gateway.dart:19:      'ensure_daily_mission',
lib\features\home\data\remote\supabase_weekly_yuzu_leaderboard_gateway.dart:19:    final response = await _client.rpc('list_weekly_yuzu_leaderboard');
lib\features\home\data\remote\supabase_weekly_yuzu_leaderboard_gateway.dart:20:    return weeklyYuzuLeaderboardFromRpc(
lib\features\home\data\remote\supabase_weekly_yuzu_leaderboard_gateway.dart:28:WeeklyYuzuLeaderboard weeklyYuzuLeaderboardFromRpc(
lib\features\home\data\remote\streak_flame_gateway.dart:31:    return streakFlameFromRpc(await _client.rpc('light_streak_flame'), ownerId);
lib\features\home\data\remote\streak_flame_gateway.dart:35:StreakFlameResult streakFlameFromRpc(Object? response, String ownerId) {
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:11:  static const String _shopItemsTable = 'pet_items';
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:12:  static const String _userInventoryTable = 'user_pet_inventory';
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:13:  static const String _shopPurchasesTable = 'shop_purchases';
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:14:  static const String _usersTable = 'users';
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:18:    final response = await _supabaseClient.from(_shopItemsTable).select();
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:32:        .from(_usersTable)
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:44:      await _supabaseClient.from(_usersTable).update({
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:50:    await _supabaseClient.from(_userInventoryTable).upsert({
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:58:    await _supabaseClient.from(_shopPurchasesTable).insert({
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:74:        .from(_userInventoryTable)
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:83:        .from(_userInventoryTable)
lib\features\home\data\remote\supabase_period_yuzu_leaderboard_gateway.dart:18:        .rpc('list_period_yuzu_leaderboard', params: {'p_period': period.name});
lib\features\home\data\remote\supabase_period_yuzu_leaderboard_gateway.dart:19:    return periodYuzuLeaderboardFromRpc(response,
lib\features\home\data\remote\supabase_period_yuzu_leaderboard_gateway.dart:24:PeriodYuzuLeaderboard periodYuzuLeaderboardFromRpc(
lib\features\settings\presentation\screens\settings_screen.dart:32:      resetRemote: () => SupabaseService.client.rpc('reset_my_onboarding'),
lib\features\onboarding\data\repositories\onboarding_repository.dart:37:          .from('users')
lib\features\onboarding\data\repositories\onboarding_repository.dart:42:          .from('user_settings')
lib\features\onboarding\data\repositories\onboarding_repository.dart:49:          .from('user_language_profiles')
lib\features\onboarding\data\repositories\onboarding_repository.dart:87:      final response = await _client.rpc(
lib\features\onboarding\data\repositories\onboarding_repository.dart:88:        'check_username_available',
lib\features\onboarding\data\repositories\onboarding_repository.dart:109:      final response = await _client.rpc(
lib\features\onboarding\data\repositories\onboarding_repository.dart:110:        'check_phone_available',
lib\features\onboarding\data\repositories\onboarding_repository.dart:133:      final result = await _client.rpc(
lib\features\onboarding\data\repositories\onboarding_repository.dart:134:        'complete_onboarding',
lib\features\home\data\datasources\user_supabase_datasource.dart:13:  static const String _usersTable = 'users';
lib\features\home\data\datasources\user_supabase_datasource.dart:18:        .from(_usersTable)
lib\features\home\data\datasources\user_supabase_datasource.dart:31:    await _supabaseClient.from(_usersTable).upsert({
lib\features\home\data\datasources\user_supabase_datasource.dart:43:    await _supabaseClient.from(_usersTable).update({
lib\features\home\data\datasources\user_supabase_datasource.dart:59:    await _supabaseClient.from(_usersTable).update({
lib\features\home\data\datasources\user_supabase_datasource.dart:69:        .from(_usersTable)
lib\features\auth\data\repositories\account_phone_verification_gateway.dart:122:      await _client.rpc('sync_my_verified_phone');
lib\features\onboarding\data\datasources\supabase_onboarding_status_loader.dart:5:      .from('users')
lib\features\friends\data\datasources\friend_phone_verification_datasource.dart:24:          .from('users')
lib\features\settings\data\account_contact_repository.dart:50:        await _client.rpc('sync_my_verified_email');
lib\features\settings\data\account_contact_repository.dart:52:      final response = await _client.rpc('get_my_account_contact_settings');
lib\features\settings\data\account_contact_repository.dart:88:      final response = await _client.rpc(
lib\features\settings\data\account_contact_repository.dart:89:        'update_my_account_contact_visibility',
lib\features\friends\data\datasources\friends_supabase_datasource.dart:115:      final rows = _rows(await _client.rpc('search_friend', params: {
lib\features\friends\data\datasources\friends_supabase_datasource.dart:134:        await _client.rpc('get_my_friend_discovery_settings'),
lib\features\friends\data\datasources\friends_supabase_datasource.dart:136:      return FriendDiscoverySettings.fromRemote(row);
lib\features\friends\data\datasources\friends_supabase_datasource.dart:147:        await _client.rpc('update_my_friend_discovery_settings', params: {
lib\features\friends\data\datasources\friends_supabase_datasource.dart:152:      return FriendDiscoverySettings.fromRemote(row);
lib\features\friends\data\datasources\friends_supabase_datasource.dart:159:      final result = await _client.rpc('sync_my_verified_friend_phone');
lib\features\friends\data\datasources\friends_supabase_datasource.dart:178:      final result = await _client.rpc(
lib\features\friends\data\datasources\friends_supabase_datasource.dart:179:        'send_friend_request',
lib\features\friends\data\datasources\friends_supabase_datasource.dart:199:      final result = await _client.rpc('respond_friend_request', params: {
lib\features\friends\data\datasources\friends_supabase_datasource.dart:215:      final rows = _rows(await _client.rpc('list_friend_requests', params: {
lib\features\friends\data\datasources\friends_supabase_datasource.dart:241:      final rows = _rows(await _client.rpc('list_accepted_friends', params: {
lib\features\friends\data\datasources\friends_supabase_datasource.dart:277:      channel.onPostgresChanges(
lib\features\settings\presentation\providers\current_user_profile_provider.dart:13:  factory CurrentUserProfile.fromRemote(
lib\features\settings\presentation\providers\current_user_profile_provider.dart:46:      .from('users')
lib\features\settings\presentation\providers\current_user_profile_provider.dart:51:  return CurrentUserProfile.fromRemote(row, expectedUserId: session.user.id);
```

### Screen, sheet, page and route declarations

```powershell
rg --color never -n --no-heading path:\s*['\"]|^class\s+[A-Z]\w*(?:Screen|Dialog|Sheet|Page)\b lib -g *.dart
```

```text
lib\core\widgets\custom_confirm_dialog.dart:7:class CustomConfirmDialog extends StatelessWidget {
lib\core\routes\app_router.dart:94:      path: '/lesson',
lib\core\routes\app_router.dart:115:          path: '/auth',
lib\core\routes\app_router.dart:127:          path: '/reset-password',
lib\core\routes\app_router.dart:136:          path: '/onboarding',
lib\core\routes\app_router.dart:143:          path: '/home',
lib\core\routes\app_router.dart:150:          path: '/storage',
lib\core\routes\app_router.dart:175:          path: '/storage/vocabulary',
lib\core\routes\app_router.dart:191:          path: '/storage/trash',
lib\core\routes\app_router.dart:198:          path: '/storage/:photoNoteId',
lib\core\routes\app_router.dart:207:          path: '/scan',
lib\core\routes\app_router.dart:217:          path: '/scan-overlay',
lib\core\routes\app_router.dart:235:          path: '/solo-arena',
lib\core\routes\app_router.dart:242:          path: '/pet-shop',
lib\core\routes\app_router.dart:249:          path: '/friends',
lib\core\routes\app_router.dart:256:          path: '/groups',
lib\core\routes\app_router.dart:263:          path: '/settings',
lib\features\groups\presentation\groups_screen.dart:12:class GroupsScreen extends ConsumerWidget {
lib\features\notifications\presentation\screens\notification_center_screen.dart:9:class NotificationCenterScreen extends StatelessWidget {
lib\features\auth\presentation\screens\reset_password_screen.dart:12:class ResetPasswordScreen extends ConsumerStatefulWidget {
lib\features\auth\presentation\screens\auth_screen.dart:18:class AuthScreen extends ConsumerStatefulWidget {
lib\features\friends\presentation\widgets\friend_phone_verification_dialog.dart:20:class FriendPhoneVerificationDialog extends StatefulWidget {
lib\features\home\presentation\widgets\lesson_map_winding_path.dart:590:      path: '/storage',
lib\features\friends\presentation\widgets\add_friend_sheet.dart:33:class AddFriendSheet extends ConsumerStatefulWidget {
lib\features\chat\presentation\operational_social_group_sheet.dart:25:class OperationalSocialGroupSheet extends ConsumerStatefulWidget {
lib\features\home\presentation\widgets\home_map_date_filter_dialog.dart:7:class HomeMapDateFilterDialog extends StatefulWidget {
lib\features\home\presentation\screens\home_screen.dart:20:class HomeScreen extends ConsumerWidget {
lib\features\groups\data\local\groups_database.dart:154:    path: '${libraryPath.substring(0, boundary + 1)}capy_groups.db',
lib\features\friends\presentation\screens\friends_leaderboard_screen.dart:20:class FriendsLeaderboardScreen extends ConsumerWidget {
lib\features\chat\presentation\operational_chat_dictionary_sheet.dart:6:class OperationalChatDictionarySheet extends StatefulWidget {
lib\features\ai_scan\presentation\screens\selected_vocab_screen.dart:9:class SelectedVocabScreen extends StatelessWidget {
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:11:class ScanResultOverlayScreen extends ConsumerStatefulWidget {
lib\features\ai_scan\presentation\widgets\emoji_picker_dialog.dart:31:class EmojiPickerDialog extends StatefulWidget {
lib\features\ai_scan\presentation\screens\photo_scan_bottom_sheet.dart:37:class PhotoScanBottomSheet extends ConsumerStatefulWidget {
lib\features\mini_games\presentation\screens\lesson_session_screen.dart:24:class LessonSessionScreen extends ConsumerStatefulWidget {
lib\features\library\presentation\screens\storage_album_detail.dart:3:class LibraryPhotoNoteDetailScreen extends ConsumerWidget {
lib\features\library\presentation\screens\storage_album_trash.dart:3:class LibraryTrashScreen extends ConsumerWidget {
lib\features\library\presentation\screens\storage_album_screen.dart:35:class StorageAlbumScreen extends ConsumerStatefulWidget {
lib\features\library\presentation\screens\storage_album_screen.dart:51:class SelectedPhotoVocabularyScreen extends ConsumerStatefulWidget {
lib\features\friends\domain\entities\friend_entity.dart:256:class FriendPage {
lib\features\solo_arena\presentation\screens\solo_result_screen.dart:9:class SoloResultScreen extends StatelessWidget {
lib\features\mini_games\photo_order_quiz\presentation\screens\photo_order_quiz_screen.dart:13:class PhotoOrderQuizScreen extends StatefulWidget {
lib\features\solo_arena\presentation\screens\solo_lobby_screen.dart:9:class SoloLobbyScreen extends StatelessWidget {
lib\features\mini_games\photo_letter_fill\presentation\screens\photo_multi_fill_screen.dart:14:class PhotoMultiFillScreen extends StatefulWidget {
lib\features\mini_games\photo_letter_fill\presentation\screens\photo_letter_fill_screen.dart:13:class PhotoLetterFillScreen extends StatefulWidget {
lib\features\solo_arena\presentation\screens\solo_battle_screen.dart:9:class SoloBattleScreen extends StatelessWidget {
lib\features\friends\data\local\friends_database.dart:69:    path: '${libraryPath.substring(0, boundary + 1)}capy_friends.db',
lib\features\pet_shop\presentation\screens\pet_shop_screen.dart:9:class PetShopScreen extends StatelessWidget {
lib\features\onboarding\presentation\widgets\step2_language_selector.dart:265:class LanguageCountryPickerDialog extends StatefulWidget {
lib\features\settings\presentation\widgets\settings_dialog.dart:7:class SettingsDialog extends StatelessWidget {
lib\features\onboarding\presentation\screens\onboarding_wizard_screen.dart:19:class OnboardingWizardScreen extends ConsumerWidget {
lib\features\settings\presentation\screens\settings_screen.dart:39:class SettingsScreen extends ConsumerStatefulWidget {
lib\features\library\data\local\library_web_media_blob_store.dart:7:  path: 'capy_vocab_media.db',
```

### Orphaned entry points and rollout gates

```powershell
rg --color never -n --no-heading scanAndNavigate|ScanResultOverlayScreen|SelectedVocabScreen|NotificationCenterScreen|connectorSubtleCurveMaxLength|NO_FALLBACK_CODES|MODEL_CHAIN|Paywall|PaymentService|VocabRepository|NotificationSupabaseDataSource|SoloArenaSupabaseDataSource|ShopSupabaseDataSource|stagingRef lib test supabase/functions -g *.dart -g *.ts
```

```text
test\features\ai_scan\scan_flow_controller_test.dart:110:        onPressed: () => ScanFlowController.scanAndNavigate(
lib\features\groups\presentation\groups_provider.dart:42:      url?.host != '${GroupsSupabaseGateway.stagingRef}.supabase.co') {
lib\features\groups\presentation\groups_provider.dart:48:    projectRef: GroupsSupabaseGateway.stagingRef,
lib\features\vocab_scan\domain\label_connector_geometry.dart:11:const double connectorSubtleCurveMaxLength = 20;
lib\features\vocab_scan\domain\label_connector_geometry.dart:15:@Deprecated('Use connectorSubtleCurveMaxLength instead.')
lib\features\vocab_scan\domain\label_connector_geometry.dart:16:const double connectorStraightMaxLength = connectorSubtleCurveMaxLength;
lib\features\vocab_scan\domain\label_connector_geometry.dart:134:        : (2 + (fullDistance - connectorSubtleCurveMaxLength) * 0.16)
lib\features\vocab_scan\domain\label_connector_geometry.dart:429:  if (length <= connectorSubtleCurveMaxLength) {
lib\features\groups\data\groups_supabase_gateway.dart:11:  static const stagingRef = 'nxteaznowkfennxpqjmt';
lib\features\groups\data\groups_supabase_gateway.dart:22:    if (owner.projectRef != stagingRef ||
lib\features\groups\data\groups_supabase_gateway.dart:31:      'https://$stagingRef.supabase.co',
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:6:class SoloArenaSupabaseDataSource {
lib\features\solo_arena\data\datasources\solo_arena_supabase_datasource.dart:9:  SoloArenaSupabaseDataSource({SupabaseClient? supabaseClient})
lib\features\settings\presentation\widgets\pro_paywall_modal.dart:7:class ProPaywallModal extends StatelessWidget {
lib\features\settings\presentation\widgets\pro_paywall_modal.dart:8:  const ProPaywallModal({super.key});
lib\features\friends\presentation\providers\friends_provider.dart:44:      url?.host != '${FriendsSupabaseDataSource.stagingRef}.supabase.co') {
lib\features\friends\presentation\providers\friends_provider.dart:50:    projectRef: FriendsSupabaseDataSource.stagingRef,
test\features\groups\groups_supabase_gateway_test.dart:68:        projectRef: GroupsSupabaseGateway.stagingRef,
lib\features\notifications\presentation\screens\notification_center_screen.dart:9:class NotificationCenterScreen extends StatelessWidget {
lib\features\notifications\presentation\screens\notification_center_screen.dart:10:  const NotificationCenterScreen({super.key});
lib\features\notifications\presentation\screens\notification_center_screen.dart:16:        child: Text('NotificationCenterScreen'),
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:5:class NotificationSupabaseDataSource {
lib\features\notifications\data\datasources\notification_supabase_datasource.dart:8:  NotificationSupabaseDataSource({SupabaseClient? supabaseClient})
test\features\friends\friends_supabase_datasource_test.dart:83:        projectRef: FriendsSupabaseDataSource.stagingRef,
test\features\friends\friends_supabase_datasource_test.dart:112:          projectRef: FriendsSupabaseDataSource.stagingRef,
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:5:class ShopSupabaseDataSource {
lib\features\pet_shop\data\datasources\shop_supabase_datasource.dart:8:  ShopSupabaseDataSource({SupabaseClient? supabaseClient})
test\features\friends\friends_notifier_test.dart:12:  projectRef: FriendsSupabaseDataSource.stagingRef,
lib\features\friends\data\datasources\friends_supabase_datasource.dart:12:  static const stagingRef = 'nxteaznowkfennxpqjmt';
lib\features\friends\data\datasources\friends_supabase_datasource.dart:23:    if (owner.projectRef != stagingRef ||
lib\features\friends\data\datasources\friends_supabase_datasource.dart:32:      'https://$stagingRef.supabase.co',
lib\core\services\payment_service.dart:36:class PaymentService {
lib\core\services\payment_service.dart:45:    debugPrint('PaymentService đã được khởi tạo thành công.');
lib\core\routes\app_router.dart:230:              child: ScanResultOverlayScreen(record: record),
lib\features\ai_scan\presentation\widgets\note_template_selector.dart:284:                                  : _showProTemplatePaywall,
lib\features\ai_scan\presentation\widgets\note_template_selector.dart:347:      _showProTemplatePaywall();
lib\features\ai_scan\presentation\widgets\note_template_selector.dart:419:  Future<void> _showProTemplatePaywall() async {
test\features\chat\operational_social_group_ui_test.dart:18:    projectRef: OperationalChatSupabaseGateway.stagingRef,
test\features\chat\operational_social_group_ui_test.dart:22:    projectRef: OperationalChatSupabaseGateway.stagingRef,
test\features\chat\operational_chat_supabase_gateway_test.dart:166:            projectRef: OperationalChatSupabaseGateway.stagingRef, userId: a),
test\features\chat\operational_chat_supabase_gateway_test.dart:183:          projectRef: OperationalChatSupabaseGateway.stagingRef, userId: b)
test\features\chat\operational_chat_supabase_gateway_test.dart:227:        '${OperationalChatSupabaseGateway.stagingRef}.supabase.co');
test\features\chat\operational_chat_supabase_gateway_test.dart:316:            projectRef: OperationalChatSupabaseGateway.stagingRef, userId: a),
test\features\chat\operational_chat_supabase_gateway_test.dart:845:            projectRef: OperationalChatSupabaseGateway.stagingRef, userId: a),
lib\features\ai_scan\presentation\controllers\scan_flow_controller.dart:16:  static Future<void> scanAndNavigate(
lib\features\chat\presentation\operational_chat_provider.dart:99:      url?.host == '${OperationalChatSupabaseGateway.stagingRef}.supabase.co';
lib\features\chat\presentation\operational_chat_provider.dart:111:      projectRef: OperationalChatSupabaseGateway.stagingRef,
test\features\chat\operational_chat_provider_test.dart:147:          'https://${OperationalChatSupabaseGateway.stagingRef}.supabase.co',
test\features\chat\operational_chat_provider_test.dart:178:        projectRef: OperationalChatSupabaseGateway.stagingRef, userId: user);
test\features\chat\operational_chat_overlay_test.dart:18:      projectRef: OperationalChatSupabaseGateway.stagingRef, userId: _user);
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:11:class ScanResultOverlayScreen extends ConsumerStatefulWidget {
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:12:  const ScanResultOverlayScreen({required this.record, super.key});
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:17:  ConsumerState<ScanResultOverlayScreen> createState() =>
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:18:      _ScanResultOverlayScreenState();
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:21:class _ScanResultOverlayScreenState
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:22:    extends ConsumerState<ScanResultOverlayScreen> {
lib\features\ai_scan\presentation\screens\scan_result_overlay_screen.dart:32:  void didUpdateWidget(covariant ScanResultOverlayScreen oldWidget) {
lib\features\ai_scan\presentation\screens\selected_vocab_screen.dart:9:class SelectedVocabScreen extends StatelessWidget {
lib\features\ai_scan\presentation\screens\selected_vocab_screen.dart:10:  const SelectedVocabScreen({super.key});
lib\features\ai_scan\presentation\screens\selected_vocab_screen.dart:16:        child: Text('SelectedVocabScreen'),
lib\features\chat\data\operational_chat_supabase_gateway.dart:15:  static const stagingRef = 'nxteaznowkfennxpqjmt';
lib\features\chat\data\operational_chat_supabase_gateway.dart:50:    if (owner.projectRef != stagingRef ||
lib\features\chat\data\operational_chat_supabase_gateway.dart:59:      'https://$stagingRef.supabase.co',
lib\features\home\data\repositories\vocab_repository.dart:5:class VocabRepository {
lib\features\home\data\repositories\vocab_repository.dart:8:  VocabRepository({SupabaseClient? supabaseClient})
lib\features\home\presentation\providers\home_provider.dart:164:  final source = NotificationSupabaseDataSource();
```

### Redacted history scan for known credential shapes

```powershell
git log --all --full-history --format=%H --name-only -G AIza[0-9A-Za-z_-]{35}|sb_secret_[0-9A-Za-z_-]{12,}|sbp_[0-9a-fA-F]{30,}|eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{10,} -- .env .env.example assets lib supabase README.md docs tool
```

```text
(no stdout)
```

### History of the dotenv path

```powershell
git log --all --full-history "--format=%h %s" -- .env
```

```text
a0ee7a2 refactor: update project structure, switch to Gemini 1.5 Flash, setup .gitignore, update docs
f40a1fa feat: setup project
```

### Source table ownership and timestamp index
Migrations only. Algorithm matches check-in CREATE TABLE blocks for public/private schemas and scans ALTER TABLE statements for explicit ADD/DROP COLUMN and RLS switches. A dash means no matching source clause. Conditional migrations, dynamic SQL, inheritance, renamed columns and applied state require catalog verification. See the raw statements for exact types/defaults and keys.
| Relation | user_id | created_at | updated_at | deleted_at | CREATE source | RLS switch source |
|---|---|---|---|---|---|---|
| private.account_contact_history | yes | yes | — | — | supabase/migrations/20260924120000_add_verified_account_contacts.sql:65 | supabase/migrations/20260924120000_add_verified_account_contacts.sql:107 |
| private.account_contact_settings | yes | yes | yes | — | supabase/migrations/20260924120000_add_verified_account_contacts.sql:56 | supabase/migrations/20260924120000_add_verified_account_contacts.sql:106 |
| private.chat_translation_provider_state | — | — | yes | — | supabase/migrations/20260918120000_add_chat_translation_queue_claim.sql:63 | — |
| private.friend_discovery_events | yes | — | — | — | supabase/migrations/20260922120000_add_friend_management_contract.sql:93 | supabase/migrations/20260922120000_add_friend_management_contract.sql:114 |
| private.friend_discovery_settings | yes | yes | yes | — | supabase/migrations/20260922120000_add_friend_management_contract.sql:84 | supabase/migrations/20260922120000_add_friend_management_contract.sql:113 |
| private.friend_search_rate_limits | yes | — | — | — | supabase/migrations/20260922120000_add_friend_management_contract.sql:107 | supabase/migrations/20260922120000_add_friend_management_contract.sql:115 |
| private.learning_group_join_rate_limits | yes | — | — | — | supabase/migrations/20261013140000_add_learning_groups.sql:113 | supabase/migrations/20261013140000_add_learning_groups.sql:124 |
| private.learning_group_moderation_events | — | — | — | — | supabase/migrations/20261013140000_add_learning_groups.sql:86 | supabase/migrations/20261013140000_add_learning_groups.sql:123 |
| private.learning_group_system_tasks | — | yes | yes | — | supabase/migrations/20261020130000_add_learning_group_assignments.sql:3 | supabase/migrations/20261020130000_add_learning_group_assignments.sql:58 |
| private.learning_group_vocabulary_progress | — | — | — | — | supabase/migrations/20261020130000_add_learning_group_assignments.sql:35 | supabase/migrations/20261020130000_add_learning_group_assignments.sql:60 |
| private.learning_group_vocabulary_shares | — | — | yes | — | supabase/migrations/20261020130000_add_learning_group_assignments.sql:24 | supabase/migrations/20261020130000_add_learning_group_assignments.sql:59 |
| private.promotion_redemptions | yes | — | — | — | supabase/migrations/20260924120000_add_verified_account_contacts.sql:90 | supabase/migrations/20260924120000_add_verified_account_contacts.sql:109 |
| private.social_chat_group_audit | — | yes | — | — | supabase/migrations/20261022120000_complete_social_group_beta.sql:45 | — |
| private.subscription_contact_snapshots | yes | — | — | — | supabase/migrations/20260924120000_add_verified_account_contacts.sql:79 | supabase/migrations/20260924120000_add_verified_account_contacts.sql:108 |
| private.teacher_verification_events | — | yes | — | — | supabase/migrations/20261013120000_add_teacher_identity_contract.sql:51 | supabase/migrations/20261013120000_add_teacher_identity_contract.sql:73 |
| public.ai_scan_requests | yes | yes | yes | — | supabase/migrations/20260828173421_add_ai_scan_request_ledger.sql:3 | supabase/migrations/20260828173421_add_ai_scan_request_ledger.sql:39 |
| public.chat_conversations | — | yes | — | — | supabase/migrations/20260915120000_add_operational_chat_security.sql:39 | supabase/migrations/20260915120000_add_operational_chat_security.sql:271 |
| public.chat_correction_events | — | yes | — | — | supabase/migrations/20260920120000_add_chat_correction_resolution_audit.sql:12 | supabase/migrations/20260920120000_add_chat_correction_resolution_audit.sql:139 |
| public.chat_corrections | — | yes | yes | — | supabase/migrations/20260915120000_add_operational_chat_security.sql:92 | supabase/migrations/20260915120000_add_operational_chat_security.sql:275 |
| public.chat_members | yes | — | — | — | supabase/migrations/20260915120000_add_operational_chat_security.sql:49 | supabase/migrations/20260915120000_add_operational_chat_security.sql:272 |
| public.chat_messages | yes | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:112 | supabase/migrations/20260725204011_initial_schema.sql:171 |
| public.chat_operational_messages | — | — | — | yes | supabase/migrations/20260915120000_add_operational_chat_security.sql:57 | supabase/migrations/20260915120000_add_operational_chat_security.sql:273 |
| public.chat_slang_annotations | — | yes | — | — | supabase/migrations/20260920130000_add_chat_manual_span_annotations.sql:3 | supabase/migrations/20260920130000_add_chat_manual_span_annotations.sql:118 |
| public.chat_translations | — | yes | yes | — | supabase/migrations/20260915120000_add_operational_chat_security.sql:71 | supabase/migrations/20260915120000_add_operational_chat_security.sql:274 |
| public.daily_missions | yes | yes | — | — | supabase/migrations/20260928120000_add_daily_mission_contract.sql:39 | supabase/migrations/20260928120000_add_daily_mission_contract.sql:70 |
| public.friends | yes | yes | yes | — | supabase/migrations/20260725204011_initial_schema.sql:103 | supabase/migrations/20260725204011_initial_schema.sql:170 |
| public.gemini_model_health | — | — | yes | — | supabase/migrations/20260815141623_add_gemini_model_health.sql:3 | supabase/migrations/20260815141623_add_gemini_model_health.sql:12 |
| public.learning_group_announcements | — | yes | yes | — | supabase/migrations/20261013140000_add_learning_groups.sql:69 | supabase/migrations/20261013140000_add_learning_groups.sql:122 |
| public.learning_group_invites | — | yes | — | — | supabase/migrations/20261013140000_add_learning_groups.sql:50 | supabase/migrations/20261013140000_add_learning_groups.sql:121 |
| public.learning_group_members | yes | — | yes | — | supabase/migrations/20261013140000_add_learning_groups.sql:20 | supabase/migrations/20261013140000_add_learning_groups.sql:120 |
| public.learning_groups | — | yes | yes | — | supabase/migrations/20261013140000_add_learning_groups.sql:6 | supabase/migrations/20261013140000_add_learning_groups.sql:119 |
| public.lesson_completion_receipts | yes | — | — | — | supabase/migrations/20260930160000_add_lesson_completion_sync.sql:6 | supabase/migrations/20260930160000_add_lesson_completion_sync.sql:90 |
| public.lesson_streak_days | yes | yes | — | — | supabase/migrations/20261004120000_settle_lesson_rewards.sql:57 | supabase/migrations/20261004120000_settle_lesson_rewards.sql:92 |
| public.lessons | — | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:28 | supabase/migrations/20260725204011_initial_schema.sql:162 |
| public.library_change_events | yes | — | — | — | supabase/migrations/20260910120000_add_library_cloud_pull_feed.sql:8 | supabase/migrations/20260910120000_add_library_cloud_pull_feed.sql:25 |
| public.manual_streak_days | yes | yes | — | — | supabase/migrations/20261008130000_add_daily_flame_checkin.sql:4 | supabase/migrations/20261008130000_add_daily_flame_checkin.sql:10 |
| public.media_assets | yes | yes | yes | yes | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:7 | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:232 |
| public.notifications | yes | yes | — | — | supabase/migrations/20260725204011_initial_schema.sql:141 | supabase/migrations/20260725204011_initial_schema.sql:174 |
| public.pet_items | — | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:86 | supabase/migrations/20260725204011_initial_schema.sql:168 |
| public.photo_note_vocabularies | — | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:65 | supabase/migrations/20260725204011_initial_schema.sql:166 |
| public.photo_notes | yes | yes | yes | yes | supabase/migrations/20260725204011_initial_schema.sql:56 | supabase/migrations/20260725204011_initial_schema.sql:165, supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:236 |
| public.scan_runs | yes | yes | yes | — | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:59 | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:233 |
| public.shop_purchases | yes | yes | — | — | supabase/migrations/20260725204011_initial_schema.sql:120 | supabase/migrations/20260725204011_initial_schema.sql:172 |
| public.solo_arena_matches | — | yes | — | — | supabase/migrations/20260725204011_initial_schema.sql:71 | supabase/migrations/20260725204011_initial_schema.sql:167 |
| public.subscriptions | yes | yes | — | — | supabase/migrations/20260725204011_initial_schema.sql:130 | supabase/migrations/20260725204011_initial_schema.sql:173, supabase/migrations/20260827203358_harden_subscription_entitlements.sql:37 |
| public.teacher_profiles | yes | — | yes | — | supabase/migrations/20261013120000_add_teacher_identity_contract.sql:14 | supabase/migrations/20261013120000_add_teacher_identity_contract.sql:37 |
| public.user_language_profiles | yes | yes | yes | — | supabase/migrations/20260914120000_add_chat_language_profiles.sql:4 | supabase/migrations/20260914120000_add_chat_language_profiles.sql:37 |
| public.user_pet_inventory | yes | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:95 | supabase/migrations/20260725204011_initial_schema.sql:169 |
| public.user_settings | yes | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:20 | supabase/migrations/20260725204011_initial_schema.sql:161, supabase/migrations/20260730151830_harden_onboarding_security.sql:6 |
| public.user_vocab_progress | yes | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:46 | supabase/migrations/20260725204011_initial_schema.sql:164 |
| public.users | — | yes | yes | — | supabase/migrations/20260725204011_initial_schema.sql:7 | supabase/migrations/20260725204011_initial_schema.sql:160, supabase/migrations/20260730151830_harden_onboarding_security.sql:5 |
| public.vocab_annotations | yes | yes | yes | yes | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:133 | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:235 |
| public.vocab_detections | yes | yes | — | — | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:96 | supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql:234 |
| public.vocabularies | — | — | — | — | supabase/migrations/20260725204011_initial_schema.sql:36 | supabase/migrations/20260725204011_initial_schema.sql:163 |
| public.yuzu_reward_ledger | yes | yes | — | — | supabase/migrations/20261004120000_settle_lesson_rewards.sql:29 | supabase/migrations/20261004120000_settle_lesson_rewards.sql:91 |

## GATE REPORT

### 1. Commands run

PowerShell commands are grouped by invocation, followed by actual Python calls in the evidence generators. Flutter/Deno attempts with a temporary workdir used the scratch copy. An initial report-command-log quoting attempt re-ran some read-only discovery and the same production catalog probe, which again received HTTP 403. The replacement wrote command text as a literal.

#### Read attached request

````powershell
Get-Content -Raw -LiteralPath 'C:/Users/LEGION/.codex/attachments/db133cc6-815c-41a5-b904-ed45848a7dd5/Pasted text.txt'
````

#### Initial Git and instruction discovery

````powershell
git status --short --branch
rg --files --hidden -g AGENTS.md -g SKILL.md -g '!**/.git/**' .claude docs
rg --files -g db_status.md
````

#### Initial skills and commit history

````powershell
Get-ChildItem .claude/skills/*/SKILL.md | ForEach-Object { $_.FullName; Get-Content $_ -TotalCount 8 }
rg --files --hidden -g AGENTS.md -g '!**/.git/**'
git log --oneline -20
````

#### Initial tools

````powershell
Get-Command flutter,dart,deno,supabase,psql,docker,python,rg -ErrorAction SilentlyContinue | Select-Object Name,Source
Get-ChildItem Env: | Where-Object Name -Match 'SUPABASE|DATABASE|POSTGRES|ANDROID|JAVA' | Select-Object -ExpandProperty Name
Get-ChildItem -Force | Select-Object -ExpandProperty Name
Get-ChildItem -Force supabase | Select-Object -ExpandProperty Name
````

#### Initial inventory

````powershell
Get-Content pubspec.yaml
rg --files lib test supabase docs android ios | rg -v '\.(png|jpg|webp|ico|svg|gif|json)$'
````

#### skills

````powershell
Get-Content -LiteralPath .claude/skills/flutter-expert/SKILL.md,.claude/skills/ponytail/SKILL.md,.claude/skills/using-superpowers/SKILL.md
````

#### tools

````powershell
Get-Content android/local.properties | Select-String '^(flutter|sdk)\.sdk='
Get-Content package.json
Get-ChildItem node_modules/.bin -Name -ErrorAction SilentlyContinue | Select-String 'supabase'
Get-ChildItem supabase/.temp -Name
Get-ChildItem Env: | Where-Object Name -Match 'TOKEN|SUPABASE|DATABASE|POSTGRES|PG' | Select-Object -ExpandProperty Name
py --version
Get-ChildItem D:/ -Directory | Select-Object -ExpandProperty Name
````

#### instructions

````powershell
git ls-files '*AGENTS.md'
Test-Path docs/audit
Get-Content db_status.md -TotalCount 65
````

#### skill adapter

````powershell
if (Test-Path .claude/skills/using-superpowers/references/codex-tools.md) { Get-Content .claude/skills/using-superpowers/references/codex-tools.md } else { 'Missing Codex skill adapter' }
````

#### copy

````powershell
$auditCopy = Join-Path $env:TEMP ('CapyVocab-audit-' + [guid]::NewGuid().ToString('N').Substring(0,8))
robocopy (Get-Location).Path $auditCopy /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XD .git .dart_tool .gradle .idea .tmp build node_modules artifacts .temp /XF .env key.properties *.jks *.keystore
if ($LASTEXITCODE -ge 8) { exit $LASTEXITCODE }
$auditCopy
````

#### live help

````powershell
& ./node_modules/.bin/supabase.cmd --version
& ./node_modules/.bin/supabase.cmd db query --help
& ./node_modules/.bin/supabase.cmd db advisors --help
& ./node_modules/.bin/supabase.cmd functions list --help
Get-Content supabase/.temp/project-ref
````

#### source entry

````powershell
rg -n "path:|GoRoute|redirect:|Screen\(|ShellRoute|const String" lib/core/routes/app_router.dart
rg -n "ProviderScope|Supabase\.initialize|dotenv|runApp|WidgetsFlutterBinding|error|Runtime" lib/main.dart lib/app.dart
rg -n "^class [A-Z]\w*(Screen|Page|Sheet|Dialog)\b" lib/features
rg --files supabase/functions -g index.ts -g deno.json -g '*prompt*'
rg -n "^\[|verify_jwt" supabase/config.toml
````

#### flutter prep

````powershell
$auditFlutter = 'D:/05_DevTools/flutter_sdk/bin/flutter.bat'
$env:CI='true'
& $auditFlutter --version 2>&1 | Tee-Object audit-flutter-version.log
& $auditFlutter pub get 2>&1 | Tee-Object audit-pub-get.log
exit $LASTEXITCODE
````

#### live probe

````powershell
$auditCli = './node_modules/.bin/supabase.cmd'
$auditTarget = 'vmxonxqxrlkssdzsucrg'
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' db query --project-ref $auditTarget 'select current_database(), current_user, current_setting(''server_version'');'
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' db advisors --project-ref $auditTarget --type all --level info --fail-on none
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' functions list --project-ref $auditTarget
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' migration list --help
````

#### test gates

````powershell
rg -n "fromEnvironment|Platform\.environment|dotenv\.load|https?://.*supabase" test tool -g '*.dart' -g '*.ps1' -o --no-heading | Select-Object -First 95
git ls-files -- .env .env.example assets/config/client.config android/local.properties
git check-ignore .env assets/config/client.config android/local.properties
rg -n "^\s*-\s+.*(\.env|client.config)|GEMINI|VILAO|ANON|PUBLISHABLE" pubspec.yaml lib/main.dart lib/core/config supabase/functions -o -g '!*.lock' | Select-Object -First 100
````

#### todos and source

````powershell
rg -n --no-heading '\b(TODO|FIXME|HACK)\b' lib supabase/functions supabase/migrations test tool android ios -g '!*.lock'
rg -n 'scanAndNavigate|ScanResultOverlayScreen|/scan-overlay|SelectedVocabScreen|NotificationCenterScreen|@Deprecated|class .*Scaffold' lib test
rg -n 'class .*Screen|Scaffold\(' lib/features/solo_arena lib/features/pet_shop lib/features/notifications
````

#### flutter discover

````powershell
Get-ChildItem D:/05_DevTools -Force | Select-Object Name,LinkType,Target
Get-ChildItem .dart_tool -Name
if (Test-Path .flutter-plugins-dependencies) { (Get-Content .flutter-plugins-dependencies -Raw | ConvertFrom-Json).version }
rg -n -m 6 'flutter\.bat|flutter_sdk|flutterSdkPath' .vscode tool docs/github-app-sync-2026-11-12.md .idea -g '!*.lock'
where.exe /R D:\05_DevTools flutter.bat
````

#### live retries

````powershell
$auditCli = './node_modules/.bin/supabase.cmd'
$auditTarget = 'vmxonxqxrlkssdzsucrg'
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' db query --linked --project-ref $auditTarget 'select current_database(), current_user, current_setting(''server_version'');'
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' db advisors --linked --project-ref $auditTarget --type all --level info --fail-on none
& $auditCli --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' migration list --linked --project-ref $auditTarget
````

#### Deno check

````powershell
$env:NO_COLOR='1'
deno --version
Push-Location supabase/functions/gemini-vision-scan
deno check index.ts 2>&1 | Tee-Object '../../../audit-vision-deno.log'
$visionStatus = $LASTEXITCODE
Pop-Location
Push-Location supabase/functions/chat-translation-worker
deno check index.ts 2>&1 | Tee-Object '../../../audit-translation-deno.log'
"VISION_EXIT=$visionStatus TRANSLATION_EXIT=$LASTEXITCODE"
Pop-Location
````

#### artifacts and env

````powershell
Get-ChildItem build -Recurse -File -Include 'AssetManifest.bin','app-debug.apk','flutter_assets.d','lcov.info' | Select-Object -ExpandProperty FullName
rg -n '^[A-Z_][A-Z_0-9]*\s*=' .env .env.example assets/config/client.config -o
rg -n 'CAPY_LIBRARY_.*E2E|skip:|Platform\.environment' test/features/library/data/remote/library_sync_staging_e2e_test.dart
git status --porcelain=v1 --untracked-files=all
````

#### SDK paths

````powershell
$auditCfg = Get-Content .dart_tool/package_config.json -Raw | ConvertFrom-Json
$auditCfg | Select-Object generator,generatorVersion,flutterRoot,flutterVersion,pubCache
$auditCfg.packages | Where-Object name -EQ 'flutter' | Select-Object rootUri
Get-ChildItem D:/,C:/,C:/Users/LEGION -Directory -Force | Where-Object Name -Match 'flutter|sdk|tools|dev'
Test-Path D:/flutter_sdk/bin/flutter.bat
Get-Content android/local.properties | Select-String '^sdk\.dir='
Get-Command java,node,adb,gradle,git -ErrorAction SilentlyContinue | Select-Object Name,Source
docker images --format '{{.Repository}}:{{.Tag}}'
````

#### pipeline refs

````powershell
rg -n 'MODEL_CHAIN|NO_FALLBACK_CODES|gemini-[0-9]|AI_MODEL_HEALTH|ai_model_health|timeout|AbortSignal|Deno.env.get|authenticate|verify|method|Deno.serve|hierarchy|canary' supabase/functions/{gemini-vision-scan,chat-translation-worker} -g '!**/*test*' -g '!**/p6/**'
````

#### architecture refs

````powershell
rg -n '\.rpc\(|\.from\(|postgresChanges|onPostgresChanges|channel\(' lib -g '*.dart' -g '!**/widgets/**'
rg -n 'String.fromEnvironment|bool.fromEnvironment|int.fromEnvironment|kIsWeb' lib/features/library lib/core/services/gemini_vision_service.dart lib/features/ai_scan lib/features/chat lib/features/friends lib/features/groups
````

#### activity

````powershell
rg -n '^class |^enum |void |Future<' lib/features/ai_scan/presentation/providers/scan_provider.dart lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart lib/features/ai_scan/data/services/scan_image_compressor.dart lib/features/mini_games/application/lesson_session_controller.dart lib/features/home/data/repositories/vocab_repository.dart
````

#### pipeline corrected

````powershell
rg -n 'MODEL_CHAIN|NO_FALLBACK_CODES|gemini-[0-9]|ai_model_health|timeout|AbortSignal|Deno.env.get|authenticate|verify|method|Deno.serve|hierarchy|canary' supabase/functions/gemini-vision-scan supabase/functions/chat-translation-worker supabase/functions/_shared -g '!**/*test*' -g '!**/p6/**' -g '!*.lock'
rg -n 'max|quality|autoCorrectionAngle|keepExif|compressWithList|orientation' lib/features/ai_scan/data/services/scan_image_compressor.dart
rg -n 'solver|silhouette|fallback|bool.fromEnvironment|kDebugMode' lib/features/ai_scan/presentation/widgets/vocab_canvas_overlay.dart lib/features/vocab_scan
````

#### routes expanded

````powershell
rg -n 'context\.(go|push)|NavigationDestination|Navigator\.|onTap:|showModalBottomSheet|_Tab' lib/shared/navigation lib/features/home/presentation/screens lib/features/library/presentation/screens lib/features/groups/presentation/groups_screen.dart lib/features/friends/presentation/screens lib/features/settings/presentation/screens -g '*.dart'
````

#### git secrets and asset structure

````powershell
$auditPattern = 'AIza[0-9A-Za-z_-]{35}|sb_secret_[0-9A-Za-z_-]{12,}|sbp_[0-9a-fA-F]{30,}|eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{10,}'
git log --all --full-history --format='%h %s' -- .env
git log --all --full-history --format='%H' --name-only -G $auditPattern -- .env .env.example assets lib supabase README.md docs tool
rg --hidden -l $auditPattern lib assets supabase/functions --glob '!*.lock'
Get-ChildItem -LiteralPath 'build/app/outputs/flutter-apk/app-debug.apk' | Select-Object Name,LastWriteTime
rg -n '^\s*[-a-z_].*:' pubspec.yaml | Select-Object -First 70
````

#### SDK broad discovery and explicit attempts

````powershell
$auditSdkPaths = @('D:/flutter_sdk/bin/flutter.bat','D:/05_DevTools/flutter_sdk/bin/flutter.bat','C:/flutter/bin/flutter.bat',"$env:USERPROFILE/flutter/bin/flutter.bat")
$auditSdkPaths | ForEach-Object { "$_ $(Test-Path -LiteralPath $_)" }
where.exe /R D:\01_Projects flutter.bat
where.exe /R C:\Users\LEGION\AppData\Local flutter.bat
flutter --version
flutter pub get
flutter analyze
flutter test
flutter test --coverage
flutter build apk --debug
````

#### Deno suites

````powershell
$env:NO_COLOR='1'
Push-Location supabase/functions/gemini-vision-scan
cmd /c 'deno test --allow-env --allow-read > ../../../audit-vision-tests.log 2>&1'
"VISION_EXIT=$LASTEXITCODE"
Pop-Location
Push-Location supabase/functions/chat-translation-worker
cmd /c 'deno test --allow-env --allow-read > ../../../audit-translation-tests.log 2>&1'
"TRANSLATION_EXIT=$LASTEXITCODE"
Pop-Location
Get-Content audit-vision-tests.log,audit-translation-tests.log -Tail 11
````

#### client settings and platform

````powershell
rg -n 'fromEnvironment|dotenv|SUPABASE_' lib/main.dart lib/core/services/supabase_service.dart lib/core/services/gemini_vision_service.dart
rg -n 'signing|applicationId|namespace|minSdk|targetSdk|kotlin|ndk' android/app/build.gradle.kts
rg -n 'uses-permission|queries|intent-filter|icon|networkSecurity|usesCleartext' android/app/src/main/AndroidManifest.xml
rg -n 'NS.*UsageDescription|UILaunchStoryboardName|CFBundleURL|UIBackgroundModes' ios/Runner/Info.plist
rg -n 'ASSETCATALOG_COMPILER_APPICON_NAME|CODE_SIGN|DEVELOPMENT_TEAM|IPHONEOS_DEPLOYMENT_TARGET|PRODUCT_BUNDLE_IDENTIFIER' ios/Runner.xcodeproj/project.pbxproj
rg -n 'Semantics\(|semanticLabel:|tooltip:|FirebaseCrashlytics|Sentry|runZonedGuarded|FlutterError\.onError|PlatformDispatcher\.instance.onError|localizationsDelegates|supportedLocales' lib | Select-Object -First 65
rg -n 'strong-mode|include:|exclude:|linter:' analysis_options.yaml
````

#### state & Dart business

````powershell
rg -n '^[A-Za-z_].*\b(class|enum) |\b(class|enum) \w+|Duration\(|threshold|dedup|normalize|isCorrect|score|strength|streak|interval|dueAt|retry|LIMIT|limit' lib/features/mini_games/application/lesson_question_builder.dart lib/features/mini_games/application/lesson_session_controller.dart lib/features/mini_games/application/lesson_source_builder.dart lib/features/home/data/repositories/vocab_repository.dart lib/core/entitlements/entitlement_provider.dart lib/core/services/payment_service.dart
rg -n 'SharedPreferences|openDatabase\(|indexedDB|factory|outbox|cursor|updatedAt|deletedAt|retention|externalId|randomUuid|version' lib/features/library/presentation/providers/library_sync_provider.dart lib/features/library/application/library_sync_worker.dart lib/features/library/application/library_cloud_pull_worker.dart lib/features/library/data/local/library_database_schema.dart lib/features/chat/data/operational_chat_database.dart lib/features/friends/data/repositories/cached_friends_repository.dart lib/features/groups/data/cached_groups_repository.dart lib/features/home/application/daily_mission_coordinator.dart | Select-Object -First 145
rg -n '\b(randomUuid|generateUuid|generateRandomUuid|newUuid)\b' lib
````

#### docs candidates

````powershell
rg -n -i 'gemini[- ](1\.5|2\.5|3\.)|\.env|scanAndNavigate|scan-overlay|only.*(android|ios)|không.*supabase|no.*supabase|type.check|no-check|offline|firebase' README.md CURRENT_STATE.md PROJECT_STATUS.md scan_feature_handoff.md huong_dan_cai_dat_api_key.md docs/architecture.md docs/scan-feature.md docs/huong_dan_cai_dat_api_key.md docs/github-vilao-sync.md docs/two_photo_games_rules_plan.md supabase/functions/gemini-vision-scan/p6/README.md
````

#### Deno source detail

````powershell
rg -n 'VILAO|MODEL|NO_FALLBACK|TIMEOUT|MAX_|SCHEMA_VERSION|imageBase64|mimeType|scanRequestId|request_id|Response\(' supabase/functions/gemini-vision-scan/index.ts supabase/functions/gemini-vision-scan/model_policy.ts supabase/functions/gemini-vision-scan/scan_gateway.ts supabase/functions/gemini-vision-scan/detection_hierarchy.ts supabase/functions/gemini-vision-scan/gemini_client.ts supabase/functions/chat-translation-worker/handler.ts supabase/functions/chat-translation-worker/contracts.ts supabase/functions/chat-translation-worker/index.ts supabase/functions/_shared/auth.ts
````

#### Flutter commands

````powershell
flutter --version
flutter pub get
flutter analyze
flutter test
flutter test --coverage
flutter build apk --debug
````

#### source anchors

````powershell
rg -n 'Future<|static const|maxBytes|_qualities|_longEdges|autoCorrection|exif|scanImage|save|upsert|insert' lib/features/ai_scan/data/services/scan_image_compressor.dart lib/features/ai_scan/presentation/providers/scan_provider.dart lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart lib/core/services/gemini_vision_service.dart
rg -n 'SRS|srs|nextReview|easeFactor|scheduleReview|dueAt|LearningEvent|writeLessonCompletion|recordLessonCompletion|normalizeLessonAnswer|grade|dedup|uuidV4|Uuid' lib -g '*.dart' | Select-Object -First 120
````

#### flags paths docs

````powershell
rg -n 'CAPY_|defaultValue:|stagingRef|client\.supabaseUrl|Platform\.' lib/features/library/presentation/providers/library_sync_provider.dart lib/features/mini_games/presentation/providers/lesson_completion_sync_provider.dart lib/features/chat/presentation/operational_chat_provider.dart lib/features/groups/presentation/groups_provider.dart lib/features/friends/presentation/providers/friends_provider.dart
rg -n 'tables|models|\.env|Gemini|Flutter|offline|cloud|payment|status' README.md PROJECT_STATUS.md CURRENT_STATE.md docs/architecture.md | Select-Object -First 135
rg -n -i 'cron\.schedule|cron\.unschedule|net\.http_post|ai_model_health' supabase/migrations | Select-Object -First 70
rg -n 'class .*Model|class .*Record|class .*Dto|const .*Table.*=' lib/features lib/core/services | Select-Object -First 115
````

#### production client metadata

````powershell
$auditTarget='vmxonxqxrlkssdzsucrg'
foreach ($auditConfigFile in '.env','assets/config/client.config') {
  $auditUrlLine = (Select-String -Path $auditConfigFile -Pattern '^SUPABASE_URL\s*=').Line
  "$auditConfigFile explicit requested project URL: $($auditUrlLine -match [regex]::Escape($auditTarget + '.supabase.co'))"
}
Get-Command xcodebuild -ErrorAction SilentlyContinue
git ls-files 'ios/*' 'android/*' | rg 'AppIcon|LaunchScreen|ic_launcher|launch_background'
rg -n -i 'init|job|CREATE TABLE|create or replace function' supabase/migrations/2026*scan* -g '*.sql' -l
````

#### anonymous metadata probe

````powershell
@'
import base64, json, urllib.error, urllib.request
from pathlib import Path
values = dict(line.split("=", 1) for line in Path("assets/config/client.config").read_text(encoding="utf-8-sig").splitlines() if "=" in line and not line.lstrip().startswith("#"))
url = values["SUPABASE_URL"].strip().strip("'"+chr(34)).rstrip("/")
key = values["SUPABASE_ANON_KEY"].strip().strip("'"+chr(34))
expected = "https://vmxonxqxrlkssdzsucrg.supabase.co"
safe = key.startswith("sb_publishable_")
if key.startswith("eyJ") and len(key.split(".")) == 3:
    claim = key.split(".")[1]
    safe = json.loads(base64.urlsafe_b64decode(claim + "=" * (-len(claim) % 4))).get("role") == "anon"
if url == expected and safe:
    try:
        with urllib.request.urlopen(urllib.request.Request(url + "/rest/v1/", headers={"apikey": key, "Accept": "application/openapi+json"}), timeout=12) as r:
            print("HTTP", r.status)
            spec = json.load(r)
            for endpoint, methods in sorted(spec.get("paths", {}).items()):
                print(endpoint, " ".join(method for method in methods if method in {"get","head","post","put","patch","delete"}))
    except urllib.error.HTTPError as e:
        print("HTTP", e.code)
        print(e.read().decode(errors="replace"))
    except urllib.error.URLError as e:
        print(type(e).__name__, e.reason)
else:
    print("Requested host / public credential validation failed; no request made.")
'@ | py -
````

#### client detail

````powershell
rg -n 'widgets|operational|MaterialApp|ThemeMode|locale' lib/app.dart
rg -n 'getApplicationDocumentsDirectory|Blob|IndexedDB|openDatabase|SharedPreferences|getTemporaryDirectory|replace|saveJpeg' lib/features/ai_scan/data/services/scan_image_storage_io.dart lib/features/ai_scan/data/services/scan_image_storage_web.dart lib/features/library/data/local/library_database_factory_web.dart lib/features/library/data/local/library_web_media_blob_store.dart lib/features/library/data/local/legacy_scan_import_queue.dart lib/features/onboarding/application/onboarding_status_store.dart lib/features/ai_scan/presentation/label_template_store.dart
rg -n 'delete|deletedAt|upsert|retry|consent|pull|conflict' lib/features/library/application/library_sync_worker.dart lib/features/library/application/library_cloud_pull_worker.dart lib/features/library/data/remote/supabase_library_sync_gateway.dart | Select-Object -First 90
rg -n 'Future<|bool |switch |enum |defaultValue' lib/features/groups/presentation/groups_screen.dart lib/features/onboarding/data/repositories/onboarding_repository.dart lib/features/friends/presentation/screens/friends_leaderboard_screen.dart lib/core/entitlements/entitlement_provider.dart lib/features/auth/data/repositories/auth_repository_impl.dart | Select-Object -First 90
````

#### migration evidence sample

````powershell
rg --files supabase/migrations supabase/schema -g '*.sql' | Sort-Object
rg -n -i '^\s*create table|^\s*create (type|view|materialized view)|enable row level security|using\s*\(\s*true\s*\)' supabase/migrations supabase/schema -g '*.sql' | Select-Object -First 130
````

#### live full catalog attempt

````powershell
@'
BEGIN TRANSACTION READ ONLY;
SELECT 'column' AS kind, table_schema AS schema_name, table_name AS object_name, to_jsonb(c) AS metadata FROM information_schema.columns c WHERE table_schema IN ('public','private','auth','storage')
UNION ALL SELECT 'relation_rls', n.nspname, r.relname, jsonb_build_object('kind',r.relkind,'rls',r.relrowsecurity,'forced',r.relforcerowsecurity,'anon_select',has_table_privilege('anon',r.oid,'SELECT'),'anon_insert',has_table_privilege('anon',r.oid,'INSERT'),'anon_update',has_table_privilege('anon',r.oid,'UPDATE'),'anon_delete',has_table_privilege('anon',r.oid,'DELETE')) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage') AND r.relkind IN ('r','p','v','m','f')
UNION ALL SELECT 'constraint', n.nspname, r.relname, jsonb_build_object('name',c.conname,'type',c.contype,'definition',pg_get_constraintdef(c.oid)) FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'index',schemaname,tablename,to_jsonb(i) FROM pg_indexes i WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'policy',schemaname,tablename,to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'trigger',n.nspname,r.relname,jsonb_build_object('name',t.tgname,'enabled',t.tgenabled,'definition',pg_get_triggerdef(t.oid)) FROM pg_trigger t JOIN pg_class r ON r.oid=t.tgrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE NOT t.tgisinternal AND n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'routine',n.nspname,p.proname,jsonb_build_object('arguments',pg_get_function_arguments(p.oid),'identity',pg_get_function_identity_arguments(p.oid),'returns',pg_get_function_result(p.oid),'language',l.lanname,'security_definer',p.prosecdef,'anon_execute',has_function_privilege('anon',p.oid,'EXECUTE')) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace JOIN pg_language l ON l.oid=p.prolang WHERE n.nspname IN ('public','private','auth','storage') AND p.prokind IN ('f','p')
UNION ALL SELECT 'enum',n.nspname,t.typname,jsonb_build_object('label',e.enumlabel,'order',e.enumsortorder) FROM pg_enum e JOIN pg_type t ON t.oid=e.enumtypid JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'view',n.nspname,r.relname,jsonb_build_object('definition',pg_get_viewdef(r.oid)) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE r.relkind IN ('v','m') AND n.nspname IN ('public','private','auth','storage')
ORDER BY 1,2,3,4;
SELECT id, name, public, file_size_limit, allowed_mime_types FROM storage.buckets ORDER BY id;
SELECT jobid, jobname, schedule, active FROM cron.job ORDER BY jobid;
SELECT version, name FROM supabase_migrations.schema_migrations ORDER BY version;
ROLLBACK;
'@ | Set-Content -Encoding ascii -LiteralPath 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-catalog.sql'
& ./node_modules/.bin/supabase.cmd --workdir 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd' db query --linked --project-ref vmxonxqxrlkssdzsucrg --file 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-catalog.sql'
````

#### exact scan and handler excerpts

````powershell
rg -n -C 2 'usesHierarchyRanking|fallbackModel|recordSuccess|recordFailure|Circuit|scanRequest|parseScan|healthConfig' supabase/functions/gemini-vision-scan/index.ts supabase/functions/gemini-vision-scan/scan_gateway.ts supabase/functions/gemini-vision-scan/model_policy.ts
rg -n 'function |MAX_|schema|image|client_request|tier' supabase/functions/gemini-vision-scan/scan_request.ts
rg -n 'function |const header|headers.get|return jsonResponse|status:' supabase/functions/chat-translation-worker/handler.ts supabase/functions/chat-translation-worker/index.ts
rg -n 'Deno\.serve|invoke\(' lib supabase/functions -g '*.dart' -g 'index.ts'
````

#### readiness exact references

````powershell
rg -n 'Future<|provider|subscription|Supabase|mock|Soon|sắp' lib/features/pet_shop/presentation/screens/pet_shop_screen.dart lib/features/solo_arena/presentation/screens/solo_lobby_screen.dart lib/core/services/payment_service.dart
rg -n 'onboarding|reset-password|initialLocation|session|return .auth' lib/core/routes/app_router.dart
rg -n 'persist|Version|after|updated_at|merge|replace|abort|applyCloud|conflict' lib/features/library/data/local/sqlite_library_store.dart | Select-Object -First 65
rg -n 'title:|showModal|isStaging|isOnWeb|online|flags|staging' lib/features/chat/presentation/operational_chat_provider.dart lib/features/friends/presentation/providers/friends_provider.dart lib/features/groups/presentation/groups_provider.dart
rg -n 'markDeleted|trash|purge|days:|SharedPreferences|getInstance' lib/features/library/presentation/providers/library_provider.dart lib/features/library/presentation/screens/storage_album_screen.dart lib/features/library/application/library_photo_note_deletion_service.dart
rg -n 'channel\(|onPostgresChanges|SharedPreferences' lib/features/home lib/features/language_profile lib/core/theme
````

#### source known mismatch raw candidate

````powershell
rg -n -C 3 'skill_level|total_coins|wrong_count|study_points|photo_note_id|scan_runs|gemini_model_health' lib/features/home/data/repositories/vocab_repository.dart lib/features/library/data/remote/supabase_library_sync_gateway.dart supabase/migrations/20260815141623_add_gemini_model_health.sql supabase/migrations/20260829152311_add_gemini_model_circuit_breaker.sql
rg -n 'const .*default|_is.*Enabled|bool.fromEnvironment|createRandomUuidV4' lib/features/settings/presentation/screens/settings_screen.dart lib/features/library/application/library_sync_worker.dart lib/features/mini_games/presentation/providers/lesson_completion_sync_provider.dart
````

#### generate static appendices

````powershell
@'
from pathlib import Path
import hashlib, re, subprocess, sys, zipfile
scratch = Path(sys.argv[1])
def call(*a):
    return subprocess.run(a,capture_output=True,encoding='utf-8',errors='replace').stdout.rstrip()
def fence(s,kind='text'):
    f=chr(96)*max(3,1+max((len(m.group()) for m in re.finditer(r'\x60+',s)),default=0))
    return f+kind+'\n'+s+'\n'+f
parts=['## Evidence appendix']
def run(title,*a):
    raw=call(*a)
    parts.extend(['### '+title,fence(subprocess.list2cmdline(a),'powershell'),fence(raw or '(no stdout)')])
    return raw
files=call('git','ls-files','-co','--exclude-standard').splitlines()
tree={}
for file in files:
    cursor=tree
    comps=file.split('/')
    for i,name in enumerate(comps[:3]):
        cursor=cursor.setdefault(name+('/' if i<len(comps)-1 else ''),{})
def draw(tree,prefix=''):
    nodes=sorted(tree.items(),key=lambda kv:(not kv[0].endswith('/'),kv[0].lower()))
    for i,(name,kids) in enumerate(nodes):
        last=i==len(nodes)-1
        yield prefix+('└── ' if last else '├── ')+name
        yield from draw(kids,prefix+('    ' if last else '│   '))
parts+=['### Repository tree','Input is git ls-files -co --exclude-standard, reduced to the first three path components. Ignored files and empty directories are outside the listing.',fence('.\n'+'\n'.join(draw(tree)))]
run('Git branch and working changes at audit start','git','status','--short','--branch')
run('Commit history','git','log','--oneline','-20')
todo=run('TODO, FIXME and HACK','rg','--color','never','-n','--no-heading',r'\b(TODO|FIXME|HACK)\b','lib','supabase/functions','supabase/migrations','test','tool','android','ios','-g','!*.lock')
parts+=[fence('len(stdout.splitlines()) = '+str(len(todo.splitlines()))+'\n'+'\n'.join('len(re.findall(r"\\b'+k+'\\b", stdout)) = '+str(len(re.findall(r'\b'+k+r'\b',todo))) for k in ['TODO','FIXME','HACK']))]
lock=Path('pubspec.lock').read_text(encoding='utf-8')
pub=Path('pubspec.yaml').read_text(encoding='utf-8')
scope=False
deps=[]
for i,line in enumerate(pub.splitlines(),1):
    if line in ('dependencies:','dev_dependencies:'): scope=True
    elif line=='flutter:': scope=False
    dep=re.fullmatch(r'  (\w+):\s*(.*)',line)
    if not(scope and dep): continue
    name,constraint=dep.groups()
    match=re.search(r'^  '+re.escape(name)+r':\n(?:(?!^  \w+:).*\n)*?    version: ("?[^"\n]+"?)$',lock,re.M)
    version=match.group(1).strip('"') if match else '—'
    hits=call('rg','--color','never','-n','-m','1','package:'+name+'[/"]','lib','test','tool','-g','*.dart')
    paths=sorted(hits.splitlines(),key=lambda h:not h.startswith('lib'))
    ref=', '.join(chr(96)+':'.join(h.split(':',2)[:2]).replace('\\','/')+chr(96) for h in paths[:2])
    notes={'flutter_lints':'Analyzer include at analysis_options.yaml:7.','video_player_win':'See plugin references below.','flutter':'Flutter SDK package.','flutter_test':'Flutter SDK test harness.'}.get(name,'')
    deps.append(f'| {name} | {constraint or "Flutter SDK"} | {version} | pubspec.yaml:{i} | {ref or "No direct Dart import found."} {notes} |')
parts+=['### Direct dependency inventory','Declarations and lockfile versions with representative source hits from rg -n -m 1 package:<dependency> lib test tool -g *.dart. Plugin and tooling use can occur without a Dart import.','| Dependency | Constraint | Lockfile | Declaration | Evidence |\n|---|---|---|---|---|\n'+'\n'.join(deps)]
run('Desktop plugin, audio and confetti references','rg','--color','never','-n','video_player_win|audioplayers|confetti','lib','test','tool','macos','pubspec.yaml','pubspec.lock')
p=Path('build/app/outputs/flutter-apk/app-debug.apk')
with zipfile.ZipFile(p) as z:
    base='assets/flutter_assets/'
    asset=base+'assets/config/client.config'
    names=z.namelist()
    manifest=z.read(base+'AssetManifest.bin')
    checks=[str(p),*[n for n in names if n.startswith(base) and ('AssetManifest' in n or 'client.config' in n)],'root .env ZIP entry: '+str(base+'.env' in names),'dotenv basenames under flutter_assets: '+str([n for n in names if n.startswith(base) and Path(n).name.startswith('.env')]),'manifest .env markers: '+str(re.findall(rb'[\w./-]+\.env(?:\.[\w-]+)?(?=[^A-Za-z0-9_.-]|$)',manifest)),'client.config listed by manifest: '+str(b'assets/config/client.config' in manifest),'APK config matches checkout bytes: '+str(hashlib.sha256(z.read(asset)).digest()==hashlib.sha256(Path('assets/config/client.config').read_bytes()).digest())]
parts+=['### Existing APK asset listing','Python ZipFile.namelist(), binary AssetManifest.bin byte checks and SHA-256 equality. No configuration bytes printed.',fence('\n'.join(checks))]
run('Repository asset and template declarations','rg','--color','never','-n',r'^\s*- .*config|^\s*- .*\.env|^\s*SUPABASE_[A-Z_]+\s*=','pubspec.yaml','.env.example','assets/config/client.config','-o')
rg=['rg','--color','never','--sort','path','-n','-U','-i','--no-heading']
sql=['supabase/migrations','supabase/schema','-g','*.sql']
run('SQL table definitions in migrations and checked-in snapshot',*rg,r'(?m)^[ \t]*create\s+table\s+(?:if not exists\s+)?[^;]+;',*sql)
run('SQL column and constraint changes, indexes, RLS switches and triggers',*rg,r'(?m)^[ \t]*(?:alter\s+table\s+[^;]+|create\s+(?:unique\s+)?index\s+[^;]+|create\s+(?:constraint\s+)?trigger\s+[^;]+|drop\s+(?:index|trigger|table)\s+[^;]+);',*sql)
run('SQL policy definitions and role grants',*rg,r'(?m)^[ \t]*(?:(?:create|drop|alter)\s+policy\s+[^;]+|(?:grant|revoke)\s+[^;]+);',*sql)
run('SQL routine signatures, enum and view definitions, cron and bucket references',*rg,r'(?m)^[ \t]*(?:create\s+(?:or\s+replace\s+)?(?:function|procedure)\s+[\s\S]*?\breturns\b[^\n]*|create\s+(?:or\s+replace\s+)?(?:(?:materialized\s+)?view|type)\s+[^;]+;|(?:perform|select)\s+cron\.(?:schedule|unschedule)\b[^;]+;|insert\s+into\s+storage\.buckets\b[^;]+;)',*sql)
run('SQL source file history','rg','--files','--sort','path',*sql)
run('Dart data access, table constants and row codecs','rg','--color','never','-n','-U','--no-heading',r"\.from\((?:'[^']+'|_[A-Za-z]\w*|bucketName)\)|\.rpc\(\s*'[^']+'|onPostgresChanges\(|(?:[Tt]able|ucketName)\s*=\s*'[^']+'|\.fromRemote\(|\w+From(?:Remote|Rpc|Cloud)\(",'lib','-g','*.dart')
run('Screen, sheet, page and route declarations','rg','--color','never','-n','--no-heading',r"""path:\s*['"]|^class\s+[A-Z]\w*(?:Screen|Dialog|Sheet|Page)\b""",'lib','-g','*.dart')
run('Orphaned entry points and rollout gates','rg','--color','never','-n','--no-heading',r'scanAndNavigate|ScanResultOverlayScreen|SelectedVocabScreen|NotificationCenterScreen|connectorSubtleCurveMaxLength|NO_FALLBACK_CODES|MODEL_CHAIN|Paywall|PaymentService|VocabRepository|NotificationSupabaseDataSource|SoloArenaSupabaseDataSource|ShopSupabaseDataSource|stagingRef','lib','test','supabase/functions','-g','*.dart','-g','*.ts')
pattern=r'AIza[0-9A-Za-z_-]{35}|sb_secret_[0-9A-Za-z_-]{12,}|sbp_[0-9a-fA-F]{30,}|eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{10,}'
run('Redacted history scan for known credential shapes','git','log','--all','--full-history','--format=%H','--name-only','-G',pattern,'--','.env','.env.example','assets','lib','supabase','README.md','docs','tool')
run('History of the dotenv path','git','log','--all','--full-history','--format=%h %s','--','.env')
evidence='\n\n'.join(parts)
assert not re.search(pattern,evidence),'Credential-shaped value in evidence!'
(scratch/'audit-appendix.md').write_text(evidence,encoding='utf-8')
print('Appendix generated with credential-shape assertion.')
print('\n'.join(checks))
print('\n'.join(deps))
print('TODO/FIXME/HACK matching lines:',len(todo.splitlines()))

'@ | Set-Content -Encoding utf8 -LiteralPath 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-appendix.py'
py 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-appendix.py' 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd'
````

#### business and mapping anchors

````powershell
rg -n '^final class |^class ' lib/features/library/domain/entities/{photo_note,media_asset}.dart
````

#### schema profile and legacy comparison

````powershell
$auditF = 'supabase/migrations/20260725204011_initial_schema.sql'
rg -n -A 12 'create table if not exists public\.(user_vocab_progress|solo_arena_matches|photo_notes|shop_purchases|chat_messages|vocabularies)' $auditF
rg -n 'study_points|correct_count|last_reviewed|is_learned|purchased_at|completed_at|remaining|total_coins|notification_type|is_read|status' lib/features/home/data/repositories/vocab_repository.dart lib/features/pet_shop/data/datasources/shop_supabase_datasource.dart lib/features/solo_arena/data/datasources/solo_arena_supabase_datasource.dart lib/features/notifications/data/datasources/notification_supabase_datasource.dart
rg -n 'auth/v1/user|Authorization|SUPABASE_|\.timeout|constructor' supabase/functions/_shared/auth.ts lib/core/services/gemini_vision_service.dart
rg -n 'kind|parent_id|threshold|MAX_|image_base64|client_request_id' supabase/functions/gemini-vision-scan/image_payload.ts supabase/functions/gemini-vision-scan/detection_hierarchy.ts
rg -n -i 'create table.*(teachers|identity|group)|create function.*(teacher|group)|storage\.buckets' supabase/migrations/20261013120000_add_teacher_identity_contract.sql supabase/migrations/20261013140000_add_learning_groups.sql supabase/migrations/20260929132557_add_chat_album_image_shares.sql supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql
````

#### feature anchors

````powershell
rg -n 'label|correct|save|Annotat|VocabCanvasOverlay|Storage' lib/features/ai_scan/presentation/screens/photo_scan_bottom_sheet.dart | Select-Object -First 52
rg -n 'context.push|Lesson|period|Daily|review' lib/features/home/presentation/screens/home_screen.dart | Select-Object -First 55
rg -n 'Speech|speak|look|word|review|practice' lib/features/library/presentation/screens/storage_album_detail.dart | Select-Object -First 45
rg -n '^final class |^class ' lib/features/library/domain/entities/photo_note.dart lib/features/library/domain/entities/media_asset.dart lib/features/library/domain/entities/scan_models.dart lib/features/library/domain/entities/album_models.dart lib/features/chat/domain/operational_chat.dart lib/features/friends/domain/entities/friend_entity.dart
rg -n 'EXIF|Exif|orientation|fallback|reject' test/features/ai_scan -g '*compress*' lib/features/ai_scan/data/services/scan_image_compressor.dart
````

#### working change checksum before report

````powershell
$auditPaths = @('lib/features/chat/presentation/operational_chat_overlay.dart','lib/features/chat/presentation/operational_social_group_creator.dart','lib/features/chat/presentation/operational_social_group_sheet.dart','test/features/chat/operational_social_group_ui_test.dart')
Get-FileHash -Algorithm SHA256 -LiteralPath $auditPaths | ForEach-Object { $_.Hash + ' ' + (Resolve-Path -Relative -LiteralPath $_.Path) }
git diff --check
````

#### source exact slices

````powershell
$auditSlices = @{
 'supabase/functions/gemini-vision-scan/index.ts'=@('59-89','220-238','318-349','392-445','590-654');
 'supabase/functions/gemini-vision-scan/image_payload.ts'=@('80-127');
 'supabase/functions/gemini-vision-scan/scan_gateway.ts'=@('1-43');
 'supabase/functions/chat-translation-worker/index.ts'=@('9-55');
 'supabase/functions/chat-translation-worker/handler.ts'=@('38-84');
 'lib/features/ai_scan/data/services/scan_image_compressor.dart'=@('11-60');
 'lib/features/home/data/repositories/vocab_repository.dart'=@('47-74');
 'lib/features/settings/presentation/screens/settings_screen.dart'=@('560-617');
 'lib/features/library/presentation/providers/library_sync_provider.dart'=@('12-36');
 'lib/features/library/application/library_sync_worker.dart'=@('288-330')
}
foreach ($auditEntry in $auditSlices.GetEnumerator()) {
  $auditLines = Get-Content -Encoding utf8 -LiteralPath $auditEntry.Key
  foreach ($auditRange in $auditEntry.Value) {
    $auditStart,$auditEnd=$auditRange.Split('-')
    for ($auditI=[int]$auditStart; $auditI -le [int]$auditEnd -and $auditI -le $auditLines.Count; $auditI++) { '{0}:{1}:{2}' -f $auditEntry.Key,$auditI,$auditLines[$auditI-1] }
  }
}
````

#### second history scan

````powershell
@'
from pathlib import Path
import re, subprocess
args=['git','log','--all','--full-history','--format=commit %H','-p','--no-ext-diff','--no-color','--','.']
p=subprocess.Popen(args,stdout=subprocess.PIPE,encoding='utf-8',errors='replace')
pattern=re.compile(r'AIza[0-9A-Za-z_-]{35}|sb_secret_[0-9A-Za-z_-]{12,}|sbp_[0-9a-fA-F]{30,}|eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{10,}|sk-[A-Za-z0-9_-]{32,}|ghp_[A-Za-z0-9]{36}')
env_name=re.compile(r'^[-+]\s*(SUPABASE_ANON_KEY|GEMINI_API_KEY|VILAO_API_KEY|SUPABASE_SERVICE_ROLE_KEY)\s*=')
found=set()
configs=set()
commit=file=''
for line in p.stdout:
    if line.startswith('commit '):
        commit=line.split()[1]
    elif line.startswith('diff --git '):
        file=line.strip().split(' b/',1)[-1]
    elif line.startswith(('+','-')) and not line.startswith(('+++','---')):
        if pattern.search(line):
            found.add((commit,file))
        if file=='.env' and env_name.search(line):
            configs.add((commit,file,env_name.search(line)[1]))
print('git log exit:',p.wait())
print('Credential-shaped diff lines. Output is commit and path only:')
for row in sorted(found): print(*row)
print('Historical .env assignment names. Values omitted:')
for row in sorted(configs): print(*row)
'@ | py -
````

#### specific final anchors

````powershell
rg -n 'GEMINI_HEALTH_STORE|PROMPT\s*=|buildScanPrompt|healthStore:|providerMode|legacy_area|request_id' supabase/functions/gemini-vision-scan/index.ts supabase/functions/gemini-vision-scan/scan_gateway.ts
rg -n 'case|status|verified|default|placeholder' lib/features/onboarding/presentation/screens/onboarding_wizard_screen.dart | Select-Object -First 35
rg -n 'test\(|testWidgets\(|skip:' test/features/chat/operational_social_group_ui_test.dart test/features/library/data/remote/library_sync_staging_e2e_test.dart | Select-Object -Last 14
rg -n 'static const String bucketName|return .*jpg|relativePath|resolve.*Path' lib/core/services/storage_service.dart lib/features/chat/data/operational_chat_supabase_gateway.dart
rg -n 'photo_notes|chat_album_images|cron\.schedule|vault\.decrypted' supabase/migrations/20260903120000_add_library_cloud_storage_contract.sql supabase/migrations/20260929132557_add_chat_album_image_shares.sql supabase/migrations/20260918130000_add_chat_translation_worker_wakeup.sql | Select-Object -Last 45
rg -n 'FlutterError\.onError|PlatformDispatcher\.instance\.onError|runZonedGuarded|FirebaseCrashlytics|Sentry|localizationsDelegates|supportedLocales|flutter_localizations|gen_l10n' lib pubspec.yaml
rg -n 'ThemeMode|SharedPreferences|theme' lib/core/theme/theme_provider.dart lib/app.dart
rg -n 'grant|revoke|create policy' supabase/migrations/20260729074440_harden_users_arena_and_photo_notes_rls.sql
rg -n 'class |rpc\(|watch' lib/features/home/presentation/providers/streak_flame_provider.dart lib/features/groups/presentation/group_management_sheet.dart | Select-Object -First 24
````

#### appendix inspection

````powershell
$auditFile='C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-appendix.md'
Get-Item -LiteralPath $auditFile | Select-Object Length
Select-String -LiteralPath $auditFile -Pattern '^###|^len\(' | ForEach-Object Line
rg -n '\b(temporary|functions\.gemini|functions\.chat|Supabase|placeholder)\b' .env.example -o
````

#### narrow source details

````powershell
rg -n -i 'hierarchy|contained_object|component|object, part|schema_version' docs/scan-feature.md scan_feature_handoff.md PROJECT_STATUS.md supabase/functions/gemini-vision-scan/scan_prompt.ts | Select-Object -First 35
rg -n 'BigInt|BigInt\.|_validate|autoCorrection|keepExif|hasJpeg' lib/features/ai_scan/data/services/scan_image_compressor.dart
rg -n 'album.*jpg|\.jpg|storageKey|objectPath' lib/features/chat/data/operational_chat_supabase_gateway.dart lib/core/services/storage_service.dart | Select-Object -First 28
rg -n 'create table|revoke all on table' supabase/migrations/20260918120000_add_chat_translation_queue_claim.sql
rg -n 'local.*lesson|persist|attempt|reward' lib/features/mini_games/application/lesson_session_controller.dart | Select-Object -Last 34
rg -n 'nextReview|Future<|^final class' lib/features/library/domain/entities/learning_models.dart | Select-Object -First 22
rg -n 'OAuth|google|apple|signIn|confirmation' lib/features/auth/presentation/screens/auth_screen.dart | Select-Object -First 30
rg -n 'initial.*memory|init|cache' lib/main.dart | Select-Object -First 20
````

#### appendix scope and schema snapshot diagnostic

````powershell
$auditLines = Get-Content -Encoding utf8 -LiteralPath 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-appendix.md'
for ($auditI=0; $auditI -lt $auditLines.Count; $auditI++) { if ($auditLines[$auditI] -match '^###') { "$($auditI + 1) $($auditLines[$auditI])" } }
rg -n -i 'create table.*(ai_scan_requests|daily_missions|learning_groups|chat_conversations|gemini_model_health)|create (or replace )?function.*(pull_library_delta|submit_lesson_completion)' supabase/schema/supabase_schema_final_secure.sql supabase/migrations
rg --files --hidden -g lcov.info -g '!.git/**' -g '!node_modules/**' -g '!build/**'
````

#### schema identifiers and image paths

````powershell
rg -n -i '^\s*create table (if not exists )?([a-z]+\.)?[a-z_]+' supabase/migrations -o
rg -n 'objectPath|album_images|normalized|photoNoteObjectPath|jpeg' lib/features/chat/domain/operational_chat.dart lib/core/services/storage_service.dart
rg -n -i 'EXIF|orientation' docs/scan-feature.md scan_feature_handoff.md test/features/ai_scan lib/features/ai_scan -g '*.dart' -g '*.md' | Select-Object -First 26
rg -n 'CREATE OR REPLACE FUNCTION.*(lesson|flame)' supabase/migrations/20260930160000_add_lesson_completion_sync.sql supabase/migrations/20261004120000_settle_lesson_rewards.sql supabase/migrations/20261008130000_add_daily_flame_checkin.sql
rg -n 'scan_attempt|openAi|Google|readEnv' supabase/functions/gemini-vision-scan/scan_gateway.ts
rg -n 'is_correct|correctCount|correct_count|sourceFingerprint|checkpoint|correct' lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart | Select-Object -First 20
````

#### specific policy and scan details

````powershell
rg -n 'using\s*\(\s*true\s*\)|enable row level security|force row level security|revoke all on (table|schema)|^CREATE TABLE private' supabase/migrations/20260725204011_initial_schema.sql supabase/migrations/20260918120000_add_chat_translation_queue_claim.sql supabase/migrations/20260828174457_restrict_ai_scan_ledger_service_role.sql
rg -n 'noteId|messageId|image\.|owner\.userId' lib/features/chat/application/operational_chat_relay.dart | Select-Object -First 38
rg -n 'isCorrect|grade|sync_lesson_completion|p_.*' lib/features/mini_games/data/remote/supabase_lesson_completion_sync_gateway.dart
rg -n 'import.*scan_prompt|PROMPT|openAi' supabase/functions/gemini-vision-scan/index.ts
rg -n 'create or replace function|enable row level|grant|revoke' supabase/migrations/20261013120000_add_teacher_identity_contract.sql -i | Select-Object -First 36
rg -n 'softDelete|restore|dispose|clear|scoped' lib/features/language_profile/application/language_profile_store.dart lib/features/onboarding/application/onboarding_status_store.dart lib/features/library/application/library_photo_note_deletion_service.dart
````

#### remaining documentation and SQL comparisons

````powershell
rg -n -i 'gemini[- ](1\.5|2\.5|3\.5|3\.6|3\.7)|model.chain|load .*\.env|only staging|staging only|không.*(upload|đồng bộ).*scan' -g '*.md' -g '!docs/baselines/**' -g '!node_modules/**' . | Select-Object -First 105
rg -n -i 'total_coins|update.*users|user_client_update|user_.*guard|security definer' supabase/migrations/20260729074440_harden_users_arena_and_photo_notes_rls.sql supabase/migrations/20261004120000_settle_lesson_rewards.sql | Select-Object -First 45
Get-Content -LiteralPath lib/features/pet_shop/data/datasources/shop_supabase_datasource.dart -Encoding utf8 | Select-Object -Skip 36 -First 30
rg -n 'purchase|sku|amount|transaction_id' supabase/migrations/20260725204011_initial_schema.sql
````

#### source table index

````powershell
@'
from pathlib import Path
from collections import defaultdict
import re,sys
out=[]
origins=defaultdict(list)
fields=defaultdict(set)
keys={'user_id','created_at','updated_at','deleted_at'}
paths=sorted(Path('supabase/migrations').glob('*.sql'))
table_re=re.compile(r'(?im)^[ \t]*create\s+table\s+(?:if\s+not\s+exists\s+)?((?:public|private)\.\w+)\s*\(([\s\S]+?)^\s*\);')
alter_re=re.compile(r'(?im)^[ \t]*alter\s+table\s+(?:(?:if\s+exists|only)\s+)?((?:public|private)\.\w+)\s+([^;]+);')
field_re=re.compile(r'(?im)^[ \t]*(user_id|created_at|updated_at|deleted_at)\b')
add_re=re.compile(r'(?i)\b(add|drop)\s+column\s+(?:if\s+(?:not\s+)?exists\s+)?(user_id|created_at|updated_at|deleted_at)\b')
rls=defaultdict(list)
for path in paths:
    body=path.read_text(encoding='utf-8-sig')
    for m in table_re.finditer(body):
        table=m[1].lower()
        origins[table].append(f'{path.as_posix()}:{1+body.count(chr(10),0,m.start(1))}')
        fields[table].update(n.lower() for n in field_re.findall(m[2]))
    for m in alter_re.finditer(body):
        table=m[1].lower()
        for op,col in add_re.findall(m[2]):
            if op.lower()=='add': fields[table].add(col.lower())
            else: fields[table].discard(col.lower())
        if re.search(r'\b(?:enable|disable|force)\s+row\s+level\s+security\b',m[2],re.I):
            rls[table].append(f'{path.as_posix()}:{1+body.count(chr(10),0,m.start(1))}')
out.extend(['### Source table ownership and timestamp index',
'Migrations only. Algorithm matches check-in CREATE TABLE blocks for public/private schemas and scans ALTER TABLE statements for explicit ADD/DROP COLUMN and RLS switches. A dash means no matching source clause. Conditional migrations, dynamic SQL, inheritance, renamed columns and applied state require catalog verification. See the raw statements for exact types/defaults and keys.',
'| Relation | user_id | created_at | updated_at | deleted_at | CREATE source | RLS switch source |',
'|---|---|---|---|---|---|---|'])
for table in sorted(origins):
    values=['yes' if k in fields[table] else '—' for k in ('user_id','created_at','updated_at','deleted_at')]
    out.append('| '+' | '.join([table,*values,', '.join(origins[table]),', '.join(rls[table]) or '—'])+' |')
Path(sys.argv[1]).write_text('\n'.join(out)+'\n',encoding='utf-8')
print('len(origins) =',len(origins))

'@ | Set-Content -Encoding utf8 -LiteralPath 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-table-index.py'
py 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-table-index.py' 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-table-index.md'
Get-Content -Encoding utf8 -LiteralPath 'C:/Users/LEGION/AppData/Local/Temp/CapyVocab-audit-f57e2ebd/audit-table-index.md' | Select-Object -First 9
````

#### Delivery and verification

````powershell
py audit-finalize.py <scratch> <workspace>
git status --short --branch --untracked-files=all
git diff --check
Get-Item -LiteralPath docs/audit/PROJECT_AUDIT.md
Get-FileHash -Algorithm SHA256 -LiteralPath <the pre-existing changed paths>
````

### 2. VERIFIED / INFERRED / UNKNOWN counts

Counted lines beginning with a bullet or table row immediately followed by the exact bracketed finding marker. Appendix, repeated descriptions, and summary status cells are outside this count.

| Status | Count |
|---|---:|
| VERIFIED | 72 |
| INFERRED | 2 |
| UNKNOWN | 14 |

### 3. Access and verification gaps

- Production Supabase returned HTTP 403 for catalog, migration history, advisors and deployed function listing. The public OpenAPI metadata endpoint returned HTTP 401. Live drift, grants, exact schema, deployment versions and runtime model remain unknown.
- Flutter SDK lookup failed. Fresh build, analyze, Flutter test totals and LCOV coverage are unavailable. No active iOS build runner or production/device acceptance evidence was available.
- Source-based inventories and raw extracts are recorded above. Dynamic SQL, environment-dependent code paths, and production end-to-end behavior remain outside the verified scope.
