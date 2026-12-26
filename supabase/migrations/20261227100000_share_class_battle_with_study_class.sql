-- One class for everything. The weekly race had classes and codes of its own,
-- next to the study classes in learning_groups. From here on every class in the
-- race is a study class: same members, same invite code, same owner.

ALTER TABLE private.class_teams
    ADD COLUMN group_id UUID UNIQUE REFERENCES public.learning_groups(id) ON DELETE CASCADE,
    -- FALSE after the owner took the class out of the race. The row stays, so
    -- reports and results cannot be wiped by leaving and coming back.
    ADD COLUMN competing BOOLEAN NOT NULL DEFAULT TRUE;

-- Whoever had joined or owned a class could not delete the account: these rows
-- held on to it. They now go with the account.
ALTER TABLE public.learning_group_invites
    DROP CONSTRAINT learning_group_invites_created_by_fkey,
    ADD CONSTRAINT learning_group_invites_created_by_fkey
        FOREIGN KEY (created_by) REFERENCES public.users(id) ON DELETE CASCADE;
ALTER TABLE public.learning_group_announcements
    DROP CONSTRAINT learning_group_announcements_author_user_id_fkey,
    ADD CONSTRAINT learning_group_announcements_author_user_id_fkey
        FOREIGN KEY (author_user_id) REFERENCES public.users(id) ON DELETE CASCADE;
ALTER TABLE private.learning_group_system_tasks
    DROP CONSTRAINT learning_group_system_tasks_created_by_fkey,
    ADD CONSTRAINT learning_group_system_tasks_created_by_fkey
        FOREIGN KEY (created_by) REFERENCES public.users(id) ON DELETE CASCADE;
ALTER TABLE private.learning_group_moderation_events
    DROP CONSTRAINT learning_group_moderation_events_actor_user_id_fkey,
    DROP CONSTRAINT learning_group_moderation_events_target_user_id_fkey,
    ADD CONSTRAINT learning_group_moderation_events_actor_user_id_fkey
        FOREIGN KEY (actor_user_id) REFERENCES public.users(id) ON DELETE CASCADE,
    ADD CONSTRAINT learning_group_moderation_events_target_user_id_fkey
        FOREIGN KEY (target_user_id) REFERENCES public.users(id) ON DELETE CASCADE;

-- Public name of a class: its title without the signs the board does not take.
CREATE FUNCTION private.class_public_name(p_title TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT private.clean_class_name(left(btrim(regexp_replace(
        COALESCE(p_title, ''), '[^[:alnum:] .,&/-]+|\s+', ' ', 'g')), 24), 24);
$$;

-- Puts everybody of a study class who races for no other class into the race.
CREATE FUNCTION private.fill_class_team(p_group UUID)
RETURNS VOID LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
    INSERT INTO private.class_members (user_id, class_id, joined_day)
    SELECT member.user_id, team.id, private.shop_day()
    FROM private.class_teams AS team
    JOIN public.learning_groups AS room ON room.id = team.group_id AND room.status = 'active'
    JOIN public.learning_group_members AS member
        ON member.group_id = room.id AND member.status = 'active'
    WHERE team.group_id = p_group AND team.competing
    ON CONFLICT (user_id) DO NOTHING;
$$;

-- A study class with its owner and an invite code.
CREATE FUNCTION private.open_study_class(p_owner UUID, p_title TEXT, p_code TEXT)
RETURNS UUID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_request UUID := gen_random_uuid();
    v_group UUID;
BEGIN
    INSERT INTO public.learning_groups (owner_teacher_id, title, creation_request_id)
    VALUES (p_owner, p_title, v_request) RETURNING id INTO v_group;
    INSERT INTO public.learning_group_members (group_id, user_id, role, status, joined_at, last_request_id)
    VALUES (v_group, p_owner, 'owner_teacher', 'active', now(), v_request);
    INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, request_id)
    VALUES (v_group, p_owner, 'group_created', v_request);
    INSERT INTO public.learning_group_invites (group_id, code, token_hash, expires_at, created_by, request_id)
    VALUES (v_group, p_code, encode(extensions.digest(lower(p_code), 'sha256'), 'hex'),
        now() + INTERVAL '90 days', p_owner, v_request);
    RETURN v_group;
END;
$$;

-- Classes already in the race become study classes. Codes of eight characters
-- keep working; the older ones of six get a new code.
DO $$
DECLARE
    v_team private.class_teams;
    v_group UUID;
BEGIN
    FOR v_team IN SELECT * FROM private.class_teams WHERE group_id IS NULL ORDER BY created_at LOOP
        v_group := private.open_study_class(v_team.owner_id, v_team.name,
            CASE WHEN char_length(v_team.code) = 8 THEN v_team.code ELSE private.random_code(8) END);
        INSERT INTO public.learning_group_members (group_id, user_id, role, status, joined_at)
        SELECT v_group, member.user_id, 'student', 'active', now()
        FROM private.class_members AS member
        WHERE member.class_id = v_team.id AND member.user_id <> v_team.owner_id;
        UPDATE private.class_teams SET group_id = v_group WHERE id = v_team.id;
    END LOOP;
END;
$$;

ALTER TABLE private.class_teams ALTER COLUMN group_id SET NOT NULL;
ALTER TABLE private.class_teams DROP COLUMN code;

-- The owner of a class is the owner of the study class, and it ends with the
-- account, like every study class.
DROP TRIGGER trg_hand_over_classes ON public.users;
DROP FUNCTION private.hand_over_classes();

-- Whoever enters or leaves the study class enters or leaves the race with it.
CREATE FUNCTION private.sync_class_team_member()
RETURNS TRIGGER LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_team UUID;
BEGIN
    SELECT team.id INTO v_team FROM private.class_teams AS team WHERE team.group_id = NEW.group_id;
    IF NOT FOUND THEN RETURN NEW; END IF;
    PERFORM private.close_class_week();
    IF NEW.status = 'active' THEN
        PERFORM private.fill_class_team(NEW.group_id)
        WHERE TG_OP = 'INSERT' OR OLD.status <> 'active';
    ELSE
        DELETE FROM private.class_members AS member
        WHERE member.user_id = NEW.user_id AND member.class_id = v_team;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER sync_class_team_member AFTER INSERT OR UPDATE OF status ON public.learning_group_members
FOR EACH ROW EXECUTE FUNCTION private.sync_class_team_member();

CREATE FUNCTION private.sync_class_team()
RETURNS TRIGGER LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF NEW.title <> OLD.title THEN
        BEGIN
            UPDATE private.class_teams SET name = private.class_public_name(NEW.title)
            WHERE group_id = NEW.id;
        EXCEPTION WHEN invalid_parameter_value THEN
            NULL; -- Not fit for the public board: the old name stays there.
        END;
    END IF;
    IF NEW.status <> OLD.status THEN
        PERFORM private.close_class_week();
        IF NEW.status = 'active' THEN
            PERFORM private.fill_class_team(NEW.id);
        ELSE
            DELETE FROM private.class_members AS member USING private.class_teams AS team
            WHERE team.group_id = NEW.id AND member.class_id = team.id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER sync_class_team AFTER UPDATE OF title, status ON public.learning_groups
FOR EACH ROW EXECUTE FUNCTION private.sync_class_team();

-- The code is the invite of the study class. New: the classes a person could
-- race for, and the one still waiting for its owner to say yes.
CREATE OR REPLACE FUNCTION private.class_state(p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    WITH today AS (SELECT private.class_week(private.shop_day()) AS week),
    scored AS MATERIALIZED (
        SELECT score.* FROM today CROSS JOIN LATERAL private.class_scores(today.week) AS score),
    mine AS (SELECT * FROM private.class_members AS member WHERE member.user_id = p_user)
    SELECT jsonb_build_object(
        'days_left', today.week + 7 - private.shop_day(),
        'mine', (SELECT private.class_board_row(team, score.score, score.rank, score.members)
            || jsonb_build_object(
                'group_id', team.group_id,
                'code', COALESCE((SELECT invite.code FROM public.learning_group_invites AS invite
                    WHERE invite.group_id = team.group_id AND invite.revoked_at IS NULL
                      AND invite.expires_at > now()), ''),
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
        'classes', COALESCE((SELECT jsonb_agg(jsonb_build_object(
                'group_id', room.id,
                'name', room.title,
                'is_owner', room.owner_teacher_id = p_user,
                'school', team.school,
                'competing', COALESCE(team.competing, FALSE)) ORDER BY room.created_at, room.id)
            FROM public.learning_group_members AS member
            JOIN public.learning_groups AS room ON room.id = member.group_id AND room.status = 'active'
            LEFT JOIN private.class_teams AS team ON team.group_id = room.id
            WHERE member.user_id = p_user AND member.status = 'active'), '[]'::JSONB),
        'waiting_for', (SELECT room.title FROM public.learning_group_members AS member
            JOIN public.learning_groups AS room ON room.id = member.group_id AND room.status = 'active'
            WHERE member.user_id = p_user AND member.status = 'pending'
            ORDER BY member.requested_at DESC LIMIT 1),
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

-- The owner sends a study class into the race (again: with another school);
-- a member picks the class to race for. Words from before do not move along.
CREATE FUNCTION public.enter_class_battle(p_group_id UUID, p_school TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_room public.learning_groups;
    v_team UUID;
BEGIN
    PERFORM private.close_class_week();
    SELECT room.* INTO v_room FROM public.learning_groups AS room
    WHERE room.id = p_group_id AND room.status = 'active'
      AND private.is_learning_group_active_member(room.id, v_user)
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF v_room.owner_teacher_id = v_user AND p_school IS NOT NULL THEN
        INSERT INTO private.class_teams (name, school, owner_id, group_id)
        VALUES (private.class_public_name(v_room.title), private.clean_class_name(p_school, 40), v_user, v_room.id)
        ON CONFLICT (group_id) DO UPDATE
        SET name = EXCLUDED.name, school = EXCLUDED.school, competing = TRUE;
        PERFORM private.fill_class_team(v_room.id);
        PERFORM private.notify_learning_group(v_room.id, 'Đại chiến lớp có lớp: ',
            'Mỗi từ bạn học đều cộng điểm cho lớp.', 'class-race:' || v_room.id);
    END IF;
    SELECT team.id INTO v_team FROM private.class_teams AS team
    WHERE team.group_id = v_room.id AND team.competing;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_competing' USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO private.class_members (user_id, class_id, joined_day)
    VALUES (v_user, v_team, private.shop_day())
    ON CONFLICT (user_id) DO UPDATE SET class_id = EXCLUDED.class_id, joined_day = EXCLUDED.joined_day
    WHERE private.class_members.class_id <> EXCLUDED.class_id;
    RETURN private.class_state(v_user);
END;
$$;

-- Only the owner takes the whole class out. The study class itself stays.
CREATE FUNCTION public.withdraw_class_battle(p_group_id UUID)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_team UUID;
BEGIN
    PERFORM private.close_class_week();
    UPDATE private.class_teams AS team SET competing = FALSE
    WHERE team.group_id = p_group_id AND team.owner_id = v_user RETURNING team.id INTO v_team;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_owner_required' USING ERRCODE = '42501';
    END IF;
    DELETE FROM private.class_members AS member WHERE member.class_id = v_team;
    RETURN private.class_state(v_user);
END;
$$;

-- The functions below keep their names and answers for apps already installed.

-- A new class for the race is a new study class.
CREATE OR REPLACE FUNCTION public.create_class_team(p_name TEXT, p_school TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_name TEXT := private.clean_class_name(p_name, 24);
BEGIN
    IF NOT private.is_verified_teacher(v_user) THEN
        RAISE EXCEPTION 'verified_teacher_required' USING ERRCODE = '42501';
    END IF;
    IF EXISTS (SELECT 1 FROM private.class_members AS member WHERE member.user_id = v_user) THEN
        RAISE EXCEPTION 'class_exists' USING ERRCODE = 'P0001';
    END IF;
    RETURN public.enter_class_battle(
        private.open_study_class(v_user, v_name, private.random_code(8)), COALESCE(p_school, ''));
END;
$$;

CREATE OR REPLACE FUNCTION public.preview_class_team(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_room public.learning_groups;
    v_team private.class_teams;
BEGIN
    PERFORM private.require_user();
    SELECT room.* INTO v_room FROM public.learning_group_invites AS invite
    JOIN public.learning_groups AS room ON room.id = invite.group_id AND room.status = 'active'
    WHERE invite.code = upper(btrim(COALESCE(p_code, '')))
      AND invite.revoked_at IS NULL AND invite.expires_at > now();
    IF NOT FOUND THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    SELECT * INTO v_team FROM private.class_teams AS team WHERE team.group_id = v_room.id;
    v_team.id := COALESCE(v_team.id, v_room.id);
    v_team.name := v_room.title;
    v_team.school := COALESCE(v_team.school, '');
    RETURN private.class_board_row(v_team, 0, NULL, (SELECT count(*)::INTEGER
        FROM public.learning_group_members AS member
        WHERE member.group_id = v_room.id AND member.status = 'active'));
END;
$$;

-- Asks the owner, like every other way into a study class.
CREATE OR REPLACE FUNCTION public.join_class_team(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    IF public.request_learning_group_join(p_code, gen_random_uuid()) IS NULL THEN
        RAISE EXCEPTION 'class_not_found' USING ERRCODE = 'P0002';
    END IF;
    RETURN private.class_state(v_user);
END;
$$;

-- Leaves the race, or takes a classmate out of it when the owner asks. The
-- study class is left from its own page.
CREATE OR REPLACE FUNCTION public.leave_class_team(p_user_id UUID DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_leaving UUID := COALESCE(p_user_id, v_user);
BEGIN
    PERFORM private.close_class_week();
    IF v_leaving <> v_user AND EXISTS (
        SELECT 1 FROM private.class_members AS member
        JOIN private.class_teams AS team ON team.id = member.class_id
        WHERE member.user_id = v_leaving AND team.owner_id <> v_user) THEN
        RAISE EXCEPTION 'class_owner_required' USING ERRCODE = '42501';
    END IF;
    DELETE FROM private.class_members AS member WHERE member.user_id = v_leaving;
    RETURN private.class_state(v_user);
END;
$$;

REVOKE ALL ON FUNCTION
    private.class_public_name(TEXT),
    private.fill_class_team(UUID),
    private.open_study_class(UUID, TEXT, TEXT),
    private.sync_class_team_member(),
    private.sync_class_team(),
    public.enter_class_battle(UUID, TEXT),
    public.withdraw_class_battle(UUID)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.enter_class_battle(UUID, TEXT),
    public.withdraw_class_battle(UUID)
TO authenticated;
