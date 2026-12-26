-- Run as postgres on a migrated database; everything is rolled back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_what TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN IF p_ok IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', p_what; END IF; RETURN 'ok ' || p_what; END $$;
CREATE FUNCTION pg_temp.fails(p_sql TEXT, p_error TEXT, p_what TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    BEGIN EXECUTE p_sql; EXCEPTION WHEN OTHERS THEN RETURN pg_temp.ok(SQLERRM = p_error, p_what || ' (' || SQLERRM || ')'); END;
    RAISE EXCEPTION 'FAILED: % was allowed', p_what;
END $$;
\set a '''dddddddd-0000-4000-8000-000000000001'''
\set b '''dddddddd-0000-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', id || '@audio.test' FROM unnest(ARRAY[:a, :b]) AS id;
DELETE FROM private.word_audio_months;

SELECT pg_temp.ok(NOT has_function_privilege(role, 'public.reserve_word_audio_ahead(uuid,integer)', 'EXECUTE'), role || ' cannot count words') FROM unnest(ARRAY['anon','authenticated']) AS role;
SELECT pg_temp.ok(has_function_privilege('service_role', 'public.reserve_word_audio_ahead(uuid,integer)', 'EXECUTE'), 'the server can');

SELECT count(public.reserve_word_audio_ahead(:a, 8)) FROM generate_series(1, 100);
SELECT pg_temp.ok((SELECT characters = 800 FROM private.word_audio_months), 'prepared words are counted like others');
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio_ahead(%L, 8)', :a), 'word_audio_daily_limit', 'the 101st word of a day is not prepared');
SELECT pg_temp.ok((SELECT words = 100 FROM private.word_audio_days WHERE user_id = :a) AND (SELECT characters = 800 FROM private.word_audio_months), 'a refused word costs nothing');
SELECT count(public.reserve_word_audio(:a, 8)) FROM generate_series(1, 50);
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio(%L, 8)', :a), 'word_audio_daily_limit', 'fifty tapped words are left, the next one is refused');

SELECT count(public.reserve_word_audio(:b, 8)) FROM generate_series(1, 99);
SELECT public.reserve_word_audio_ahead(:b, 8);
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio_ahead(%L, 8)', :b), 'word_audio_daily_limit', 'tapped words count for both');

DELETE FROM private.word_audio_days;
UPDATE private.word_audio_months SET characters = 799990;
SELECT public.reserve_word_audio_ahead(:b, 10);
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio_ahead(%L, 1)', :b), 'word_audio_monthly_limit', 'the character after 800,000');
SELECT public.reserve_word_audio(:b, 1);
SELECT pg_temp.ok((SELECT characters = 800001 FROM private.word_audio_months), 'a tapped word is still read');
SELECT pg_temp.fails('SELECT public.reserve_word_audio_ahead(NULL, 1)', 'invalid_word_audio', 'words are prepared for a person');
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio_ahead(%L, 0)', :b), 'invalid_word_audio', 'an impossible length');
ROLLBACK;
