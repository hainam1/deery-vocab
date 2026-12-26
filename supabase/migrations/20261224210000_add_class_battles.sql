-- Classes made by the students themselves race every week, Monday to Sunday.
-- (Teacher groups in learning_groups are something else.) The score is the
-- average number of words per classmate, at most 30 a day each, so one person
-- cannot carry a class and a big class has no head start.

CREATE TABLE private.class_teams (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    school TEXT NOT NULL,
    code TEXT NOT NULL UNIQUE CHECK (code ~ '^[A-HJKMNP-Z2-9]{6}$'),
    owner_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    -- Reported by several people: no longer on the public board.
    hidden BOOLEAN NOT NULL DEFAULT FALSE
);

-- The primary key is the rule: one class per person.
CREATE TABLE private.class_members (
    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    class_id UUID NOT NULL REFERENCES private.class_teams(id) ON DELETE CASCADE,
    joined_day DATE NOT NULL
);
CREATE INDEX class_members_class_idx ON private.class_members (class_id);

CREATE TABLE private.class_reports (
    class_id UUID NOT NULL REFERENCES private.class_teams(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    PRIMARY KEY (class_id, user_id)
);

-- One row per finished week, so a week is closed exactly once.
CREATE TABLE private.class_weeks (
    week_start DATE PRIMARY KEY CHECK (extract(isodow FROM week_start) = 1)
);
CREATE TABLE private.class_results (
    week_start DATE NOT NULL REFERENCES private.class_weeks(week_start) ON DELETE CASCADE,
    class_id UUID NOT NULL REFERENCES private.class_teams(id) ON DELETE CASCADE,
    rank INTEGER NOT NULL CHECK (rank > 0),
    score INTEGER NOT NULL CHECK (score > 0),
    PRIMARY KEY (week_start, class_id)
);

ALTER TABLE private.class_teams ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.class_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.class_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.class_weeks ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.class_results ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.class_teams, private.class_members, private.class_reports,
    private.class_weeks, private.class_results FROM PUBLIC, anon, authenticated;

INSERT INTO public.pet_items (
    id, item_name, price, rarity, category, slot, description, sort_order, is_reward, is_active
) VALUES (
    'bg_champion', 'Sân vô địch', 0, 'legendary', 'background', 'background',
    'Chỉ dành cho lớp thắng Đại chiến lớp.', 520, TRUE, TRUE
);

CREATE FUNCTION private.class_week(p_day DATE)
RETURNS DATE LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT p_day - (extract(isodow FROM p_day)::INTEGER - 1);
$$;

-- Words of one person in one week, counted from the day of joining the class.
CREATE FUNCTION private.class_member_points(p_user UUID, p_since DATE, p_week DATE)
RETURNS INTEGER LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT COALESCE(sum(LEAST(studied.words, 30)), 0)::INTEGER FROM (
        SELECT sum(receipt.total_items) AS words
        FROM public.lesson_completion_receipts AS receipt
        WHERE receipt.user_id = p_user AND receipt.reward_status <> 'rejected'
          AND receipt.mission_date BETWEEN GREATEST(p_week, p_since) AND p_week + 6
        GROUP BY receipt.mission_date) AS studied;
$$;

-- Ten points per word and classmate. Fewer than five people count as five, and
-- a class is ranked from three members on.
CREATE FUNCTION private.class_scores(p_week DATE)
RETURNS TABLE (class_id UUID, members INTEGER, score INTEGER, rank INTEGER)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT total.class_id, total.members, total.score,
        CASE WHEN total.members >= 3 AND total.score > 0 AND NOT total.hidden THEN
            row_number() OVER (
                PARTITION BY total.members >= 3 AND total.score > 0 AND NOT total.hidden
                ORDER BY total.score DESC, total.words DESC, total.created_at, total.class_id)::INTEGER
        END
    FROM (
        SELECT team.id AS class_id, team.hidden, team.created_at,
            count(*)::INTEGER AS members, sum(points.words)::INTEGER AS words,
            round(10.0 * sum(points.words) / GREATEST(count(*), 5))::INTEGER AS score
        FROM private.class_teams AS team
        JOIN private.class_members AS member ON member.class_id = team.id
        CROSS JOIN LATERAL (SELECT private.class_member_points(
            member.user_id, member.joined_day, p_week) AS words) AS points
        GROUP BY team.id
    ) AS total;
$$;

-- Closes last week the first time anybody looks. Prizes need a real contest:
-- at least two ranked classes. Only classmates who studied are paid.
CREATE FUNCTION private.close_class_week()
RETURNS VOID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_week DATE := private.class_week(private.shop_day()) - 7;
    v_prize RECORD;
BEGIN
    INSERT INTO private.class_weeks (week_start) VALUES (v_week) ON CONFLICT DO NOTHING;
    IF NOT FOUND THEN RETURN; END IF;
    INSERT INTO private.class_results (week_start, class_id, rank, score)
    SELECT v_week, scored.class_id, scored.rank, scored.score
    FROM private.class_scores(v_week) AS scored WHERE scored.rank IS NOT NULL;
    IF (SELECT count(*) FROM private.class_results AS result
        WHERE result.week_start = v_week) < 2 THEN RETURN; END IF;
    FOR v_prize IN
        SELECT member.user_id, result.rank, team.name
        FROM private.class_results AS result
        JOIN private.class_teams AS team ON team.id = result.class_id
        JOIN private.class_members AS member ON member.class_id = result.class_id
        WHERE result.week_start = v_week AND result.rank <= 3
          AND private.class_member_points(member.user_id, member.joined_day, v_week) > 0
        ORDER BY member.user_id
    LOOP
        PERFORM private.apply_coin_event(v_prize.user_id,
            CASE v_prize.rank WHEN 1 THEN 50 WHEN 2 THEN 30 ELSE 20 END,
            'social_reward', 'class-week:' || v_week, 'Giải Đại chiến lớp');
        IF v_prize.rank = 1 THEN
            INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity)
            VALUES (v_prize.user_id, 'bg_champion', 'background', 1)
            ON CONFLICT (user_id, item_id) DO NOTHING;
        END IF;
        PERFORM private.notify_user(v_prize.user_id, 'class',
            'Lớp ' || v_prize.name || ' đứng hạng ' || v_prize.rank || '!',
            'Quà tuần đã vào tài khoản của bạn.', '/class', 'class-week:' || v_week);
    END LOOP;
END;
$$;

CREATE FUNCTION private.class_board_row(p_team private.class_teams, p_score INTEGER, p_rank INTEGER, p_members INTEGER)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object('id', p_team.id, 'name', p_team.name, 'school', p_team.school,
        'score', p_score, 'rank', p_rank, 'members', p_members,
        'champion', EXISTS (SELECT 1 FROM private.class_results AS won
            WHERE won.class_id = p_team.id AND won.rank = 1
              AND won.week_start = private.class_week(private.shop_day()) - 7));
$$;

CREATE FUNCTION private.class_state(p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    WITH today AS (SELECT private.class_week(private.shop_day()) AS week),
    scored AS MATERIALIZED (
        SELECT score.* FROM today CROSS JOIN LATERAL private.class_scores(today.week) AS score),
    mine AS (SELECT * FROM private.class_members AS member WHERE member.user_id = p_user)
    SELECT jsonb_build_object(
        'days_left', today.week + 7 - private.shop_day(),
        'mine', (SELECT private.class_board_row(team, score.score, score.rank, score.members)
            || jsonb_build_object(
                'code', team.code,
                'is_owner', team.owner_id = p_user,
                'people', (SELECT jsonb_agg(jsonb_build_object(
                        'id', person.id,
                        'name', COALESCE(NULLIF(btrim(person.display_name), ''), '@' || person.username),
                        'avatar_url', person.avatar_url,
                        'is_me', person.id = p_user,
                        'is_owner', person.id = team.owner_id,
                        'words', person.words) ORDER BY person.words DESC, person.joined_day, person.id)
                    FROM (SELECT profile.id, profile.display_name, profile.username,
                                 profile.avatar_url, member.joined_day,
                                 private.class_member_points(member.user_id, member.joined_day, today.week) AS words
                          FROM private.class_members AS member
                          JOIN public.users AS profile ON profile.id = member.user_id
                          WHERE member.class_id = team.id) AS person))
            FROM mine JOIN private.class_teams AS team ON team.id = mine.class_id
            JOIN scored AS score ON score.class_id = team.id),
        'board', COALESCE((SELECT jsonb_agg(private.class_board_row(team, score.score, score.rank, score.members)
                ORDER BY score.rank)
            FROM scored AS score JOIN private.class_teams AS team ON team.id = score.class_id
            WHERE score.rank <= 20), '[]'::JSONB),
        'last_week', COALESCE((SELECT jsonb_agg(private.class_board_row(team, result.score, result.rank, NULL)
                ORDER BY result.rank)
            FROM private.class_results AS result JOIN private.class_teams AS team ON team.id = result.class_id
            WHERE result.week_start = today.week - 7 AND result.rank <= 3 AND NOT team.hidden), '[]'::JSONB)
    ) FROM today;
$$;

-- Names are public, so only plain characters and no common insults.
CREATE FUNCTION private.clean_class_name(p_name TEXT, p_max INTEGER)
RETURNS TEXT LANGUAGE plpgsql IMMUTABLE SET search_path = '' AS $$
DECLARE
    v_name TEXT := regexp_replace(btrim(COALESCE(p_name, '')), '\s+', ' ', 'g');
BEGIN
    IF char_length(v_name) NOT BETWEEN 2 AND p_max
        OR v_name !~ '^[[:alnum:]][[:alnum:] .,&/-]*$'
        OR lower(v_name) ~ '(^|[^[:alnum:]])(địt|đụ|lồn|cặc|buồi|đĩ|đéo|đm|dm|vcl|vkl|clgt|fuck|shit|bitch|dick|cunt|nigger|sex|porn)([^[:alnum:]]|$)' THEN
        RAISE EXCEPTION 'invalid_class_name' USING ERRCODE = '22023';
    END IF;
    RETURN v_name;
END;
$$;

CREATE FUNCTION public.get_class_battle()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    PERFORM private.close_class_week();
    RETURN private.class_state(v_user);
END;
$$;

CREATE FUNCTION public.create_class_team(p_name TEXT, p_school TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_name TEXT := private.clean_class_name(p_name, 24);
    v_school TEXT := private.clean_class_name(p_school, 40);
    v_letters CONSTANT TEXT := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    v_code TEXT;
    v_id UUID;
BEGIN
    PERFORM private.close_class_week();
    IF EXISTS (SELECT 1 FROM private.class_members AS member WHERE member.user_id = v_user) THEN
        RAISE EXCEPTION 'class_exists' USING ERRCODE = 'P0001';
    END IF;
    LOOP
        SELECT string_agg(substr(v_letters, 1 + get_byte(extensions.gen_random_bytes(1), 0) % 31, 1), '')
        INTO v_code FROM generate_series(1, 6);
        INSERT INTO private.class_teams (name, school, code, owner_id)
        VALUES (v_name, v_school, v_code, v_user)
        ON CONFLICT (code) DO NOTHING RETURNING id INTO v_id;
        EXIT WHEN v_id IS NOT NULL;
    END LOOP;
    BEGIN
        INSERT INTO private.class_members (user_id, class_id, joined_day)
        VALUES (v_user, v_id, private.shop_day());
    EXCEPTION WHEN unique_violation THEN
        RAISE EXCEPTION 'class_exists' USING ERRCODE = 'P0001';
    END;
    RETURN private.class_state(v_user);
END;
$$;

-- What the person is about to join, before joining.
CREATE FUNCTION public.preview_class_team(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_team private.class_teams;
BEGIN
    PERFORM private.require_user();
    SELECT * INTO v_team FROM private.class_teams AS team
    WHERE team.code = upper(btrim(COALESCE(p_code, '')));
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    RETURN private.class_board_row(v_team, 0, NULL, (SELECT count(*)::INTEGER
        FROM private.class_members AS member WHERE member.class_id = v_team.id));
END;
$$;

CREATE FUNCTION public.join_class_team(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_id UUID;
BEGIN
    PERFORM private.close_class_week();
    SELECT team.id INTO v_id FROM private.class_teams AS team
    WHERE team.code = upper(btrim(COALESCE(p_code, ''))) FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF (SELECT count(*) FROM private.class_members AS member WHERE member.class_id = v_id) >= 60 THEN
        RAISE EXCEPTION 'class_full' USING ERRCODE = 'P0001';
    END IF;
    BEGIN
        INSERT INTO private.class_members (user_id, class_id, joined_day)
        VALUES (v_user, v_id, private.shop_day());
    EXCEPTION WHEN unique_violation THEN
        RAISE EXCEPTION 'class_exists' USING ERRCODE = 'P0001';
    END;
    RETURN private.class_state(v_user);
END;
$$;

-- Leaves the class, or removes a classmate when the owner asks. The class goes
-- to the next member when the owner leaves, and ends with the last one.
CREATE FUNCTION public.leave_class_team(p_user_id UUID DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_leaving UUID := COALESCE(p_user_id, v_user);
    v_team private.class_teams;
    v_next UUID;
BEGIN
    PERFORM private.close_class_week();
    SELECT team.* INTO v_team FROM private.class_members AS member
    JOIN private.class_teams AS team ON team.id = member.class_id
    WHERE member.user_id = v_leaving FOR UPDATE OF team;
    IF NOT FOUND THEN RETURN private.class_state(v_user); END IF;
    IF v_leaving <> v_user AND v_team.owner_id <> v_user THEN
        RAISE EXCEPTION 'class_owner_required' USING ERRCODE = '42501';
    END IF;
    DELETE FROM private.class_members AS member WHERE member.user_id = v_leaving;
    SELECT member.user_id INTO v_next FROM private.class_members AS member
    WHERE member.class_id = v_team.id ORDER BY member.joined_day, member.user_id LIMIT 1;
    IF v_next IS NULL THEN
        DELETE FROM private.class_teams AS team WHERE team.id = v_team.id;
    ELSIF v_team.owner_id = v_leaving THEN
        UPDATE private.class_teams SET owner_id = v_next WHERE id = v_team.id;
    END IF;
    RETURN private.class_state(v_user);
END;
$$;

CREATE FUNCTION public.report_class_team(p_class_id UUID)
RETURNS VOID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    PERFORM 1 FROM private.class_teams AS team WHERE team.id = p_class_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    INSERT INTO private.class_reports (class_id, user_id) VALUES (p_class_id, v_user)
    ON CONFLICT DO NOTHING;
    UPDATE private.class_teams AS team SET hidden = TRUE WHERE team.id = p_class_id
      AND (SELECT count(*) FROM private.class_reports AS report WHERE report.class_id = p_class_id) >= 5;
END;
$$;

-- An owner who deletes the account must not take the class along.
CREATE FUNCTION private.hand_over_classes()
RETURNS TRIGGER LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    UPDATE private.class_teams AS team SET owner_id = heir.user_id
    FROM (SELECT DISTINCT ON (member.class_id) member.class_id, member.user_id
          FROM private.class_members AS member WHERE member.user_id <> OLD.id
          ORDER BY member.class_id, member.joined_day, member.user_id) AS heir
    WHERE team.owner_id = OLD.id AND heir.class_id = team.id;
    RETURN OLD;
END;
$$;
CREATE TRIGGER trg_hand_over_classes BEFORE DELETE ON public.users
FOR EACH ROW EXECUTE FUNCTION private.hand_over_classes();

REVOKE ALL ON FUNCTION
    private.class_week(DATE),
    private.class_member_points(UUID, DATE, DATE),
    private.class_scores(DATE),
    private.close_class_week(),
    private.class_board_row(private.class_teams, INTEGER, INTEGER, INTEGER),
    private.class_state(UUID),
    private.clean_class_name(TEXT, INTEGER),
    private.hand_over_classes(),
    public.get_class_battle(),
    public.create_class_team(TEXT, TEXT),
    public.preview_class_team(TEXT),
    public.join_class_team(TEXT),
    public.leave_class_team(UUID),
    public.report_class_team(UUID)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.get_class_battle(),
    public.create_class_team(TEXT, TEXT),
    public.preview_class_team(TEXT),
    public.join_class_team(TEXT),
    public.leave_class_team(UUID),
    public.report_class_team(UUID)
TO authenticated;
