-- Choosing a pet as profile picture. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.fails(p_sql TEXT, p_message TEXT, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    BEGIN EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE p_message THEN RETURN 'ok - ' || p_name; END IF;
        RAISE EXCEPTION 'FAILED: % (got: %)', p_name, SQLERRM;
    END;
    RAISE EXCEPTION 'FAILED: % (no error)', p_name;
END $$;
CREATE FUNCTION pg_temp.act_as(p_user UUID) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', COALESCE(p_user::TEXT, ''), true);
$$;
\set g '''aaaaaaaa-8888-4000-8000-000000000001'''
\set e '''bbbbbbbb-8888-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data) VALUES
(:g, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'g@avatar.test', now(), '{"full_name":"Gia","avatar_url":"https://lh3.googleusercontent.com/a/one"}'),
(:e, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'e@avatar.test', now(), '{"display_name":"Em"}');
CREATE FUNCTION pg_temp.avatar(p_user UUID) RETURNS TEXT LANGUAGE sql AS $$ SELECT avatar_url FROM public.users WHERE id = p_user $$;

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails('SELECT public.set_my_avatar(''pet_fox'')', 'unauthenticated', 'an account is required');
SELECT pg_temp.act_as(:g);
SELECT pg_temp.ok(pg_temp.avatar(:g) LIKE 'https://lh3%', 'the account picture is the default');
SELECT pg_temp.fails('SELECT public.set_my_avatar(''bg_meadow'')', 'item_unavailable', 'only pets');
SELECT pg_temp.fails('SELECT public.set_my_avatar(''https://x.test/a.png'')', 'item_unavailable', 'no foreign pictures');
SELECT pg_temp.fails('SELECT public.set_my_avatar(''pet_fox'')', 'avatar_locked', 'a pet has to be owned first');
INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity) VALUES (:g, 'pet_fox', 'pet', 1);
SELECT pg_temp.ok(public.set_my_avatar('pet_capy') = 'pet:pet_capy', 'the starter pet is always owned');
SELECT pg_temp.ok(public.set_my_avatar('pet_fox') = 'pet:pet_fox' AND TRUE, 'a pet is chosen');
SELECT pg_temp.ok(pg_temp.avatar(:g) = 'pet:pet_fox' AND pg_temp.avatar(:e) = '', 'for the caller only');
UPDATE auth.users SET raw_user_meta_data = '{"full_name":"Gia","avatar_url":"https://lh3.googleusercontent.com/a/two"}' WHERE id = :g;
SELECT pg_temp.ok(pg_temp.avatar(:g) = 'pet:pet_fox', 'signing in again keeps the pet');
SELECT pg_temp.ok(public.set_my_avatar() LIKE '%/two', 'going back takes the newest account picture');
UPDATE auth.users SET raw_user_meta_data = '{"full_name":"Gia","avatar_url":"https://lh3.googleusercontent.com/a/three"}' WHERE id = :g;
SELECT pg_temp.ok(pg_temp.avatar(:g) LIKE '%/three', 'and follows the account again');
SELECT pg_temp.act_as(:e);
SELECT pg_temp.ok(public.set_my_avatar() = '', 'an email account has no picture to go back to');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.set_my_avatar(TEXT)', 'EXECUTE'), 'not for visitors');
ROLLBACK;
