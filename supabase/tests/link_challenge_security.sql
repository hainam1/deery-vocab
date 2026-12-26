-- Link challenges. Synthetic users only; rolls back.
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
    SELECT set_config('request.jwt.claims', CASE WHEN p_user IS NULL THEN '{"role":"anon"}'
        ELSE json_build_object('sub', p_user, 'role', 'authenticated')::TEXT END, true),
        set_config('request.jwt.claim.sub', COALESCE(p_user::TEXT, ''), true);
$$;
-- Answers every question; p_right of them correctly.
CREATE FUNCTION pg_temp.play(p_attempt UUID, p_right INTEGER) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE v JSONB; q RECORD;
BEGIN
    FOR q IN SELECT question.* FROM private.challenge_questions question
        JOIN private.challenge_attempts a ON a.challenge_id = question.challenge_id
        WHERE a.id = p_attempt ORDER BY question.position LOOP
        v := public.answer_challenge_question(p_attempt, q.position,
            CASE WHEN q.position <= p_right THEN q.correct_index ELSE (q.correct_index + 1) % 4 END);
    END LOOP;
    RETURN v;
END $$;
\set a '''aaaaaaaa-3333-4000-8000-000000000001'''
\set b '''bbbbbbbb-3333-4000-8000-000000000002'''
\set c '''cccccccc-3333-4000-8000-000000000003'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data, created_at)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@challenge.test', now(), jsonb_build_object('display_name', name), now() - INTERVAL '9 days'
FROM (VALUES (:a,'An'),(:b,'Binh')) AS v(id, name);

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails('SELECT public.create_challenge_link()', 'unauthenticated', 'a visitor cannot create a challenge');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE link AS SELECT public.create_challenge_link() AS j;
SELECT pg_temp.ok((SELECT j->>'code' ~ '^[a-f0-9]{10}$' FROM link), 'the link has a short random code');
SELECT pg_temp.ok((SELECT count(*) = 10 AND bool_and((SELECT count(DISTINCT o) = 4 FROM jsonb_array_elements_text(options) o))
    FROM private.challenge_questions q JOIN private.challenge_links l ON l.id = q.challenge_id, link WHERE l.code = j->>'code'),
    'ten questions with four different options');
SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails(format('SELECT public.start_challenge_attempt(%L)', (SELECT j->>'code' FROM link)), 'challenge_not_ready', 'nobody plays before the host has a score');
SELECT pg_temp.fails('SELECT public.open_challenge_link(''nothere'')', 'challenge_not_found', 'an unknown code opens nothing');

SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE host_attempt AS SELECT public.start_challenge_attempt((SELECT j->>'code' FROM link)) AS j;
SELECT pg_temp.ok((SELECT j::TEXT NOT LIKE '%correct_index%' FROM host_attempt), 'questions arrive without their answers');
SELECT pg_temp.ok((pg_temp.play((SELECT (j->>'id')::UUID FROM host_attempt), 8)->>'finished')::BOOLEAN, 'the tenth answer ends the game');
SELECT pg_temp.ok((SELECT (public.start_challenge_attempt((SELECT j->>'code' FROM link))->>'id') = j->>'id' FROM host_attempt), 'an account plays a link once');
SELECT pg_temp.ok((public.open_challenge_link((SELECT j->>'code' FROM link))->>'host_score')::INTEGER BETWEEN 800 AND 1200, 'a right answer is worth 100 to 150 points');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id = :a), 'the host is not notified about their own game');

-- A visitor.
SELECT pg_temp.act_as(NULL);
CREATE TEMP TABLE seen AS SELECT public.open_challenge_link((SELECT j->>'code' FROM link)) AS j;
SELECT pg_temp.ok((SELECT j->>'host_id' IS NULL AND j->>'host_name' = 'An' AND j::TEXT NOT LIKE '%@%' FROM seen), 'a visitor sees a name, never an account id or email');
CREATE TEMP TABLE guest AS SELECT public.start_challenge_attempt((SELECT j->>'code' FROM link)) AS j;
SELECT pg_temp.ok((SELECT NOT (public.answer_challenge_question((j->>'id')::UUID, 5, 0)->>'accepted')::BOOLEAN FROM guest), 'questions cannot be skipped');
CREATE TEMP TABLE first_answer AS SELECT public.answer_challenge_question((j->>'id')::UUID, 1, 0) AS j FROM guest;
SELECT pg_temp.ok((SELECT f.j->>'is_correct' = public.answer_challenge_question((g.j->>'id')::UUID, 1, (f.j->>'correct_index')::INTEGER)->>'is_correct'
    FROM guest g, first_answer f), 'a second try at a question keeps the first verdict');
SELECT pg_temp.play((SELECT (j->>'id')::UUID FROM guest), 10) IS NOT NULL;
SELECT pg_temp.ok((SELECT (public.open_challenge_link((SELECT j->>'code' FROM link), (j->>'id')::UUID)->'attempt'->>'correct')::INTEGER >= 9 FROM guest), 'the browser that played sees its result');
SELECT pg_temp.ok((public.open_challenge_link((SELECT j->>'code' FROM link))->>'attempt') IS NULL, 'another visitor does not');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications WHERE user_id = :a AND type = 'challenge' AND body LIKE 'Đã có 1 lượt%'), 'the host learns that someone played');

-- Time.
CREATE TEMP TABLE slow AS SELECT public.start_challenge_attempt((SELECT j->>'code' FROM link)) AS j;
UPDATE private.challenge_attempts SET started_at = started_at - INTERVAL '64 seconds' WHERE id = (SELECT (j->>'id')::UUID FROM slow);
SELECT pg_temp.ok((SELECT NOT (public.answer_challenge_question((j->>'id')::UUID, 1, 0)->>'accepted')::BOOLEAN FROM slow), 'answers after the minute do not count');
SELECT pg_temp.ok((SELECT finished_at = started_at + INTERVAL '60 seconds' FROM private.challenge_attempts WHERE id = (SELECT (j->>'id')::UUID FROM slow)), 'a late game ends at its minute');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications WHERE user_id = :a), 'visitors share one line in the bell');

-- Signing up afterwards.
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data, created_at)
VALUES (:c, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'chi@challenge.test', now(), '{"display_name":"Chi"}', clock_timestamp());
SELECT pg_temp.fails(format('SELECT public.claim_challenge_attempt(%L)', (SELECT j->>'id' FROM guest)), 'unauthenticated', 'a visitor cannot claim');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.fails(format('SELECT public.claim_challenge_attempt(%L)', (SELECT j->>'id' FROM guest)), 'challenge_already_played', 'the host cannot claim a visitor score');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.ok((SELECT public.claim_challenge_attempt((j->>'id')::UUID)->>'gift' = 'pet_hamster' FROM guest), 'a new account keeps the score and gets the pet');
SELECT pg_temp.ok((SELECT public.claim_challenge_attempt((j->>'id')::UUID)->>'gift' IS NULL FROM guest), 'claiming twice gives nothing more');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.user_pet_inventory WHERE user_id = :c AND item_id = 'pet_hamster' AND slot = 'pet'), 'the pet is in the wardrobe once');
SELECT pg_temp.ok((SELECT sum(amount) = 50 FROM public.coin_ledger WHERE user_id = :a AND kind = 'social_reward'), 'the host is thanked with 50 coins once');
SELECT pg_temp.act_as(:b);
SELECT pg_temp.fails(format('SELECT public.finish_challenge_attempt(%L)', (SELECT j->>'id' FROM guest)), 'challenge_not_found', 'a claimed attempt answers only to its account');
SELECT pg_temp.ok((SELECT public.claim_challenge_attempt((j->>'id')::UUID)->>'gift' IS NULL FROM slow), 'an old account keeps the score without a gift');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.user_pet_inventory WHERE user_id = :b), 'and receives no pet');

-- Limits.
SELECT pg_temp.act_as(:a);
SELECT count(public.create_challenge_link()) FROM generate_series(1, 9);
SELECT pg_temp.fails('SELECT public.create_challenge_link()', 'challenge_daily_limit', 'ten links a day');
SELECT pg_temp.ok(jsonb_array_length(public.list_challenge_links()) = 10, 'the host sees their links');
UPDATE private.challenge_links SET expires_at = now() - INTERVAL '1 minute' WHERE code = (SELECT j->>'code' FROM link);
SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails(format('SELECT public.start_challenge_attempt(%L)', (SELECT j->>'code' FROM link)), 'challenge_expired', 'an old link cannot be played');
SELECT pg_temp.ok((public.open_challenge_link((SELECT j->>'code' FROM link))->>'expired')::BOOLEAN, 'but still shows its scores');

-- Privileges.
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_class c WHERE c.relnamespace = 'private'::regnamespace AND c.relname LIKE 'challenge%' AND c.relkind = 'r'
    AND (has_table_privilege('anon', c.oid, 'SELECT') OR has_table_privilege('authenticated', c.oid, 'SELECT'))), 'nobody reads the tables directly');
SELECT pg_temp.ok((SELECT array_agg(p.proname::TEXT ORDER BY p.proname) = ARRAY['answer_challenge_question','finish_challenge_attempt','open_challenge_link','start_challenge_attempt']
    FROM pg_proc p WHERE p.pronamespace IN ('public'::regnamespace,'private'::regnamespace) AND p.proname LIKE '%challenge%' AND has_function_privilege('anon', p.oid, 'EXECUTE')), 'visitors can call four functions only');
ROLLBACK;
