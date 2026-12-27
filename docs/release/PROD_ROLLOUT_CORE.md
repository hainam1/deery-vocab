# Core production rollout · Phase P2 rehearsal record

## 2026-12-28 friend quests, support QR, letter-fill typing fix · done

- Migration `20261231120000_add_friend_quests.sql` applied. Backup first:
  `CapyVocabApp-backup-20261224/before-friend-quests/`.
- Production after: 114 quests; `quest_progress` identical to the local result;
  users (23), coins (38,239) and claims (26) unchanged.
- Code `e718178`; web build `20261227171237`, version
  `2e727902-9e34-4cf0-9851-7495aa958f3b`. Previous build kept in
  `build/web_live_until_20261228_support`.
- Verified on deeryvocab.com: version, main bundles and the QR image match the
  build; policy pages answer 200.
- Not tried on a real phone or browser: typing in the letter game, scanning the
  QR code, claiming the two quests.
- Web rollback: swap the build folder back and deploy. The quests can stay.

## 2026-12-27 terms, consent record and chat safety · done

Carried out on 2026-12-27 with approval, in this order, after a new restore point (`before-terms-and-chat-safety`):

1. `20261231100000_record_terms_acceptance.sql` and `20261231110000_add_chat_safety.sql`. 23 accounts, 14 friend rows, 34 messages and 38,239 coins as before; the changed and new functions equal the tested ones and are closed to `anon`.
2. The web version (`71e9b583`, build number `20261227163855`, commit `e33b5b0`), with `/terms`, `/payment` and `/pro`. The live files match the build. The version before it is kept in `build/web_live_until_20261227_chatsafety`; it also works with the new database, but asks nobody to agree and has no block or report.

**Not done on Production:** agreeing to the terms, blocking, reporting and the word filter with real accounts; the report page of the admin console. Nothing is sold; the seller's details are not filled in. The phone apps are not published.

## 2026-12-27 arena for fun, no stakes and no match rewards · done

Carried out on 2026-12-27 with approval, in this order, after a new restore point (`before-arena-for-fun`):

1. `20261230100000_remove_arena_stakes.sql`. No new tables. No match had an open stake. 23 accounts, 54 matches and 38,239 coins as before; the two changed functions equal the tested ones and are closed to `anon`.
2. The web version (`738ca575`, build number `20261227154957`, commit `2595998`). The live files match the build. The version before it is kept in `build/web_live_until_20261227_arenafun`; its coin slider does nothing against the new database.

**Not done on Production:** a match between two signed-in accounts. The phone apps are not published; their coin slider now does nothing.

## 2026-12-27 guide for new users, five guide pages · done

Carried out on 2026-12-27 with approval. Web only, no migration:

1. The web version (`662a89e6`, build number `20261227145519`, commit `a9f935b`). The live files match the build. The version before it is kept in `build/web_live_until_20261227_guide`.

**Not done on Production:** the first steps with a new account and a real scan. The phone apps are not published.

## 2026-12-27 pins and class notices in the chat, photos of friends · done

Carried out on 2026-12-27 with approval, in this order:

1. `20261229110000_pin_class_announcements.sql` (one default) and the web builds `20261226181820` and `20261226182914`.
2. After a new restore point (`before-chat-pins`): `20261229120000_chat_message_pins.sql`. One new private table, three functions. 20 accounts, 5 classes, 11 chats and 27 messages as before; closed to `anon`.
3. The web version (`8d2f60c5`, build number `20261226190042`). The live files match the build. The version before it is kept in `build/web_live_until_20261227_chatpins` and also works with the new database.

**Not done on Production:** pinning a message and saving a photo with real accounts. The phone apps are not published.

## 2026-12-27 tools for leading a class or a group chat · done

Carried out on 2026-12-27 with approval, in this order, after a new restore point (`before-group-tools`):

1. `20261229100000_group_tools_for_teachers.sql`. Thirteen functions and one wider check, no new tables. 20 accounts, 4 classes and 10 chats as before; closed to `anon`.
2. The web version (`d6ad0a2a`, build number `20261226175730`). The live files match the build. The version before it is kept in `build/web_live_until_20261227_grouptools` and also works with the new database.

**Not done on Production:** adding, removing and deleting with real accounts. The phone apps are not published.

## 2026-12-26 friends stay online for five minutes · done

Carried out on 2026-12-26 with approval, in this order, after a new restore point (`before-friends-stay-online`):

1. `20261228120000_keep_friends_online_after_leaving.sql`. One function, no table changes. 20 accounts, 12 friend rows and 32,777 coins as before; closed to `anon`.
2. The web version (`4010c7c8`, build number `20261226071058`): it says "here" again when the session is renewed, and the privacy page names the five minutes. The live files match the build. The version before it is kept in `build/web_live_until_20261226_stayonline` and also works with the new database.

From this release on, the web is built and published from the `deery-vocab` folder.

**Not done on Production:** a look at the dots with two people on two phones. The phone apps are not published.

## 2026-12-26 open pages move to a new version by themselves · done

Web only, with approval: `86686b6a`, build number `20261226051903`. An open page looks for a new build number every 5 minutes and on return to the tab, and loads it while the tab is hidden or on moving between the main pages; otherwise a small bar offers it. No migration, no function change. The live files match the build. The version before it is kept in `build/web_live_until_20261226_selfupdate`.

Pages opened before this release do not have the check yet and need one reload by hand. Build every later release with `deploy/cloudflare/build.sh`: without its number, open pages do not notice the release.

**Not done on Production:** an open page moving to a later version; that needs the next release. It was tried on a local server with two builds. Safari and real phones were not tried.

## 2026-12-26 flashcards in the fun corner · done

Web only, with approval: `c95e69be`. The buttons "Flashcard" and "Lớp học" left Home; flashcards are the wide first tile of "Góc vui", classes open from Friends and the side menu. No migration, no function change. The live files match the build. The version before it is kept in `build/web_live_until_20261226_flashcards`.

## 2026-12-26 shorter scan sheet · done

Web only, with approval: `09eac586`. The topics are a list behind one line, and the scans left are a line under the title. No migration, no function change. The live files match the build. The version before it is kept in `build/web_live_until_20261226_scansheet`.

## 2026-12-26 scans for a topic, words by topic · done

With approval, in this order. No migration.

1. The function `gemini-vision-scan`, version 48. Version 47 is kept in `CapyVocabApp-backup-20261224/gemini-vision-scan-v47`; the rollback command is in `db_status.md`.
2. The web version (`a6471632`). The live files match the build. The version before it is kept in `build/web_live_until_20261226_topics` and also works with the new function.

**Not done on Production:** a scan with a signed-in account. The phone apps are not published.

## 2026-12-26 map button between the arrows · done

Web only, with approval: `7fd5086e` (the button moved), then `e220d469` (its name is now "Đổi bản đồ"). No migration. The live files match the build. The versions before are kept in `build/web_live_until_20261226_themebutton` and `build/web_live_until_20261226_maplabel`.

## 2026-12-26 friends see who is online, short map again · done

Carried out on 2026-12-26 with approval, in this order, after a new restore point (`before-friends-presence`):

1. `20261228110000_show_friends_who_is_here.sql`. One function, no table changes. 20 accounts and 32,777 coins as before; closed to `anon`.
2. The web version (`9197c999`). The version before it is kept in `build/web_live_until_20261226_presence` and also works with the new database.

**Not done on Production:** a look at the dots with two signed-in accounts. The phone apps are not published.

## 2026-12-26 friends play at the same time, full map, two reported errors · done

Carried out on 2026-12-26 with approval, in this order, after a new restore point (`before-live-arena`):

1. `20261228100000_play_friend_matches_live.sql`. Afterwards: 20 accounts and 49 matches as before, the 6 open matches closed (one friend match won by the player who had finished, five practice matches cancelled), `arena-sweep` running every minute, `get_arena_live` closed to `anon`.
2. The web version (`7e8a0b53`). The live files match the build, and the sign-in page opened in a fresh browser. The version before it is kept in `build/web_live_until_20261226_livearena`. That version cannot play friend matches on the new database.

The two errors on the "Lỗi" list of the admin page: a label with a very short word failed at about one place in twenty because of rounding (fixed here, with a test), and the fill-in lesson opened the keyboard before its field was ready (already fixed in the web version of the evening of 2026-12-25).

**Not done on Production:** a match between two signed-in accounts. The phone apps are not published.

## 2026-12-25 Home without the large scan button, map above Góc vui · done

Web only, with approval: version `7da720a2`, no migration. The live files match the build. The version before it is kept in `build/web_live_until_20261225_maphome`.

## 2026-12-25 simpler Home and one class for homework and the race · done

Carried out on 2026-12-25 with approval, in this order, after a new restore point (`before-shared-class`):

1. `20261227100000_share_class_battle_with_study_class.sql`. Afterwards: 20 accounts as before, the one race class linked to a study class with its member, no class function open to `anon`.
2. The web version (`7d441572`). The live files match the build, and the sign-in page opened in a fresh browser. The version before it is kept in `build/web_live_until_20261225_sharedclass`.

**Not done on Production:** the new screens with a signed-in account. The phone apps are not published.

## 2026-12-25 thirteenth update · messages to everyone, everyone can lead a group, scene sounds · done

Carried out on 2026-12-25 with approval, in this order, after a new restore point:

1. `20261226100000_let_everyone_lead_groups.sql` and `20261226110000_add_app_announcements.sql`. Afterwards: 18 accounts as before, only the four link challenge functions open to `anon`, RLS on every public table and on both new private tables.
2. The web version, with the 36 scene sounds. The live files were compared with the build, and the sign-in page opened in a fresh browser.

**Not done on Production:** a message to everyone, a gift from such a message and a sound with a signed-in account. The phone apps are not published.

## 2026-12-25 twelfth update · plurals, flashcards, "Đúng hay Sai", 3.6 Flash, faster web · done

Carried out on 2026-12-25 with approval, in this order, after a new restore point:

1. Seven migrations, `20261225150000` to `20261225220000`. Afterwards: 14 accounts as before, 10,431 plurals, only the four link challenge functions open to `anon`, RLS on every table.
2. The secret `GOOGLE_TTS_KEY`, then `word-audio` (first deployment) and `gemini-vision-scan`. The scan uses `gem/gemini-3.6-flash` with `gemini-3.5-flash-lite` as backup; no model secret is set.
3. The web version. Cloudflare served the new `main.dart.wasm` with the old `main.dart.mjs` for about a minute; they only work together. Compare both files with the build before calling a release done.

Tried before the release against the local stack: two photos saved with the previous web version were still there in the new one, and the old photo file was gone. **Not done on Production:** a scan and a spoken word with a signed-in account. The arena words are not recorded in advance yet. The phone apps are not published.

After a rollback of the web version, photos of a device show again only from the cloud copy.

## 2026-12-25 eleventh update · language profiles for older accounts · done

Carried out on 2026-12-25 with approval, after a new restore point: `20261225140000_ensure_language_profiles.sql`, then the web version. The order does not matter for this one.

## 2026-12-25 tenth update · chat delivery, Pro photo limit, readable text, spoken words · steps 1 and 4 done

Steps 1 and 4 were carried out on 2026-12-25 with approval, after a new restore point. Steps 2 and 3 wait for the Google key. Until then words are read with the voice of the device.

1. Take a restore point, then apply `20261225100000_add_word_audio.sql` (one Storage bucket, two counters, one service-role function) and `20261225110000_sync_chat_read_positions.sql` (one table, one function), `20261225120000_raise_pro_scan_quota.sql` (functions only: fifty photos a day with Deery Pro) and `20261225130000_correct_arena_readings.sql` (three labels). No existing table changes.
2. Store the secret `GOOGLE_TTS_KEY`, a Google Cloud key restricted to the Text-to-Speech API, and deploy `word-audio`.
3. Record the arena words with the scripts in `tool/word_audio` and upload them to the bucket `word-audio`. About 460,000 billed characters, tags included, counted in `private.word_audio_months`.
4. Publish the web version, never before step 1: chat asks Realtime for `chat_read_positions`, and without that table it gets no live updates. The web version that is live now keeps working with the new database.
5. Smoke test: two accounts write to each other and read on a second device; one listening match and the loudspeaker of one saved word that is not in the arena.

To stop all new recordings at once, delete the secret. Words already recorded keep working.

## 2026-12-24 ninth update · find friends by name, arena languages · done

Carried out on 2026-12-25 with approval, in this order, after a new restore point. Accounts, coins and matches are unchanged.

1. Apply, in this order, `20261224310000_find_friends_by_name.sql` (functions only), `20261224320000_arena_vocabulary.sql` (word tables, about 1 MB) and `20261224330000_arena_language_and_level.sql` (language and level of matches and challenge links; replaces the old English word list).
2. Publish the web version. It calls `search_people` and sends a language and a level; published before step 1, friend search and new matches would fail. The web version that is live now works with the new database.
3. Smoke test: search a friend by name, play one practice match in a language other than English.

## 2026-12-24 eighth update · 64 files live · done

The seventh update was carried out on 2026-12-24: restore point, 59 files, client privilege check, web version, smoke test. Accounts and coins are unchanged.

Carried out on 2026-12-24 with approval, in this order, after a new restore point:

1. Apply `20261224260000_add_user_feedback.sql`, `20261224270000_set_scan_daily_quota.sql`, `20261224280000_speed_up_time_zone_check.sql`, `20261224290000_add_gift_codes.sql` and `20261224300000_add_admin_console.sql`. Then add the publisher's address to `private.admin_emails`; the migration leaves the list empty.
2. Store the secrets `FEEDBACK_RESEND_API_KEY` (a Resend key that can only send), `FEEDBACK_TO_EMAIL` and `FEEDBACK_FROM_EMAIL`, then deploy `send-feedback`.
3. Deploy `gemini-vision-scan`. For a spare key add `GEMINI_API_KEY_2`; without it the function works with one key.
4. Publish the web version last: Settings calls `send-feedback` and `redeem_gift_code`, the scan box reads `get_my_scan_quota`, and the app calls `log_app_open`.
5. Send one report with a temporary account, check that it reaches the publisher and that this account cannot open `/admin`, delete the account.

Feedback and sign-up mail share the 100 mails a day of the free Resend plan.

Still open from step 5 of the seventh update: the Facebook provider, Vietnamese mail templates, password rules. Facebook also needs Meta's app review and business verification, see [SOCIAL_SIGN_IN.md](SOCIAL_SIGN_IN.md).

## 2026-12-24 seventh update · Everything at once for deeryvocab.com · 59 files

This replaces the two-wave order below. `20261224250000_harden_social_features.sql` refers to the Chat tables, so all 59 pending files go in chronological order. The rehearsal passed locally with hosted default privileges: 10 accounts and 1000 coins unchanged, 16 SQL suites passed. **Production still needs explicit approval and a restore point.**

Order on the day:

1. Take a restore point: a dump of the schema, `auth` and `public` data, stored off the server.
2. Apply the 59 files in chronological order. Compare accounts, coins and ledger with the dump.
3. Run `client_privileges_security.sql` and check the `anon` function list.
4. Deploy `gemini-vision-scan`. It needs `GEMINI_API_KEY`; `GEMINI_BASE_URL` and `GEMINI_MODEL` are optional. **Done on 2026-12-24 as v42**, ahead of the migrations; v41 accepted calls from anyone. The daily scan limit starts with step 2.
5. Auth settings:
   - Site URL `https://deeryvocab.com`.
   - Redirect URLs `https://deeryvocab.com`, `https://deeryvocab.com/**`, `capyvocab://login-callback/`, `capyvocab://reset-password/`.
   - Google and Facebook on, Facebook without email allowed. Provider callback `https://vmxonxqxrlkssdzsucrg.supabase.co/auth/v1/callback`, see [SOCIAL_SIGN_IN.md](SOCIAL_SIGN_IN.md).
   - Passwords of at least 8 characters and leaked-password protection where the plan has it.
   - **Own SMTP sender. Done on 2026-12-24 with Resend**, 100 mails a day on the free plan; Site URL is set too. Still to do: install `supabase/templates/confirmation.html` and `recovery.html`. The built-in one only writes to members of the Supabase organization, two messages an hour. Without a sender, strangers cannot confirm an email sign-up or reset a password.
6. Publish the web version as described in [deploy/cloudflare](../../deploy/cloudflare/README.md). The build flag `SOCIAL_PRODUCTION=true` opens Friends, Groups and Chat on Production; never use it before step 2.
7. Smoke test with a synthetic account, then remove that account.

Phone release builds: sign with the release key and add `--obfuscate --split-debug-info=<folder>`; keep that folder to read crash reports.

## 2026-12-24 sixth update · Social features and pet avatars · 33 files for rehearsal

Eight migrations join the core wave, last in order: `20261224180000_add_link_challenges.sql`, `20261224190000_add_duo_pets.sql`, `20261224200000_add_daily_hunt.sql`, `20261224210000_add_class_battles.sql`, `20261224220000_add_monthly_recap.sql`, `20261224230000_add_pet_avatars.sql`, `20261224240000_add_journey_avatars_and_balance.sql` and `20261224250000_harden_social_features.sql`. Each passes its own test on the local development database. **The 33-file wave still has to be rehearsed with Production's default privileges.** After the wave the catalog holds 255 items and 112 quests.

> Ship the class-code client update before enabling eight-character codes. Existing six-character invitations remain valid. The hardening migration passed 13 local SQL suites in rolled-back transactions. Rehearse the full sequence with hosted grants and run `client_privileges_security.sql` before deployment.

Before release:

- **Four functions are meant for visitors without an account** and keep `EXECUTE` for `anon`: `open_challenge_link`, `start_challenge_attempt`, `answer_challenge_question` and `finish_challenge_attempt`. On the local database no other function in `public` has it. Production grants new functions to `anon` by default, so check this list again after the rehearsal.
- **Private bucket `daily_hunt`** is created by the migration: 1 MiB a file, JPEG, PNG or WebP. Check afterwards that it is not public.
- **Build phone apps with `--dart-define=PUBLIC_WEB_URL=https://<web address>`.** Without it a phone shares pictures without a link. The web version uses its own address.
- Apply the migrations before publishing the app and the web version; challenge links open on the web version.

## 2026-12-24 fifth update · Trend shop items · Wave is now 25 files

`20261224170000_add_trend_shop_items.sql` joins the core wave, last in order. It only inserts 146 shop items and 23 collection quests; it changes no table, function or grant. After the wave the catalog holds 242 items and 92 quests. It passes the shop and economy tests on the local development database. **The 25-file wave still has to be rehearsed with Production's default privileges.** An older app draws Capy or its default scenery for an item it does not know.

## 2026-12-24 fourth update · Photo sync, languages, Facebook without email · Wave is now 24 files

`20261224140000_allow_facebook_without_email.sql`, `20261224150000_add_learning_languages.sql` and `20261224160000_sync_photos_across_devices.sql` join the core wave, last in order. Each passes its own test on the local development database. **The 24-file wave still has to be rehearsed with Production's default privileges.**

Deploy `gemini-vision-scan` after the migrations and before the app: the new app sends WebP and a learning language, which the older function does not read.

## 2026-12-24 third update · Arena games and social profiles · Wave is now 21 files

`20261224120000_add_arena_games.sql` and `20261224130000_save_social_profiles.sql` join the core wave, last in order. They pass their own tests on the local development database. **The 21-file wave still has to be rehearsed with Production's default privileges**; the tables below cover 19 files. Google and Facebook also need provider settings, see [SOCIAL_SIGN_IN.md](SOCIAL_SIGN_IN.md).

## 2026-12-24 second update · Learning map themes · Wave is now 19 files

`20261224110000_add_learning_map_themes.sql` joins the core wave, last in order. It was rehearsed locally with Production's default privileges; Production was not contacted. After the wave the catalog holds 96 items and 69 quests.

| Check | Outcome |
|---|---|
| Core wave, 19 files | Applied; 72/72 quests and shop, 77/77 economy, 20/20 rollout, 5/5 client privileges, 6/6 parallel sessions |
| Social wave afterwards, 26 files | Applied; the same suites pass with the same counts |

## 2026-12-24 update · Quests and shop expansion · Wave was 18 files

`20261224100000_add_quests_and_shop_expansion.sql` joins the core wave, last in order. It was rehearsed locally with Production's default privileges; Production was not contacted.

| Check | Outcome |
|---|---|
| Core wave, 18 files | Applied; 64/64 quests and shop, 77/77 economy, 20/20 rollout, 5/5 client privileges, 6/6 parallel sessions |
| Social wave afterwards, 26 files | Applied; the same suites pass with the same counts |

The table below describes the earlier 17-file rehearsal.

## 2026-12-23 second update · Production compared read-only · Wave was 17 files

Production was read, never written. It has the expected 23 versions, 10 accounts holding 100 coins each, and no scan requests.

| Check | Outcome |
|---|---|
| Tables, columns, constraints, indexes, policies, triggers, views, RLS, Realtime, buckets, function bodies, grants | Production and a local 23-version build are identical. The only difference is the unused local `pg_net` extension |
| Default privileges | **Production grants every new public table and function to `anon`, `authenticated` and `service_role`; the local CLI does not.** Earlier rehearsals missed this. The rehearsal now sets the same defaults first |
| Core wave on that database: 16 files plus `20261223130000` | Applied; 20/20 rollout, 77/77 economy, 5/5 client privileges, 5/5 parallel sessions; 10 accounts and 1000 coins unchanged, no ledger drift |
| Social wave afterwards: 25 files plus `20261223140000` | Applied; the same SQL suites pass |
| Two waves against chronological order (before the two new files) | 1,432 catalog entries identical |

**Found and fixed.** With hosted defaults, `learning_groups`, `learning_group_members` and `learning_group_announcements` kept write grants for `anon` and `authenticated`. RLS had no write policy, so nothing was exploitable. `20261223140000` removes them. `20261223130000` removes unused write privileges from `anon` on every public table. [client_privileges_security.sql](../../supabase/tests/client_privileges_security.sql) checks both.

**Not proven for the social wave.** On the full schema, `backend_audit`, `group_gt1`, `group_gt3`, `group_gt4` and `social_group_chat` pass through a fixture shim. The other older suites stop on their own fixtures or migration-time assertions and need rework. The app still limits Friends, Groups and Chat to the Staging host.

**Still required.** A restore point, and explicit approval for the Production write.

## 2026-12-23 update · SQL rehearsal passed locally · Production still needs separate approval

This section replaces the older "blocked" and "unrun" SQL results below. They are kept as history.

| Check | Outcome |
|---|---|
| Production order: 23 applied versions, then the 16 selected files | Passed from an empty local database |
| Chronological order: every migration in the repository | Passed from an empty local database |
| [core_rollout_matrix.sql](../../supabase/tests/core_rollout_matrix.sql) | 20/20 on both |
| [economy_arena_security.sql](../../supabase/tests/economy_arena_security.sql) | 77/77 on both |
| [economy_concurrency.sh](../../supabase/tests/economy_concurrency.sh) with real parallel sessions | 5/5 on both |
| Public `complete_onboarding` wrappers before and after the onboarding fix | Byte-identical |
| Browser run on the Production-order database | Sign-up, onboarding, Home, shop, arena, notifications and settings passed |

**Four files joined the original 12.** `20260928140000` is required because Home streams `public.users`. The three `20261223*` files add notifications, coins with the shop, and Solo Arena.

**Still open before asking for approval**

- The 23-version baseline was rebuilt from repository files. Compare it with a fresh Production schema dump.
- Supabase advisors have not run. The Android check covered sign-in, Home, one purchase and opening a practice match on an API 35 emulator; no physical device was used.
- `20261223110000` writes one opening ledger entry per account from the live balance. Take the restore point immediately before applying.

**2026-12-06 · Rehearsal blocked before local restore · Production apply requires separate approval**

## P2c gate update

The onboarding draft passed the static scope check. Its only replacements are the two existing private signatures below. It contains no public-wrapper DDL.

```text
private.complete_onboarding_for_current_user(text,text,integer,text,text,text,text,integer,text,text,text)
private.complete_onboarding_for_current_user(text,text,integer,text,text,text,text,text,text,integer)
```

Docker reported storage driver `overlayfs`, root `/var/lib/docker`, and server `29.9.3`. The open data image is `C:\Users\LEGION\AppData\Local\Docker\wsl\disk\docker_data.vhdx`. C: had **9,189,265,408 free bytes**, below the 10 GB guard. `hello-world`, both SQL replay orders, the live wrapper-definition diff, clone checks and Android smoke were unrun. The draft remains outside `supabase/migrations` pending both replay results. [Draft](p2b/20261206184202_allow_email_only_onboarding.sql) · [Static review](p2b/STATIC_REVIEW.md)

## GATE REPORT

Production schema, role metadata, and migration history were exported successfully. The history dump contains **23 versions**. The isolated Supabase clone could not finish starting. Docker's container metadata filesystem became read-only during startup. The rehearsal database is now dead and its database port is unreachable. No subset SQL ran, so the subset's SQL dependency closure remains unverified. No production user data or media was copied. Production received no application writes, migrations, or deployments.

The new migration [20261206175949_reconcile_manual_and_lesson_streaks.sql](../../supabase/migrations/20261206175949_reconcile_manual_and_lesson_streaks.sql) is an **unapplied draft**. It combines lesson and manual dates using `UNION` and restores the two later flame helpers from the original check-in migration. Existing migrations are unchanged.

## Evidence and blocked checks

The source project was inspected with CLI 2.114.0. Dumps remain outside the repo in `%TEMP%\CapyVocab-p2-20261206-core`. The schema dump explicitly selected `public,private,auth,storage,supabase_migrations`. Only `supabase_migrations` was requested in the data dump.

| Check | Outcome |
|---|---|
| Production schema, roles, migration history exports | Passed. SHA-256 and version-only evidence below. |
| Clone restore and exact history/routine/relation comparison | Blocked. No dump was restored. Fresh production metadata was captured via the unchanged P1 query. There is no local result to diff. |
| Replay of the ten files and forward reconciliation | Blocked before the first file. No migration stdout/stderr exists. The P2c candidate below adds the conditional onboarding draft to the ten files and streak reconciliation. |
| 13-, 8-, and 10-argument onboarding | SQL calls unrun. The current fresh email-only client payload conflicts with both legacy phone validators, as detailed below. |
| Manual/lesson streaks, reward arithmetic, replay, ranked leaderboards, Library sequencing/EXECUTE, and two-user RLS | Unrun. No actual ledger, rank, or policy-isolation results exist. |
| Clone advisors by lint name | Unrun. The before/after counts are unavailable. Production A2 findings are a separate result. |
| Android local smoke | Unrun. An AVD was available, but the local API and database did not start. There are no smoke logs or screenshots. |

### Expected clone matrix

All numerical results below are fixture expectations from source. The clone produced no actual rows.

| Scenario | Expected fixture result | Actual |
|---|---|---|
| Manual only and lesson only | Each gives a one-day streak for a fresh owner. | Unrun |
| Manual and rewarded lesson on the same day | One date in the union. Two preceding manual-only dates make the resulting mixed streak three. | Unrun |
| Timezone rollover | `2031-04-05 17:00:00Z` starts April 6 in Ho Chi Minh City. UTC remains April 5 until `2031-04-06 00:00:00Z`. | Unrun |
| Alpha first receipt, exact duplicate, replay | Four items against target two earn 150. The duplicate keeps one ledger row and wallet `200 + 150 = 350`. Replay earns `floor(150 / 3) = 50`. Wallet ends at 400, with 150 weekly Yuzu. | Unrun |
| Beta first receipt | Two items against target two earn 100. Wallet `400 + 100 = 500`, weekly Yuzu 100. | Unrun |
| Period and weekly rank | Total: Beta 500 then Alpha 400. Same-day period: Alpha `150 + 50 = 200` then Beta 100. Legacy weekly: Alpha 150 then Beta 100. | Unrun |
| Library feed and privileges | A later same-owner write waits on the capture lock and receives a higher cursor after the first transaction commits. Other owners can progress independently. Both `has_function_privilege` calls return `false`. | Unrun |
| Two-user isolation | Each owner sees only their own language profile, daily missions, lesson receipts, Yuzu ledger and lesson streak days. Verify cross-owner writes are denied. | Unrun |

The restore attempt used project ID `capyvocab_p2_core_20261206` at ports 56321–56329. Docker reported:

```text
Warning: failed to cache migrations catalog: error exporting pg-delta catalog: error running container: exit 125:
docker: Error response from daemon: commit failed: write /var/lib/desktop-containerd/daemon/io.containerd.snapshotter.v1.overlayfs/metadata.db: read-only file system
LegacyContainerCreateError: failed to create docker container: Error response from daemon: write /var/lib/desktop-containerd/daemon/io.containerd.metadata.v1.bolt/meta.db: read-only file system
Docker inspect: dead running=false pid=0
127.0.0.1:56322 TCP handshake failed
```

Windows reported 10,944,512 bytes free on C: at diagnosis. After free space recovered to approximately 2.9 GB, restarting the rehearsal container still failed because Docker had marked it for removal. A network-disabled `/bin/true` probe on the already-downloaded PostgreSQL image returned exit 125 with an `input/output error` reading its containerd image blob. Other Docker stacks were left alone.

| Export | Bytes | SHA-256 |
|---|---:|---|
| `schema.sql` | 243278 | `3de73cab698c3d30d749ae97f2f3a6c9c54a8838884e05ca235f86ff6b4189b2` |
| `roles.sql` | 370 | `168a95a9c745af5ed4679751f90419ac9dc434240a213b03e32a06d5664c2308` |
| `history.sql` | 96764 | `bf543bfa38b01abde45ce38fd24daf551f4ad2138c4ae6782ecc02895e960724` |

The 23 version values extracted from the production history COPY match the A2 live migration list. No migration statement bodies are included in this report.

| Production versions |
|---|
| `20260725204011` |
| `20260729065229` |
| `20260729065255` |
| `20260729074440` |
| `20260730074054` |
| `20260730074241` |
| `20260730091212` |
| `20260730145012` |
| `20260730151830` |
| `20260801070841` |
| `20260801072258` |
| `20260804065808` |
| `20260806080704` |
| `20260806081825` |
| `20260815141623` |
| `20260827203358` |
| `20260828173421` |
| `20260828174457` |
| `20260829152311` |
| `20260903120000` |
| `20260910120000` |
| `20260916120000` |
| `20261008130000` |

## Current Flutter and exclusions

- **`20260928140000` is required.** Corrected 2026-12-23: Home streams its own `public.users` row, so balance and streak updates need that table in the Realtime publication. Other subscriptions target operational chat/learning-group tables, `friends`, `notifications` and `solo_arena_matches`. [Chat](../../lib/features/chat/data/operational_chat_supabase_gateway.dart#L863) · [Groups](../../lib/features/groups/data/groups_supabase_gateway.dart#L592) · [Friends](../../lib/features/friends/data/datasources/friends_supabase_datasource.dart#L275) · [Arena](../../lib/features/solo_arena/data/arena_gateway.dart) · [Home query](../../lib/features/home/data/datasources/user_supabase_datasource.dart#L18)
- **The approved core subset does not complete fresh current-client onboarding.** SMS is disabled and validation skips the phone input in the email-only path. The fresh draft defaults to an empty phone, and Flutter sends it as `p_phone` in the 13-argument RPC. That wrapper calls both helpers, each of which rejects an empty phone with SQLSTATE `22023`. Legacy-format synthetic phone values can exercise the three signatures on a future clone. They do not reproduce the fresh Flutter payload. The excluded `20260924120000` begins the verified-contact and onboarding replacement chain. A core-only compatibility change or a tested expansion of the subset needs separate approval. No such change was made. [SMS flag](../../lib/features/auth/domain/account_phone.dart#L6) · [Draft default and RPC payload](../../lib/features/onboarding/data/repositories/onboarding_repository.dart#L60) · [Age/phone validation](../../lib/features/onboarding/presentation/providers/onboarding_provider.dart#L592) · [13-argument delegates](../../supabase/migrations/20260917120000_merge_onboarding_language_contracts.sql#L26) · [First phone check](../../supabase/migrations/20260916120000_add_onboarding_language_preferences.sql#L55) · [Second phone check](../../supabase/migrations/20260914120000_add_chat_language_profiles.sql#L88)
- **Account contact settings are reduced.** Since 2026-12-23, Settings shows and changes the account email and hides friend visibility when the excluded contact RPCs are missing. Dormant SMS verification would also need its completion RPC. Friends, groups, operational chat and their related RPCs remain outside this phase and keep their existing staging-host checks. [Settings contact repository](../../lib/features/settings/data/account_contact_repository.dart#L46) · [Phone verification RPC](../../lib/features/auth/data/repositories/account_phone_verification_gateway.dart#L122) · [Friends](../../lib/features/friends/presentation/providers/friends_provider.dart#L39) · [Groups](../../lib/features/groups/presentation/groups_provider.dart#L37) · [Chat](../../lib/features/chat/presentation/operational_chat_provider.dart#L155)

## Ordered production runbook · after a passing rehearsal and separate approval

**Current release gate is closed.** Re-establish the isolated clone, match the 23-version set plus key routine/relation and grant metadata, complete both replay orders and the SQL and Android matrices before requesting apply approval. Promote the onboarding draft only after email-only onboarding passes in both orders and the staging-order public wrapper pg_get_functiondef snapshots match before and after the draft.

### 1. Capture and verify a restore point

Record the production project ref, database version, current migration versions, backup timestamp and availability of a suitable managed backup or PITR point. Verify the restore on an isolated target. Preserve a secure database restore point sufficient to recover **data as well as schema**, since rewards and mission activity can change persisted records. Preserve the separate Storage inventory and object backup if the chosen recovery route relies on them. The rehearsal exports are configuration evidence and do not contain the data needed for a production rollback. [Supabase database backups](https://supabase.com/docs/guides/platform/backups) · [Supabase CLI restore and migration history](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)

Example schema/history record before approval. The operator supplies a restricted backup folder outside the repository after verifying the linked project.

```powershell
$cli = (Resolve-Path .\node_modules\.bin\supabase.cmd).Path
$production = 'vmxonxqxrlkssdzsucrg'
if ((Get-Content supabase/.temp/project-ref -Raw).Trim() -ne $production) {
    throw 'Production project link mismatch'
}
& $cli migration list --linked --project-ref $production
& $cli db dump --linked --project-ref $production --schema public,private,auth,storage,supabase_migrations --file "$backup\schema.sql"
& $cli db dump --linked --project-ref $production --role-only --file "$backup\roles.sql"
& $cli db dump --linked --project-ref $production --data-only --use-copy --schema supabase_migrations --file "$backup\history.sql"
Get-FileHash -Algorithm SHA256 "$backup\schema.sql","$backup\roles.sql","$backup\history.sql"
```

Stop on any nonzero CLI exit or failed restore verification. Keep the rehearsal and protected production restores separate. The isolated clone should seed the private `photo_notes` bucket using synthetic fixtures after comparing schema and migration metadata; avoid copying production objects or user rows.

### 2. Restrict the migration workdir and prove the non-contiguous plan

Construct an external migration workdir that contains **only** the 23 verified, already-applied versions plus the 33 selected files below after successful rehearsal, or a revised list that has independently passed rehearsal. No other SQL files, seeds, roles, or Vault updates are included. Use the fresh live history and abort if it differs from the expected baseline. Run `--include-all` only in this workdir, since selected missing versions precede already-applied versions. Preview both the selected project and exact ordered versions. [CLI push flags](https://supabase.com/docs/reference/cli/supabase-db-push)

```powershell
$baseline = @(
    '20260725204011','20260729065229','20260729065255','20260729074440',
    '20260730074054','20260730074241','20260730091212','20260730145012',
    '20260730151830','20260801070841','20260801072258','20260804065808',
    '20260806080704','20260806081825','20260815141623','20260827203358',
    '20260828173421','20260828174457','20260829152311','20260903120000',
    '20260910120000','20260916120000','20261008130000'
)
$selected = @(
    '20260914120000','20260917120000','20260928120000','20260928130000',
    '20260928140000','20260930160000','20261001014515','20261004120000',
    '20261004130000','20261008120000','20261008173000','20261206175949',
    '20261206184202','20261223100000','20261223110000','20261223120000',
    '20261223130000','20261224100000','20261224110000','20261224120000',
    '20261224130000','20261224140000','20261224150000','20261224160000',
    '20261224170000','20261224180000','20261224190000','20261224200000',
    '20261224210000','20261224220000','20261224230000','20261224240000','20261224250000'
)
$workspace = Join-Path $env:TEMP ('CapyVocab-core-release-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $workspace | Out-Null
& $cli init --workdir $workspace
if ($LASTEXITCODE -ne 0) { throw 'Release workdir initialization failed' }
$stage = Join-Path $workspace 'supabase/migrations'
New-Item -ItemType Directory -Path $stage -Force | Out-Null
foreach ($version in ($baseline + $selected)) {
    $files = @(Get-ChildItem supabase/migrations -File -Filter "${version}_*.sql")
    if ($files.Count -ne 1) { throw "Expected one file for $version" }
    Copy-Item -LiteralPath $files[0].FullName -Destination $stage
}
if (@(Get-ChildItem $stage -File).Count -ne 56) { throw 'Unexpected staged file count' }
& $cli db push --workdir $workspace --project-ref $production --include-all --skip-vault --dry-run
if ($LASTEXITCODE -ne 0) { throw 'Dry-run failed' }
```

The dry-run must propose exactly the **33 ordered versions** in `$selected`. Treat the proposed list as a gate. Pause before any production write. Validate the same file hashes and baseline again at the approved apply window.

### 3. Apply only after approval, then verify every boundary

Future operator command, **not authorized by P2**:

```powershell
& $cli db push --workdir $workspace --project-ref $production --include-all --skip-vault
```

If CLI output disagrees with the reviewed target, versions, or order, stop. After a failure, read the history and catalog before retrying. Compare actual committed versions with inspected objects. A failed later migration can leave an earlier prefix applied.

```sql
SELECT version FROM supabase_migrations.schema_migrations ORDER BY version;

SELECT to_regclass('public.user_language_profiles'),
       to_regclass('public.daily_missions'),
       to_regclass('public.lesson_completion_receipts'),
       to_regclass('public.yuzu_reward_ledger'),
       to_regclass('public.lesson_streak_days');

SELECT p.proname, p.pronargs, pg_get_function_identity_arguments(p.oid)
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' AND p.proname IN (
  'complete_onboarding', 'ensure_daily_mission', 'sync_lesson_completion',
  'list_weekly_yuzu_leaderboard', 'list_period_yuzu_leaderboard', 'pull_library_delta')
ORDER BY p.proname,p.pronargs;

SELECT pg_get_viewdef('private.streak_activity_days'::regclass, true);
SELECT pg_get_functiondef('private.recompute_lesson_streak(uuid)'::regprocedure);
SELECT pg_get_functiondef('private.refresh_lesson_streak_on_new_mission()'::regprocedure);
SELECT has_function_privilege('anon','public.capture_library_change_event()','EXECUTE') AS anon_execute,
       has_function_privilege('authenticated','public.capture_library_change_event()','EXECUTE') AS authenticated_execute;

SELECT c.relname, c.relrowsecurity, count(p.polname) AS policy_count
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
LEFT JOIN pg_policy p ON p.polrelid=c.oid
WHERE n.nspname='public' AND c.relname IN (
 'user_language_profiles','daily_missions','lesson_completion_receipts','yuzu_reward_ledger','lesson_streak_days')
GROUP BY c.relname,c.relrowsecurity ORDER BY c.relname;
```

Expected after an unchanged 19-version wave: 42 applied versions with the former 23 still present, the planned RPC signatures and RLS tables, a union in the view, both helpers reading the view, and both capture EXECUTE results false. Repeat read-only advisor checks. Use approved synthetic accounts for any production smoke. Keep social gating and both scan deployments unchanged.

### Rollback by boundary

| Boundary | Containment and recovery |
|---|---|
| Backup, staging or dry-run fails | Discard or correct the isolated workdir. Production application state has not been changed by those steps. |
| Onboarding or daily-mission schema step fails | Stop the wave. Inspect migration history and catalog. For a committed incompatible prefix, rehearse a forward repair that preserves legacy overloads and new rows, or use the verified restore point if service recovery requires rollback. |
| Library ordering step fails | Inspect the capture function body and EXECUTE ACL. Restore the previous verified function behavior with separately rehearsed recovery SQL if replication continuity requires it. Assess cursors before normal sync resumes. |
| Receipt, reward, leaderboard or streak step fails | Stop rollout and hold exposed reward/sync entry points through the release controls available to the operator. Preserve all post-point receipts, coins and ledger changes for reconciliation. Use forward repair or a verified snapshot/PITR rollback after assessing post-point writes. A migration-history edit alone cannot reverse data or DDL. |
| Post-deployment verification fails | Keep the release gate closed. Compare the committed prefix, read-only invariants and smoke failures before choosing forward repair or restore. A restore needs separate authorization and a plan for writes since the snapshot. |

## Intentionally pending version list

These 25 versions are outside the proposed core wave. The current production baseline still lacks these **and** the ten proposed existing versions. The reconciliation and onboarding forward migrations have not run anywhere.

| Version and migration | Reason |
|---|---|
| `20260915120000_add_operational_chat_security.sql` | Operational chat remains dark. |
| `20260918120000_add_chat_translation_queue_claim.sql` | Translation queue stays out of the core subset. |
| `20260918125000_enable_chat_translation_wakeup_extensions.sql` | No translation HTTP extension rollout. |
| `20260918130000_add_chat_translation_worker_wakeup.sql` | No worker wakeup, Vault setup or recovery cron. |
| `20260920120000_add_chat_correction_resolution_audit.sql` | Chat corrections stay dark. |
| `20260920130000_add_chat_manual_span_annotations.sql` | Chat annotations stay dark. |
| `20260921120000_add_vilao_chat_translation_v2.sql` | No ViLao translation worker rollout. |
| `20260922120000_add_friend_management_contract.sql` | Friend discovery and mutation RPCs remain gated. |
| `20260923120000_accept_supabase_auth_phone_format.sql` | Verified phone discovery belongs to the deferred Friends contract. |
| `20260924120000_add_verified_account_contacts.sql` | Account contacts are outside the allowlist. The fresh email-only onboarding mismatch remains open. |
| `20260929132557_add_chat_album_image_shares.sql` | Chat image-sharing Storage and message fields stay dark. |
| `20260929143000_add_chat_album_image_labels.sql` | Chat image label fields stay dark. |
| `20260930130000_restore_chat_label_validator_execute.sql` | Chat image label validator grant belongs to the deferred image-sharing chain. |
| `20261001014150_harden_friend_client_writes.sql` | Friend write cutover waits for compatible RPCs and client rollout. |
| `20261001014152_validate_chat_image_payloads.sql` | Chat image payload validation is outside the core Library contract. |
| `20261001014725_retry_chat_image_cleanup.sql` | Chat image cleanup is outside the core Library contract. |
| `20261013120000_add_teacher_identity_contract.sql` | Teacher identity is outside the core scope. |
| `20261013130000_harden_teacher_verification_service_auth.sql` | Teacher verification writes remain deferred with teacher identity. |
| `20261013140000_add_learning_groups.sql` | Learning-group schema and membership stay dark. |
| `20261017120000_add_learning_group_chat.sql` | Learning-group chat stays dark. |
| `20261020120000_add_learning_group_management_reads.sql` | Learning-group management reads stay dark. |
| `20261020130000_add_learning_group_assignments.sql` | Learning-group assignments and sharing stay dark. |
| `20261021110000_add_gemini_chat_translation_v3.sql` | No Gemini translation worker rollout. |
| `20261021120000_add_social_group_chat.sql` | Social group chat stays dark. |
| `20261022120000_complete_social_group_beta.sql` | Social group lifecycle and moderation stay dark. |
