-- Reconcile a database where daily flame was applied before lesson rewards.
-- UNION keeps a manual check-in and a lesson completed on the same day as one day.
CREATE OR REPLACE VIEW private.streak_activity_days AS
SELECT user_id, mission_date FROM public.lesson_streak_days
UNION
SELECT user_id, mission_date FROM public.manual_streak_days;

REVOKE ALL ON private.streak_activity_days FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.recompute_lesson_streak(p_user_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_day DATE;
    v_streak INTEGER := 0;
BEGIN
    PERFORM 1 FROM public.users AS profile WHERE profile.id = p_user_id FOR UPDATE;
    SELECT max(day.mission_date)
    INTO v_day
    FROM private.streak_activity_days AS day
    WHERE day.user_id = p_user_id;

    WHILE v_day IS NOT NULL AND EXISTS (
        SELECT 1
        FROM private.streak_activity_days AS day
        WHERE day.user_id = p_user_id
          AND day.mission_date = v_day
    ) LOOP
        v_streak := v_streak + 1;
        v_day := v_day - 1;
    END LOOP;

    UPDATE public.users
    SET streak_days = v_streak,
        updated_at = statement_timestamp()
    WHERE id = p_user_id;

    RETURN v_streak;
END;
$function$;

REVOKE ALL ON FUNCTION private.recompute_lesson_streak(UUID)
FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.refresh_lesson_streak_on_new_mission()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_latest DATE;
BEGIN
    PERFORM 1 FROM public.users AS profile WHERE profile.id = NEW.user_id FOR UPDATE;
    SELECT max(day.mission_date)
    INTO v_latest
    FROM private.streak_activity_days AS day
    WHERE day.user_id = NEW.user_id;

    IF v_latest IS NULL OR NEW.mission_date > v_latest + 1 THEN
        UPDATE public.users
        SET streak_days = 0,
            updated_at = statement_timestamp()
        WHERE id = NEW.user_id;
    END IF;
    RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.refresh_lesson_streak_on_new_mission()
FROM PUBLIC, anon, authenticated;
