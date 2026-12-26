-- Words a group gets wrong and reviews of them. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-7777-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.act_as(p_n INTEGER) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', COALESCE(pg_temp.person(p_n)::TEXT, ''), true);
$$;
-- A finished lesson: every word right in the end, those of [p_wrong] wrong first.
CREATE FUNCTION pg_temp.lesson(p_n INTEGER, p_id TEXT, p_words TEXT[], p_wrong TEXT[], p_age INTERVAL DEFAULT '1 hour') RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.lesson_completion_receipts (result_id, session_id, user_id, mission_date, total_items, completed_items,
        source_revision_hash, rule_version, normalizer_version, evidence, completed_at, accepted_at, completion_ordinal)
    SELECT 'hard-' || p_n || p_id, 'hard-' || p_n || p_id, pg_temp.person(p_n), (now() - p_age)::DATE, cardinality(p_words), cardinality(p_words),
        repeat('a', 32), 'v1', 'v1', jsonb_build_object(
            'items', (SELECT jsonb_agg(jsonb_build_object('id', 'i-' || w, 'word', w)) FROM unnest(p_words) AS w),
            'attempts', jsonb_build_array(
                jsonb_build_object('id', 'a1', 'verdicts', (SELECT jsonb_agg(jsonb_build_object('item_id', 'i-' || w, 'is_correct', NOT w = ANY (p_wrong))) FROM unnest(p_words) AS w)),
                jsonb_build_object('id', 'a2', 'verdicts', (SELECT jsonb_agg(jsonb_build_object('item_id', 'i-' || w, 'is_correct', true)) FROM unnest(p_words) AS w)))),
        now() - p_age, now() - p_age,
        (SELECT 1 + count(*) FROM public.lesson_completion_receipts WHERE user_id = pg_temp.person(p_n));
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'p' || n || '@hard.test', now(), jsonb_build_object('display_name', 'Bạn ' || n)
FROM generate_series(1, 7) AS n;
ALTER TABLE public.lesson_completion_receipts DROP CONSTRAINT lesson_completion_receipts_user_id_mission_date_fkey;

-- 1 teaches 2 to 5; 6 is a stranger; 7 only asked to join.
SELECT pg_temp.act_as(1);
SELECT public.create_learning_group('Lớp A', '', gen_random_uuid()) AS g \gset
INSERT INTO public.learning_group_members (group_id, user_id, role, status, joined_at)
SELECT :'g', pg_temp.person(n), 'student', 'active', now() FROM generate_series(2, 5) AS n;
INSERT INTO public.learning_group_members (group_id, user_id, role, status) VALUES (:'g', pg_temp.person(7), 'student', 'pending');
SELECT pg_temp.act_as(2); SELECT public.set_learning_group_vocabulary_sharing(:'g', true);
SELECT pg_temp.act_as(3); SELECT public.set_learning_group_vocabulary_sharing(:'g', true);
SELECT pg_temp.lesson(2, 'a', '{apple,dog,cat,qzxword}', '{apple,dog,qzxword}');
SELECT pg_temp.lesson(3, 'a', '{Apple,dog,cat,qzxword}', '{Apple,qzxword}');

SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.list_learning_group_hard_words(:'g')), 'two sharing students are too few');
-- 4 studied before sharing, 5 never shares.
SELECT pg_temp.lesson(4, 'a', '{apple,dog}', '{apple}');
SELECT pg_temp.lesson(5, 'a', '{apple,dog,cat}', '{apple,dog,cat}');
SELECT pg_temp.act_as(4); SELECT public.set_learning_group_vocabulary_sharing(:'g', true);
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok((SELECT string_agg(lower(word) || ':' || language || ':' || wrong_student_count || '/' || student_count || ':' || in_dictionary, ' ')
    FROM public.list_learning_group_hard_words(:'g')) = 'apple:en:3/3:true qzxword:en:2/2:false',
    'counts people, both spellings, older lessons and only who shares; one person alone stays hidden');
SELECT pg_temp.ok((SELECT array_agg(attname::TEXT ORDER BY attname) FROM unnest((SELECT proargnames FROM pg_proc WHERE proname = 'list_learning_group_hard_words')) AS attname)
    = '{in_dictionary,language,p_group_id,student_count,word,wrong_student_count}', 'no names in the answer');
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT * FROM public.list_learning_group_hard_words(%L)', :'g'), 'group_not_found_or_denied', 'students cannot ask');
SELECT pg_temp.act_as(6);
SELECT pg_temp.fails(format('SELECT * FROM public.list_learning_group_hard_words(%L)', :'g'), 'group_not_found_or_denied', 'strangers cannot ask');

-- Reviews.
SELECT pg_temp.act_as(1);
SELECT now() + INTERVAL '7 days' AS due, gen_random_uuid() AS req \gset
CREATE FUNCTION pg_temp.review(p_group UUID, p_words TEXT, p_due TEXT, p_language TEXT DEFAULT 'en') RETURNS TEXT LANGUAGE sql AS $$
    SELECT format('SELECT public.create_learning_group_review(%L, ''Ôn'', %L, %L, %L, gen_random_uuid())', p_group, p_language, p_words, p_due);
$$;
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple,qzxword}', :'due'), 'invalid_system_task', 'only words with a card');
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple,apple}', :'due'), 'invalid_system_task', 'each word once');
SELECT pg_temp.fails(pg_temp.review(:'g', '{}', :'due'), 'invalid_system_task', 'at least one word');
SELECT pg_temp.fails(pg_temp.review(:'g', '{a,b,c,d,e,f,g,h,i,j,k}', :'due'), 'invalid_system_task', 'at most ten words');
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple}', (now() - INTERVAL '1 day')::TEXT), 'invalid_system_task', 'a date to come');
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple}', :'due', 'xx'), 'invalid_flashcards', 'a known language');
SELECT public.create_learning_group_review(:'g', ' Ôn lại ', 'en', '{apple,dog}', :'due', :'req') AS t \gset
SELECT pg_temp.ok(public.create_learning_group_review(:'g', 'Ôn lại', 'en', '{apple,dog}', :'due', :'req') = :'t', 'asking twice makes one review');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_review(%L, ''Ôn lại'', ''en'', ''{apple}'', %L, %L)', :'g', :'due', :'req'), 'system_task_request_conflict', 'not for other words');
SELECT pg_temp.ok((SELECT count(*) = 4 AND count(DISTINCT user_id) = 4 FROM public.notifications WHERE source_key = 'group-review:' || :'g'), 'every student is told once, not who only asked to join');
SELECT pg_temp.ok((SELECT progress_status = 'owner_view' AND review_words = '{apple,dog}' AND assigned_student_count = 4 AND completed_student_count = 0
    FROM public.list_learning_group_system_tasks(:'g') WHERE task_id = :'t'), 'the teacher sees the review');
SELECT pg_temp.fails(format('SELECT public.finish_learning_group_review(%L)', :'t'), 'group_not_found_or_denied', 'the teacher does not finish it');
SELECT pg_temp.act_as(5);
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple}', :'due'), 'group_not_found_or_denied', 'students cannot give one');
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND jsonb_array_length(j->'cards') = 2 AND j->'cards'->0 ? 'meaning' FROM (SELECT public.get_learning_group_review(:'t') AS j) s), 'cards with meanings');
SELECT pg_temp.ok((SELECT progress_status = 'not_started' FROM public.list_learning_group_system_tasks(:'g') WHERE task_id = :'t'), 'open without sharing progress');
SELECT pg_temp.ok(public.finish_learning_group_review(:'t') AND public.finish_learning_group_review(:'t'), 'finishing twice is fine');
SELECT pg_temp.ok((SELECT progress_status = 'completed' AND mastery_percent = 100 FROM public.list_learning_group_system_tasks(:'g') WHERE task_id = :'t'), 'done');
SELECT pg_temp.act_as(2);
SELECT public.finish_learning_group_review(:'t');
SELECT pg_temp.act_as(7);
SELECT pg_temp.fails(format('SELECT public.get_learning_group_review(%L)', :'t'), 'group_not_found_or_denied', 'not before joining');
SELECT pg_temp.act_as(6);
SELECT pg_temp.fails(format('SELECT public.finish_learning_group_review(%L)', :'t'), 'group_not_found_or_denied', 'strangers cannot finish');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok((SELECT completed_student_count = 2 FROM public.list_learning_group_system_tasks(:'g') WHERE task_id = :'t'), 'the class total counts both');
SELECT pg_temp.ok((SELECT string_agg(completed_task_count::TEXT, ',' ORDER BY student_user_id) = '1,0,0,0' FROM public.list_learning_group_learning_overview(:'g')), 'by name only for who shares');

-- An ordinary task still counts new words.
SELECT public.create_learning_group_system_task(:'g', 'Từ mới', 1, :'due', gen_random_uuid()) AS n \gset
SELECT pg_temp.lesson(3, 'b', '{horse}', '{}', '-1 second');
SELECT pg_temp.ok((SELECT completed_student_count = 1 AND review_words IS NULL FROM public.list_learning_group_system_tasks(:'g') WHERE task_id = :'n'), 'new words still count');
SELECT pg_temp.fails(format('SELECT public.get_learning_group_review(%L)', :'n'), 'group_not_found_or_denied', 'an ordinary task has no cards');

SELECT public.create_learning_group_review(:'g', 'Ôn', 'en', '{apple}', :'due', gen_random_uuid()) FROM generate_series(1, 4);
SELECT pg_temp.fails(pg_temp.review(:'g', '{apple}', :'due'), 'too_many_reviews', 'five open reviews at most');
SELECT public.close_learning_group_system_task(:'g', :'t', gen_random_uuid());
SELECT pg_temp.act_as(3);
SELECT pg_temp.ok(NOT public.finish_learning_group_review(:'t'), 'a closed review no longer counts');

-- Mistakes grow old, and leave with the consent.
SELECT pg_temp.act_as(1);
UPDATE private.learning_group_vocabulary_progress SET last_wrong_at = now() - INTERVAL '31 days' WHERE group_id = :'g' AND word = 'qzxword';
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.list_learning_group_hard_words(:'g') WHERE word = 'qzxword'), 'only the last thirty days');
SELECT pg_temp.act_as(4); SELECT public.set_learning_group_vocabulary_sharing(:'g', false);
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.list_learning_group_hard_words(:'g'))
    AND NOT EXISTS (SELECT 1 FROM private.learning_group_vocabulary_progress WHERE student_user_id = pg_temp.person(4)), 'nothing is kept after sharing stops');
SELECT pg_temp.ok((SELECT bool_and(has_function_privilege('authenticated', oid, 'EXECUTE') AND NOT has_function_privilege('anon', oid, 'EXECUTE')) AND count(*) = 6
    FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname IN ('list_learning_group_hard_words', 'create_learning_group_review',
        'get_learning_group_review', 'finish_learning_group_review', 'list_learning_group_system_tasks', 'list_learning_group_learning_overview')), 'signed-in people only');
SELECT pg_temp.ok((SELECT relrowsecurity FROM pg_class WHERE oid = 'private.learning_group_review_done'::regclass)
    AND NOT has_table_privilege('authenticated', 'private.learning_group_review_done', 'SELECT'), 'the table is closed');
ROLLBACK;
