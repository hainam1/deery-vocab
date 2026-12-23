# Phase P2b · Static onboarding and streak review

**2026-12-06 · Source-only review**

## GATE REPORT

The email-only blocker is confirmed in both private onboarding helpers. Option (a) needs the `20260914` language-profile table and the `20260922` Friends helpers for its complete runtime surface. Option (b) patches both legacy helpers. The draft is outside `supabase/migrations` and is available for a future rehearsal. Applying `20260924` later redirects all public onboarding overloads to a verified-email implementation that ignores the supplied phone. That compatibility is established from source. Transaction replay and API behavior remain unverified.

Both reconciled streak helpers match `20261008130000` after whitespace normalization. The source scan covered the 59 original migrations plus the reconciliation and found eight matching definitions. No Docker, database, or production commands ran.

## A1 · Why the email-only payload fails

Both helpers reject `NULL` and the empty string with the same SQL.

```sql
IF p_phone IS NULL OR p_phone !~ '^0[0-9]{9}$' THEN
    RAISE EXCEPTION 'Invalid phone number' USING ERRCODE = '22023';
END IF;
```

The source locations are [20260914, line 88](../../../supabase/migrations/20260914120000_add_chat_language_profiles.sql#L88) and [20260916, line 55](../../../supabase/migrations/20260916120000_add_onboarding_language_preferences.sql#L55). The 13-argument `20260917` RPC forwards `p_phone` to both helpers. Its preferences call runs first. The 8-argument wrapper supplies locale defaults and delegates to the same 10-argument preferences helper. [13-argument routing](../../../supabase/migrations/20260917120000_merge_onboarding_language_contracts.sql#L26) · [8- and 10-argument routing](../../../supabase/migrations/20260916120000_add_onboarding_language_preferences.sql#L140)

1. Flutter disables SMS verification. The age-step validator returns before phone validation, and the phone input is hidden. [SMS flag](../../../lib/features/auth/domain/account_phone.dart#L6) · [Validator](../../../lib/features/onboarding/presentation/providers/onboarding_provider.dart#L592) · [Widget](../../../lib/features/onboarding/presentation/widgets/step2_age_phone.dart#L97)
2. A fresh account with a null profile phone loads `''`. Normalization trims it and leaves it empty. [Draft mapping](../../../lib/features/onboarding/data/repositories/onboarding_repository.dart#L60) · [Normalization](../../../lib/features/onboarding/domain/entities/onboarding_data.dart#L78)
3. The notifier submits the normalized data and the repository sends `'p_phone': normalized.phone` in the 13-argument RPC. [Notifier](../../../lib/features/onboarding/presentation/providers/onboarding_provider.dart#L444) · [RPC payload](../../../lib/features/onboarding/data/repositories/onboarding_repository.dart#L133)

## A2 · Option (a) and the 20260924 dependency closure

The closure below is relative to the recorded 23-version production baseline. The already-applied base provides `public.users`, `public.friends`, `public.user_settings`, `public.subscriptions`, prior profile/phone contracts, the `private` schema and managed Auth. The already-applied `20260916` provides `interface_locale` and `learning_locale`. This is a static closure of object and runtime dependencies, including SQL in function bodies that PostgreSQL can defer resolving until invocation. [A2 history](../../audit/LIVE_BASELINE.md#migration-drift) · [Base schema](../../../supabase/migrations/20260725204011_initial_schema.sql) · [Locale preferences](../../../supabase/migrations/20260916120000_add_onboarding_language_preferences.sql#L1)

| Earlier missing version | Required by 20260924 itself? | Evidence |
|---|---|---|
| `20260914120000` | Yes | `complete_verified_onboarding` upserts `public.user_language_profiles`. This migration creates that table. [Consumer](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L670) · [Provider](../../../supabase/migrations/20260914120000_add_chat_language_profiles.sql#L4) |
| `20260922120000` | Yes, for the full replacement RPC contract | `search_friend` calls `private.normalize_friend_username` and `private.consume_friend_search_budget`. `20260922` creates both, plus the private rate-limit table used by the budget helper. [Consumer](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L544) · [Providers](../../../supabase/migrations/20260922120000_add_friend_management_contract.sql#L122) |
| `20260923120000` | No direct dependency | The four definitions are replacements of existing discovery RPCs. `20260924` replaces `search_friend` again and calls the helpers supplied by `20260922`. If carrying the staging sequence intact, apply `20260923` before `20260924`; reversing those two would overwrite username-only search with the older discovery implementation. [0923 replacements](../../../supabase/migrations/20260923120000_accept_supabase_auth_phone_format.sql#L5) · [0924 search](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L519) |
| `20260917120000` | No direct dependency, but part of the approved P2 core | `20260924` creates or replaces the 13-argument public overload itself. Its cleanup loop tolerates absent legacy private signatures. The merged path is therefore a staging predecessor and part of the rehearsal baseline, rather than a dependency of the verified helper. [13-argument definition](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L688) · [Conditional cleanup](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L744) |
| `20260915120000` and subsequent operational-chat/translation versions before 0924 | No direct dependency | `20260924` reads the existing `public.friends` table and `20260922` uses the base friend/profile schema. Their code does not call the chat acceptance trigger or depend on a chat table. Skipping 0915 leaves that legacy-write trigger absent. [Friend contact query](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L437) · [0922 friend flow](../../../supabase/migrations/20260922120000_add_friend_management_contract.sql#L584) · [Separate chat guard](../../../supabase/migrations/20260915120000_add_operational_chat_security.sql#L4) |

Thus, on the approved P2 core clone, the **additional required earlier version is 20260922**. Including 0923 preserves the staged intermediate phone-discovery behavior for its surviving RPCs. That is a separate scope choice. The 0922 preflight also checks normalized legacy email uniqueness before proceeding. [Preflight and indexes](../../../supabase/migrations/20260922120000_add_friend_management_contract.sql#L1)

### Behavior introduced by 20260924

| Surface | Change |
|---|---|
| Existing phone data | Converts ten-digit Vietnamese local values to E.164, aborts on unresolved non-null formats, and adds a constraint allowing E.164 or NULL. The normalizer strips formatting and supports Auth's digits-only form. [Conversion and validation](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L3) |
| Contact privacy | Creates private settings, verified history, subscription snapshots, and promotion-redemption records with RLS and service-role access. Visibility defaults off. Backfills matched verified Auth/profile values, tracks replacements, and clears sharing on contact changes. [Tables and backfill](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L56) · [Change trigger](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L186) |
| Account contact RPCs | Syncs only confirmed Auth email/phone into the caller's profile. Reads owner settings and accepts a visibility opt-in only for the corresponding confirmed contact. Phone sync disables sharing on the synchronized number. [Sync and owner settings](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L259) |
| Friends | Accepted friends must be mutual before shared contact fields are returned. Each value also requires opt-in and a matching confirmed Auth value. Search narrows to exact username, uses the existing budget, and returns a public projection plus relationship state. [Disclosure](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L421) · [Search](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L519) |
| Subscriptions and promotions | Seeds verified snapshots for eligible subscriptions. Future subscription inserts and relevant renewals require a confirmed email and snapshot optional confirmed phone. Adds private promotion uniqueness and review fields without adding a redemption RPC here. [Promotion table](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L90) · [Subscription trigger](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L472) |
| Onboarding and phone validation | Replaces five public onboarding signatures and routes them through a confirmed-email gate that syncs verified email, completes the profile, and upserts settings and language data. The phone parameter is retained for caller compatibility. `check_phone_available` becomes an authenticated format check and does not check uniqueness or verification. [Onboarding and grants](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L588) · [Phone RPC](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L806) |

## A3 · Option (b) draft and later compatibility

[Open the single forward-migration draft](20261206184202_allow_email_only_onboarding.sql). It is a rehearsal candidate stored outside the canonical migration directory. It replaces the two existing private function bodies in place, preserving their signatures, owners and ACLs. It changes no public wrapper. The only behavior changes are the optional-phone predicate and the value assigned to `public.users.phone`.

```sql
IF NULLIF(BTRIM(p_phone), '') IS NOT NULL AND p_phone !~ '^0[0-9]{9}$' THEN
    RAISE EXCEPTION 'Invalid phone number' USING ERRCODE = '22023';
END IF;
-- In the existing UPDATE:
phone = COALESCE(NULLIF(BTRIM(p_phone), ''), phone),
```

NULL, empty, and space-only input preserve the existing phone, including NULL on a fresh account. A non-empty value must still pass the existing legacy pattern against the original input. Existing column checks and uniqueness still apply. The database does not receive a trusted email-only mode flag. This optional-phone contract applies to any authenticated caller of the existing onboarding wrappers. It still does not verify a supplied phone or alter the existing Auth gate.

### Source proof for applying 20260924 afterward

`20260924` replaces the public overloads. The 13-argument representative forwards the compatibility argument unchanged.

```sql
SELECT private.complete_verified_onboarding(
    $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13
);
```

The 10- and 8-argument wrappers supply defaults and call the same helper. All five wrappers were checked. The new helper declares `p_phone` in its signature, but its executable body has no reference to it. Its contact gate is:

```sql
IF NOT EXISTS (
    SELECT 1
    FROM auth.users
    WHERE id = v_user
      AND email_confirmed_at IS NOT NULL
      AND email IS NOT NULL
) THEN
    RAISE EXCEPTION 'verified_email_required' USING ERRCODE = '22023';
END IF;

PERFORM public.sync_my_verified_email();
```

The helper's profile UPDATE omits `phone`. The migration constraint explicitly accepts NULL. Thus the draft leaves new missing-phone rows admissible and preserves valid legacy values that `20260924` converts. After the upgrade, confirmed-email users can still call 13/10/8 with an empty or null phone. Unconfirmed email will fail the new gate independently of phone. The migration revokes client execution of old helpers when present, so the public paths no longer depend on the draft helper bodies. This is a source-level proof of phone compatibility, conditional on successful 0924 application and valid remaining inputs. [Constraint](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L30) · [New helper](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L590) · [Public overloads](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L688) · [Old helper ACLs](../../../supabase/migrations/20260924120000_add_verified_account_contacts.sql#L744)

| Option | Trade-offs |
|---|---|
| (a) Rehearse 0924 with its closure | Establishes verified-contact and the final email-only routing together. Pulls the Friends management backend into the rehearsal, changes the phone format, introduces contact backfills and subscription-trigger behavior, restricts search, and adds an email-confirmation gate for legacy callers. The staging UI gates are separate. |
| (b) Rehearse the two-helper draft | Keeps the rehearsal focused on current email-only onboarding and leaves contact privacy, Friends discovery, subscription behavior and phone storage semantics otherwise intact. Adds an interim private-helper revision and still leaves the current Settings contact RPCs missing. The later upgrade changes verification policy for all wrappers. |

## B · Static streak reconciliation

Whitespace-normalized comparisons of the complete declarations and bodies produced **empty diffs** for both `private.recompute_lesson_streak(uuid)` and `private.refresh_lesson_streak_on_new_mission()`. The new view always unions manual and lesson dates and deduplicates overlaps. This makes the unchanged helpers see what the full-history branch of the original flame migration was designed to read. [Original flame migration](../../../supabase/migrations/20261008130000_add_daily_flame_checkin.sql) · [Forward reconciliation](../../../supabase/migrations/20261206175949_reconcile_manual_and_lesson_streaks.sql) · [Complete source grep and hashes](STREAK_SOURCE_AUDIT.txt)

| Definition | References and disposition |
|---|---|
| [0412 recompute](../../../supabase/migrations/20261004120000_settle_lesson_rewards.sql#L136) | Reads lesson dates directly at lines 148 and 153. Replaced by the forward migration. |
| [0412 mission refresh](../../../supabase/migrations/20261004120000_settle_lesson_rewards.sql#L173) | Reads lesson dates directly at line 184. Replaced by the forward migration. |
| [0412 reward settlement](../../../supabase/migrations/20261004120000_settle_lesson_rewards.sql#L204) | Writes the lesson-only source table at line 295, then calls recompute. The write preserves the receipt link; the union-derived streak is computed by the reconciled helper. |
| [0813 recompute](../../../supabase/migrations/20261008130000_add_daily_flame_checkin.sql#L33) | Reads `streak_activity_days` at lines 46 and 51. The forward version restores this body. |
| [0813 mission refresh](../../../supabase/migrations/20261008130000_add_daily_flame_checkin.sql#L71) | Reads the view at line 83. The forward version restores this body. |
| [0813 manual flame](../../../supabase/migrations/20261008130000_add_daily_flame_checkin.sql#L100) | Checks the view at line 125, writes a manual-only source row at line 128, then calls recompute. |
| [Forward recompute](../../../supabase/migrations/20261206175949_reconcile_manual_and_lesson_streaks.sql#L10) | Reads the union view at lines 23 and 28. |
| [Forward mission refresh](../../../supabase/migrations/20261206175949_reconcile_manual_and_lesson_streaks.sql#L48) | Reads the union view at line 60. |

**Days 1–3 active, days 4–8 absent, opens on day 9.** Recompute alone counts backward from the latest activity, day 3, so it returns 3. With no day-9 activity, creating a day-9 mission fires the after-insert trigger. Since 9 > 3 + 1, the helper stores 0. Opening the app with a cached mission or reusing an existing mission does not itself fire the insert trigger. A subsequent day-9 manual check-in or qualifying lesson adds current-day activity and recomputes to 1. These are predicted source semantics, not executed fixture results. [Mission trigger](../../../supabase/migrations/20261004120000_settle_lesson_rewards.sql#L200) · [Insert-once mission RPC](../../../supabase/migrations/20260928130000_ensure_daily_mission.sql#L61) · [Reset condition](../../../supabase/migrations/20261206175949_reconcile_manual_and_lesson_streaks.sql#L63)

