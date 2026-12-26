-- The arena game "Đúng hay Sai". Synthetic users only; rolls back.
-- Checks counts and rules, never particular words, so the bank can be edited.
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
\set a '''aaaaaaaa-6666-4000-8000-000000000001'''
\set b '''bbbbbbbb-6666-4000-8000-000000000002'''
\set v '''dddddddd-6666-4000-8000-000000000004'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@truefalse.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:v,'Vera')) AS v(id, name);
UPDATE public.users SET age = 20 WHERE id IN (:a,:b,:v);
INSERT INTO public.friends (user_id, friend_id, status) VALUES (:a,:b,'accepted'),(:b,:a,'accepted') ON CONFLICT DO NOTHING;
DELETE FROM public.user_language_profiles WHERE user_id IN (:a,:b,:v);
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code, proficiency_level) VALUES (:v,'en','de','beginner');
INSERT INTO public.user_pet_inventory (user_id, item_id, quantity) SELECT :a, id, 9 FROM public.pet_items WHERE category = 'skill';
SELECT private.apply_coin_event(id, 1000, 'lesson_reward', 'seed', 'seed') FROM public.users WHERE id IN (:a,:b);
SELECT pg_temp.act_as(:a);

-- Every language at every level, three matches each.
CREATE TEMP TABLE made AS SELECT language, level, 'vi' AS native, public.create_arena_match(gen_random_uuid(), NULL, 0, 'truefalse', language, level) AS j
FROM unnest(ARRAY['vi','en','zh','ja','ko','fr','de','es','it','pt','ru']) AS language,
     unnest(ARRAY['easy','medium','hard','extreme','mix']) AS level, generate_series(1, 3);
SELECT pg_temp.act_as(:v);
INSERT INTO made SELECT 'de', 'mix', 'en', public.create_arena_match(gen_random_uuid(), NULL, 0, 'truefalse', 'de', 'mix');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE asked AS SELECT made.language, made.level, made.native, question.*, private.arena_step(made.level, question.position, 10) AS step
FROM made JOIN private.arena_questions question ON question.match_id = (made.j->>'id')::UUID;
CREATE TEMP TABLE bank AS SELECT pair.language, pair.native, word.* FROM (SELECT DISTINCT language, native FROM made) AS pair
CROSS JOIN LATERAL private.arena_bank(pair.language, pair.native) AS word;
CREATE INDEX ON bank (language, native, label); CREATE INDEX ON bank (language, native, meaning); ANALYZE bank;
CREATE TEMP TABLE q AS SELECT asked.*, word.id AS word_id, word.pos, word.near, word.meaning, word.level AS word_level, shown.id AS shown_id, shown.pos AS shown_pos, shown.level AS shown_level
FROM asked JOIN bank word ON word.language = asked.language AND word.native = asked.native AND word.label = asked.prompt
JOIN bank shown ON shown.language = asked.language AND shown.native = asked.native AND shown.meaning = asked.note;
SELECT pg_temp.ok((SELECT count(*) = 1660 AND bool_and(word_level = step AND solution = meaning) FROM q), 'eleven languages and five levels: every word belongs to the level and has a real meaning');
SELECT pg_temp.ok((SELECT bool_and((correct_index = 0) = (word_id = shown_id) AND options = '["true","false"]') FROM q), 'true shows the meaning of the word, false shows another');
SELECT pg_temp.ok((SELECT bool_and(shown_pos = pos AND shown_id <> ALL (near) AND lower(note) <> lower(solution)) FROM q WHERE correct_index = 1), 'a false meaning is the same kind of word and never a near synonym');
SELECT pg_temp.ok((SELECT avg((shown_level = step)::INT) > 0.95 AND max(abs(shown_level - step)) <= 2 FROM q WHERE correct_index = 1), 'and of a similar level');
SELECT pg_temp.ok((SELECT bool_and(lower(prompt) NOT IN (lower(note), lower(solution))) FROM q), 'no word is written like its meaning');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM (SELECT match_id, word_id AS id FROM q UNION ALL SELECT match_id, shown_id FROM q WHERE correct_index = 1) x GROUP BY match_id, id HAVING count(*) > 1), 'no word or meaning returns within a match');
SELECT pg_temp.ok((SELECT min(yes) = 4 AND max(yes) = 6 AND count(DISTINCT yes) = 3 FROM (SELECT count(*) FILTER (WHERE correct_index = 0) AS yes FROM q GROUP BY match_id) x), 'four to six of ten are true');
SELECT pg_temp.ok((SELECT count(*) = 10 AND min(yes) > 0.3 AND max(yes) < 0.7 FROM (SELECT avg(1 - correct_index) AS yes FROM q GROUP BY position) x), 'and no place in the match gives it away');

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

-- Playing. p_plan: r right, w wrong, - no answer.
CREATE FUNCTION pg_temp.start() RETURNS UUID LANGUAGE sql AS $$
    SELECT (public.create_arena_match(gen_random_uuid(), NULL, 0, 'truefalse', 'ja', 'easy')->>'id')::UUID;
$$;
CREATE FUNCTION pg_temp.play(p_match UUID, p_plan TEXT) RETURNS SETOF JSONB LANGUAGE plpgsql AS $$
DECLARE v_turn JSONB; v_q private.arena_questions%ROWTYPE; v_at INT; v_r JSONB;
BEGIN
    LOOP
        v_turn := public.next_arena_question(p_match);
        EXIT WHEN v_turn IS NULL;
        v_at := (v_turn->>'position')::INT;
        EXIT WHEN v_at > length(p_plan);
        SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = v_at;
        IF v_turn ?| ARRAY['answer','answer_text','correct_index','solution','meaning'] OR strpos((v_turn - 'note')::TEXT, v_q.solution) > 0 THEN
            RAISE EXCEPTION 'answer leaked: %', v_turn;
        END IF;
        v_r := public.answer_arena_question(p_match, v_at,
            CASE substr(p_plan, v_at, 1) WHEN 'r' THEN v_q.correct_index WHEN 'w' THEN 1 - v_q.correct_index END);
        IF v_r->>'meaning' IS DISTINCT FROM v_q.solution THEN RAISE EXCEPTION 'the real meaning is missing: %', v_r; END IF;
        RETURN NEXT v_r;
    END LOOP;
END $$;
CREATE TEMP TABLE m AS SELECT pg_temp.start() AS id;
SELECT pg_temp.ok((SELECT t->>'game' = 'truefalse' AND (t->>'remaining_ms')::INT BETWEEN 7000 AND 8000 AND length(t->>'note') > 0 AND t->'options' = '["true","false"]' AND t->'hint' = 'null'::JSONB
    FROM (SELECT public.next_arena_question(id) t FROM m) x), 'eight seconds for a word and a meaning');
CREATE TEMP TABLE r AS SELECT row_number() OVER () AS at, x AS j FROM m, pg_temp.play(id, 'wrw-rrrrrr') x;
SELECT pg_temp.ok((SELECT (j->>'points')::INT = -100 AND j->>'score' = '0' AND j->>'timed_out' = 'false' FROM r WHERE at = 1), 'wrong costs 100, and the score stays at zero');
SELECT pg_temp.ok((SELECT (j->>'points')::INT BETWEEN 140 AND 150 AND (j->>'score')::INT = (j->>'points')::INT - 100 FROM r WHERE at = 2), 'right earns 100 and the speed bonus');
SELECT pg_temp.ok((SELECT j->>'points' = '0' AND j->>'timed_out' = 'true' AND j->>'is_correct' = 'false' AND length(j->>'meaning') > 0 FROM r WHERE at = 4), 'no answer costs nothing and still shows the meaning');
SELECT pg_temp.ok((SELECT host_score = (g->>'my_score')::INT AND status = 'completed' AND host_score = (SELECT sum(points) FROM private.arena_turns WHERE match_id = m.id)
        AND jsonb_array_length(g->'review') = 10 AND (SELECT bool_and(length(x->>'answer') > 0 AND length(x->>'shown') > 0 AND COALESCE(x->>'choice' IN ('true','false'), TRUE)
            AND (x->>'choice' IS NULL) = ((x->>'position')::INT = 4)) FROM jsonb_array_elements(g->'review') x)
    FROM m JOIN public.solo_arena_matches USING (id) CROSS JOIN LATERAL public.get_arena_match(m.id) g), 'the review shows the word, what was asked and the real meaning');
CREATE TEMP TABLE low AS SELECT pg_temp.start() AS id;
SELECT count(*) FROM low, pg_temp.play(id, 'wwwwwwwwww');
SELECT pg_temp.ok((SELECT host_score = 0 AND guest_score >= 0 AND (public.get_arena_match(id)->>'my_score') = '0' FROM low JOIN public.solo_arena_matches USING (id)), 'ten wrong answers end at zero');

-- A repeated or late answer.
CREATE TEMP TABLE again AS SELECT pg_temp.start() AS id;
SELECT count(*) FROM again, pg_temp.play(id, 'w');
SELECT pg_temp.ok((SELECT j->>'is_correct' = 'false' AND j->>'points' = '-100' AND length(j->>'meaning') > 0 FROM again JOIN private.arena_questions q ON q.match_id = id AND q.position = 1
    CROSS JOIN LATERAL public.answer_arena_question(id, 1, q.correct_index) j), 'a repeated answer keeps the first verdict');
SELECT pg_temp.ok((SELECT sum(points) = -100 AND count(*) FILTER (WHERE answered_at IS NOT NULL) = 1 FROM private.arena_turns JOIN again ON match_id = id), 'and is charged once');
SELECT pg_temp.fails('SELECT public.answer_arena_question((SELECT id FROM again), 2, 2)', 'invalid_choice', 'there is no third option');
SELECT pg_temp.fails('SELECT public.answer_arena_question((SELECT id FROM again), 2, NULL, ''true'')', 'invalid_choice', 'text is not an option');
UPDATE private.arena_turns SET deadline_at = clock_timestamp() - INTERVAL '3 seconds' WHERE match_id = (SELECT id FROM again) AND position = 2;
SELECT pg_temp.ok((SELECT j->>'points' = '0' AND j->>'timed_out' = 'true' FROM again CROSS JOIN LATERAL public.answer_arena_question(id, 2, 0) j), 'too late counts as no answer, without a penalty');

-- Skills.
CREATE TEMP TABLE s AS SELECT pg_temp.start() AS id;
CREATE TEMP TABLE stock AS SELECT item_id, quantity FROM public.user_pet_inventory WHERE user_id = :a;
SELECT pg_temp.ok((SELECT NOT (t->'skills' ? 'fifty') AND t->'skills' ?& ARRAY['time','shield','double'] FROM (SELECT public.next_arena_question(id) t FROM s) x), 'fifty is not offered');
SELECT pg_temp.fails('SELECT public.use_arena_skill((SELECT id FROM s), 1, ''fifty'')', 'skill_unavailable', 'and refused');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM stock JOIN public.user_pet_inventory owned ON owned.user_id = :a AND owned.item_id = stock.item_id AND owned.quantity <> stock.quantity)
    AND NOT EXISTS (SELECT 1 FROM private.arena_skill_uses JOIN s ON match_id = id), 'and not spent');
SELECT pg_temp.ok((SELECT (public.use_arena_skill(id, 1, 'shield')->>'shield_ready')::BOOLEAN FROM s), 'a shield can be used');
SELECT pg_temp.ok((SELECT j->>'retry' = 'false' AND j->>'is_correct' = 'false' AND j->>'points' = '0' AND j->>'timed_out' = 'false' FROM s JOIN private.arena_questions q ON q.match_id = id AND q.position = 1
    CROSS JOIN LATERAL public.answer_arena_question(id, 1, 1 - q.correct_index) j), 'it takes the penalty but gives no second try');
SELECT public.next_arena_question(id) FROM s;
SELECT pg_temp.ok((SELECT (public.use_arena_skill(id, 2, 'double')->>'doubled')::BOOLEAN FROM s), 'double can be used');
SELECT pg_temp.ok((SELECT (j->>'points')::INT BETWEEN 280 AND 300 FROM s JOIN private.arena_questions q ON q.match_id = id AND q.position = 2
    CROSS JOIN LATERAL public.answer_arena_question(id, 2, q.correct_index) j), 'and doubles a right answer');
CREATE TEMP TABLE quiz AS SELECT (public.create_arena_match(gen_random_uuid())->>'id')::UUID AS id;
SELECT pg_temp.ok((SELECT t->'skills' ? 'fifty' AND jsonb_array_length(public.use_arena_skill(id, 1, 'fifty')->'removed') = 2 FROM quiz CROSS JOIN LATERAL public.next_arena_question(id) t), 'the quiz keeps fifty');
SELECT pg_temp.ok((SELECT NOT (j ? 'meaning') AND j->>'points' = '0' FROM quiz CROSS JOIN LATERAL public.answer_arena_question(id, 1, NULL) j)
    AND (SELECT NOT (x ? 'shown') FROM quiz, jsonb_array_elements(public.get_arena_match(id)->'review') x), 'and its answers stay as they were');

-- Capy plays by the same rules.
CREATE TEMP TABLE bots AS SELECT score FROM made JOIN private.arena_bot_scores ON match_id = (j->>'id')::UUID;
SELECT pg_temp.ok((SELECT count(*) = 166 AND min(score) >= 0 AND max(score) <= 1400 AND avg(score) BETWEEN 400 AND 700 FROM bots), 'the practice opponent scores like a player who knows a bit less than half');

-- Two friends, with a stake, one of them guessing.
CREATE TEMP TABLE duel AS SELECT (public.create_arena_match(gen_random_uuid(), :b, 20, 'truefalse', 'zh', 'mix')->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok((SELECT x->>'game' = 'truefalse' FROM jsonb_array_elements(public.list_arena_matches()) x WHERE x->>'id' = (SELECT id::TEXT FROM duel)), 'the friend sees which game it is');
SELECT public.respond_arena_match(id, true) FROM duel;
SELECT pg_temp.ok((SELECT count(*) = 20 AND bool_and(length(verdict->>'meaning') > 0) FROM duel, pg_temp.both(id, 'rrrrrr----', 'wrwrwrwrww')), 'both learn the real meaning after each answer');
SELECT pg_temp.ok((SELECT status = 'completed' AND winner_id = :a FROM public.solo_arena_matches JOIN duel USING (id))
    AND (SELECT sum(amount) = 0 FROM public.coin_ledger, duel WHERE source_key LIKE 'arena:' || duel.id || ':%'), 'six known words beat ten guesses, and the coins add up');

-- Constraints and privileges.
SELECT pg_temp.fails('UPDATE private.arena_questions SET correct_index = 2 WHERE solution IS NOT NULL', '%arena_questions_answer_check%', 'the key is one of two');
SELECT pg_temp.fails('UPDATE private.arena_questions SET options = ''["a","b"]'' WHERE match_id = (SELECT id FROM quiz)', '%arena_questions_answer_check%', 'other games keep four options');
SELECT pg_temp.fails('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, ''poker'')', 'invalid_match', 'unknown games are still refused');
SELECT pg_temp.ok(public.create_arena_match(gen_random_uuid(), NULL, 0, 'chain', 'en', 'easy')->>'game' = 'chain', 'an app from before can still start a chain');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS role WHERE has_table_privilege(role, 'private.arena_questions', 'SELECT') OR has_column_privilege(role, 'private.arena_questions', 'solution', 'SELECT')), 'clients cannot read the key');
SELECT pg_temp.ok((SELECT count(*) = 5 AND NOT bool_or(has_function_privilege('authenticated', oid, 'EXECUTE') OR has_function_privilege('anon', oid, 'EXECUTE'))
    FROM pg_proc WHERE pronamespace = 'private'::regnamespace AND proname IN ('arena_seconds','arena_user_score','create_arena_questions','arena_turn_json','arena_match_json')), 'clients cannot call the helpers');
SELECT pg_temp.ok((SELECT count(*) = 3 AND bool_and(has_function_privilege('authenticated', oid, 'EXECUTE') AND NOT has_function_privilege('anon', oid, 'EXECUTE'))
    FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname IN ('create_arena_match','use_arena_skill','answer_arena_question')), 'the public functions keep their rights');
ROLLBACK;
