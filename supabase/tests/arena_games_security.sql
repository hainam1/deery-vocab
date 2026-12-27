-- The six arena games. Synthetic users only; rolls back.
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
    SELECT set_config('request.jwt.claims',
        json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', p_user::TEXT, true);
$$;
\set a '''aaaaaaaa-2222-4000-8000-000000000001'''
\set b '''bbbbbbbb-2222-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@games.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh')) AS v(id, name);
UPDATE public.users SET age = 20 WHERE id IN (:a,:b);
INSERT INTO public.friends (user_id, friend_id, status) VALUES (:a,:b,'accepted'),(:b,:a,'accepted')
ON CONFLICT DO NOTHING;
INSERT INTO public.user_pet_inventory (user_id, item_id, quantity)
SELECT :a, id, 9 FROM public.pet_items WHERE category = 'skill';
SELECT private.apply_coin_event(id, 1000, 'lesson_reward', 'seed', 'seed') FROM public.users WHERE id IN (:a,:b);
SELECT pg_temp.act_as(:a);

-- The English word bank, as a player without a language profile gets it.
CREATE TEMP VIEW bank AS SELECT label AS word_en, spelling, meaning AS meaning_vi, level FROM private.arena_bank('en', 'vi');
SELECT pg_temp.ok((SELECT count(*) >= 2000 FROM bank) AND NOT EXISTS (SELECT 1 FROM bank GROUP BY lower(word_en) HAVING count(*) > 1), 'no word appears twice');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM bank GROUP BY lower(meaning_vi) HAVING count(*) > 1), 'no two words share a meaning, so words made of the same letters stay apart');
SELECT pg_temp.ok((SELECT bool_and(spelling ~ '^[a-z]{2,}$' AND spelling = lower(word_en)) FROM bank WHERE spelling IS NOT NULL), 'a spelled word is plain letters');

-- 60 matches of every game, read as the server stored them.
CREATE TEMP TABLE made AS
SELECT game, (public.create_arena_match(gen_random_uuid(), NULL, 0, game)->>'id')::UUID AS id
FROM unnest(ARRAY['quiz','chain','pairs','scramble','missing','listen']) AS game, generate_series(1, 60);
CREATE TEMP TABLE asked AS SELECT made.game, question.* FROM made JOIN private.arena_questions AS question ON question.match_id = made.id;
SELECT pg_temp.ok((SELECT count(*) = 3600 FROM asked), 'every match has ten questions');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(options) = 4 AND correct_index BETWEEN 0 AND 3
    AND (SELECT count(DISTINCT o) = 4 FROM jsonb_array_elements_text(options) o)) FROM asked WHERE game IN ('quiz','chain','missing','listen')),
    'choice games offer four different options');
SELECT pg_temp.ok((SELECT bool_and((SELECT count(*) = 1 FROM jsonb_array_elements_text(options) o WHERE left(o,1) = right(prompt,1))
    AND left(options->>correct_index,1) = right(prompt,1)) FROM asked WHERE game = 'chain'), 'chain has exactly one word that fits');
SELECT pg_temp.ok((SELECT bool_and(next.prompt = this.options->>this.correct_index) FROM asked this
    JOIN asked next ON next.match_id = this.match_id AND next.position = this.position + 1 WHERE this.game = 'chain'), 'the right word starts the next link');
SELECT pg_temp.ok((SELECT bool_and(word.word_en IS NOT NULL) FROM asked LEFT JOIN bank word
    ON word.meaning_vi = note AND word.spelling = replace(prompt, '_', options->>correct_index) WHERE game = 'missing'), 'the missing letter completes the word whose meaning is shown');
SELECT pg_temp.ok((SELECT bool_and(prompt LIKE '_%\_%') FROM asked WHERE game = 'missing'), 'the first letter is never missing');
SELECT pg_temp.ok((SELECT bool_and(word.word_en IS NOT NULL) FROM asked LEFT JOIN bank word
    ON word.word_en = prompt AND word.meaning_vi = options->>correct_index WHERE game = 'listen'), 'listening offers the real meaning');
SELECT pg_temp.ok((SELECT bool_and(correct_index IS NULL AND word.word_en IS NOT NULL
    AND array_to_string(ARRAY(SELECT jsonb_array_elements_text(options)), '') <> answer_text
    AND (SELECT string_agg(o, '' ORDER BY o) FROM jsonb_array_elements_text(options) o)
      = (SELECT string_agg(l, '' ORDER BY l) FROM regexp_split_to_table(answer_text, '') l))
    FROM asked LEFT JOIN bank word ON word.spelling = answer_text AND word.meaning_vi = prompt WHERE game = 'scramble'),
    'spelling mixes exactly the letters of the word');
SELECT pg_temp.ok((SELECT count(*) = 2400 AND bool_and(word.meaning_vi = asked.options->>substr(asked.answer_text, part.place::INT, 1)::INT)
    FROM asked CROSS JOIN LATERAL regexp_split_to_table(asked.prompt, '\|') WITH ORDINALITY AS part(word_en, place)
    LEFT JOIN bank word ON word.word_en = part.word_en WHERE asked.game = 'pairs'), 'pairs key matches the word bank');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM asked WHERE game <> 'chain' GROUP BY match_id, prompt HAVING count(*) > 1), 'no repeated question in a match');

-- Playing.
CREATE FUNCTION pg_temp.start(p_game TEXT) RETURNS UUID LANGUAGE sql AS $$
    SELECT (public.create_arena_match(gen_random_uuid(), NULL, 0, p_game)->>'id')::UUID;
$$;
CREATE FUNCTION pg_temp.play(p_match UUID) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE v_turn JSONB; v_q private.arena_questions%ROWTYPE; v_last JSONB;
BEGIN
    LOOP
        v_turn := public.next_arena_question(p_match);
        EXIT WHEN v_turn IS NULL;
        IF v_turn ?| ARRAY['answer','answer_text','correct_index'] OR v_turn->'hint' <> 'null'::JSONB THEN
            RAISE EXCEPTION 'answer leaked: %', v_turn;
        END IF;
        SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = (v_turn->>'position')::INT;
        v_last := public.answer_arena_question(p_match, v_q.position, v_q.correct_index, v_q.answer_text);
        IF (v_last->>'is_correct')::BOOLEAN IS NOT TRUE THEN RAISE EXCEPTION 'right answer refused: %', v_last; END IF;
    END LOOP;
    RETURN public.get_arena_match(p_match);
END $$;
-- An accepted match between friends, question by question. A plan has one letter
-- per question: r right, w wrong, - no answer. Returns what each was shown.
CREATE FUNCTION pg_temp.both(p_match UUID, p_host TEXT, p_guest TEXT) RETURNS TABLE (who TEXT, turn JSONB, verdict JSONB) LANGUAGE plpgsql AS $$
DECLARE v_m public.solo_arena_matches%ROWTYPE; v_q private.arena_questions%ROWTYPE; v_live JSONB; v_do TEXT; v_time INTERVAL := '5 seconds';
BEGIN
    SELECT * INTO v_m FROM public.solo_arena_matches WHERE id = p_match;
    PERFORM pg_temp.act_as(v_m.host_user_id); PERFORM public.get_arena_live(p_match);
    PERFORM pg_temp.act_as(v_m.guest_user_id); PERFORM public.get_arena_live(p_match);
    FOR i IN 1..length(p_host) LOOP
        UPDATE private.arena_rounds SET starts_at = starts_at - v_time WHERE match_id = p_match;
        UPDATE private.arena_turns SET deadline_at = deadline_at - v_time, answered_at = answered_at - v_time WHERE match_id = p_match;
        SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = i;
        FOREACH who IN ARRAY ARRAY['host','guest'] LOOP
            PERFORM pg_temp.act_as(CASE who WHEN 'host' THEN v_m.host_user_id ELSE v_m.guest_user_id END);
            v_live := public.get_arena_live(p_match); turn := v_live->'turn';
            IF (turn->>'position')::INT IS DISTINCT FROM i THEN RAISE EXCEPTION 'question % is not on: %', i, v_live; END IF;
            IF turn ?| ARRAY['answer','answer_text','correct_index','solution','meaning'] OR turn->'hint' <> 'null'::JSONB
               OR v_q.solution IS NOT NULL AND strpos((turn - 'note')::TEXT, v_q.solution) > 0 THEN
                RAISE EXCEPTION 'answer leaked: %', turn;
            END IF;
            v_do := substr(CASE who WHEN 'host' THEN p_host ELSE p_guest END, i, 1);
            verdict := public.answer_arena_question(p_match, i,
                CASE v_do WHEN 'r' THEN v_q.correct_index WHEN 'w' THEN (v_q.correct_index + 1) % jsonb_array_length(v_q.options) END,
                CASE v_do WHEN 'r' THEN v_q.answer_text WHEN 'w' THEN right(v_q.answer_text, -1) || left(v_q.answer_text, 1) END);
            RETURN NEXT;
        END LOOP;
    END LOOP;
END $$;
CREATE TEMP TABLE played AS SELECT game, pg_temp.play(pg_temp.start(game)) AS r
FROM unnest(ARRAY['quiz','chain','pairs','scramble','missing','listen']) AS game;
SELECT pg_temp.ok((SELECT bool_and(r->>'status' = 'completed' AND r->>'game' = game AND (r->>'my_score')::INT BETWEEN 1400 AND 1500) FROM played),
    'every game can be won outright and scores alike, with no answer leaked');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(r->'review') = 10
    AND (SELECT bool_and(x->>'answer' = x->>'choice' AND x->>'prompt' NOT LIKE '%|%' AND length(x->>'answer') > 0) FROM jsonb_array_elements(r->'review') x)) FROM played),
    'the review spells out every answer');
SELECT pg_temp.ok((SELECT bool_and(x->>'answer' LIKE '%, %, %, %') FROM played, jsonb_array_elements(r->'review') x WHERE game = 'pairs'), 'pairs review lists the four meanings');

CREATE TEMP TABLE s AS SELECT pg_temp.start('scramble') AS id;
SELECT pg_temp.ok((SELECT (q->>'remaining_ms')::INT BETWEEN 24000 AND 25000 FROM (SELECT public.next_arena_question((SELECT id FROM s)) q) x), 'spelling has 25 seconds');
SELECT pg_temp.fails('SELECT public.answer_arena_question((SELECT id FROM s), 1, 0)', 'invalid_choice', 'an option number is not a spelling');
SELECT pg_temp.fails('SELECT public.answer_arena_question((SELECT id FROM s), 1, NULL, repeat(''a'', 41))', 'invalid_choice', 'long text is refused');
SELECT pg_temp.ok((SELECT r->>'hint' = left(q.answer_text, (length(q.answer_text) + 1) / 2) AND r->'removed' IN ('[]'::JSONB, 'null'::JSONB)
    FROM (SELECT public.use_arena_skill((SELECT id FROM s), 1, 'fifty') r) x, private.arena_questions q WHERE q.match_id = (SELECT id FROM s) AND q.position = 1),
    'fifty shows the first half of the word');
SELECT pg_temp.ok((public.use_arena_skill((SELECT id FROM s), 1, 'fifty')->'skills'->>'fifty')::INT = 8, 'a retried hint is spent once');
SELECT public.use_arena_skill((SELECT id FROM s), 1, 'shield');
SELECT pg_temp.ok((public.answer_arena_question((SELECT id FROM s), 1, NULL, 'zzzz')->>'retry')::BOOLEAN, 'a shield forgives a misspelling');
SELECT pg_temp.ok((SELECT (public.answer_arena_question(match_id, 1, NULL, ' ' || upper(answer_text) || ' ')->>'is_correct')::BOOLEAN
    FROM private.arena_questions WHERE match_id = (SELECT id FROM s) AND position = 1), 'case and spaces do not matter');
SELECT pg_temp.ok((SELECT r->>'is_correct' = 'true' AND r->>'timed_out' = 'false' FROM (SELECT public.answer_arena_question((SELECT id FROM s), 1, NULL, 'zzzz') r) x), 'a repeated answer keeps the first verdict');
SELECT public.next_arena_question((SELECT id FROM s));
SELECT pg_temp.ok((SELECT r->>'is_correct' = 'false' AND r->>'timed_out' = 'false' AND length(r->>'answer') > 3 FROM (SELECT public.answer_arena_question((SELECT id FROM s), 2, NULL, 'zzzz') r) x), 'a misspelling is wrong and shows the word');
SELECT public.next_arena_question((SELECT id FROM s));
SELECT pg_temp.ok((SELECT r->>'is_correct' = 'false' AND r->>'timed_out' = 'true' FROM (SELECT public.answer_arena_question((SELECT id FROM s), 3) r) x), 'no answer counts as time out');
SELECT public.next_arena_question((SELECT id FROM s));
UPDATE private.arena_turns SET deadline_at = clock_timestamp() - INTERVAL '3 seconds' WHERE match_id = (SELECT id FROM s) AND position = 4;
SELECT pg_temp.ok((SELECT (public.answer_arena_question(match_id, 4, NULL, answer_text)->>'timed_out')::BOOLEAN
    FROM private.arena_questions WHERE match_id = (SELECT id FROM s) AND position = 4), 'a late right answer scores nothing');
SELECT public.next_arena_question((SELECT id FROM s));
UPDATE private.arena_turns SET deadline_at = clock_timestamp() + INTERVAL '10 seconds' WHERE match_id = (SELECT id FROM s) AND position = 5;
SELECT pg_temp.ok((SELECT (public.answer_arena_question(match_id, 5, NULL, answer_text)->>'points')::INT = 100
    FROM private.arena_questions WHERE match_id = (SELECT id FROM s) AND position = 5), 'the speed bonus ends after 15 seconds');

CREATE TEMP TABLE c AS SELECT pg_temp.start('chain') AS id;
SELECT pg_temp.ok((SELECT (q->>'remaining_ms')::INT BETWEEN 14000 AND 15000 AND length(q->>'note') > 0 FROM (SELECT public.next_arena_question((SELECT id FROM c)) q) x), 'chain has 15 seconds and shows the meaning');
SELECT pg_temp.fails('SELECT public.answer_arena_question((SELECT id FROM c), 1, NULL, ''x'')', 'invalid_choice', 'text is not an option');
SELECT pg_temp.ok((SELECT jsonb_array_length(r->'removed') = 2 AND r->'hint' = 'null'::JSONB FROM (SELECT public.use_arena_skill((SELECT id FROM c), 1, 'fifty') r) x), 'fifty still removes options in choice games');

-- Creating.
SELECT pg_temp.fails('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, ''poker'')', 'invalid_match', 'unknown games are refused');
SELECT pg_temp.fails('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, NULL)', 'invalid_match', 'a game is required');
SELECT pg_temp.ok(public.create_arena_match(p_operation_id => '00000000-0000-4000-8000-0000000000c1')->>'game' = 'quiz', 'older clients still get the quiz');
SELECT pg_temp.fails('SELECT public.create_arena_match(''00000000-0000-4000-8000-0000000000c1'', NULL, 0, ''chain'')', 'operation_conflict', 'one operation is one game');
CREATE TEMP TABLE d AS SELECT (public.create_arena_match(gen_random_uuid(), :b, 20, 'pairs')->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok((SELECT x->>'game' = 'pairs' FROM jsonb_array_elements(public.list_arena_matches()) x WHERE x->>'id' = (SELECT id::TEXT FROM d)), 'the friend sees which game it is');
SELECT public.respond_arena_match((SELECT id FROM d), true);
SELECT pg_temp.ok((SELECT count(*) = 20 AND bool_and(turn->>'game' = 'pairs' AND (verdict->>'is_correct')::BOOLEAN = (who = 'guest')) FROM pg_temp.both((SELECT id FROM d), 'wwwwwwwwww', 'rrrrrrrrrr')), 'both friends play the same game');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok((SELECT r->>'status' = 'completed' AND r->>'outcome' = 'loss' AND r->'opponent_score' <> 'null'::JSONB FROM (SELECT public.get_arena_match((SELECT id FROM d)) r) x), 'a friend match of pairs settles');
SELECT pg_temp.ok((SELECT count(*) FROM public.coin_ledger WHERE user_id IN (:a,:b) AND source_key LIKE 'arena:' || (SELECT id FROM d) || '%') = 0, 'a friend match moves no coins');

-- Privileges.
SELECT pg_temp.ok((SELECT count(*) = 6 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'private' AND p.proname IN ('arena_seconds','arena_answer_label','arena_quiz','create_arena_questions','arena_turn_json','arena_match_json')
      AND NOT (has_function_privilege('authenticated', p.oid, 'EXECUTE') OR has_function_privilege('anon', p.oid, 'EXECUTE'))), 'clients cannot call the private helpers');
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(has_function_privilege('authenticated', p.oid, 'EXECUTE') AND NOT has_function_privilege('anon', p.oid, 'EXECUTE'))
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.proname IN ('create_arena_match','answer_arena_question')),
    'one version of each function, for signed-in users only');
ROLLBACK;
