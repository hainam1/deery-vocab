-- Closes the gaps found in the 2026-12-24 security review. Every rule here
-- limits what a modified client can do; the app itself keeps working unchanged.

-- 1. Profiles are written by server functions only. The app has no direct write,
-- while the old column grants let anybody store any picture address (shown to
-- friends, so it could track them) or pick their own account role.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
ON public.users FROM PUBLIC, anon, authenticated;

-- 2. People can edit their own sign-in metadata, so a picture in it is only
-- believed when it is hosted by Google or Facebook.
CREATE OR REPLACE FUNCTION private.provider_avatar(p_metadata JSONB)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT CASE WHEN length(photo.url) <= 2048 AND photo.url ~
        '^https://(([a-z0-9-]+[.])*(googleusercontent[.]com|fbcdn[.]net|fbsbx[.]com)|graph[.]facebook[.]com)/[^[:space:]]*$'
        THEN photo.url ELSE '' END
    FROM (SELECT COALESCE(NULLIF(p_metadata ->> 'avatar_url', ''),
                          p_metadata ->> 'picture', '') AS url) AS photo;
$$;

-- 3. No list means no profiles. It used to mean every account of the app.
CREATE OR REPLACE FUNCTION private.get_public_profiles(p_profile_ids UUID[] DEFAULT NULL)
RETURNS TABLE (id UUID, display_name TEXT, username TEXT, avatar_url TEXT,
    study_points INTEGER, streak_days INTEGER, user_level INTEGER)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT profile.id, profile.display_name, profile.username, profile.avatar_url,
        profile.study_points, profile.streak_days, profile.user_level
    FROM public.users AS profile
    WHERE (SELECT auth.uid()) IS NOT NULL AND profile.id = ANY(p_profile_ids);
$$;
CREATE OR REPLACE FUNCTION public.get_public_profiles(profile_ids UUID[] DEFAULT NULL)
RETURNS TABLE (id UUID, display_name TEXT, username TEXT, avatar_url TEXT,
    study_points INTEGER, streak_days INTEGER, user_level INTEGER)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT * FROM private.get_public_profiles(profile_ids);
$$;
REVOKE ALL ON FUNCTION public.get_public_profiles(UUID[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_public_profiles(UUID[]) TO authenticated;

ALTER FUNCTION public.check_username_available(TEXT) SET search_path = '';

-- The phone pre-check told anybody which numbers have an account. It now looks
-- at the form only; saving the profile still refuses a number that is taken.
CREATE OR REPLACE FUNCTION public.check_phone_available(p_phone TEXT)
RETURNS BOOLEAN LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
    SELECT (SELECT auth.uid()) IS NOT NULL
        AND COALESCE(p_phone, '') ~ '^[+]?[0-9 .-]{6,20}$';
$$;
ALTER FUNCTION public.reset_my_onboarding() SET search_path = '';

-- 4. Characters nobody can see: control codes, zero-width marks, the marks that
-- turn text around (used to fake another name) and blank letters.
CREATE FUNCTION private.hidden_text_pattern()
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT '[\u0001-\u001F\u007F-\u009F\u00AD\u115F\u1160\u200B\u200E\u200F\u202A-\u202E\u2060-\u2064\u2066-\u2069\u3164\uFEFF\uFFA0]';
$$;

-- Names are cleaned, never refused, so no sign-up can fail because of this.
-- The joiners U+200C and U+200D stay: emoji and some languages need them.
CREATE FUNCTION private.clean_display_name()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_name TEXT := left(btrim(regexp_replace(regexp_replace(NEW.display_name,
        '\s+', ' ', 'g'), private.hidden_text_pattern(), '', 'g')), 60);
BEGIN
    NEW.display_name := CASE
        WHEN NEW.display_name IS NULL THEN NULL
        WHEN btrim(regexp_replace(v_name, '[\u200C\u200D]', '', 'g')) <> '' THEN v_name
        ELSE 'Học viên' END;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_clean_display_name BEFORE INSERT OR UPDATE OF display_name
ON public.users FOR EACH ROW EXECUTE FUNCTION private.clean_display_name();

-- Arguments: the error to raise, then the columns to look at.
CREATE FUNCTION private.reject_hidden_text()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_text TEXT;
BEGIN
    FOR i IN 1 .. TG_NARGS - 1 LOOP
        v_text := to_jsonb(NEW) ->> TG_ARGV[i];
        IF v_text ~ private.hidden_text_pattern()
            OR btrim(regexp_replace(v_text, '[\u200C\u200D]', '', 'g')) = '' THEN
            RAISE EXCEPTION '%', TG_ARGV[0] USING ERRCODE = '22023';
        END IF;
    END LOOP;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_hunt_visible_text BEFORE INSERT ON private.hunt_posts
FOR EACH ROW EXECUTE FUNCTION private.reject_hidden_text('invalid_word', 'word', 'meaning');
CREATE TRIGGER trg_duo_visible_text BEFORE INSERT ON private.duo_pets
FOR EACH ROW EXECUTE FUNCTION private.reject_hidden_text('invalid_name', 'name');
CREATE TRIGGER trg_class_visible_text BEFORE INSERT ON private.class_teams
FOR EACH ROW EXECUTE FUNCTION private.reject_hidden_text('invalid_class_name', 'name', 'school');

-- 5. Repeating an action (playing a link, taking a sticker off and on, inviting
-- again) keeps one line up to date, but it may call for attention only once
-- every ten minutes.
CREATE OR REPLACE FUNCTION private.notify_user(
    p_user_id UUID, p_type TEXT, p_title TEXT, p_body TEXT, p_route TEXT, p_source_key TEXT
) RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    INSERT INTO public.notifications AS line (user_id, type, title, body, route, source_key)
    VALUES (p_user_id, p_type, p_title, p_body, p_route, p_source_key)
    ON CONFLICT (user_id, source_key) WHERE source_key IS NOT NULL
    DO UPDATE SET type = EXCLUDED.type, title = EXCLUDED.title,
        body = EXCLUDED.body, route = EXCLUDED.route,
        is_read = line.is_read AND EXCLUDED.type IN ('challenge', 'hunt', 'duo')
            AND line.created_at > statement_timestamp() - INTERVAL '10 minutes',
        created_at = CASE WHEN EXCLUDED.type IN ('challenge', 'hunt', 'duo')
            AND line.created_at > statement_timestamp() - INTERVAL '10 minutes'
            THEN line.created_at ELSE statement_timestamp() END;

    -- Bounded history without depending on a scheduled job.
    DELETE FROM public.notifications AS old
    WHERE old.user_id = p_user_id
      AND old.created_at < statement_timestamp() - INTERVAL '90 days';
END;
$$;

-- 6. A flood of visitors must not lock people with an account out of a link:
-- each group has its own 300 places, and visits without an answer are cleared.
CREATE OR REPLACE FUNCTION public.start_challenge_attempt(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_link private.challenge_links;
    v_attempt private.challenge_attempts;
    v_host_done BOOLEAN;
BEGIN
    -- Serialises the cap and the one-attempt rule for this link.
    SELECT * INTO v_link FROM private.challenge_links AS link
    WHERE link.code = p_code FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'challenge_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF v_link.expires_at <= statement_timestamp() THEN
        RAISE EXCEPTION 'challenge_expired' USING ERRCODE = 'P0001';
    END IF;
    IF v_user IS NOT NULL THEN
        SELECT * INTO v_attempt FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = v_link.id AND attempt.user_id = v_user;
    END IF;
    IF v_attempt.id IS NULL THEN
        SELECT bool_or(private.challenge_attempt_over(attempt)) INTO v_host_done
        FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = v_link.id AND attempt.user_id = v_link.host_user_id;
        IF v_user IS DISTINCT FROM v_link.host_user_id
            AND v_host_done IS DISTINCT FROM TRUE THEN
            RAISE EXCEPTION 'challenge_not_ready' USING ERRCODE = 'P0001';
        END IF;
        DELETE FROM private.challenge_attempts AS empty
        WHERE empty.challenge_id = v_link.id AND empty.user_id IS NULL
          AND empty.started_at < statement_timestamp() - INTERVAL '10 minutes'
          AND NOT EXISTS (SELECT 1 FROM private.challenge_answers AS answer
                          WHERE answer.attempt_id = empty.id);
        IF (SELECT count(*) FROM private.challenge_attempts AS attempt
            WHERE attempt.challenge_id = v_link.id
              AND (attempt.user_id IS NULL) = (v_user IS NULL)) >= 300 THEN
            RAISE EXCEPTION 'challenge_full' USING ERRCODE = 'P0001';
        END IF;
        INSERT INTO private.challenge_attempts (challenge_id, user_id, guest_number)
        VALUES (v_link.id, v_user, floor(random() * 1000)::INTEGER)
        RETURNING * INTO v_attempt;
    END IF;
    RETURN private.challenge_attempt_json(v_attempt) || jsonb_build_object(
        'seconds_left', GREATEST(0, private.challenge_seconds()
            - extract(epoch FROM clock_timestamp() - v_attempt.started_at)),
        'questions', (
            SELECT jsonb_agg(jsonb_build_object(
                'position', question.position,
                'prompt', question.prompt,
                'options', question.options
            ) ORDER BY question.position)
            FROM private.challenge_questions AS question
            WHERE question.challenge_id = v_link.id
        )
    );
END;
$$;

-- 7. A class code opens a list of pupils. Eight letters instead of six make
-- guessing a thousand times slower; codes already shared keep working.
ALTER TABLE private.class_teams DROP CONSTRAINT class_teams_code_check;
ALTER TABLE private.class_teams ADD CONSTRAINT class_teams_code_check
    CHECK (code ~ '^[A-HJKMNP-Z2-9]{6}([A-HJKMNP-Z2-9]{2})?$');
CREATE OR REPLACE FUNCTION public.create_class_team(p_name TEXT, p_school TEXT)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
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
        INTO v_code FROM generate_series(1, 8);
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

-- 8. Scanning a photo costs the app money. Two hundred photos in a day are far
-- above real use; the limit stops a script that keeps sending new requests.
-- The check runs before the reservation, so a finished scan can still be reread.
CREATE FUNCTION private.check_scan_budget()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        PERFORM pg_catalog.pg_advisory_xact_lock(
            pg_catalog.hashtextextended('scan:' || NEW.user_id, 0));
        -- A repeated request does not count as a new photo.
        IF NOT EXISTS (SELECT 1 FROM public.ai_scan_requests AS known
                WHERE known.user_id = NEW.user_id
                  AND known.client_request_id = NEW.client_request_id)
            AND (SELECT count(*) FROM public.ai_scan_requests AS request
                WHERE request.user_id = NEW.user_id
                  AND request.created_at > statement_timestamp() - INTERVAL '1 day') >= 200 THEN
            RAISE EXCEPTION 'scan_daily_limit' USING ERRCODE = 'P0001';
        END IF;
    ELSIF NEW.attempt_count >= 60 THEN
        RAISE EXCEPTION 'scan_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_scan_budget BEFORE INSERT ON public.ai_scan_requests
FOR EACH ROW EXECUTE FUNCTION private.check_scan_budget();
CREATE TRIGGER trg_scan_retry_budget BEFORE UPDATE OF status ON public.ai_scan_requests
FOR EACH ROW WHEN (OLD.status = 'failed' AND NEW.status = 'processing')
EXECUTE FUNCTION private.check_scan_budget();

-- 9. The photo library accepts photos only, of a size a camera produces.
UPDATE storage.buckets SET file_size_limit = 20971520,
    allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
WHERE id = 'photo_notes' AND file_size_limit IS NULL AND allowed_mime_types IS NULL;

-- 10. The last two tables without row security. Clients have no access to them.
ALTER TABLE IF EXISTS private.chat_translation_provider_state ENABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS private.social_chat_group_audit ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON FUNCTION private.hidden_text_pattern(), private.clean_display_name(),
    private.reject_hidden_text(), private.check_scan_budget()
FROM PUBLIC, anon, authenticated;


-- 11. A lesson is played on the device, so its result is only a claim. Three a
-- day are accepted already; one claim is now as large as a lesson can be, and
-- quests count at most a hundred words of it.
CREATE FUNCTION private.check_lesson_claim()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF NEW.total_items > 500 OR octet_length(NEW.evidence::TEXT) > 2097152 THEN
        RAISE EXCEPTION 'lesson_too_large' USING ERRCODE = '22023';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_check_lesson_claim BEFORE INSERT ON public.lesson_completion_receipts
FOR EACH ROW EXECUTE FUNCTION private.check_lesson_claim();

DO $$
DECLARE
    v_old TEXT := pg_get_functiondef('private.quest_progress(uuid,private.quests,date,date,text)'::REGPROCEDURE);
    v_new TEXT := replace(v_old, 'sum(receipt.total_items)', 'sum(LEAST(receipt.total_items, 100))');
BEGIN
    IF v_new = v_old THEN
        RAISE EXCEPTION 'quest_progress has changed: review the word cap';
    END IF;
    EXECUTE v_new;
END;
$$;

-- 12. Far above what fingers can type, low enough to stop a script. The app
-- keeps the message and sends it again later.
CREATE INDEX IF NOT EXISTS idx_chat_messages_sender_sent
    ON public.chat_operational_messages(sender_id, sent_at DESC);
CREATE FUNCTION private.limit_chat_flood()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF (SELECT count(*) FROM (
            SELECT 1 FROM public.chat_operational_messages AS message
            WHERE message.sender_id = NEW.sender_id
              AND message.sent_at > statement_timestamp() - INTERVAL '1 minute'
            LIMIT 120) AS recent) >= 120 THEN
        RAISE EXCEPTION 'chat_rate_limited' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_limit_chat_flood BEFORE INSERT ON public.chat_operational_messages
FOR EACH ROW EXECUTE FUNCTION private.limit_chat_flood();

-- 13. TRUNCATE ignores row security. The API cannot send it, and no client role
-- has a reason to hold it.
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION private.check_lesson_claim(), private.limit_chat_flood()
FROM PUBLIC, anon, authenticated;
