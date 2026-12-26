-- People can study more than English. The interface and the chat stay Vietnamese
-- or English, so native_language_code is unchanged. Keep the list in step with
-- learningLanguageCodes in the app and LEARNING_LANGUAGES in gemini-vision-scan.

ALTER TABLE public.user_language_profiles
    DROP CONSTRAINT user_language_profiles_learning_language_code_check,
    ADD CONSTRAINT user_language_profiles_learning_language_code_check
        CHECK (learning_language_code IN (
            'vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru', 'th', 'id'));

CREATE OR REPLACE FUNCTION private.complete_verified_onboarding(p_display_name text, p_username text, p_age integer, p_phone text, p_account_role text, p_interface_locale text, p_learning_locale text, p_reminder_time text, p_study_end_time text, p_daily_target_words integer, p_native_language_code text, p_learning_language_code text, p_proficiency_level text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF BTRIM(COALESCE(p_display_name, '')) = ''
       OR BTRIM(COALESCE(p_username, '')) !~ '^[a-zA-Z0-9_]{3,20}$'
       OR p_age IS NULL OR p_age NOT BETWEEN 1 AND 120
       OR p_account_role IS NULL
       OR p_account_role NOT IN ('personal', 'parent', 'teacher')
       OR p_interface_locale !~ '^[a-z]{2,3}-[A-Z]{2}$'
       OR p_learning_locale !~ '^[a-z]{2,3}-[A-Z]{2}$'
       OR p_reminder_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       OR p_study_end_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       OR p_reminder_time::TIME = p_study_end_time::TIME
       OR p_daily_target_words IS NULL OR p_daily_target_words <= 0
       OR p_native_language_code NOT IN ('vi', 'en')
       OR p_learning_language_code NOT IN (
           'vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru', 'th', 'id')
       OR p_native_language_code = p_learning_language_code
       OR p_proficiency_level NOT IN ('beginner', 'intermediate', 'advanced') THEN
        RAISE EXCEPTION 'invalid_onboarding_data' USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM auth.users
        WHERE id = v_user
          AND email_confirmed_at IS NOT NULL
          AND NULLIF(BTRIM(email), '') IS NOT NULL
    ) THEN
        PERFORM public.sync_my_verified_email();
    ELSIF NOT EXISTS (
        SELECT 1
        FROM auth.users AS account
        JOIN auth.identities AS identity ON identity.user_id = account.id
        WHERE account.id = v_user
          AND NULLIF(BTRIM(account.email), '') IS NULL
          AND identity.provider = 'facebook'
    ) THEN
        RAISE EXCEPTION 'verified_email_required' USING ERRCODE = '22023';
    END IF;

    UPDATE public.users
    SET display_name = BTRIM(p_display_name),
        username = LOWER(BTRIM(p_username)),
        age = p_age,
        account_role = p_account_role,
        onboarding_completed = TRUE,
        updated_at = NOW()
    WHERE id = v_user;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;

    INSERT INTO public.user_settings (
        user_id, interface_locale, learning_locale, reminder_time,
        study_end_time, daily_target_words
    ) VALUES (
        v_user, p_interface_locale, p_learning_locale, p_reminder_time,
        p_study_end_time, p_daily_target_words
    ) ON CONFLICT (user_id) DO UPDATE
    SET interface_locale = EXCLUDED.interface_locale,
        learning_locale = EXCLUDED.learning_locale,
        reminder_time = EXCLUDED.reminder_time,
        study_end_time = EXCLUDED.study_end_time,
        daily_target_words = EXCLUDED.daily_target_words;

    INSERT INTO public.user_language_profiles (
        user_id, native_language_code, learning_language_code, proficiency_level
    ) VALUES (
        v_user, p_native_language_code, p_learning_language_code,
        p_proficiency_level
    ) ON CONFLICT (user_id) DO UPDATE
    SET native_language_code = EXCLUDED.native_language_code,
        learning_language_code = EXCLUDED.learning_language_code,
        proficiency_level = EXCLUDED.proficiency_level,
        updated_at = NOW();
    RETURN TRUE;
END;
$function$;

REVOKE ALL ON FUNCTION private.complete_verified_onboarding(
    TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;
