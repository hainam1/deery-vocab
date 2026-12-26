-- Messages from the publisher to everyone, shown on Home and in the
-- notification center while they run. One may carry a gift code.
CREATE TABLE private.app_announcements (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL CHECK (char_length(title) BETWEEN 1 AND 80),
    body TEXT NOT NULL DEFAULT '' CHECK (char_length(body) <= 300),
    -- Empty: people who read English see the Vietnamese text.
    title_en TEXT NOT NULL DEFAULT '' CHECK (char_length(title_en) <= 80),
    body_en TEXT NOT NULL DEFAULT '' CHECK (char_length(body_en) <= 300),
    gift_code_id UUID REFERENCES private.gift_codes(id) ON DELETE SET NULL,
    route TEXT CHECK (route IN ('/scan', '/quests', '/pet-shop', '/solo-arena', '/groups', '/class', '/hunt')),
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    CHECK (ends_at > starts_at)
);
CREATE INDEX app_announcements_ends_idx ON private.app_announcements (ends_at) WHERE is_active;
-- Who put one away. It then leaves Home on every device of that person.
CREATE TABLE private.app_announcement_closes (
    announcement_id UUID NOT NULL REFERENCES private.app_announcements(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    closed_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (announcement_id, user_id)
);
CREATE INDEX app_announcement_closes_user_idx ON private.app_announcement_closes (user_id);
ALTER TABLE private.app_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.app_announcement_closes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.app_announcements, private.app_announcement_closes
FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.get_app_announcements() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object(
            'id', note.id, 'title', note.title, 'body', note.body,
            'title_en', note.title_en, 'body_en', note.body_en, 'route', note.route,
            'starts_at', note.starts_at, 'ends_at', note.ends_at, 'closed', note.closed,
            'gift', CASE WHEN gift.id IS NOT NULL THEN jsonb_build_object(
                'code', gift.code, 'kind', gift.reward_kind, 'amount', gift.reward_amount,
                'state', CASE
                    WHEN EXISTS (SELECT 1 FROM private.gift_code_uses AS used
                        WHERE used.code_id = gift.id AND used.user_id = v_user) THEN 'received'
                    WHEN NOT gift.is_active OR gift.expires_at <= statement_timestamp()
                        OR gift.used_count >= gift.max_uses THEN 'over'
                    ELSE 'open' END) END)
            ORDER BY note.starts_at DESC, note.id)
        FROM (SELECT running.*, EXISTS (SELECT 1 FROM private.app_announcement_closes AS closing
                WHERE closing.announcement_id = running.id AND closing.user_id = v_user) AS closed
            FROM private.app_announcements AS running
            WHERE running.is_active AND running.starts_at <= statement_timestamp()
              AND running.ends_at > statement_timestamp()
            ORDER BY running.starts_at DESC, running.id LIMIT 10) AS note
        LEFT JOIN private.gift_codes AS gift ON gift.id = note.gift_code_id), '[]');
END;
$$;
CREATE FUNCTION public.close_app_announcement(p_id UUID) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    INSERT INTO private.app_announcement_closes (announcement_id, user_id)
    SELECT note.id, v_user FROM private.app_announcements AS note
    WHERE note.id = p_id AND note.starts_at <= statement_timestamp()
    ON CONFLICT DO NOTHING;
END;
$$;

-- The admin page.
CREATE FUNCTION public.admin_announcements(p_page INTEGER DEFAULT 0) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin UUID := private.require_admin();
BEGIN
    RETURN jsonb_build_object('total', (SELECT count(*) FROM private.app_announcements), 'rows', COALESCE((
        SELECT jsonb_agg(jsonb_build_object('id', page.id, 'title', page.title, 'body', page.body,
            'starts_at', page.starts_at, 'ends_at', page.ends_at, 'is_active', page.is_active,
            'code', gift.code, 'gift_kind', gift.reward_kind, 'gift_amount', gift.reward_amount,
            'received', gift.used_count) ORDER BY page.created_at DESC, page.id)
        FROM (SELECT * FROM private.app_announcements ORDER BY created_at DESC, id
            LIMIT 25 OFFSET 25 * least(greatest(COALESCE(p_page, 0), 0), 100000)) AS page
        LEFT JOIN private.gift_codes AS gift ON gift.id = page.gift_code_id), '[]'));
END;
$$;
-- With p_code it also makes that gift code, for everyone and until the
-- message ends: both are saved, or neither.
CREATE FUNCTION public.admin_create_announcement(
    p_title TEXT, p_body TEXT, p_title_en TEXT, p_body_en TEXT, p_route TEXT,
    p_starts_at TIMESTAMPTZ, p_ends_at TIMESTAMPTZ,
    p_code TEXT DEFAULT NULL, p_kind TEXT DEFAULT NULL, p_amount INTEGER DEFAULT NULL
) RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_title TEXT := btrim(COALESCE(p_title, ''));
    v_starts TIMESTAMPTZ := greatest(COALESCE(p_starts_at, statement_timestamp()), statement_timestamp());
    v_code TEXT := private.clean_gift_code(left(p_code, 100));
    v_gift UUID;
    v_id UUID;
BEGIN
    IF p_ends_at IS NULL OR p_ends_at <= v_starts OR p_ends_at > v_starts + INTERVAL '90 days' THEN
        RAISE EXCEPTION 'invalid_period' USING ERRCODE = '22023';
    END IF;
    IF p_code IS NOT NULL THEN
        IF v_code = '' THEN RAISE EXCEPTION 'invalid_code' USING ERRCODE = '22023'; END IF;
        PERFORM public.admin_create_gift_codes(v_code, 1, p_kind, p_amount, NULL, p_ends_at, left(v_title, 200));
        SELECT gift.id INTO STRICT v_gift FROM private.gift_codes AS gift WHERE gift.code = v_code;
    END IF;
    BEGIN
        INSERT INTO private.app_announcements
            (title, body, title_en, body_en, gift_code_id, route, starts_at, ends_at, created_by)
        VALUES (v_title, btrim(COALESCE(p_body, '')), btrim(COALESCE(p_title_en, '')),
            btrim(COALESCE(p_body_en, '')), v_gift, NULLIF(p_route, ''), v_starts, p_ends_at, v_admin)
        RETURNING id INTO v_id;
    EXCEPTION WHEN check_violation THEN
        RAISE EXCEPTION 'invalid_announcement' USING ERRCODE = '22023';
    END;
    PERFORM private.log_admin('announcement_new', v_title, jsonb_build_object(
        'starts_at', v_starts, 'ends_at', p_ends_at, 'code', NULLIF(v_code, '')));
    RETURN v_id;
END;
$$;
-- Stopping one also stops its code, and opening it again brings both back.
CREATE FUNCTION public.admin_set_announcement(p_id UUID, p_active BOOLEAN) RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_admin UUID := private.require_admin();
    v_note private.app_announcements;
BEGIN
    UPDATE private.app_announcements SET is_active = COALESCE(p_active, FALSE)
    WHERE id = p_id RETURNING * INTO v_note;
    IF v_note.id IS NULL THEN RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002'; END IF;
    UPDATE private.gift_codes SET is_active = v_note.is_active WHERE id = v_note.gift_code_id;
    PERFORM private.log_admin('announcement_state', v_note.title, jsonb_build_object('active', v_note.is_active));
END;
$$;

DO $$
DECLARE v_fn REGPROCEDURE;
BEGIN
    FOR v_fn IN SELECT p.oid::REGPROCEDURE FROM pg_proc AS p
        WHERE p.pronamespace = 'public'::REGNAMESPACE AND p.proname IN ('get_app_announcements',
            'close_app_announcement', 'admin_announcements', 'admin_create_announcement', 'admin_set_announcement')
    LOOP
        EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', v_fn);
        EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_fn);
    END LOOP;
END $$;
