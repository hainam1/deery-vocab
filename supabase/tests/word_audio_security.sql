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

SELECT pg_temp.ok((SELECT public AND file_size_limit = 204800 AND allowed_mime_types = ARRAY['audio/mpeg'] FROM storage.buckets WHERE id = 'word-audio'), 'the bucket holds small MP3 files only');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname = 'storage' AND concat(qual, with_check) LIKE '%word-audio%'), 'no rule lets a client write there');
SELECT pg_temp.ok(NOT has_function_privilege(role, 'public.reserve_word_audio(uuid,integer)', 'EXECUTE'), role || ' cannot count words') FROM unnest(ARRAY['anon','authenticated']) AS role;
SELECT pg_temp.ok(has_function_privilege('service_role', 'public.reserve_word_audio(uuid,integer)', 'EXECUTE'), 'the server can');
SELECT pg_temp.ok(NOT has_table_privilege(role, tab, 'SELECT, INSERT, UPDATE, DELETE'), role || ' cannot touch ' || tab)
FROM unnest(ARRAY['anon','authenticated']) AS role, unnest(ARRAY['private.word_audio_months','private.word_audio_days']) AS tab;

SELECT count(public.reserve_word_audio(:a, 8)) FROM generate_series(1, 150);
SELECT pg_temp.ok((SELECT characters = 1200 FROM private.word_audio_months), 'characters add up');
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio(%L, 8)', :a), 'word_audio_daily_limit', 'the 151st new word of a day');
SELECT pg_temp.ok((SELECT characters = 1200 FROM private.word_audio_months), 'a refused word costs nothing');
SELECT public.reserve_word_audio(:b, 8);
SELECT pg_temp.ok((SELECT words = 1 FROM private.word_audio_days WHERE user_id = :b), 'each person has their own count');
UPDATE private.word_audio_days SET day = day - 1;
SELECT public.reserve_word_audio(:a, 8);
SELECT pg_temp.ok((SELECT count(*) = 1 AND min(words) = 1 FROM private.word_audio_days WHERE user_id = :a), 'a new day starts again and drops the old one');
UPDATE private.word_audio_months SET characters = 999990;
SELECT public.reserve_word_audio(NULL, 10);
SELECT pg_temp.fails('SELECT public.reserve_word_audio(NULL, 1)', 'word_audio_monthly_limit', 'the character after one million');
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio(%L, 1)', :b), 'word_audio_monthly_limit', 'nor for a person');
UPDATE private.word_audio_months SET month = (month - INTERVAL '1 month')::DATE;
SELECT public.reserve_word_audio(:b, 5);
SELECT pg_temp.ok((SELECT count(*) = 2 FROM private.word_audio_months), 'a new month starts again');
SELECT pg_temp.fails(format('SELECT public.reserve_word_audio(%L, %s)', :a, n), 'invalid_word_audio', 'an impossible length ' || n) FROM unnest(ARRAY['0','-5','100001','NULL']) AS n;
ROLLBACK;
