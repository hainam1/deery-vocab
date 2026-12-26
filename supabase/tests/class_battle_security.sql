-- The weekly race between classes. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-6666-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
-- [p_day] counts from the Monday of this week.
CREATE FUNCTION pg_temp.study(p_n INTEGER, p_day INTEGER, p_words INTEGER, p_ordinal INTEGER DEFAULT 1) RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.lesson_completion_receipts (result_id, session_id, user_id, mission_date, total_items, completed_items,
        source_revision_hash, rule_version, normalizer_version, evidence, completed_at, completion_ordinal)
    SELECT id, id, pg_temp.person(p_n), private.class_week(private.shop_day()) + p_day, p_words, p_words,
        repeat('a', 32), 'v1', 'v1', '{}', now(), p_ordinal
    FROM (SELECT format('class-test-%s-%s-%s', p_n, p_day, p_ordinal) AS id) AS receipt;
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'p' || n || '@class.test', now(), jsonb_build_object('display_name', 'Bạn ' || n)
FROM generate_series(1, 70) AS n;
-- Receipts without their missions, and without the other features listening.
SET LOCAL session_replication_role = replica;
SELECT pg_temp.study(n, d, 40) FROM generate_series(1, 3) AS n, generate_series(-7, -6) AS d;
SELECT pg_temp.study(n, -7, 5) FROM generate_series(4, 6) AS n;
SET LOCAL session_replication_role = origin;
DELETE FROM private.class_teams;
DELETE FROM private.class_weeks;
-- Into the study class, past the owner's yes.
CREATE FUNCTION pg_temp.member(p_n INTEGER, p_group UUID, p_status TEXT DEFAULT 'active') RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.learning_group_members (group_id, user_id, role, status, joined_at)
    VALUES (p_group, pg_temp.person(p_n), 'student', p_status, now())
    ON CONFLICT (group_id, user_id) DO UPDATE SET status = EXCLUDED.status;
$$;

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails('SELECT public.get_class_battle()', 'unauthenticated', 'an account is required');
SELECT pg_temp.act_as(pg_temp.person(1));
SELECT pg_temp.fails('SELECT public.create_class_team(''10A1 <b>'', ''THPT A'')', 'invalid_class_name', 'plain names only');
SELECT pg_temp.fails('SELECT public.create_class_team(''10A1'', ''đm trường'')', 'invalid_class_name', 'no insults');
SELECT pg_temp.ok(private.clean_class_name('THPT Đức  Dục', 40) = 'THPT Đức Dục', 'real names with similar letters pass');
SELECT pg_temp.ok((SELECT j->'mine'->>'name' = '10A1' AND (j->'mine'->>'is_owner')::BOOLEAN AND j->'mine'->>'rank' IS NULL FROM (SELECT public.create_class_team(' 10A1 ', 'THPT Lê Lợi') AS j) s), 'a student opens a class');
SELECT pg_temp.fails('SELECT public.create_class_team(''10A2'', ''THPT A'')', 'class_exists', 'one class per person');
SELECT id AS class_a, group_id AS group_a, public.get_class_battle()->'mine'->>'code' AS code_a FROM private.class_teams WHERE name = '10A1' \gset
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.learning_groups WHERE id = :'group_a' AND owner_teacher_id = pg_temp.person(1) AND title = '10A1'), 'which is a study class');
SELECT pg_temp.ok(public.get_learning_group_invite(:'group_a')->>'code' = :'code_a', 'with one code for both');
SELECT pg_temp.act_as(pg_temp.person(2));
SELECT pg_temp.fails('SELECT public.join_class_team(''ZZZZZZ'')', 'class_not_found', 'a wrong code opens nothing');
SELECT pg_temp.ok((public.preview_class_team(lower(:'code_a'))->>'school') = 'THPT Lê Lợi', 'the class is shown before joining');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.learning_group_members WHERE user_id = pg_temp.person(2)), 'without joining');
SELECT pg_temp.ok((SELECT j->>'waiting_for' = '10A1' AND j->>'mine' IS NULL FROM (SELECT public.join_class_team(:'code_a') AS j) s), 'joining waits for the owner');
SELECT pg_temp.fails(format('SELECT public.enter_class_battle(%L)', :'group_a'), 'class_not_found', 'waiting people do not race');
SELECT pg_temp.act_as(pg_temp.person(1));
SELECT public.respond_learning_group_join(:'group_a', pg_temp.person(2), 'approve', gen_random_uuid());
SELECT pg_temp.act_as(pg_temp.person(2));
SELECT pg_temp.ok((public.get_class_battle()->'mine'->>'name') = '10A1', 'the yes of the owner puts them into the race');
SELECT pg_temp.fails(format('SELECT public.join_class_team(%L)', :'code_a'), 'already_group_member', 'joining once');
SELECT pg_temp.fails(format('SELECT public.leave_class_team(%L)', pg_temp.person(1)), 'class_owner_required', 'only the owner removes people');
SELECT pg_temp.fails(format('SELECT public.withdraw_class_battle(%L)', :'group_a'), 'class_owner_required', 'or takes the class out');
SELECT pg_temp.member(3, :'group_a');
SELECT pg_temp.act_as(pg_temp.person(3));
SELECT pg_temp.ok(jsonb_array_length(public.get_class_battle()->'mine'->'people') = 3, 'three classmates');

-- A study class that was there before is sent into the race by its owner.
SELECT pg_temp.act_as(pg_temp.person(4));
SELECT public.create_learning_group('Lớp 11B (Toán)', '', gen_random_uuid()) AS group_b \gset
SELECT pg_temp.member(n, :'group_b') FROM generate_series(5, 6) AS n;
SELECT pg_temp.member(2, :'group_b');
SELECT pg_temp.ok((SELECT j->>'mine' IS NULL AND j->'classes' @> '[{"is_owner": true, "competing": false}]' FROM (SELECT public.get_class_battle() AS j) s), 'a study class does not race by itself');
SELECT pg_temp.act_as(pg_temp.person(5));
SELECT pg_temp.fails(format('SELECT public.enter_class_battle(%L, ''THPT B'')', :'group_b'), 'class_not_competing', 'members cannot send it');
SELECT pg_temp.act_as(pg_temp.person(65));
SELECT pg_temp.fails(format('SELECT public.enter_class_battle(%L, ''THPT B'')', :'group_b'), 'class_not_found', 'strangers neither');
SELECT pg_temp.act_as(pg_temp.person(4));
SELECT pg_temp.fails(format('SELECT public.enter_class_battle(%L, ''đm'')', :'group_b'), 'invalid_class_name', 'the school name is checked');
SELECT pg_temp.ok((SELECT j->'mine'->>'name' = 'Lớp 11B Toán' AND jsonb_array_length(j->'mine'->'people') = 3 FROM (SELECT public.enter_class_battle(:'group_b', 'THPT Trần Phú') AS j) s), 'the owner sends it, with everybody still free');
SELECT id AS class_b FROM private.class_teams WHERE group_id = :'group_b' \gset
SELECT public.create_learning_group_invite(:'group_b', now() + INTERVAL '7 days', gen_random_uuid())->>'code' AS code_b \gset
SELECT pg_temp.ok(public.get_class_battle()->'mine'->>'code' = :'code_b', 'the race shows the live code');
SELECT pg_temp.ok(NOT (public.get_class_battle()::TEXT LIKE '%' || :'code_a' || '%'), 'the code of another class stays secret');
SELECT pg_temp.ok((SELECT class_id = :'class_a' FROM private.class_members WHERE user_id = pg_temp.person(2)), 'who already races elsewhere stays there');
SELECT pg_temp.act_as(pg_temp.person(2));
SELECT pg_temp.ok((public.enter_class_battle(:'group_b')->'mine'->>'group_id') = :'group_b', 'until they choose');
SELECT pg_temp.ok((public.enter_class_battle(:'group_a')->'mine'->>'group_id') = :'group_a', 'and back');
SELECT pg_temp.member(2, :'group_b', 'left');
SELECT pg_temp.ok((SELECT class_id = :'class_a' FROM private.class_members WHERE user_id = pg_temp.person(2)), 'leaving one class does not touch the other');
UPDATE public.learning_groups SET title = 'đm' WHERE id = :'group_b';
SELECT pg_temp.ok((SELECT name = 'Lớp 11B Toán' FROM private.class_teams WHERE id = :'class_b'), 'insults never reach the board');
UPDATE public.learning_groups SET title = '11B' WHERE id = :'group_b';
SELECT pg_temp.ok((SELECT name = '11B' FROM private.class_teams WHERE id = :'class_b'), 'a new title does');
SELECT pg_temp.act_as(pg_temp.person(4));
SELECT pg_temp.ok(public.withdraw_class_battle(:'group_b')->>'mine' IS NULL, 'the owner takes the class out');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.class_members WHERE class_id = :'class_b'), 'with everybody in it');
SELECT pg_temp.member(7, :'group_b');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.class_members WHERE user_id = pg_temp.person(7)), 'newcomers do not bring it back');
SELECT pg_temp.member(7, :'group_b', 'removed');
SELECT public.enter_class_battle(:'group_b', 'THPT Trần Phú') IS NOT NULL;
SELECT public.archive_learning_group(:'group_b', gen_random_uuid());
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.class_members WHERE class_id = :'class_b'), 'a closed class does not race');
SELECT public.restore_learning_group(:'group_b', gen_random_uuid());
SELECT pg_temp.ok((SELECT count(*) = 3 FROM private.class_members WHERE class_id = :'class_b'), 'an opened one does again');

-- Scoring.
SET LOCAL session_replication_role = replica;
SELECT pg_temp.study(1, 0, 20), pg_temp.study(1, 0, 25, 2);
SET LOCAL session_replication_role = origin;
UPDATE private.class_members SET joined_day = private.class_week(private.shop_day());
SELECT pg_temp.ok((SELECT score = 60 AND members = 3 AND rank = 1 FROM private.class_scores(private.class_week(private.shop_day())) WHERE class_id = :'class_a'), 'thirty words a day at most, shared by at least five');
SELECT pg_temp.ok((SELECT rank IS NULL FROM private.class_scores(private.class_week(private.shop_day())) WHERE class_id = :'class_b'), 'no words, no rank');
UPDATE private.class_members SET joined_day = joined_day + 1 WHERE user_id = pg_temp.person(1);
SELECT pg_temp.ok((SELECT score = 0 FROM private.class_scores(private.class_week(private.shop_day())) WHERE class_id = :'class_a'), 'words from before joining do not move along');

-- Closing last week.
UPDATE private.class_members SET joined_day = joined_day - 30;
DELETE FROM private.class_members WHERE user_id = pg_temp.person(3);
INSERT INTO private.class_members (user_id, class_id, joined_day) VALUES (pg_temp.person(7), :'class_a', private.shop_day() - 30), (pg_temp.person(3), :'class_a', private.shop_day());
DELETE FROM private.class_weeks;
SELECT pg_temp.act_as(pg_temp.person(1));
SELECT pg_temp.ok((SELECT (j->'mine'->>'champion')::BOOLEAN AND j->'last_week'->0->>'name' = '10A1' AND jsonb_array_length(j->'last_week') = 2 FROM (SELECT public.get_class_battle() AS j) s), 'the first look closes last week');
SELECT count(public.get_class_battle()) FROM generate_series(1, 3);
SELECT pg_temp.ok((SELECT count(*) = 2 AND sum(amount) = 100 FROM public.coin_ledger WHERE source_key LIKE 'class-week:%' AND user_id IN (SELECT user_id FROM private.class_members WHERE class_id = :'class_a')), 'winners who studied are paid once');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.coin_ledger WHERE source_key LIKE 'class-week:%' AND user_id IN (pg_temp.person(3), pg_temp.person(7))), 'not the ones who did not, or joined later');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM public.user_pet_inventory WHERE item_id = 'bg_champion' AND user_id IN (pg_temp.person(1), pg_temp.person(2))), 'and get the background');
SELECT pg_temp.ok((SELECT count(*) = 3 AND sum(amount) = 90 FROM public.coin_ledger WHERE source_key LIKE 'class-week:%' AND user_id IN (SELECT pg_temp.person(n) FROM generate_series(4, 6) AS n)), 'second place gets less');
SELECT pg_temp.fails('SELECT public.purchase_shop_item(''bg_champion'')', '%', 'the background cannot be bought');
DELETE FROM private.class_weeks;
UPDATE private.class_teams SET hidden = TRUE WHERE id = :'class_b';
SELECT public.get_class_battle() IS NOT NULL;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM private.class_results), 'one class alone wins no prize');
UPDATE private.class_teams SET hidden = FALSE;

-- Leaving, reports.
SELECT pg_temp.act_as(pg_temp.person(1));
SELECT pg_temp.ok((SELECT jsonb_array_length(j->'mine'->'people') = 3 FROM (SELECT public.leave_class_team(pg_temp.person(7)) AS j) s), 'the owner removes a stranger');
SELECT pg_temp.act_as(pg_temp.person(3));
SELECT pg_temp.ok((public.leave_class_team()->>'mine') IS NULL, 'a member stops racing');
SELECT pg_temp.ok(private.is_learning_group_active_member(:'group_a', pg_temp.person(3)), 'and stays in the study class');
SELECT pg_temp.member(2, :'group_a', 'left');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.class_members WHERE user_id = pg_temp.person(2)), 'leaving the study class leaves the race');
DELETE FROM public.users WHERE id = pg_temp.person(1);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.class_teams WHERE id = :'class_a'), 'the class ends with the account of its owner');
CREATE FUNCTION pg_temp.report(p_n INTEGER, p_class UUID) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(pg_temp.person(p_n)); PERFORM public.report_class_team(p_class); END $$;
SELECT pg_temp.report(65, :'class_b'), pg_temp.report(65, :'class_b'), pg_temp.report(66, :'class_b'), pg_temp.report(67, :'class_b'), pg_temp.report(68, :'class_b');
SELECT pg_temp.ok((SELECT NOT hidden FROM private.class_teams WHERE id = :'class_b'), 'four people are not enough to hide a class');
SELECT pg_temp.report(69, :'class_b');
SELECT pg_temp.ok((SELECT hidden FROM private.class_teams WHERE id = :'class_b'), 'five are');

SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname ~ 'class_(week|member|score|board|state|name|public_name|battle|team|public)|open_study' AND p.pronamespace IN ('public'::regnamespace,'private'::regnamespace)
    AND has_function_privilege('anon', p.oid, 'EXECUTE')), 'visitors can call none of this');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname ~ 'class_(week|member|score|board|state|name|public_name|battle|team|public)|open_study' AND p.pronamespace = 'private'::regnamespace
    AND has_function_privilege('authenticated', p.oid, 'EXECUTE')), 'helpers stay private');
ROLLBACK;
