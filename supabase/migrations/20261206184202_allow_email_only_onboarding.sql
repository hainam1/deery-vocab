-- Email-only clients send a blank phone. Both legacy private helpers must accept it
-- while still validating any phone that is supplied. Public wrappers are unchanged.
BEGIN;

-- CREATE OR REPLACE preserves owner and ACL. Require the two existing
-- private overloads so this work cannot silently create a missing helper.
DO $guard$
BEGIN
    IF to_regprocedure('private.complete_onboarding_for_current_user(text,text,integer,text,text,text,text,integer,text,text,text)') IS NULL
        OR to_regprocedure('private.complete_onboarding_for_current_user(text,text,integer,text,text,text,text,text,text,integer)') IS NULL THEN
        RAISE EXCEPTION 'Both existing private onboarding helpers are required';
    END IF;
END;
$guard$;

CREATE OR REPLACE FUNCTION private.complete_onboarding_for_current_user(
    p_display_name TEXT,
    p_username TEXT,
    p_age INT,
    p_phone TEXT,
    p_account_role TEXT,
    p_reminder_time TEXT,
    p_study_end_time TEXT,
    p_daily_target_words INT,
    p_native_language_code TEXT,
    p_learning_language_code TEXT,
    p_proficiency_level TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user_id UUID := (SELECT auth.uid());
    v_updated_rows INT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
    END IF;
    IF BTRIM(COALESCE(p_display_name, '')) = '' THEN
        RAISE EXCEPTION 'Display name is required' USING ERRCODE = '22023';
    END IF;
    IF BTRIM(COALESCE(p_username, '')) !~ '^[a-zA-Z0-9_]{3,20}$' THEN
        RAISE EXCEPTION 'Invalid username' USING ERRCODE = '22023';
    END IF;
    IF p_age IS NULL OR p_age < 1 OR p_age > 120 THEN
        RAISE EXCEPTION 'Age must be between 1 and 120'
            USING ERRCODE = '22023';
    END IF;
    IF NULLIF(BTRIM(p_phone), '') IS NOT NULL AND p_phone !~ '^0[0-9]{9}$' THEN
        RAISE EXCEPTION 'Invalid phone number' USING ERRCODE = '22023';
    END IF;
    IF p_account_role IS NULL
       OR p_account_role NOT IN ('personal', 'parent') THEN
        RAISE EXCEPTION 'Invalid account role' USING ERRCODE = '22023';
    END IF;
    IF p_reminder_time IS NULL
       OR p_reminder_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'Invalid reminder time' USING ERRCODE = '22023';
    END IF;
    IF p_study_end_time IS NULL
       OR p_study_end_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'Invalid study end time' USING ERRCODE = '22023';
    END IF;
    IF p_study_end_time::TIME = p_reminder_time::TIME THEN
        RAISE EXCEPTION 'Study end time must differ from start time'
            USING ERRCODE = '22023';
    END IF;
    IF p_daily_target_words IS NULL OR p_daily_target_words <= 0 THEN
        RAISE EXCEPTION 'Daily target must be greater than zero'
            USING ERRCODE = '22023';
    END IF;
    IF COALESCE(p_native_language_code, '') NOT IN ('vi', 'en')
       OR COALESCE(p_learning_language_code, '') NOT IN ('vi', 'en')
       OR p_native_language_code = p_learning_language_code THEN
        RAISE EXCEPTION 'Invalid language pair' USING ERRCODE = '22023';
    END IF;
    IF COALESCE(p_proficiency_level, '')
       NOT IN ('beginner', 'intermediate', 'advanced') THEN
        RAISE EXCEPTION 'Invalid proficiency level' USING ERRCODE = '22023';
    END IF;

    UPDATE public.users
    SET display_name = BTRIM(p_display_name),
        username = LOWER(BTRIM(p_username)),
        age = p_age,
        phone = COALESCE(NULLIF(BTRIM(p_phone), ''), phone),
        account_role = p_account_role,
        updated_at = NOW()
    WHERE id = v_user_id;

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;
    IF v_updated_rows <> 1 THEN
        RAISE EXCEPTION 'User profile not found' USING ERRCODE = 'P0002';
    END IF;

    INSERT INTO public.user_settings (
        user_id, reminder_time, study_end_time, daily_target_words
    ) VALUES (
        v_user_id, p_reminder_time, p_study_end_time, p_daily_target_words
    )
    ON CONFLICT (user_id) DO UPDATE
    SET reminder_time = EXCLUDED.reminder_time,
        study_end_time = EXCLUDED.study_end_time,
        daily_target_words = EXCLUDED.daily_target_words;

    INSERT INTO public.user_language_profiles (
        user_id, native_language_code, learning_language_code,
        proficiency_level
    ) VALUES (
        v_user_id, p_native_language_code, p_learning_language_code,
        p_proficiency_level
    )
    ON CONFLICT (user_id) DO UPDATE
    SET native_language_code = EXCLUDED.native_language_code,
        learning_language_code = EXCLUDED.learning_language_code,
        proficiency_level = EXCLUDED.proficiency_level,
        updated_at = NOW();

    UPDATE public.users
    SET onboarding_completed = TRUE, updated_at = NOW()
    WHERE id = v_user_id;

    RETURN TRUE;
END;
$function$;

CREATE OR REPLACE FUNCTION private.complete_onboarding_for_current_user(
  p_display_name text,
  p_username text,
  p_age integer,
  p_phone text,
  p_account_role text,
  p_interface_locale text,
  p_learning_locale text,
  p_reminder_time text,
  p_study_end_time text,
  p_daily_target_words integer
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
    v_user_id uuid := (SELECT auth.uid());
    v_updated_rows integer;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
    END IF;
    IF BTRIM(COALESCE(p_display_name, '')) = '' THEN
        RAISE EXCEPTION 'Display name is required' USING ERRCODE = '22023';
    END IF;
    IF BTRIM(COALESCE(p_username, '')) !~ '^[a-zA-Z0-9_]{3,20}$' THEN
        RAISE EXCEPTION 'Invalid username' USING ERRCODE = '22023';
    END IF;
    IF p_age IS NULL OR p_age < 1 OR p_age > 120 THEN
        RAISE EXCEPTION 'Age must be between 1 and 120' USING ERRCODE = '22023';
    END IF;
    IF NULLIF(BTRIM(p_phone), '') IS NOT NULL AND p_phone !~ '^0[0-9]{9}$' THEN
        RAISE EXCEPTION 'Invalid phone number' USING ERRCODE = '22023';
    END IF;
    IF p_account_role IS NULL OR p_account_role NOT IN ('personal', 'parent') THEN
        RAISE EXCEPTION 'Invalid account role' USING ERRCODE = '22023';
    END IF;
    IF p_interface_locale IS NULL
       OR p_interface_locale !~ '^[a-z]{2,3}-[A-Z]{2}$' THEN
        RAISE EXCEPTION 'Invalid interface locale' USING ERRCODE = '22023';
    END IF;
    IF p_learning_locale IS NULL
       OR p_learning_locale !~ '^[a-z]{2,3}-[A-Z]{2}$' THEN
        RAISE EXCEPTION 'Invalid learning locale' USING ERRCODE = '22023';
    END IF;
    IF p_reminder_time IS NULL
       OR p_reminder_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'Invalid reminder time' USING ERRCODE = '22023';
    END IF;
    IF p_study_end_time IS NULL
       OR p_study_end_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'Invalid study end time' USING ERRCODE = '22023';
    END IF;
    IF p_study_end_time::time = p_reminder_time::time THEN
        RAISE EXCEPTION 'Study end time must differ from start time'
            USING ERRCODE = '22023';
    END IF;
    IF p_daily_target_words IS NULL OR p_daily_target_words <= 0 THEN
        RAISE EXCEPTION 'Daily target must be greater than zero'
            USING ERRCODE = '22023';
    END IF;

    UPDATE public.users
    SET
        display_name = BTRIM(p_display_name),
        username = LOWER(BTRIM(p_username)),
        age = p_age,
        phone = COALESCE(NULLIF(BTRIM(p_phone), ''), phone),
        account_role = p_account_role,
        updated_at = NOW()
    WHERE id = v_user_id;

    GET DIAGNOSTICS v_updated_rows = ROW_COUNT;
    IF v_updated_rows <> 1 THEN
        RAISE EXCEPTION 'User profile not found' USING ERRCODE = 'P0002';
    END IF;

    INSERT INTO public.user_settings (
        user_id,
        interface_locale,
        learning_locale,
        reminder_time,
        study_end_time,
        daily_target_words
    )
    VALUES (
        v_user_id,
        p_interface_locale,
        p_learning_locale,
        p_reminder_time,
        p_study_end_time,
        p_daily_target_words
    )
    ON CONFLICT (user_id) DO UPDATE
    SET
        interface_locale = EXCLUDED.interface_locale,
        learning_locale = EXCLUDED.learning_locale,
        reminder_time = EXCLUDED.reminder_time,
        study_end_time = EXCLUDED.study_end_time,
        daily_target_words = EXCLUDED.daily_target_words;

    UPDATE public.users
    SET onboarding_completed = TRUE, updated_at = NOW()
    WHERE id = v_user_id;

    RETURN TRUE;
END;
$function$;

COMMIT;
