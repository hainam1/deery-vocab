-- The publisher's admin pages, plus the two small reports they read: which
-- days a person opened the app, and which errors the app met.

-- Takes every busy table at once or none of them, so this file and a person who
-- is using the app can never wait for each other. Gives up after five seconds.
DO $$
BEGIN
    FOR i IN 1 .. 25 LOOP
        BEGIN
            LOCK TABLE public.coin_ledger, public.users,
                public.ai_scan_requests, public.lesson_completion_receipts IN ACCESS EXCLUSIVE MODE NOWAIT;
            RETURN;
        EXCEPTION WHEN lock_not_available THEN
            PERFORM pg_sleep(0.2);
        END;
    END LOOP;
    RAISE EXCEPTION 'tables_busy' USING ERRCODE = '55P03';
END;
$$;

-- 1. Who is an admin. Left empty here: the address is added by hand on each
-- server, so it is not written in the repository. Only a confirmed address
-- counts, and no API role can read or change the list.
CREATE TABLE private.admin_emails (
    email TEXT PRIMARY KEY CHECK (email = lower(btrim(email)) AND email LIKE '%_@_%')
);
CREATE TABLE private.admin_log (
    id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    admin_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    target TEXT NOT NULL DEFAULT '',
    detail JSONB NOT NULL DEFAULT '{}',
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp()
);

-- 2. One row per person, day and platform. Kept 400 days.
CREATE TABLE private.app_days (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    day DATE NOT NULL,
    platform TEXT NOT NULL CHECK (platform IN ('web', 'android', 'ios', 'other')),
    app_version TEXT NOT NULL CHECK (char_length(app_version) <= 40),
    opens INTEGER NOT NULL DEFAULT 1,
    -- Time from start to the first picture, of the latest opening.
    start_ms INTEGER,
    errors_sent INTEGER NOT NULL DEFAULT 0,
    last_open_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (user_id, day, platform)
);
CREATE INDEX app_days_day_idx ON private.app_days (day);

-- 3. App errors, grouped. They are not tied to a person.
CREATE TABLE private.app_errors (
    fingerprint TEXT PRIMARY KEY,
    message TEXT NOT NULL,
    stack TEXT NOT NULL DEFAULT '',
    platform TEXT NOT NULL,
    app_version TEXT NOT NULL,
    times INTEGER NOT NULL DEFAULT 1,
    first_seen TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    last_seen TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    fixed_at TIMESTAMPTZ
);
CREATE TABLE private.app_error_days (
    fingerprint TEXT NOT NULL REFERENCES private.app_errors(fingerprint) ON DELETE CASCADE,
    day DATE NOT NULL,
    times INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY (fingerprint, day)
);

ALTER TABLE private.user_feedback ADD COLUMN handled_at TIMESTAMPTZ;

ALTER TABLE private.admin_emails ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.admin_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.app_days ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.app_errors ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.app_error_days ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.admin_emails, private.admin_log, private.app_days,
    private.app_errors, private.app_error_days FROM PUBLIC, anon, authenticated, service_role;

CREATE INDEX ai_scan_requests_started_idx ON public.ai_scan_requests (started_at);
CREATE INDEX coin_ledger_created_idx ON public.coin_ledger (created_at);
CREATE INDEX lesson_receipts_accepted_idx ON public.lesson_completion_receipts (accepted_at);

CREATE FUNCTION private.is_admin() RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (
        SELECT 1 FROM auth.users AS account
        JOIN private.admin_emails AS admin ON admin.email = lower(account.email)
        WHERE account.id = (SELECT auth.uid()) AND account.email_confirmed_at IS NOT NULL
          AND (account.banned_until IS NULL OR account.banned_until < statement_timestamp()));
$$;
CREATE FUNCTION private.require_admin() RETURNS UUID
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF NOT private.is_admin() THEN
        RAISE EXCEPTION 'admin_required' USING ERRCODE = '42501';
    END IF;
    RETURN (SELECT auth.uid());
END;
$$;
CREATE FUNCTION private.log_admin(p_action TEXT, p_target TEXT, p_detail JSONB DEFAULT '{}') RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
    INSERT INTO private.admin_log (admin_id, action, target, detail)
    VALUES ((SELECT auth.uid()), p_action, p_target, p_detail);
$$;
CREATE FUNCTION private.vn_day(p_at TIMESTAMPTZ) RETURNS DATE
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT (p_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE;
$$;
-- Midnight in Vietnam at the start of the last p_days days, today included.
CREATE FUNCTION private.since_days(p_days INTEGER) RETURNS TIMESTAMPTZ
LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT (private.shop_day() - (least(greatest(COALESCE(p_days, 30), 1), 730) - 1))::TIMESTAMP
        AT TIME ZONE 'Asia/Ho_Chi_Minh';
$$;

-- A day counts when the person opened the app or did something in it, so the
-- numbers also cover the time before openings were recorded.
CREATE VIEW private.active_days WITH (security_invoker = TRUE) AS
    SELECT user_id, day FROM private.app_days
    UNION SELECT user_id, private.vn_day(started_at) FROM public.ai_scan_requests
    UNION SELECT user_id, private.vn_day(accepted_at) FROM public.lesson_completion_receipts
    UNION SELECT sender_id, private.vn_day(sent_at) FROM public.chat_operational_messages
    UNION SELECT host_user_id, private.vn_day(created_at) FROM public.solo_arena_matches
    UNION SELECT guest_user_id, private.vn_day(accepted_at) FROM public.solo_arena_matches
        WHERE guest_user_id IS NOT NULL AND accepted_at IS NOT NULL
    UNION SELECT user_id, private.vn_day(claimed_at) FROM private.quest_claims;
REVOKE ALL ON private.active_days FROM PUBLIC, anon, authenticated, service_role;

-- 4. What the app itself sends.
CREATE FUNCTION public.log_app_open(p_platform TEXT, p_app_version TEXT, p_start_ms INTEGER DEFAULT NULL)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_start INTEGER := CASE WHEN p_start_ms BETWEEN 1 AND 120000 THEN p_start_ms END;
BEGIN
    INSERT INTO private.app_days AS seen (user_id, day, platform, app_version, start_ms)
    VALUES (v_user, private.shop_day(),
        CASE WHEN p_platform IN ('web', 'android', 'ios') THEN p_platform ELSE 'other' END,
        left(COALESCE(p_app_version, ''), 40), v_start)
    ON CONFLICT (user_id, day, platform) DO UPDATE SET
        opens = least(seen.opens + 1, 10000), app_version = EXCLUDED.app_version,
        start_ms = COALESCE(EXCLUDED.start_ms, seen.start_ms), last_open_at = statement_timestamp();
    DELETE FROM private.app_days AS old
    WHERE old.user_id = v_user AND old.day < private.shop_day() - 400;
END;
$$;

-- Addresses, ids, link parameters, keys, phone numbers and the values quoted in
-- database errors never reach the table.
CREATE FUNCTION private.scrub_error(p_text TEXT) RETURNS TEXT
LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
DECLARE v_text TEXT := COALESCE(p_text, '');
BEGIN
    v_text := regexp_replace(v_text, '(https?://[^\s?#]+)[?#]\S*', '\1', 'g');
    v_text := regexp_replace(v_text, '(\S)[?#][^\s=?#]*=\S*', '\1', 'g');
    v_text := regexp_replace(v_text, '((token|secret|password|api_?key)["'']?\s*[:=]\s*["'']?)[^\s"'',&}]+',
        '\1[key]', 'gi');
    v_text := regexp_replace(v_text, '=\([^)]*\)', '=([value])', 'g');
    v_text := regexp_replace(v_text, '[[:alnum:]._%+-]+(@|%40)[[:alnum:].-]+', '[email]', 'gi');
    v_text := regexp_replace(v_text,
        '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '[id]', 'gi');
    v_text := regexp_replace(v_text, '[A-Za-z0-9_.-]{40,}', '[key]', 'g');
    v_text := regexp_replace(v_text, '\+?[0-9]([ .()-]?[0-9]){6,}', '[number]', 'g');
    RETURN v_text;
END;
$$;
CREATE FUNCTION public.report_app_error(
    p_message TEXT, p_stack TEXT, p_platform TEXT, p_app_version TEXT
) RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_day DATE := private.shop_day();
    v_platform TEXT := CASE WHEN p_platform IN ('web', 'android', 'ios') THEN p_platform ELSE 'other' END;
    v_version TEXT := left(COALESCE(p_app_version, ''), 40);
    v_message TEXT := left(private.scrub_error(left(p_message, 4000)), 500);
    v_stack TEXT := left(private.scrub_error(left(p_stack, 8000)), 4000);
    v_print TEXT;
BEGIN
    IF btrim(v_message) = '' THEN RETURN; END IF;
    -- Thirty a day per person and platform is plenty to notice a problem.
    INSERT INTO private.app_days AS seen (user_id, day, platform, app_version, errors_sent)
    VALUES (v_user, v_day, v_platform, v_version, 1)
    ON CONFLICT (user_id, day, platform) DO UPDATE SET errors_sent = seen.errors_sent + 1
    WHERE seen.errors_sent < 30;
    IF NOT FOUND THEN RETURN; END IF;

    v_print := md5(v_platform || regexp_replace(v_message, '[0-9]+', '#', 'g')
        || split_part(v_stack, E'\n', 1));
    DELETE FROM private.app_errors AS old WHERE old.last_seen < statement_timestamp() - INTERVAL '90 days';
    -- The table stays small, and made-up messages cannot keep a real one out:
    -- the oldest error seen only once makes room.
    IF NOT EXISTS (SELECT 1 FROM private.app_errors AS known WHERE known.fingerprint = v_print)
        AND (SELECT count(*) FROM private.app_errors) >= 2000 THEN
        DELETE FROM private.app_errors AS old WHERE old.fingerprint = (
            SELECT known.fingerprint FROM private.app_errors AS known
            ORDER BY known.times > 1, known.last_seen LIMIT 1);
    END IF;
    INSERT INTO private.app_errors AS known (fingerprint, message, stack, platform, app_version)
    VALUES (v_print, v_message, v_stack, v_platform, v_version)
    ON CONFLICT (fingerprint) DO UPDATE SET times = known.times + 1, last_seen = statement_timestamp(),
        app_version = EXCLUDED.app_version, stack = EXCLUDED.stack, fixed_at = NULL;
    INSERT INTO private.app_error_days AS line (fingerprint, day) VALUES (v_print, v_day)
    ON CONFLICT (fingerprint, day) DO UPDATE SET times = line.times + 1;
END;
$$;

-- 5. The pages. Every function starts with require_admin().
CREATE FUNCTION public.admin_me() RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$ SELECT private.is_admin(); $$;

CREATE FUNCTION public.admin_overview(p_days INTEGER DEFAULT 30) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_from TIMESTAMPTZ := private.since_days(p_days);
    v_first DATE := private.vn_day(v_from);
    v_span INTEGER := private.shop_day() - v_first + 1;
    v_before TIMESTAMPTZ := v_from - make_interval(days => v_span);
BEGIN
    RETURN jsonb_build_object(
        'users', (SELECT count(*) FROM public.users),
        'pro', (SELECT count(*) FROM public.subscriptions
            WHERE status = 'active' AND end_date > statement_timestamp()),
        'active_today', (SELECT count(DISTINCT user_id) FROM private.active_days WHERE day = private.shop_day()),
        'now', (SELECT jsonb_build_object(
            'new_users', (SELECT count(*) FROM public.users WHERE created_at >= v_from),
            'active', (SELECT count(DISTINCT user_id) FROM private.active_days WHERE day >= v_first),
            'scans', (SELECT count(*) FROM public.ai_scan_requests WHERE started_at >= v_from),
            'lessons', (SELECT count(*) FROM public.lesson_completion_receipts WHERE accepted_at >= v_from))),
        'before', (SELECT jsonb_build_object(
            'new_users', (SELECT count(*) FROM public.users WHERE created_at >= v_before AND created_at < v_from),
            'active', (SELECT count(DISTINCT user_id) FROM private.active_days
                WHERE day >= v_first - v_span AND day < v_first),
            'scans', (SELECT count(*) FROM public.ai_scan_requests
                WHERE started_at >= v_before AND started_at < v_from),
            'lessons', (SELECT count(*) FROM public.lesson_completion_receipts
                WHERE accepted_at >= v_before AND accepted_at < v_from))),
        'todo', jsonb_build_object(
            'feedback', (SELECT count(*) FROM private.user_feedback WHERE handled_at IS NULL),
            'reports', (SELECT count(DISTINCT report.post_id) FROM private.hunt_reports AS report
                JOIN private.hunt_posts AS post ON post.id = report.post_id WHERE NOT post.hidden)
              + (SELECT count(DISTINCT report.class_id) FROM private.class_reports AS report
                JOIN private.class_teams AS team ON team.id = report.class_id WHERE NOT team.hidden),
            'errors', (SELECT count(*) FROM private.app_errors WHERE fixed_at IS NULL),
            'coin_drift', (SELECT count(*) FROM private.coin_balance_drift)),
        'days', (SELECT jsonb_agg(jsonb_build_object('day', d::DATE,
                'new_users', COALESCE(fresh.n, 0), 'active', COALESCE(seen.n, 0),
                'scans', COALESCE(scan.n, 0), 'lessons', COALESCE(lesson.n, 0)) ORDER BY d)
            FROM generate_series(v_first::TIMESTAMP, private.shop_day()::TIMESTAMP, INTERVAL '1 day') AS d
            LEFT JOIN (SELECT private.vn_day(created_at) AS day, count(*) AS n FROM public.users
                WHERE created_at >= v_from GROUP BY 1) AS fresh ON fresh.day = d::DATE
            LEFT JOIN (SELECT day, count(DISTINCT user_id) AS n FROM private.active_days
                WHERE day >= v_first GROUP BY 1) AS seen ON seen.day = d::DATE
            LEFT JOIN (SELECT private.vn_day(started_at) AS day, count(*) AS n FROM public.ai_scan_requests
                WHERE started_at >= v_from GROUP BY 1) AS scan ON scan.day = d::DATE
            LEFT JOIN (SELECT private.vn_day(accepted_at) AS day, count(*) AS n
                FROM public.lesson_completion_receipts
                WHERE accepted_at >= v_from GROUP BY 1) AS lesson ON lesson.day = d::DATE),
        'platforms', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', platform, 'n', n) ORDER BY n DESC), '[]')
            FROM (SELECT platform, count(DISTINCT user_id) AS n FROM private.app_days
                WHERE day >= v_first GROUP BY 1) AS line));
END;
$$;

CREATE FUNCTION public.admin_users(
    p_search TEXT DEFAULT '', p_filter TEXT DEFAULT 'all', p_sort TEXT DEFAULT 'newest', p_page INTEGER DEFAULT 0
) RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_like TEXT := '%' || regexp_replace(lower(left(btrim(COALESCE(p_search, '')), 100)), '([\\%_])', '\\\1', 'g') || '%';
BEGIN
    RETURN (WITH person AS (
        SELECT profile.id, profile.username, profile.display_name, profile.email, profile.avatar_url,
            profile.created_at, profile.total_coins AS coins, profile.streak_days AS streak,
            plan.end_date AS pro_until,
            greatest(account.last_sign_in_at, (SELECT max(seen.last_open_at) FROM private.app_days AS seen
                WHERE seen.user_id = profile.id)) AS last_seen,
            (SELECT count(*) FROM public.ai_scan_requests AS scan WHERE scan.user_id = profile.id) AS scans
        FROM public.users AS profile
        JOIN auth.users AS account ON account.id = profile.id
        LEFT JOIN public.subscriptions AS plan ON plan.user_id = profile.id
            AND plan.status = 'active' AND plan.end_date > statement_timestamp()
        WHERE v_like = '%%' OR lower(profile.username) LIKE v_like
            OR lower(profile.display_name) LIKE v_like OR lower(profile.email) LIKE v_like
            OR profile.id::TEXT = lower(btrim(p_search))
    ), chosen AS (
        SELECT * FROM person WHERE CASE p_filter
            WHEN 'pro' THEN pro_until IS NOT NULL
            WHEN 'new' THEN created_at >= private.since_days(7)
            WHEN 'active' THEN last_seen >= private.since_days(7)
            WHEN 'quiet' THEN last_seen IS NULL OR last_seen < private.since_days(30)
            ELSE TRUE END
    ), page AS (
        SELECT *, row_number() OVER (ORDER BY
            CASE p_sort WHEN 'coins' THEN coins WHEN 'scans' THEN scans END DESC NULLS LAST,
            CASE WHEN p_sort = 'seen' THEN last_seen END DESC NULLS LAST,
            created_at DESC, id) AS place
        FROM chosen ORDER BY place
        LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)
    )
    SELECT jsonb_build_object('total', (SELECT count(*) FROM chosen), 'rows',
        COALESCE((SELECT jsonb_agg(to_jsonb(page) - 'place' ORDER BY place) FROM page), '[]')));
END;
$$;

CREATE FUNCTION public.admin_user(p_user_id UUID) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_out JSONB;
BEGIN
    SELECT jsonb_build_object(
        'id', profile.id, 'username', profile.username, 'display_name', profile.display_name,
        'email', account.email, 'email_confirmed', account.email_confirmed_at IS NOT NULL,
        'avatar_url', profile.avatar_url, 'created_at', profile.created_at,
        'last_sign_in', account.last_sign_in_at, 'coins', profile.total_coins,
        'streak', profile.streak_days, 'role', profile.account_role,
        'onboarded', profile.onboarding_completed,
        'sign_in_with', (SELECT COALESCE(jsonb_agg(login.provider ORDER BY login.provider), '[]')
            FROM auth.identities AS login WHERE login.user_id = profile.id),
        'learning', (SELECT learn.learning_language_code FROM public.user_language_profiles AS learn
            WHERE learn.user_id = profile.id),
        'pro_until', (SELECT plan.end_date FROM public.subscriptions AS plan WHERE plan.user_id = profile.id
            AND plan.status = 'active' AND plan.end_date > statement_timestamp()),
        'scans', (SELECT count(*) FROM public.ai_scan_requests AS scan WHERE scan.user_id = profile.id),
        'scans_today', (SELECT count(*) FROM public.ai_scan_requests AS scan
            WHERE scan.user_id = profile.id AND scan.started_at >= private.since_days(1)),
        'lessons', (SELECT count(*) FROM public.lesson_completion_receipts AS done WHERE done.user_id = profile.id),
        'photos', (SELECT count(*) FROM public.photo_notes AS note
            WHERE note.user_id = profile.id AND note.deleted_at IS NULL),
        'arena', (SELECT count(*) FROM public.solo_arena_matches AS game
            WHERE profile.id IN (game.host_user_id, game.guest_user_id)),
        'friends', (SELECT count(*) FROM public.friends AS pair WHERE pair.status = 'accepted'
            AND profile.id IN (pair.user_id, pair.friend_id)),
        'devices', (SELECT COALESCE(jsonb_agg(jsonb_build_object('platform', seen.platform,
                'app_version', seen.app_version, 'last_open_at', seen.last_open_at)
                ORDER BY seen.last_open_at DESC), '[]')
            FROM (SELECT DISTINCT ON (platform) platform, app_version, last_open_at FROM private.app_days
                WHERE user_id = profile.id ORDER BY platform, day DESC) AS seen),
        'coin_lines', (SELECT COALESCE(jsonb_agg(jsonb_build_object('amount', line.amount, 'kind', line.kind,
                'balance', line.balance_after, 'at', line.created_at) ORDER BY line.seq DESC), '[]')
            FROM (SELECT * FROM public.coin_ledger WHERE user_id = profile.id
                ORDER BY seq DESC LIMIT 20) AS line))
    INTO v_out
    FROM public.users AS profile JOIN auth.users AS account ON account.id = profile.id
    WHERE profile.id = p_user_id;
    IF v_out IS NULL THEN RAISE EXCEPTION 'user_not_found' USING ERRCODE = 'P0002'; END IF;
    RETURN v_out;
END;
$$;

CREATE FUNCTION public.admin_scans(p_days INTEGER DEFAULT 30) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_from TIMESTAMPTZ := private.since_days(p_days);
    v_first DATE := private.vn_day(v_from);
BEGIN
    RETURN (WITH scan AS (SELECT * FROM public.ai_scan_requests WHERE started_at >= v_from)
    SELECT jsonb_build_object(
        'total', count(*), 'ok', count(*) FILTER (WHERE status = 'succeeded'),
        'failed', count(*) FILTER (WHERE status = 'failed'),
        'people', count(DISTINCT user_id),
        'p50_ms', percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE status = 'succeeded'),
        'p95_ms', percentile_cont(0.95) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE status = 'succeeded'),
        'input_tokens', COALESCE(sum(input_token_count), 0),
        'output_tokens', COALESCE(sum(output_token_count), 0),
        'words', COALESCE(sum(word_count), 0),
        'retried', count(*) FILTER (WHERE attempt_count > 1),
        'daily_limit', private.scan_daily_limit(),
        'at_limit_today', (SELECT count(*) FROM (SELECT 1 FROM public.ai_scan_requests AS today
            WHERE today.status = 'succeeded' AND today.completed_at >= private.since_days(1)
            GROUP BY today.user_id HAVING count(*) >= private.scan_daily_limit()) AS full_day),
        'days', (SELECT jsonb_agg(jsonb_build_object('day', d::DATE, 'ok', COALESCE(line.ok, 0),
                'failed', COALESCE(line.failed, 0)) ORDER BY d)
            FROM generate_series(v_first::TIMESTAMP, private.shop_day()::TIMESTAMP, INTERVAL '1 day') AS d
            LEFT JOIN (SELECT private.vn_day(started_at) AS day, count(*) FILTER (WHERE status = 'succeeded') AS ok,
                count(*) FILTER (WHERE status = 'failed') AS failed FROM scan GROUP BY 1) AS line
                ON line.day = d::DATE),
        'errors', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n) ORDER BY n DESC), '[]')
            FROM (SELECT COALESCE(error_code, 'unknown') AS name, count(*) AS n FROM scan
                WHERE status = 'failed' GROUP BY 1 ORDER BY 2 DESC LIMIT 8) AS line),
        'models', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n, 'p50_ms', p50) ORDER BY n DESC), '[]')
            FROM (SELECT COALESCE(model_used, '?') AS name, count(*) AS n,
                percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms) AS p50 FROM scan
                WHERE status = 'succeeded' GROUP BY 1 ORDER BY 2 DESC LIMIT 8) AS line),
        'words_top', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n) ORDER BY n DESC, name), '[]')
            FROM (SELECT word_normalized AS name, count(DISTINCT user_id) AS n FROM public.vocab_detections
                WHERE created_at >= v_from GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 12) AS line),
        'health', (SELECT COALESCE(jsonb_agg(jsonb_build_object('model', model_name, 'state', circuit_state,
                'healthy', is_healthy, 'last_success_at', last_success_at, 'failures', system_failure_count,
                'quota_errors', quota_rpm_error_count + quota_tpm_error_count + quota_rpd_error_count
                    + quota_unknown_error_count, 'last_quota_error_at', last_quota_error_at)
                ORDER BY last_success_at DESC NULLS LAST), '[]') FROM public.gemini_model_health))
    FROM scan);
END;
$$;

CREATE FUNCTION public.admin_economy(p_days INTEGER DEFAULT 30) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_from TIMESTAMPTZ := private.since_days(p_days);
    v_first DATE := private.vn_day(v_from);
BEGIN
    RETURN (WITH line AS (SELECT * FROM public.coin_ledger WHERE created_at >= v_from)
    SELECT jsonb_build_object(
        'held', (SELECT COALESCE(sum(total_coins::BIGINT), 0) FROM public.users),
        'median', (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY total_coins) FROM public.users),
        'earned', COALESCE(sum(amount) FILTER (WHERE amount > 0), 0),
        'spent', COALESCE(-sum(amount) FILTER (WHERE amount < 0), 0),
        'drift', (SELECT count(*) FROM private.coin_balance_drift),
        'days', (SELECT jsonb_agg(jsonb_build_object('day', d::DATE, 'earned', COALESCE(flow.earned, 0),
                'spent', COALESCE(flow.spent, 0)) ORDER BY d)
            FROM generate_series(v_first::TIMESTAMP, private.shop_day()::TIMESTAMP, INTERVAL '1 day') AS d
            LEFT JOIN (SELECT private.vn_day(created_at) AS day, sum(amount) FILTER (WHERE amount > 0) AS earned,
                -sum(amount) FILTER (WHERE amount < 0) AS spent FROM line GROUP BY 1) AS flow ON flow.day = d::DATE),
        'kinds', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', kind, 'n', n, 'total', total)
                ORDER BY abs(total) DESC), '[]')
            FROM (SELECT kind, count(*) AS n, sum(amount) AS total FROM line GROUP BY 1) AS part),
        'items', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'category', category, 'n', n,
                'coins', coins) ORDER BY n DESC, name), '[]')
            FROM (SELECT item.item_name AS name, item.category, sum(buy.quantity) AS n, sum(abs(buy.amount)) AS coins
                FROM public.shop_purchases AS buy JOIN public.pet_items AS item ON item.id = buy.item_id
                WHERE buy.created_at >= v_from GROUP BY 1, 2 ORDER BY 3 DESC, 1 LIMIT 12) AS part),
        'richest', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', id, 'name', name, 'coins', total_coins)
                ORDER BY total_coins DESC), '[]')
            FROM (SELECT id, COALESCE(username, display_name) AS name, total_coins FROM public.users
                ORDER BY total_coins DESC LIMIT 8) AS part))
    FROM line);
END;
$$;

CREATE FUNCTION public.admin_learning(p_days INTEGER DEFAULT 30) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_from TIMESTAMPTZ := private.since_days(p_days);
    v_first DATE := private.vn_day(v_from);
    v_today DATE := private.shop_day();
BEGIN
    RETURN (WITH joined AS (
        SELECT id, private.vn_day(created_at) AS day, onboarding_completed FROM public.users
        WHERE created_at >= v_from
    ), cohort AS (
        SELECT id, private.vn_day(created_at) AS day FROM public.users
        WHERE private.vn_day(created_at) >= date_trunc('week', v_today::TIMESTAMP)::DATE - 49
    ), back AS (
        SELECT cohort.id, cohort.day, seen.day - cohort.day AS after
        FROM cohort JOIN private.active_days AS seen ON seen.user_id = cohort.id
            AND seen.day - cohort.day IN (1, 7, 30)
    )
    SELECT jsonb_build_object(
        'funnel', jsonb_build_array(
            jsonb_build_object('name', 'joined', 'n', (SELECT count(*) FROM joined)),
            jsonb_build_object('name', 'onboarded', 'n', (SELECT count(*) FROM joined WHERE onboarding_completed)),
            jsonb_build_object('name', 'scanned', 'n', (SELECT count(*) FROM joined WHERE EXISTS (
                SELECT 1 FROM public.ai_scan_requests AS scan
                WHERE scan.user_id = joined.id AND scan.status = 'succeeded'))),
            jsonb_build_object('name', 'learned', 'n', (SELECT count(*) FROM joined WHERE EXISTS (
                SELECT 1 FROM public.lesson_completion_receipts AS done WHERE done.user_id = joined.id))),
            jsonb_build_object('name', 'returned', 'n', (SELECT count(*) FROM joined WHERE EXISTS (
                SELECT 1 FROM private.active_days AS seen
                WHERE seen.user_id = joined.id AND seen.day > joined.day)))),
        -- "due" counts only the people whose day 1, 7 or 30 is already over.
        'weeks', (SELECT COALESCE(jsonb_agg(to_jsonb(line) ORDER BY line.week DESC), '[]') FROM (
            SELECT date_trunc('week', cohort.day::TIMESTAMP)::DATE AS week, count(*) AS size,
                count(*) FILTER (WHERE day + 1 < v_today) AS due1,
                count(*) FILTER (WHERE day + 1 < v_today AND EXISTS (
                    SELECT 1 FROM back WHERE back.id = cohort.id AND back.after = 1)) AS d1,
                count(*) FILTER (WHERE day + 7 < v_today) AS due7,
                count(*) FILTER (WHERE day + 7 < v_today AND EXISTS (
                    SELECT 1 FROM back WHERE back.id = cohort.id AND back.after = 7)) AS d7,
                count(*) FILTER (WHERE day + 30 < v_today) AS due30,
                count(*) FILTER (WHERE day + 30 < v_today AND EXISTS (
                    SELECT 1 FROM back WHERE back.id = cohort.id AND back.after = 30)) AS d30
            FROM cohort GROUP BY 1) AS line),
        'languages', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', code, 'n', n) ORDER BY n DESC, code), '[]')
            FROM (SELECT learning_language_code AS code, count(*) AS n
                FROM public.user_language_profiles GROUP BY 1) AS part),
        'games', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', game, 'n', n) ORDER BY n DESC, game), '[]')
            FROM (SELECT game, count(*) AS n FROM public.solo_arena_matches
                WHERE created_at >= v_from GROUP BY 1) AS part),
        'features', jsonb_build_array(
            jsonb_build_object('name', 'scan', 'n', (SELECT count(DISTINCT user_id)
                FROM public.ai_scan_requests WHERE started_at >= v_from)),
            jsonb_build_object('name', 'lesson', 'n', (SELECT count(DISTINCT user_id)
                FROM public.lesson_completion_receipts WHERE accepted_at >= v_from)),
            jsonb_build_object('name', 'chat', 'n', (SELECT count(DISTINCT sender_id)
                FROM public.chat_operational_messages WHERE sent_at >= v_from)),
            jsonb_build_object('name', 'arena', 'n', (SELECT count(DISTINCT host_user_id)
                FROM public.solo_arena_matches WHERE created_at >= v_from)),
            jsonb_build_object('name', 'quest', 'n', (SELECT count(DISTINCT user_id)
                FROM private.quest_claims WHERE claimed_at >= v_from)),
            jsonb_build_object('name', 'shop', 'n', (SELECT count(DISTINCT user_id)
                FROM public.shop_purchases WHERE created_at >= v_from)),
            jsonb_build_object('name', 'hunt', 'n', (SELECT count(DISTINCT user_id)
                FROM private.hunt_posts WHERE created_at >= v_from)),
            jsonb_build_object('name', 'challenge', 'n', (SELECT count(DISTINCT host_user_id)
                FROM private.challenge_links WHERE created_at >= v_from)),
            jsonb_build_object('name', 'duo', 'n', (SELECT count(DISTINCT inviter_id)
                FROM private.duo_pets WHERE created_at >= v_from)))));
END;
$$;

CREATE FUNCTION public.admin_feedback(p_filter TEXT DEFAULT 'open', p_page INTEGER DEFAULT 0) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    RETURN (WITH chosen AS (
        SELECT line.*, profile.username, profile.display_name, profile.email
        FROM private.user_feedback AS line LEFT JOIN public.users AS profile ON profile.id = line.user_id
        WHERE CASE p_filter WHEN 'open' THEN line.handled_at IS NULL
            WHEN 'done' THEN line.handled_at IS NOT NULL ELSE TRUE END
    ) SELECT jsonb_build_object('total', (SELECT count(*) FROM chosen), 'rows', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('id', id, 'user_id', user_id, 'kind', kind, 'message', message,
            'app_version', app_version, 'platform', platform, 'created_at', created_at, 'handled_at', handled_at,
            'name', COALESCE(username, display_name), 'email', email) ORDER BY created_at DESC)
        FROM (SELECT * FROM chosen ORDER BY created_at DESC
            LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)) AS page), '[]')));
END;
$$;
CREATE FUNCTION public.admin_handle_feedback(p_id UUID, p_done BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    UPDATE private.user_feedback SET handled_at = CASE WHEN p_done THEN statement_timestamp() END WHERE id = p_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002'; END IF;
    PERFORM private.log_admin('feedback', p_id::TEXT, jsonb_build_object('done', p_done));
END;
$$;

CREATE FUNCTION public.admin_reports() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    RETURN COALESCE((SELECT jsonb_agg(to_jsonb(line) ORDER BY line.hidden, line.reports DESC, line.created_at DESC)
        FROM (
            SELECT 'hunt' AS kind, post.id, post.word AS title, post.meaning AS detail, post.object_path,
                post.hidden, post.created_at, post.user_id AS owner_id,
                COALESCE(owner.username, owner.display_name) AS owner,
                (SELECT count(*) FROM private.hunt_reports AS report WHERE report.post_id = post.id) AS reports
            FROM private.hunt_posts AS post JOIN public.users AS owner ON owner.id = post.user_id
            WHERE post.hidden OR EXISTS (SELECT 1 FROM private.hunt_reports AS report WHERE report.post_id = post.id)
            UNION ALL
            SELECT 'class', team.id, team.name, team.school, NULL, team.hidden, team.created_at, team.owner_id,
                COALESCE(owner.username, owner.display_name),
                (SELECT count(*) FROM private.class_reports AS report WHERE report.class_id = team.id)
            FROM private.class_teams AS team LEFT JOIN public.users AS owner ON owner.id = team.owner_id
            WHERE team.hidden OR EXISTS (SELECT 1 FROM private.class_reports AS report WHERE report.class_id = team.id)
            ORDER BY hidden, reports DESC, created_at DESC LIMIT 100
        ) AS line), '[]');
END;
$$;
-- Showing something again also clears its reports, or the next one hides it.
CREATE FUNCTION public.admin_hide_content(p_kind TEXT, p_id UUID, p_hidden BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    IF p_hidden IS NULL THEN RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023'; END IF;
    IF p_kind = 'hunt' THEN
        UPDATE private.hunt_posts SET hidden = p_hidden WHERE id = p_id;
    ELSIF p_kind = 'class' THEN
        UPDATE private.class_teams SET hidden = p_hidden WHERE id = p_id;
    ELSE
        RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023';
    END IF;
    IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002'; END IF;
    IF NOT p_hidden THEN
        DELETE FROM private.hunt_reports WHERE p_kind = 'hunt' AND post_id = p_id;
        DELETE FROM private.class_reports WHERE p_kind = 'class' AND class_id = p_id;
    END IF;
    PERFORM private.log_admin('content', p_id::TEXT, jsonb_build_object('kind', p_kind, 'hidden', p_hidden));
END;
$$;
-- A reported photo can be looked at before deciding; other photos cannot.
CREATE FUNCTION private.can_moderate_hunt_photo(p_path TEXT) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT private.is_admin() AND EXISTS (SELECT 1 FROM private.hunt_posts AS post
        WHERE post.object_path = p_path AND (post.hidden OR EXISTS (
            SELECT 1 FROM private.hunt_reports AS report WHERE report.post_id = post.id)));
$$;
CREATE POLICY "Admins see reported hunt photos" ON storage.objects FOR SELECT TO authenticated
USING (bucket_id = 'daily_hunt' AND private.can_moderate_hunt_photo(name));

CREATE FUNCTION public.admin_gift_codes(p_search TEXT DEFAULT '', p_page INTEGER DEFAULT 0) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_code TEXT := regexp_replace(private.clean_gift_code(left(p_search, 60)), '[^A-Z0-9]', '', 'g');
    v_note TEXT := lower(left(btrim(COALESCE(p_search, '')), 60));
BEGIN
    RETURN (WITH chosen AS (SELECT * FROM private.gift_codes AS gift
        WHERE v_note = '' OR (v_code <> '' AND position(v_code IN gift.code) > 0)
            OR position(v_note IN lower(gift.note)) > 0)
    SELECT jsonb_build_object('total', (SELECT count(*) FROM chosen), 'rows', COALESCE((
        SELECT jsonb_agg(to_jsonb(page) - 'created_by' ORDER BY created_at DESC, code)
        FROM (SELECT * FROM chosen ORDER BY created_at DESC, code
            LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)) AS page), '[]')));
END;
$$;
CREATE FUNCTION public.admin_create_gift_codes(
    p_code TEXT, p_count INTEGER, p_kind TEXT, p_amount INTEGER,
    p_max_uses INTEGER, p_expires_at TIMESTAMPTZ, p_note TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_code TEXT := private.clean_gift_code(left(p_code, 100));
    v_note TEXT := left(btrim(COALESCE(p_note, '')), 200);
    -- Without 0/O, 1/I/L: these get mixed up when typed from a picture.
    v_letters CONSTANT TEXT := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    v_bytes BYTEA;
    v_codes TEXT[] := '{}';
BEGIN
    IF p_expires_at <= statement_timestamp() THEN
        RAISE EXCEPTION 'invalid_expiry' USING ERRCODE = '22023';
    END IF;
    IF v_code <> '' THEN
        IF v_code !~ '^[A-Z0-9]{4,24}$' THEN RAISE EXCEPTION 'invalid_code' USING ERRCODE = '22023'; END IF;
        v_codes := ARRAY[v_code];
    ELSE
        IF p_count IS NULL OR p_count NOT BETWEEN 1 AND 200 THEN
            RAISE EXCEPTION 'invalid_count' USING ERRCODE = '22023';
        END IF;
        FOR i IN 1 .. p_count LOOP
            v_bytes := extensions.gen_random_bytes(10);
            v_codes := v_codes || (SELECT string_agg(substr(v_letters, get_byte(v_bytes, b) % 31 + 1, 1), '')
                FROM generate_series(0, 9) AS b);
        END LOOP;
    END IF;
    INSERT INTO private.gift_codes (code, reward_kind, reward_amount, max_uses, expires_at, note, created_by)
    SELECT code, p_kind, p_amount, p_max_uses, p_expires_at, v_note, v_admin FROM unnest(v_codes) AS code;
    PERFORM private.log_admin('gift_code_new', CASE WHEN v_code <> '' THEN v_code
        ELSE cardinality(v_codes) || ' codes' END, jsonb_build_object('kind', p_kind, 'amount', p_amount,
        'max_uses', p_max_uses, 'expires_at', p_expires_at, 'note', v_note));
    RETURN to_jsonb(v_codes);
EXCEPTION
    WHEN unique_violation THEN RAISE EXCEPTION 'code_taken' USING ERRCODE = '23505';
    WHEN check_violation OR not_null_violation THEN
        RAISE EXCEPTION 'invalid_reward' USING ERRCODE = '22023';
END;
$$;
CREATE FUNCTION public.admin_set_gift_code(p_id UUID, p_active BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_code TEXT;
BEGIN
    UPDATE private.gift_codes SET is_active = COALESCE(p_active, FALSE) WHERE id = p_id RETURNING code INTO v_code;
    IF v_code IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002'; END IF;
    PERFORM private.log_admin('gift_code_state', v_code, jsonb_build_object('active', p_active));
END;
$$;

-- p_operation_id makes a repeated tap or a retry pay once.
CREATE FUNCTION public.admin_give_reward(
    p_operation_id UUID, p_user_id UUID, p_kind TEXT, p_amount INTEGER, p_note TEXT
) RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_note TEXT := left(btrim(COALESCE(p_note, '')), 200);
    v_balance INTEGER;
    v_end TIMESTAMPTZ;
    v_sent private.admin_log;
BEGIN
    IF p_operation_id IS NULL OR p_amount IS NULL OR p_amount < 1
        OR p_kind IS NULL OR p_kind NOT IN ('coins', 'pro_days')
        OR p_amount > (CASE p_kind WHEN 'coins' THEN 100000 ELSE 366 END) THEN
        RAISE EXCEPTION 'invalid_reward' USING ERRCODE = '22023';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.users WHERE id = p_user_id) THEN
        RAISE EXCEPTION 'user_not_found' USING ERRCODE = 'P0002';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('admin_reward:' || p_operation_id, 0));
    SELECT * INTO v_sent FROM private.admin_log AS line
    WHERE line.action = 'reward' AND line.detail->>'operation' = p_operation_id::TEXT;
    IF FOUND THEN
        -- The first answer got lost and the gift was changed before sending again.
        IF (v_sent.target, v_sent.detail->>'kind', v_sent.detail->>'amount')
            IS DISTINCT FROM (p_user_id::TEXT, p_kind, p_amount::TEXT) THEN
            RAISE EXCEPTION 'reward_already_sent' USING ERRCODE = '22023';
        END IF;
        RETURN jsonb_build_object('repeated', TRUE);
    END IF;
    IF p_kind = 'coins' THEN
        v_balance := private.apply_coin_event(p_user_id, p_amount, 'gift_code',
            'admin:' || p_operation_id, 'Quà từ Deery');
    ELSE
        v_end := private.add_pro_days(p_user_id, p_amount);
    END IF;
    PERFORM private.notify_user(p_user_id, 'gift', 'Bạn có quà từ Deery!',
        CASE p_kind WHEN 'coins' THEN '+' || p_amount || ' xu vàng' ELSE p_amount || ' ngày Deery Pro' END,
        '/home', 'admin:' || p_operation_id);
    PERFORM private.log_admin('reward', p_user_id::TEXT, jsonb_build_object('operation', p_operation_id,
        'kind', p_kind, 'amount', p_amount, 'note', v_note));
    RETURN jsonb_build_object('repeated', FALSE, 'balance', v_balance, 'pro_until', v_end);
END;
$$;

CREATE FUNCTION public.admin_app_health(p_days INTEGER DEFAULT 30) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_first DATE := private.vn_day(private.since_days(p_days));
BEGIN
    RETURN jsonb_build_object(
        'platforms', (SELECT COALESCE(jsonb_agg(to_jsonb(line) ORDER BY people DESC), '[]') FROM (
            SELECT platform AS name, count(DISTINCT user_id) AS people, sum(opens) AS opens,
                percentile_cont(0.5) WITHIN GROUP (ORDER BY start_ms) AS p50_ms,
                percentile_cont(0.95) WITHIN GROUP (ORDER BY start_ms) AS p95_ms
            FROM private.app_days WHERE day >= v_first GROUP BY 1) AS line),
        'versions', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n) ORDER BY n DESC), '[]') FROM (
            SELECT app_version || ' · ' || platform AS name, count(DISTINCT user_id) AS n
            FROM private.app_days WHERE day >= v_first GROUP BY 1 ORDER BY 2 DESC LIMIT 10) AS line),
        'days', (SELECT jsonb_agg(jsonb_build_object('day', d::DATE, 'errors', COALESCE(line.n, 0)) ORDER BY d)
            FROM generate_series(v_first::TIMESTAMP, private.shop_day()::TIMESTAMP, INTERVAL '1 day') AS d
            LEFT JOIN (SELECT day, sum(times) AS n FROM private.app_error_days
                WHERE day >= v_first GROUP BY 1) AS line ON line.day = d::DATE),
        'errors', (SELECT COALESCE(jsonb_agg(to_jsonb(line) ORDER BY fixed_at NULLS FIRST, last_seen DESC), '[]')
            FROM (SELECT * FROM private.app_errors
                WHERE last_seen >= v_first::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
                ORDER BY fixed_at NULLS FIRST, last_seen DESC LIMIT 50) AS line));
END;
$$;
CREATE FUNCTION public.admin_fix_error(p_fingerprint TEXT, p_fixed BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    UPDATE private.app_errors SET fixed_at = CASE WHEN p_fixed THEN statement_timestamp() END
    WHERE fingerprint = p_fingerprint;
    IF NOT FOUND THEN RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002'; END IF;
    PERFORM private.log_admin('app_error', p_fingerprint, jsonb_build_object('fixed', p_fixed));
END;
$$;

-- The last three parts live in schemas a server may not have.
CREATE FUNCTION public.admin_system() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_out JSONB;
    v_part JSONB;
BEGIN
    v_out := jsonb_build_object(
        'database_bytes', pg_database_size(current_database()),
        'connections', (SELECT count(*) FROM pg_stat_activity WHERE datname = current_database()),
        'max_connections', current_setting('max_connections')::INTEGER,
        'cache_hit', (SELECT round(100.0 * blks_hit / NULLIF(blks_hit + blks_read, 0), 1)
            FROM pg_stat_database WHERE datname = current_database()),
        'tables', (SELECT jsonb_agg(jsonb_build_object('name', name, 'bytes', bytes, 'rows', rows) ORDER BY bytes DESC)
            FROM (SELECT schemaname || '.' || relname AS name, pg_total_relation_size(relid) AS bytes,
                n_live_tup AS rows FROM pg_stat_user_tables WHERE schemaname IN ('public', 'private')
                ORDER BY 2 DESC LIMIT 10) AS part),
        'buckets', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', bucket_id, 'files', files, 'bytes', bytes)
                ORDER BY bytes DESC), '[]')
            FROM (SELECT bucket_id, count(*) AS files, COALESCE(sum((metadata->>'size')::BIGINT), 0) AS bytes
                FROM storage.objects GROUP BY 1) AS part));
    IF to_regclass('supabase_migrations.schema_migrations') IS NOT NULL THEN
        EXECUTE 'SELECT jsonb_build_object(''count'', count(*), ''latest'', max(version))
            FROM supabase_migrations.schema_migrations' INTO v_part;
        v_out := v_out || jsonb_build_object('migrations', v_part);
    END IF;
    IF to_regclass('cron.job_run_details') IS NOT NULL THEN
        EXECUTE 'SELECT COALESCE(jsonb_agg(jsonb_build_object(''name'', job.jobname, ''schedule'', job.schedule,
                ''active'', job.active, ''last_status'', run.status, ''last_run'', run.start_time)
                ORDER BY job.jobname), ''[]'')
            FROM cron.job AS job LEFT JOIN LATERAL (SELECT status, start_time FROM cron.job_run_details AS line
                WHERE line.jobid = job.jobid ORDER BY line.runid DESC LIMIT 1) AS run ON TRUE' INTO v_part;
        v_out := v_out || jsonb_build_object('jobs', v_part);
    END IF;
    IF to_regclass('extensions.pg_stat_statements') IS NOT NULL THEN
        -- Only the name of the function or table is taken out of each query.
        EXECUTE 'SELECT COALESCE(jsonb_agg(jsonb_build_object(''name'', name, ''calls'', calls,
                ''mean_ms'', mean_ms, ''max_ms'', max_ms) ORDER BY mean_ms * calls DESC), ''[]'')
            FROM (SELECT substring(query FROM ''"public"\."(\w+)"'') AS name, sum(calls) AS calls,
                round((sum(total_exec_time) / sum(calls))::NUMERIC, 1) AS mean_ms,
                round(max(max_exec_time)::NUMERIC, 1) AS max_ms
              FROM extensions.pg_stat_statements WHERE query LIKE ''WITH pgrst_source%''
              GROUP BY 1 ORDER BY sum(total_exec_time) DESC LIMIT 15) AS line WHERE name IS NOT NULL' INTO v_part;
        v_out := v_out || jsonb_build_object('calls', v_part);
    END IF;
    RETURN v_out;
END;
$$;

CREATE FUNCTION public.admin_history(p_page INTEGER DEFAULT 0) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    RETURN jsonb_build_object('total', (SELECT count(*) FROM private.admin_log), 'rows', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('at', page.created_at, 'action', page.action, 'detail', page.detail,
            -- Names are looked up now, so the log itself keeps no personal text.
            'target', COALESCE(CASE page.action
                WHEN 'reward' THEN (SELECT COALESCE(person.username, person.display_name)
                    FROM public.users AS person WHERE person.id::TEXT = page.target)
                WHEN 'feedback' THEN (SELECT COALESCE(person.username, person.display_name)
                    FROM private.user_feedback AS note JOIN public.users AS person ON person.id = note.user_id
                    WHERE note.id::TEXT = page.target)
                WHEN 'app_error' THEN (SELECT left(known.message, 120)
                    FROM private.app_errors AS known WHERE known.fingerprint = page.target)
                WHEN 'content' THEN COALESCE(
                    (SELECT post.word FROM private.hunt_posts AS post WHERE post.id::TEXT = page.target),
                    (SELECT team.name FROM private.class_teams AS team WHERE team.id::TEXT = page.target))
                ELSE page.target END, left(page.target, 8)), 'admin', COALESCE(admin.username, admin.display_name)) ORDER BY page.id DESC)
        FROM (SELECT * FROM private.admin_log ORDER BY id DESC
            LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)) AS page
        LEFT JOIN public.users AS admin ON admin.id = page.admin_id), '[]'));
END;
$$;

-- 6. Rights. A visitor can call nothing here; the pages also check the list.
DO $$
DECLARE v_fn REGPROCEDURE;
BEGIN
    FOR v_fn IN SELECT p.oid::REGPROCEDURE FROM pg_proc AS p
        WHERE (p.pronamespace = 'public'::REGNAMESPACE
               AND (p.proname LIKE 'admin\_%' OR p.proname IN ('log_app_open', 'report_app_error')))
           OR (p.pronamespace = 'private'::REGNAMESPACE AND p.proname IN ('is_admin', 'require_admin',
               'log_admin', 'vn_day', 'since_days', 'scrub_error', 'can_moderate_hunt_photo'))
    LOOP
        EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', v_fn);
        IF v_fn::TEXT NOT LIKE 'private.%' OR v_fn::TEXT LIKE '%can_moderate_hunt_photo%' THEN
            EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_fn);
        END IF;
    END LOOP;
END $$;
