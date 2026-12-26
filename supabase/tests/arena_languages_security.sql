-- Language and level of the arena. Synthetic users only; rolls back.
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
\set a '''aaaaaaaa-3333-4000-8000-000000000001'''
\set b '''bbbbbbbb-3333-4000-8000-000000000002'''
\set c '''cccccccc-3333-4000-8000-000000000003'''
\set v '''dddddddd-3333-4000-8000-000000000004'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@languages.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi'),(:v,'Vera')) AS v(id, name);
UPDATE public.users SET age = 20 WHERE id IN (:a,:b,:c,:v);
INSERT INTO public.friends (user_id, friend_id, status) VALUES (:a,:b,'accepted'),(:b,:a,'accepted')
ON CONFLICT DO NOTHING;
DELETE FROM public.user_language_profiles WHERE user_id IN (:a,:b,:c,:v);
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code, proficiency_level)
VALUES (:b,'vi','de','intermediate'),(:c,'vi','ja','advanced'),(:v,'en','vi','beginner');
SELECT pg_temp.act_as(:a);

CREATE TEMP TABLE langs AS SELECT language, language IN ('en','fr','de','es','it','pt','ru') AS spelled
FROM unnest(ARRAY['vi','en','zh','ja','ko','fr','de','es','it','pt','ru']) AS language;
CREATE TEMP TABLE levels AS SELECT level, step FROM unnest(ARRAY['easy','medium','hard','extreme','mix']) WITH ORDINALITY AS l(level, step);

-- The word bank.
SELECT pg_temp.ok((SELECT count(*) = 44 AND min(words) >= 300 FROM (SELECT count(*) AS words FROM private.arena_terms term
    JOIN private.arena_concepts concept ON concept.id = term.concept_id GROUP BY term.language, concept.level) x), 'every language has 300 words at every level');
SELECT pg_temp.ok((SELECT count(*) = 28 AND min(short) >= 150 AND min(chain) >= 200 FROM (
    SELECT count(*) FILTER (WHERE length(term.spelling) BETWEEN 4 AND 8) AS short, count(*) FILTER (WHERE term.in_chain) AS chain
    FROM private.arena_terms term JOIN private.arena_concepts concept ON concept.id = term.concept_id
    JOIN langs USING (language) WHERE langs.spelled GROUP BY term.language, concept.level) x), 'letter games have enough words at every level');
SELECT pg_temp.ok((SELECT bool_and(langs.spelled AND term.spelling = lower(term.spelling) AND length(term.spelling) >= 2 AND term.spelling !~ '[[:space:][:punct:][:digit:]]')
    FROM private.arena_terms term JOIN langs USING (language) WHERE term.spelling IS NOT NULL), 'only languages with separate letters are spelled, in plain lower case');
SELECT pg_temp.ok((SELECT bool_and(term.spelling IS NOT NULL) FROM private.arena_terms term WHERE term.in_chain OR term.in_mixed_chain), 'every chain word can be spelled');
SELECT pg_temp.ok((SELECT count(*) = 2 * count(DISTINCT concept_id) FROM private.arena_terms WHERE language IN ('vi','en'))
    AND (SELECT count(*) FROM private.arena_concepts) = (SELECT count(*) FROM private.arena_terms WHERE language = 'vi'), 'every meaning exists in Vietnamese and English');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.arena_terms GROUP BY language, lower(label) HAVING count(*) > 1), 'a word means one thing within a language');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.arena_concepts one CROSS JOIN LATERAL unnest(one.near) AS n(id)
    LEFT JOIN private.arena_concepts two ON two.id = n.id WHERE two.id IS NULL OR two.id = one.id OR one.id <> ALL (two.near)), 'near synonyms know each other');
CREATE TEMP TABLE edges AS SELECT term.language, term.concept_id AS id, concept.level, term.in_chain, term.in_mixed_chain,
    private.arena_letter(left(term.spelling, 1)) AS head, private.arena_letter(right(term.spelling, 1)) AS tail
FROM private.arena_terms term JOIN private.arena_concepts concept ON concept.id = term.concept_id WHERE term.spelling IS NOT NULL;
CREATE INDEX ON edges (language, head);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM edges this WHERE this.in_chain AND NOT EXISTS (SELECT 1 FROM edges next
    WHERE next.language = this.language AND next.level = this.level AND next.in_chain AND next.head = this.tail AND next.id <> this.id)), 'no dead end in a chain of one level');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM edges this WHERE this.in_mixed_chain AND NOT EXISTS (SELECT 1 FROM edges next
    WHERE next.language = this.language AND next.in_mixed_chain AND next.head = this.tail AND next.id <> this.id)), 'no dead end in a mixed chain');
SELECT pg_temp.ok((SELECT bool_and(EXISTS (SELECT 1 FROM edges WHERE edges.language = langs.language AND in_mixed_chain AND level = 1)) FROM langs WHERE spelled), 'a mixed chain can start with an easy word');
SELECT pg_temp.ok(private.arena_letter('École') = 'e' AND private.arena_letter('ñ') = 'n' AND private.arena_letter('ё') = private.arena_letter('Е'), 'accents and capitals do not change a letter');
SELECT pg_temp.ok((SELECT string_agg(private.arena_step('mix', p, 10)::TEXT, '' ORDER BY p) FROM generate_series(1, 10) p) = '1112223344', 'a mix climbs 3 easy, 3 medium, 2 hard, 2 extreme');
SELECT pg_temp.ok((SELECT bool_and(private.arena_step(level, p, 10) = step) FROM levels, generate_series(1, 10) p WHERE level <> 'mix'), 'a fixed level stays the same');

-- Every language, game and level, read as the server stored them.
CREATE TEMP TABLE made AS SELECT language, game, level, spelled,
    CASE WHEN spelled OR game IN ('quiz','pairs','listen') THEN public.create_arena_match(gen_random_uuid(), NULL, 0, game, language, level) END AS j
FROM langs CROSS JOIN levels CROSS JOIN unnest(ARRAY['quiz','chain','pairs','scramble','missing','listen']) AS game;
SELECT pg_temp.ok((SELECT count(*) FILTER (WHERE j IS NOT NULL) = 270 AND bool_and(j->>'language' = language AND j->>'level' = level AND j->>'game' = game) FILTER (WHERE j IS NOT NULL)
    FROM made), 'every language plays its games at every level and says so');
CREATE TEMP TABLE asked AS SELECT made.language, made.game, made.level, made.spelled, question.*,
    private.arena_step(made.level, question.position, 10) AS step
FROM made JOIN private.arena_questions question ON question.match_id = (made.j->>'id')::UUID;
CREATE TEMP TABLE bank AS SELECT langs.language, word.* FROM langs CROSS JOIN LATERAL private.arena_bank(langs.language, 'vi') AS word;
CREATE INDEX ON bank (language, label);
CREATE INDEX ON bank (language, spelling);
CREATE INDEX ON bank (language, meaning);
ANALYZE bank;
SELECT pg_temp.ok((SELECT count(*) = 2700 FROM asked), 'every match has ten questions');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(options) = 4 AND correct_index BETWEEN 0 AND 3
    AND (SELECT count(DISTINCT o) = 4 FROM jsonb_array_elements_text(options) o)) FROM asked WHERE game IN ('quiz','chain','missing','listen')),
    'choice games offer four different options');
SELECT pg_temp.ok((SELECT count(*) = 1100 AND bool_and(bank.level = asked.step) FROM asked JOIN bank ON bank.language = asked.language
    AND CASE WHEN asked.direction = 'en_vi' THEN bank.label = prompt AND bank.meaning = options->>correct_index
             ELSE bank.meaning = prompt AND bank.label = options->>correct_index END WHERE game IN ('quiz','listen')), 'quiz and listening ask real words of the chosen level');
SELECT pg_temp.ok((SELECT bool_and((SELECT count(*) = 1 FROM bank WHERE bank.language = asked.language AND
        (bank.label = asked.prompt AND bank.meaning = o OR bank.meaning = asked.prompt AND bank.label = o)) = (at - 1 = correct_index))
    FROM asked CROSS JOIN LATERAL jsonb_array_elements_text(options) WITH ORDINALITY AS option(o, at) WHERE game IN ('quiz','listen')), 'only the marked option is right');
SELECT pg_temp.ok((SELECT bool_and(other.id <> ALL (word.near)) FROM asked
    JOIN bank word ON word.language = asked.language AND CASE WHEN asked.direction = 'en_vi' THEN word.label ELSE word.meaning END = asked.prompt
    CROSS JOIN LATERAL jsonb_array_elements_text(options) AS option(o)
    JOIN bank other ON other.language = asked.language AND CASE WHEN asked.direction = 'en_vi' THEN other.meaning ELSE other.label END = o
    WHERE game IN ('quiz','listen')), 'no option is a near synonym of the right one');
SELECT pg_temp.ok((SELECT bool_and(other.id <> ALL (word.near)) FROM asked
    CROSS JOIN LATERAL regexp_split_to_table(asked.prompt, '\|') AS one(label) CROSS JOIN LATERAL regexp_split_to_table(asked.prompt, '\|') AS two(label)
    JOIN bank word ON word.language = asked.language AND word.label = one.label JOIN bank other ON other.language = asked.language AND other.label = two.label
    WHERE game = 'pairs'), 'the words of one pairs question cannot be mixed up');
SELECT pg_temp.ok((SELECT count(*) = 175 FROM asked WHERE game = 'quiz' AND direction = 'en_vi' AND spelled) AND (SELECT count(*) = 275 FROM asked WHERE game = 'quiz' AND direction = 'vi_en'), 'a quiz asks in both directions');
SELECT pg_temp.ok((SELECT bool_and((SELECT count(*) = 1 FROM jsonb_array_elements_text(options) o WHERE private.arena_letter(o) = private.arena_letter(right(prompt, 1)))
    AND private.arena_letter(options->>correct_index) = private.arena_letter(right(prompt, 1))) FROM asked WHERE game = 'chain'), 'chain has exactly one word that fits');
SELECT pg_temp.ok((SELECT bool_and(next.prompt = this.options->>this.correct_index) FROM asked this
    JOIN asked next ON next.match_id = this.match_id AND next.position = this.position + 1 WHERE this.game = 'chain'), 'the right word starts the next link');
SELECT pg_temp.ok((SELECT count(DISTINCT (match_id, position)) = 350 AND bool_and(bank.level = step) FILTER (WHERE asked.level <> 'mix')
    FROM asked JOIN bank ON bank.language = asked.language AND bank.shown = prompt AND bank.meaning = note
    WHERE game = 'chain'), 'chain words belong to the level and show their meaning');
SELECT pg_temp.ok((SELECT count(DISTINCT (match_id, position)) = 350 AND bool_and(bank.level = step AND length(bank.spelling) BETWEEN 4 AND 8 AND left(prompt, 1) <> '_')
    FROM asked JOIN bank ON bank.language = asked.language AND bank.meaning = note AND bank.shown = replace(prompt, '_', options->>correct_index)
    WHERE game = 'missing'), 'the missing letter completes a word of the level');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM asked CROSS JOIN LATERAL jsonb_array_elements_text(options) WITH ORDINALITY AS option(o, at)
    JOIN bank ON bank.language = asked.language AND bank.spelling = lower(replace(prompt, '_', o))
    WHERE game = 'missing' AND at - 1 <> correct_index), 'no other letter spells a known word');
SELECT pg_temp.ok((SELECT bool_and((SELECT count(DISTINCT private.arena_letter(o)) = 4 FROM jsonb_array_elements_text(options) o))
    FROM asked WHERE game = 'missing'), 'no two options are one letter with different accents');
SELECT pg_temp.ok((SELECT bool_and(strpos(prompt, '_') BETWEEN 2 AND length(prompt) - 1) FROM asked WHERE game = 'missing'), 'the gap is inside the word, not in its ending');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM asked JOIN private.arena_terms term ON term.language = asked.language
     AND term.spelling = lower(replace(asked.prompt, '_', asked.options->>asked.correct_index))
    CROSS JOIN LATERAL jsonb_array_elements_text(asked.options) AS choice(letter)
    WHERE asked.game = 'missing' AND lower(replace(asked.prompt, '_', choice.letter)) = ANY (term.lookalikes)), 'no other letter spells a real word');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM asked WHERE game = 'quiz' AND lower(prompt) = lower(options->>correct_index)), 'no question is its own answer');
SELECT pg_temp.ok((SELECT count(DISTINCT (match_id, position)) = 350 AND bool_and(bank.level = step AND correct_index IS NULL
        AND array_to_string(ARRAY(SELECT jsonb_array_elements_text(options)), '') <> answer_text
        AND (SELECT string_agg(o, '' ORDER BY o) FROM jsonb_array_elements_text(options) o)
          = (SELECT string_agg(l, '' ORDER BY l) FROM regexp_split_to_table(answer_text, '') l))
    FROM asked JOIN bank ON bank.language = asked.language AND bank.spelling = answer_text AND bank.meaning = prompt WHERE game = 'scramble'),
    'spelling mixes exactly the letters of a word of the level');
SELECT pg_temp.ok((SELECT count(*) = 2200 AND bool_and(bank.level = step AND bank.meaning = asked.options->>substr(asked.answer_text, part.place::INT, 1)::INT)
    FROM asked CROSS JOIN LATERAL regexp_split_to_table(asked.prompt, '\|') WITH ORDINALITY AS part(word, place)
    JOIN bank ON bank.language = asked.language AND bank.label = part.word WHERE asked.game = 'pairs'), 'pairs key matches words of the level');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM asked WHERE game <> 'chain' GROUP BY match_id, prompt HAVING count(*) > 1), 'no repeated question in a match');
SELECT pg_temp.ok((SELECT bool_and((left(shown, 1) = upper(left(shown, 1))) = (language = 'de' AND pos = 'noun') AND lower(shown) = spelling) FROM bank WHERE spelling IS NOT NULL), 'German nouns are written with a capital, nothing else is');
SELECT pg_temp.ok((SELECT bool_and(meaning.label = bank.meaning) FROM bank JOIN private.arena_terms meaning
    ON meaning.concept_id = bank.id AND meaning.language = CASE bank.language WHEN 'vi' THEN 'en' ELSE 'vi' END), 'Vietnamese is explained in English, the rest in Vietnamese');
SELECT pg_temp.ok((SELECT bool_and(word.meaning = english.label) FROM private.arena_bank('de', 'en') word
    JOIN private.arena_terms english ON english.concept_id = word.id AND english.language = 'en'), 'an English speaker gets English meanings');

-- Playing in another language.
CREATE FUNCTION pg_temp.play(p_match UUID) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE v_turn JSONB; v_q private.arena_questions%ROWTYPE; v_last JSONB; v_match public.solo_arena_matches%ROWTYPE; v_letter TEXT;
BEGIN
    SELECT * INTO v_match FROM public.solo_arena_matches WHERE id = p_match;
    LOOP
        v_turn := public.next_arena_question(p_match);
        EXIT WHEN v_turn IS NULL;
        SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = (v_turn->>'position')::INT;
        IF v_turn ?| ARRAY['answer','answer_text','correct_index'] OR v_turn->'hint' <> 'null'::JSONB THEN
            RAISE EXCEPTION 'answer leaked: %', v_turn;
        END IF;
        v_letter := CASE WHEN v_match.game = 'chain' THEN private.arena_letter(right(v_q.prompt, 1)) END;
        IF v_turn->>'language' IS DISTINCT FROM v_match.language OR v_turn->>'letter' IS DISTINCT FROM v_letter THEN
            RAISE EXCEPTION 'wrong language or letter: %', v_turn;
        END IF;
        v_last := public.answer_arena_question(p_match, v_q.position, v_q.correct_index, upper(v_q.answer_text));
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
CREATE TEMP TABLE played AS SELECT language, game, pg_temp.play((public.create_arena_match(gen_random_uuid(), NULL, 0, game, language, 'mix')->>'id')::UUID) AS r
FROM (VALUES ('ru','scramble'),('fr','scramble'),('de','chain'),('es','missing'),('ja','quiz'),('zh','pairs'),('ko','listen'),('vi','quiz')) AS g(language, game);
SELECT pg_temp.ok((SELECT bool_and(r->>'status' = 'completed' AND r->>'language' = language AND r->>'level' = 'mix'
    AND (r->>'my_score')::INT BETWEEN 1400 AND 1500) FROM played), 'other languages can be won outright, with no answer leaked');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(r->'review') = 10
    AND (SELECT bool_and(x->>'answer' = x->>'choice' AND length(x->>'answer') > 0) FROM jsonb_array_elements(r->'review') x)) FROM played), 'their review spells out every answer');

-- Choosing.
SELECT pg_temp.fails(format('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, %L, %L, ''easy'')', game, language), 'game_not_in_language', game || ' is not offered in ' || language)
FROM (VALUES ('chain','ja'),('scramble','zh'),('missing','zh'),('chain','vi'),('scramble','ko')) AS g(game, language);
SELECT pg_temp.fails(format('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, ''quiz'', %L, ''easy'')', code), 'invalid_match', 'a match in ' || code || ' is refused'),
       pg_temp.fails(format('SELECT public.create_challenge_link(%L, ''easy'')', code), 'invalid_match', 'a link in ' || code || ' is refused')
FROM unnest(ARRAY['xx','th','id','']) AS code;
SELECT pg_temp.fails('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, ''quiz'', ''de'', ''god'')', 'invalid_match', 'unknown levels are refused');
SELECT pg_temp.fails('SELECT public.create_challenge_link(''de'', ''god'')', 'invalid_match', 'a link refuses unknown levels');
\set op '''00000000-0000-4000-8000-0000000000d1'''
CREATE TEMP TABLE one AS SELECT public.create_arena_match(:op, NULL, 0, 'quiz', 'de', 'hard') AS j;
SELECT pg_temp.ok((SELECT j->>'id' FROM one) = public.create_arena_match(:op, NULL, 0, 'quiz', 'de', 'hard')->>'id'
    AND (SELECT j->>'id' FROM one) = public.create_arena_match(:op)->>'id', 'a retry returns the same match');
SELECT pg_temp.fails('SELECT public.create_arena_match(''00000000-0000-4000-8000-0000000000d1'', NULL, 0, ''quiz'', ''fr'', ''hard'')', 'operation_conflict', 'one operation is one language');
SELECT pg_temp.fails('SELECT public.create_arena_match(''00000000-0000-4000-8000-0000000000d1'', NULL, 0, ''quiz'', ''de'', ''easy'')', 'operation_conflict', 'one operation is one level');

-- Left open, the player's own profile decides.
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND j->>'level' = 'easy' FROM (SELECT public.create_arena_match(gen_random_uuid()) j) x), 'without a profile: easy English');
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok((SELECT j->>'language' = 'de' AND j->>'level' = 'medium' FROM (SELECT public.create_arena_match(gen_random_uuid()) j) x), 'an intermediate learner of German gets medium German');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.ok((SELECT j->>'language' = 'ja' AND j->>'level' = 'hard' FROM (SELECT public.create_arena_match(gen_random_uuid()) j) x), 'an advanced learner of Japanese gets hard Japanese');
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND j->>'game' = 'chain' FROM (SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, 'chain') j) x), 'an older app keeps English for letter games');
UPDATE public.user_language_profiles SET learning_language_code = 'th' WHERE user_id = :c;
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND j->>'level' = 'hard' FROM (SELECT public.create_arena_match(gen_random_uuid()) j) x), 'a learner of Thai plays English');
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND j->>'level' = 'hard' FROM (SELECT public.create_challenge_link() j) x), 'and shares English links');
UPDATE public.user_language_profiles SET learning_language_code = 'id' WHERE user_id = :c;
SELECT pg_temp.ok((SELECT j->>'language' = 'en' AND j->>'game' = 'chain' FROM (SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, 'chain') j) x), 'a learner of Indonesian plays English');
SELECT pg_temp.ok(public.create_challenge_link()->>'language' = 'en', 'and shares English links too');
UPDATE public.user_language_profiles SET learning_language_code = 'ja' WHERE user_id = :c;
SELECT pg_temp.act_as(:v);
CREATE TEMP TABLE vera AS SELECT (public.create_arena_match(gen_random_uuid())->>'id')::UUID AS id;
SELECT pg_temp.ok((SELECT count(*) = 10 FROM vera JOIN private.arena_questions question ON question.match_id = vera.id
    JOIN private.arena_terms word ON word.language = 'vi' AND word.label IN (question.prompt, question.options->>question.correct_index)
    JOIN private.arena_terms meaning ON meaning.concept_id = word.concept_id AND meaning.language = 'en'
     AND meaning.label IN (question.prompt, question.options->>question.correct_index)), 'a learner of Vietnamese is asked in English');

-- Two friends, one language, the same questions.
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE duel AS SELECT (public.create_arena_match(gen_random_uuid(), :b, 0, 'missing', 'es', 'extreme')->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok((SELECT x->>'language' = 'es' AND x->>'level' = 'extreme' AND x->>'status' = 'waiting' FROM jsonb_array_elements(public.list_arena_matches()) x
    WHERE x->>'id' = (SELECT id::TEXT FROM duel)), 'the friend sees language and level before accepting');
SELECT public.respond_arena_match((SELECT id FROM duel), true);
CREATE TEMP TABLE seen AS SELECT who, turn FROM pg_temp.both((SELECT id FROM duel), 'rrrrrrrrrr', 'wwwwwwwwww');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok((SELECT count(*) = 10 AND bool_and(mine.turn->'prompt' = theirs.turn->'prompt' AND mine.turn->'options' = theirs.turn->'options'
        AND mine.turn->>'language' = 'es' AND theirs.turn->>'language' = 'es')
    FROM seen mine JOIN seen theirs ON theirs.who = 'guest' AND theirs.turn->'position' = mine.turn->'position' WHERE mine.who = 'host'), 'both friends answer the same Spanish questions');
SELECT pg_temp.ok(public.get_arena_match((SELECT id FROM duel))->>'status' = 'completed', 'the match settles');

-- Challenge links.
CREATE TEMP TABLE links AS SELECT language, level, public.create_challenge_link(language, level) AS j
FROM (VALUES ('ko','mix'),('fr','extreme'),('vi','easy')) AS l(language, level);
SELECT pg_temp.ok((SELECT bool_and(j->>'language' = language AND j->>'level' = level) FROM links), 'a link tells its language and level');
SELECT pg_temp.ok((SELECT count(*) = 30 AND bool_and(bank.level = private.arena_step(links.level, question.position, 10))
    FROM links JOIN private.challenge_links link ON link.code = links.j->>'code' JOIN private.challenge_questions question ON question.challenge_id = link.id
    JOIN bank ON bank.language = links.language AND (bank.label = prompt AND bank.meaning = options->>correct_index OR bank.meaning = prompt AND bank.label = options->>correct_index)), 'its ten questions follow both');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.ok((SELECT j->>'language' = 'ja' AND j->>'level' = 'hard' FROM (SELECT public.create_challenge_link() j) x), 'left open, a link follows the profile');
SELECT set_config('request.jwt.claims', '', true), set_config('request.jwt.claim.sub', '', true);
SELECT pg_temp.ok((SELECT public.open_challenge_link(j->>'code')->>'language' = 'ko' FROM links WHERE language = 'ko'), 'a visitor sees the language');
SELECT pg_temp.fails('SELECT public.create_arena_match(gen_random_uuid(), NULL, 0, ''quiz'', ''de'', ''easy'')', 'Authentication required', 'a visitor cannot create a match');

-- Privileges.
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS role, unnest(ARRAY['private.arena_concepts','private.arena_terms']) AS tab,
    unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) AS privilege WHERE has_table_privilege(role, tab, privilege))
    AND (SELECT bool_and(relrowsecurity) FROM pg_class WHERE oid IN ('private.arena_concepts'::regclass, 'private.arena_terms'::regclass)), 'clients cannot read the word bank');
SELECT pg_temp.ok((SELECT count(*) = 7 AND bool_and(NOT has_function_privilege('authenticated', p.oid, 'EXECUTE') AND NOT has_function_privilege('anon', p.oid, 'EXECUTE'))
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'private'
     AND p.proname IN ('arena_player','arena_game_ready','arena_step','arena_bank','arena_quiz','create_arena_questions','arena_letter')), 'clients cannot call the helpers');
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(has_function_privilege('authenticated', p.oid, 'EXECUTE') AND NOT has_function_privilege('anon', p.oid, 'EXECUTE'))
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.proname IN ('create_arena_match','create_challenge_link')),
    'one version of each function, for signed-in users only');
ROLLBACK;
