-- Every offered learning language can be chosen; others cannot. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
-- Finishes the setup of a new account; returns the saved pair, or 'refused'.
CREATE FUNCTION pg_temp.choose(p_native TEXT, p_learning TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE v_id UUID := gen_random_uuid(); v_saved TEXT;
BEGIN
    INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    VALUES (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
            v_id || '@lang.test', now(), '{"display_name":"Lan"}');
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_id, 'role', 'authenticated')::text, true);
    PERFORM public.complete_onboarding(
        p_display_name => 'Lan', p_username => 'u' || left(replace(v_id::text, '-', ''), 12), p_age => 20, p_phone => NULL,
        p_account_role => 'personal', p_interface_locale => 'vi-VN', p_learning_locale => p_learning || '-XX',
        p_reminder_time => '20:00', p_study_end_time => '21:00', p_daily_target_words => 5,
        p_native_language_code => p_native, p_learning_language_code => p_learning, p_proficiency_level => 'beginner');
    SELECT native_language_code || '>' || learning_language_code INTO v_saved
    FROM public.user_language_profiles WHERE user_id = v_id;
    RETURN v_saved;
EXCEPTION WHEN raise_exception OR check_violation OR invalid_parameter_value THEN RETURN 'refused';
END $$;
SELECT pg_temp.ok(pg_temp.choose('vi', code) = 'vi>' || code, 'vi learns ' || code)
FROM unnest(ARRAY['en','zh','ja','ko','fr','de','es','it','pt','ru','th','id']) AS code;
SELECT pg_temp.ok(pg_temp.choose('en', 'vi') = 'en>vi', 'en learns vi');
SELECT pg_temp.ok(pg_temp.choose('en', 'ja') = 'en>ja', 'en learns ja');
SELECT pg_temp.ok(pg_temp.choose('vi', 'xx') = 'refused', 'an unknown language is refused');
SELECT pg_temp.ok(pg_temp.choose('vi', 'vi') = 'refused', 'the same language twice is refused');
SELECT pg_temp.ok(pg_temp.choose('ja', 'en') = 'refused', 'the app language is only vi or en');
ROLLBACK;
