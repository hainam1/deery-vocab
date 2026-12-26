-- The month in numbers. Synthetic users only; rolls back.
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
\set a '''aaaaaaaa-7777-4000-8000-000000000001'''
\set b '''bbbbbbbb-7777-4000-8000-000000000002'''
\set c '''cccccccc-7777-4000-8000-000000000003'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@recap.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi')) AS v(id, name);
SELECT date_trunc('month', private.shop_day())::DATE - 31 AS old, date_trunc('month', private.shop_day())::DATE AS month \gset
SET LOCAL session_replication_role = replica;
INSERT INTO public.lesson_completion_receipts (result_id, session_id, user_id, mission_date, total_items, completed_items,
    source_revision_hash, rule_version, normalizer_version, evidence, completed_at, completion_ordinal)
SELECT 'recap' || row_number() OVER (), 'recap' || row_number() OVER (), who::UUID, day::DATE, words, words, repeat('a', 32), 'v1', 'v1', '{}', now(), n
FROM (VALUES (:a, :'month', 5, 1), (:a, :'month', 7, 2), (:a, :'month'::DATE + 1, 8, 1), (:a, :'month'::DATE - 1, 99, 1), (:b, :'month', 50, 1)) AS v(who, day, words, n);
INSERT INTO public.solo_arena_matches (host_user_id, guest_user_id, bet_amount, winner_id, status, mode, finished_at)
SELECT h::UUID, g::UUID, 0, w::UUID, s, m, f::DATE + TIME '12:00' FROM (VALUES
    (:a, :b, :b, 'completed', 'friend', :'month'), (:b, :a, :b, 'completed', 'friend', :'month'), (:a, :b, :a, 'completed', 'friend', :'month'),
    (:a, :c, :c, 'completed', 'friend', :'month'), (:a, :c, NULL, 'completed', 'friend', :'month'),
    (:a, :c, :c, 'completed', 'friend', :'old'), (:c, :a, :c, 'completed', 'friend', :'old'),
    (:a, :c, NULL, 'cancelled', 'friend', :'month'), (:a, NULL, NULL, 'completed', 'practice', :'month')) AS v(h, g, w, s, m, f);
SET LOCAL session_replication_role = origin;
SELECT private.apply_coin_event(:a, 5, 'social_reward', 'hunt:test', 'x'), private.apply_coin_event(:a, 500, 'adjustment', 'gift', 'x');

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails(format('SELECT public.get_monthly_recap(%L)', :'month'), 'unauthenticated', 'an account is required');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.fails(format('SELECT public.get_monthly_recap(%L)', :'month'::DATE + 40), 'invalid_month', 'no future');
SELECT pg_temp.fails(format('SELECT public.get_monthly_recap(%L)', :'month'::DATE - 500), 'invalid_month', 'one year back at most');
SELECT public.get_monthly_recap(:'month') AS j \gset
SELECT pg_temp.ok((:'j'::JSONB->>'words')::INTEGER = 20 AND (:'j'::JSONB->>'lessons')::INTEGER = 3 AND (:'j'::JSONB->>'study_days')::INTEGER = 2, 'own words of this month only');
SELECT pg_temp.ok(:'j'::JSONB->'best_day'->>'day' = :'month' AND (:'j'::JSONB->'best_day'->>'words')::INTEGER = 12, 'the best day adds its lessons');
SELECT pg_temp.ok((:'j'::JSONB->>'wins')::INTEGER = 1 AND (:'j'::JSONB->>'losses')::INTEGER = 3, 'draws, practice and cancelled matches do not count');
SELECT pg_temp.ok(:'j'::JSONB->'rival' @> '{"won": 1, "lost": 2, "name": "Binh"}', 'the rival is who won most often');
SELECT pg_temp.ok((:'j'::JSONB->>'coins')::INTEGER = 5 AND (:'j'::JSONB->>'hunts')::INTEGER = 1, 'only earned coins');
SELECT pg_temp.ok((public.get_monthly_recap(:'old')->'rival'->>'name') = 'Chi', 'each month has its own rival');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.ok((SELECT (j->>'words')::INTEGER = 0 AND j->'best_day' = 'null' AND j->'rival' = 'null' FROM (SELECT public.get_monthly_recap(:'month') AS j) s), 'an empty month is empty');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.get_monthly_recap(DATE)', 'EXECUTE'), 'not for visitors');
ROLLBACK;
