-- Accounts from before language profiles can chat. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-7777-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.languages(p_n INTEGER) RETURNS TEXT LANGUAGE sql AS $$
    SELECT native_language_code || '>' || learning_language_code || ' ' || proficiency_level
    FROM public.user_language_profiles WHERE user_id = pg_temp.person(p_n);
$$;
CREATE FUNCTION pg_temp.sign_in(p_n INTEGER) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT, true),
           set_config('request.jwt.claim.sub', pg_temp.person(p_n)::TEXT, true);
$$;
CREATE FUNCTION pg_temp.open_chat(p_from INTEGER, p_to INTEGER) RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE v_id UUID;
BEGIN
    PERFORM pg_temp.sign_in(p_from);
    SET LOCAL ROLE authenticated;
    v_id := public.open_direct_chat(pg_temp.person(p_to));
    RESET ROLE;
    RETURN v_id::TEXT;
EXCEPTION WHEN OTHERS THEN RETURN SQLERRM;
END $$;

INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'profile' || n || '@profile.test', now() FROM generate_series(1, 6) AS n;
INSERT INTO public.user_settings (user_id, interface_locale, learning_locale) VALUES
    (pg_temp.person(1), 'vi-VN', 'en-US'), (pg_temp.person(2), 'vi-VN', 'ja-JP'),
    (pg_temp.person(3), 'en-US', 'en-US'), (pg_temp.person(4), 'vi-VN', 'th-TH')
ON CONFLICT (user_id) DO UPDATE SET interface_locale = EXCLUDED.interface_locale, learning_locale = EXCLUDED.learning_locale;
DELETE FROM public.user_settings WHERE user_id = pg_temp.person(5);

SELECT pg_temp.ok(count(*) = 0, 'an account in onboarding has no profile yet')
FROM public.user_language_profiles WHERE user_id = pg_temp.person(1);
UPDATE public.users SET onboarding_completed = true WHERE id IN (SELECT pg_temp.person(n) FROM generate_series(1, 5) AS n);
SELECT pg_temp.ok(pg_temp.languages(1) = 'vi>en beginner', 'finishing onboarding gives a profile');
SELECT pg_temp.ok(pg_temp.languages(2) = 'vi>ja beginner', 'the saved learning language is kept');
SELECT pg_temp.ok(pg_temp.languages(3) = 'en>vi beginner', 'the two languages always differ');
SELECT pg_temp.ok(pg_temp.languages(4) = 'vi>en beginner', 'a language that is not offered becomes English');
SELECT pg_temp.ok(pg_temp.languages(5) = 'vi>en beginner', 'an account without settings gets the usual pair');
SELECT pg_temp.ok(pg_temp.languages(6) IS NULL, 'an unfinished account is left alone');

UPDATE public.user_language_profiles SET learning_language_code = 'ko', proficiency_level = 'advanced' WHERE user_id = pg_temp.person(1);
UPDATE public.users SET onboarding_completed = true WHERE id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.languages(1) = 'vi>ko advanced', 'a chosen profile is never overwritten');

SELECT pg_temp.sign_in(6);
SELECT pg_temp.ok(private.complete_verified_onboarding('Quỳnh', 'quynh_profile', 20, NULL, 'personal', 'vi-VN',
    'de-DE', '20:00', '21:00', 10, 'vi', 'de', 'intermediate') IS NOT NULL, 'today''s onboarding still works');
SELECT pg_temp.ok(pg_temp.languages(6) = 'vi>de intermediate', 'today''s onboarding keeps its own choices');

INSERT INTO public.friends (user_id, friend_id, status)
VALUES (pg_temp.person(1), pg_temp.person(2), 'accepted'), (pg_temp.person(2), pg_temp.person(1), 'accepted');
DELETE FROM public.user_language_profiles WHERE user_id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.open_chat(1, 2) = 'Both language profiles are required', 'the reported failure: no profile, no chat');
SELECT private.ensure_language_profile(pg_temp.person(1));
SELECT pg_temp.ok(pg_temp.open_chat(1, 2) ~ '^[0-9a-f-]{36}$', 'the older account opens the chat');
SELECT pg_temp.ok(pg_temp.open_chat(2, 1) = pg_temp.open_chat(1, 2), 'the friend opens the same chat');
SELECT pg_temp.sign_in(1);
SELECT pg_temp.ok(private.can_insert_chat_message(pg_temp.open_chat(1, 2)::UUID, 'vi'), 'the older account can write');
SELECT pg_temp.ok(pg_temp.open_chat(1, 3) = 'Mutually accepted friendship required', 'strangers still cannot be messaged');
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'private.ensure_language_profile(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'private.ensure_language_profile(uuid)', 'EXECUTE'), 'people cannot call the helper');
ROLLBACK;
