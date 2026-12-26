-- Who is using the app right now, and since when the others are gone.
--
-- The app says "here" every 30 seconds while it is on the screen, and "left" when
-- it is hidden, closed or signed out. Without a word for 75 seconds (no network,
-- a dead battery) the person counts as gone since the last word.

-- One row per running app: closing one tab does not end the visit in another.
CREATE TABLE private.app_visits (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    visit_id UUID NOT NULL,
    platform TEXT NOT NULL CHECK (platform IN ('web', 'android', 'ios', 'other')),
    app_version TEXT NOT NULL CHECK (char_length(app_version) <= 40),
    here_since TIMESTAMPTZ NOT NULL,
    seen_at TIMESTAMPTZ NOT NULL,
    -- The last touch or key press.
    active_at TIMESTAMPTZ NOT NULL,
    left_at TIMESTAMPTZ,
    -- Counts the messages of the visit, so a late one cannot undo a newer one.
    message_no BIGINT NOT NULL,
    PRIMARY KEY (user_id, visit_id)
);
ALTER TABLE private.app_visits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.app_visits FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.is_here(p_visit private.app_visits) RETURNS BOOLEAN
LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT p_visit.left_at IS NULL AND p_visit.seen_at > statement_timestamp() - INTERVAL '75 seconds';
$$;
REVOKE ALL ON FUNCTION private.is_here(private.app_visits) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.report_presence(
    p_visit_id UUID, p_message_no BIGINT, p_here BOOLEAN, p_idle_seconds INTEGER, p_platform TEXT, p_app_version TEXT
) RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_now TIMESTAMPTZ := statement_timestamp();
    v_active TIMESTAMPTZ := v_now - make_interval(secs => least(greatest(COALESCE(p_idle_seconds, 0), 0), 864000));
BEGIN
    IF p_visit_id IS NULL OR p_message_no IS NULL OR p_here IS NULL THEN
        RAISE EXCEPTION 'invalid_presence' USING ERRCODE = '22023';
    END IF;
    -- A new visit makes the old ones needless, except the open and recent ones.
    IF NOT EXISTS (SELECT 1 FROM private.app_visits WHERE user_id = v_user AND visit_id = p_visit_id) THEN
        DELETE FROM private.app_visits AS old
        WHERE old.user_id = v_user AND (old.seen_at < v_now - INTERVAL '2 days' OR old.visit_id IN (
            SELECT visit.visit_id FROM private.app_visits AS visit WHERE visit.user_id = v_user
            ORDER BY visit.seen_at DESC OFFSET 19));
    END IF;
    INSERT INTO private.app_visits AS visit (
        user_id, visit_id, platform, app_version, here_since, seen_at, active_at, left_at, message_no)
    VALUES (v_user, p_visit_id,
        CASE WHEN p_platform IN ('web', 'android', 'ios') THEN p_platform ELSE 'other' END,
        left(COALESCE(p_app_version, ''), 40), v_now, v_now, v_active, CASE WHEN NOT p_here THEN v_now END, p_message_no)
    ON CONFLICT (user_id, visit_id) DO UPDATE SET
        -- A look at another tab does not start the time again, five minutes away do.
        here_since = CASE WHEN p_here AND COALESCE(visit.left_at, visit.seen_at) < v_now - INTERVAL '5 minutes'
            THEN v_now ELSE visit.here_since END,
        seen_at = CASE WHEN p_here OR visit.left_at IS NULL THEN v_now ELSE visit.seen_at END,
        active_at = greatest(visit.active_at, v_active),
        left_at = CASE WHEN p_here THEN NULL ELSE COALESCE(visit.left_at, v_now) END,
        app_version = EXCLUDED.app_version, message_no = EXCLUDED.message_no
    WHERE EXCLUDED.message_no > visit.message_no;
END;
$$;

-- States: using; idle (on the screen, no touch for five minutes); left; opened
-- (an older app that cannot say when it was left, only when it was opened).
CREATE FUNCTION public.admin_online(p_filter TEXT DEFAULT 'all', p_page INTEGER DEFAULT 0) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_now TIMESTAMPTZ := statement_timestamp();
BEGIN
    RETURN (WITH visits AS (
        SELECT visit.user_id, COALESCE(bool_or(private.is_here(visit)), FALSE) AS here,
            min(visit.here_since) FILTER (WHERE private.is_here(visit)) AS since,
            max(visit.active_at) FILTER (WHERE private.is_here(visit)) AS active_at,
            max(COALESCE(visit.left_at, visit.seen_at)) AS gone_at,
            jsonb_agg(DISTINCT visit.platform) FILTER (WHERE private.is_here(visit)) AS platforms,
            (array_agg(visit.platform ORDER BY visit.seen_at DESC))[1] AS last_platform
        FROM private.app_visits AS visit GROUP BY visit.user_id
    ), opened AS (
        SELECT DISTINCT ON (seen.user_id) seen.user_id, seen.last_open_at, seen.platform
        FROM private.app_days AS seen ORDER BY seen.user_id, seen.last_open_at DESC
    ), person AS (
        SELECT profile.id, profile.username, profile.display_name, profile.email, profile.avatar_url,
            CASE WHEN visits.here AND visits.active_at > v_now - INTERVAL '5 minutes' THEN 'using'
                WHEN visits.here THEN 'idle'
                WHEN visits.gone_at IS NULL OR opened.last_open_at > visits.gone_at + INTERVAL '2 minutes' THEN 'opened'
                ELSE 'left' END AS state,
            visits.since, visits.active_at, visits.gone_at, opened.last_open_at,
            CASE WHEN visits.here THEN visits.platforms
                WHEN visits.gone_at IS NULL OR opened.last_open_at > visits.gone_at + INTERVAL '2 minutes'
                    THEN jsonb_build_array(opened.platform)
                ELSE jsonb_build_array(visits.last_platform) END AS platforms
        FROM public.users AS profile
        LEFT JOIN visits ON visits.user_id = profile.id
        LEFT JOIN opened ON opened.user_id = profile.id
        WHERE visits.user_id IS NOT NULL OR opened.user_id IS NOT NULL
    ), timed AS (
        SELECT person.*, CASE state WHEN 'using' THEN since WHEN 'idle' THEN active_at
            WHEN 'left' THEN gone_at ELSE last_open_at END AS at
        FROM person
    ), chosen AS (
        SELECT * FROM timed WHERE CASE p_filter
            WHEN 'here' THEN state IN ('using', 'idle')
            WHEN 'hour' THEN state IN ('left', 'opened') AND at > v_now - INTERVAL '1 hour'
            ELSE TRUE END
    ), page AS (
        SELECT chosen.*, row_number() OVER (ORDER BY
            CASE state WHEN 'using' THEN 0 WHEN 'idle' THEN 1 ELSE 2 END, at DESC NULLS LAST, id) AS place
        FROM chosen ORDER BY place
        LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)
    )
    SELECT jsonb_build_object(
        'using', (SELECT count(*) FROM timed WHERE state = 'using'),
        'idle', (SELECT count(*) FROM timed WHERE state = 'idle'),
        'left_hour', (SELECT count(*) FROM timed WHERE state IN ('left', 'opened') AND at > v_now - INTERVAL '1 hour'),
        'today', (SELECT count(*) FROM timed WHERE state IN ('using', 'idle') OR at >= private.since_days(1)),
        'total', (SELECT count(*) FROM chosen),
        -- Seconds, not times: the clock of the admin's device may be wrong.
        'rows', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', id, 'username', username,
            'display_name', display_name, 'email', email, 'avatar_url', avatar_url, 'state', state,
            'platforms', platforms, 'at', at,
            'seconds', greatest(0, floor(extract(epoch FROM v_now - at)))::BIGINT,
            'here_seconds', greatest(0, floor(extract(epoch FROM v_now - since)))::BIGINT) ORDER BY place)
            FROM page), '[]')));
END;
$$;

-- The list of accounts knows it as well.
CREATE OR REPLACE FUNCTION public.admin_users(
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
                WHERE seen.user_id = profile.id), (SELECT max(COALESCE(visit.left_at, visit.seen_at))
                FROM private.app_visits AS visit WHERE visit.user_id = profile.id)) AS last_seen,
            EXISTS (SELECT 1 FROM private.app_visits AS visit
                WHERE visit.user_id = profile.id AND private.is_here(visit)) AS here,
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

REVOKE ALL ON FUNCTION public.report_presence(UUID, BIGINT, BOOLEAN, INTEGER, TEXT, TEXT),
    public.admin_online(TEXT, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.report_presence(UUID, BIGINT, BOOLEAN, INTEGER, TEXT, TEXT),
    public.admin_online(TEXT, INTEGER) TO authenticated;
