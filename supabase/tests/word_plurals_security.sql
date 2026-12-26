-- Plurals in the word bank, the arena and the flashcards. Synthetic users
-- only; rolls back. Few particular words, so the bank can be edited.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
\set a '''aaaaaaaa-7777-4000-8000-000000000001'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
VALUES (:a, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'an@plural.test', now(), '{"display_name":"An"}');
UPDATE public.users SET age = 20 WHERE id = :a;
SELECT set_config('request.jwt.claims', json_build_object('sub', :a, 'role', 'authenticated')::TEXT, true),
       set_config('request.jwt.claim.sub', :a, true);

-- The bank.
CREATE TEMP TABLE bank AS SELECT term.*, concept.pos FROM private.arena_terms AS term
    JOIN private.arena_concepts AS concept ON concept.id = term.concept_id;
SELECT pg_temp.ok((SELECT bool_and(pos = 'noun') FROM bank WHERE plural IS NOT NULL), 'only nouns have a plural');
SELECT pg_temp.ok((SELECT bool_and(language IN ('de','en','es','fr','it','pt','ru')) FROM bank WHERE plural IS NOT NULL), 'only in languages that have one');
SELECT pg_temp.ok((SELECT bool_and(share > 0.55) AND count(*) = 7 FROM (SELECT count(plural)::NUMERIC / count(*) AS share
    FROM bank WHERE pos = 'noun' AND language IN ('de','en','es','fr','it','pt','ru') GROUP BY language) AS each), 'most nouns of every such language have one');
SELECT pg_temp.ok((SELECT bool_and(plural ~ '^die [[:upper:]]') FROM bank WHERE language = 'de' AND plural IS NOT NULL), 'German plurals have die and a capital');
SELECT pg_temp.ok((SELECT bool_and(plural ~ '^les ') FROM bank WHERE language = 'fr' AND plural IS NOT NULL), 'French plurals have les');
SELECT pg_temp.ok((SELECT bool_and(plural !~ '[0-9|()/,]' AND char_length(plural) <= 64) FROM bank), 'a plural is only the word');
SELECT pg_temp.ok((SELECT count(*) = 4 FROM bank WHERE (language, label, plural) IN
    (('de','der Hund','die Hunde'),('de','das Buch','die Bücher'),('en','knife','knives'),('fr','le cheval','les chevaux'))), 'known plurals are right');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM bank WHERE language IN ('de','en') AND label IN ('die Musik','music','der Sauerstoff','oxygen') AND plural IS NOT NULL), 'what is not counted has none');

-- Every game: nothing before the answer, the words of the question after it.
CREATE TEMP TABLE played AS
SELECT game, language, (public.create_arena_match(gen_random_uuid(), NULL, 0, game, language, 'easy')->>'id')::UUID AS id, NULL::JSONB AS turn, NULL::JSONB AS verdict
FROM unnest(ARRAY['quiz','truefalse','pairs','scramble','missing','listen']) AS game, unnest(ARRAY['de','en','ru']) AS language LIMIT 0;
CREATE FUNCTION pg_temp.play(p_game TEXT, p_language TEXT) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE v_id UUID := (public.create_arena_match(gen_random_uuid(), NULL, 0, p_game, p_language, 'easy')->>'id')::UUID; v_turn JSONB; v_verdict JSONB;
BEGIN
    FOR v_at IN 1..10 LOOP
        v_turn := public.next_arena_question(v_id);
        SELECT public.answer_arena_question(v_id, v_at, q.correct_index, q.answer_text) INTO v_verdict
        FROM private.arena_questions AS q WHERE q.match_id = v_id AND q.position = v_at;
        INSERT INTO played VALUES (p_game, p_language, v_id, v_turn, v_verdict);
    END LOOP;
END $$;
SELECT count(pg_temp.play(game, language)) FROM unnest(ARRAY['quiz','truefalse','pairs','scramble','missing','listen']) AS game, unnest(ARRAY['de','en','ru','ja']) AS language
WHERE language <> 'ja' OR game IN ('quiz','pairs');
SELECT pg_temp.ok((SELECT count(*) = 200 AND bool_and((verdict->>'is_correct')::BOOLEAN) FROM played), 'the right answers count as before');
SELECT pg_temp.ok((SELECT NOT bool_or(turn ? 'plurals') FROM played), 'a question does not tell the plural');
SELECT pg_temp.ok((SELECT bool_and(jsonb_typeof(verdict->'plurals') = 'array') FROM played), 'every verdict has a list');
SELECT pg_temp.ok((SELECT count(*) = 18 AND bool_and(known) FROM (SELECT bool_or(jsonb_array_length(verdict->'plurals') > 0) AS known
    FROM played WHERE language <> 'ja' GROUP BY game, language) AS each), 'each game shows plurals in each language');
SELECT pg_temp.ok((SELECT bool_and(verdict->'plurals' = '[]') FROM played WHERE language = 'ja'), 'Japanese has none');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(verdict->'plurals') <= CASE game WHEN 'pairs' THEN 4 ELSE 1 END) FROM played), 'never more words than were asked');
SELECT pg_temp.ok((SELECT bool_and(EXISTS (SELECT 1 FROM bank WHERE bank.language = played.language AND bank.plural = noun->>'plural'
    AND regexp_replace(bank.label, ' \(.*\)$', '') = noun->>'word')) FROM played, jsonb_array_elements(verdict->'plurals') AS noun), 'each plural belongs to its word');
SELECT pg_temp.ok((SELECT bool_and(strpos(turn->>'prompt', noun->>'word') > 0) FROM played, jsonb_array_elements(verdict->'plurals') AS noun
    WHERE game IN ('truefalse','listen','pairs')), 'and the word is the one that was asked');
SELECT pg_temp.ok((SELECT bool_and(lower(split_part(reverse(noun->>'word'), ' ', 1)) = reverse(verdict->>'answer')) FROM played, jsonb_array_elements(verdict->'plurals') AS noun
    WHERE game = 'scramble' AND language = 'de'), 'also when only its letters were asked');
SELECT pg_temp.ok((SELECT bool_and(item->'plurals' = played.verdict->'plurals') FROM (SELECT DISTINCT id FROM played) AS match,
    jsonb_array_elements(public.get_arena_match(match.id)->'review') WITH ORDINALITY AS review(item, place)
    JOIN played ON TRUE WHERE played.id = match.id AND (played.turn->>'position')::INT = (item->>'position')::INT), 'the review says the same');

-- Flashcards.
SELECT pg_temp.ok((SELECT value->>'plural' = 'die Hunde' FROM jsonb_array_elements(public.get_word_examples('de', ARRAY['Hund']))), 'an own word gets its plural');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM jsonb_array_elements(public.get_word_examples('de', ARRAY['die Hund','das Schild','das Steuer']))), 'another gender is another word');
SELECT pg_temp.ok((SELECT count(*) = 2 AND bool_and(value->>'plural' IN ('die Hunde','die Schilde')) FROM jsonb_array_elements(public.get_word_examples('de', ARRAY['der Hund','der Schild']))), 'the same gender still finds it');
SELECT pg_temp.ok((SELECT value->>'plural' = 'les chevaux' FROM jsonb_array_elements(public.get_word_examples('fr', ARRAY['un cheval']))), 'un and le are one gender');
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'private.flashcard_gender(TEXT, TEXT)', 'EXECUTE'), 'the gender helper is private');
SELECT pg_temp.ok((SELECT bool_and(card ? 'plural') AND bool_or(card->>'plural' LIKE 'die %') FROM jsonb_array_elements(public.get_dictionary_flashcards('de', 'easy', 30)) AS card), 'and so do the cards of the dictionary');

-- Rights.
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'private.arena_plurals(public.solo_arena_matches, private.arena_questions)', 'EXECUTE')
    AND NOT has_column_privilege('authenticated', 'private.arena_terms', 'plural', 'SELECT'), 'clients cannot read the bank');
SELECT pg_temp.ok((SELECT count(*) = 3 AND bool_and(has_function_privilege('authenticated', oid, 'EXECUTE') AND NOT has_function_privilege('anon', oid, 'EXECUTE'))
    FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname IN ('answer_arena_question','get_word_examples','get_dictionary_flashcards')), 'the public functions keep their rights');
ROLLBACK;
