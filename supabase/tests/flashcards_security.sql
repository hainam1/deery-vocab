-- Flashcards: example sentences and the two read functions. Synthetic users
-- only; rolls back. Checks rules and counts, never particular sentences.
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
    SELECT set_config('request.jwt.claims', CASE WHEN p_user IS NULL THEN '' ELSE
        json_build_object('sub', p_user, 'role', 'authenticated')::TEXT END, true),
        set_config('request.jwt.claim.sub', COALESCE(p_user::TEXT, ''), true);
$$;
\set v '''aaaaaaaa-7777-4000-8000-000000000001'''
\set e '''bbbbbbbb-7777-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@flashcards.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:v,'Van'),(:e,'Emma')) AS person(id, name);
DELETE FROM public.user_language_profiles WHERE user_id IN (:v,:e);
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code, proficiency_level)
VALUES (:v,'vi','en','beginner'),(:e,'en','de','beginner');

-- The stored sentences.
SELECT pg_temp.ok((SELECT count(DISTINCT language) = 11 FROM private.word_examples), 'every language has examples');
SELECT pg_temp.ok((SELECT max(n) <= 2 FROM (SELECT count(*) AS n FROM private.word_examples GROUP BY language, concept_id) x), 'at most two examples for a word');
SELECT pg_temp.ok((SELECT bool_and(example.word_start + example.word_length - 1 <= char_length(sentence.text)
        AND btrim(substr(sentence.text, example.word_start, example.word_length)) = substr(sentence.text, example.word_start, example.word_length))
    FROM private.word_examples example JOIN private.example_sentences sentence ON sentence.id = example.sentence_id), 'the word stands inside its sentence');
SELECT pg_temp.ok((SELECT bool_and(translation.language = CASE WHEN translation.id = example.en_id THEN 'en' ELSE 'vi' END
        AND translation.language <> example.language)
    FROM private.word_examples example JOIN private.example_sentences translation ON translation.id IN (example.en_id, example.vi_id)), 'translations are in the language they claim');
SELECT pg_temp.ok((SELECT bool_and(en_id IS NOT NULL OR vi_id IS NOT NULL) FROM private.word_examples WHERE language <> 'en'), 'every foreign sentence has a translation');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.example_sentences sentence WHERE NOT EXISTS (
    SELECT 1 FROM private.word_examples example WHERE sentence.id IN (example.sentence_id, example.en_id, example.vi_id))), 'no sentence is stored without use');

-- Nobody reads the tables or calls the helpers directly.
SELECT pg_temp.ok((SELECT bool_and(relrowsecurity) AND count(*) = 3 FROM pg_class
    WHERE oid IN ('private.example_authors'::REGCLASS, 'private.example_sentences'::REGCLASS, 'private.word_examples'::REGCLASS)), 'row security is on');
SELECT pg_temp.ok((SELECT bool_and(NOT has_table_privilege(who, what, 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'))
    FROM unnest(ARRAY['anon','authenticated']) who, unnest(ARRAY['private.example_authors','private.example_sentences','private.word_examples']) what), 'clients have no table rights');
SELECT pg_temp.ok((SELECT bool_and(has_function_privilege('authenticated', f, 'EXECUTE') AND NOT has_function_privilege('anon', f, 'EXECUTE'))
    FROM unnest(ARRAY['public.get_dictionary_flashcards(text,text,integer)','public.get_word_examples(text,text[])']) f), 'only signed-in people can run the two functions');
SELECT pg_temp.ok((SELECT bool_and(NOT has_function_privilege(who, f, 'EXECUTE'))
    FROM unnest(ARRAY['anon','authenticated']) who, unnest(ARRAY['private.flashcard_key(text,text)','private.flashcard_examples(text,text,smallint)']) f), 'helpers are not callable');
SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('en','easy',5)$$, 'Authentication required', 'cards need a signed-in person');
SELECT pg_temp.fails($$SELECT public.get_word_examples('en',ARRAY['dog'])$$, 'Authentication required', 'examples need a signed-in person');

-- Bounds.
SELECT pg_temp.act_as(:v);
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('th','easy',5)$$, 'invalid_flashcards', 'a language without a word bank is refused');
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('en','huge',5)$$, 'invalid_flashcards', 'an unknown level is refused');
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('en','easy',31)$$, 'invalid_flashcards', 'more than 30 cards are refused');
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('en','easy',0)$$, 'invalid_flashcards', 'no cards are refused');
SELECT pg_temp.fails($$SELECT public.get_dictionary_flashcards('en',NULL,NULL)$$, 'invalid_flashcards', 'missing values are refused');
SELECT pg_temp.fails($$SELECT public.get_word_examples('en',array_fill('a'::TEXT, ARRAY[61]))$$, 'invalid_flashcards', 'more than 60 words are refused');
SELECT pg_temp.fails($$SELECT public.get_word_examples('en',ARRAY[repeat('a',101)])$$, 'invalid_flashcards', 'a text instead of a word is refused');
SELECT pg_temp.fails($$SELECT public.get_word_examples('en',ARRAY['a',NULL])$$, 'invalid_flashcards', 'a missing word is refused');
SELECT pg_temp.fails($$SELECT public.get_word_examples('en',NULL)$$, 'invalid_flashcards', 'a missing list is refused');
SELECT pg_temp.ok(public.get_word_examples('en', '{}') = '[]', 'an empty list has no examples');

-- Cards, as the app calls them.
CREATE TEMP TABLE cards AS SELECT language, level, card.value AS j
FROM unnest(ARRAY['vi','en','zh','ja','ko','fr','de','es','it','pt','ru']) AS language
CROSS JOIN unnest(ARRAY['easy','medium','hard','extreme','mix']) AS level
CROSS JOIN LATERAL jsonb_array_elements(public.get_dictionary_flashcards(language, level, 30)) AS card;
SELECT pg_temp.ok((SELECT count(*) = 55 * 30 FROM cards), 'every language and level deals 30 cards');
SELECT pg_temp.ok((SELECT bool_and(n = 30) FROM (SELECT count(DISTINCT j->>'id') AS n FROM cards GROUP BY language, level) x), 'no word twice in a round');
SELECT pg_temp.ok((SELECT bool_and(concept.level = array_position(ARRAY['easy','medium','hard','extreme'], cards.level))
    FROM cards JOIN private.arena_concepts concept ON concept.id = (j->>'id')::SMALLINT WHERE cards.level <> 'mix'), 'cards have the chosen level');
SELECT pg_temp.ok((SELECT bool_and(j->>'word' <> '' AND j->>'word' !~ ' \(' AND j->>'meaning' <> '') FROM cards), 'the word comes without its reading');
SELECT pg_temp.ok((SELECT count(*) FILTER (WHERE j->>'reading' IS NULL) = 0 FROM cards WHERE language = 'zh')
    AND NOT EXISTS (SELECT 1 FROM cards WHERE language NOT IN ('zh','ja','vi') AND j->>'reading' IS NOT NULL), 'Chinese and Japanese words carry a reading; one Vietnamese word has a note instead');
SELECT pg_temp.ok((SELECT bool_and(meaning.label = j->>'meaning') FROM cards JOIN private.arena_terms meaning
    ON meaning.concept_id = (j->>'id')::SMALLINT AND meaning.language = CASE WHEN cards.language = 'vi' THEN 'en' ELSE 'vi' END), 'a Vietnamese speaker reads Vietnamese meanings');
CREATE TEMP TABLE shown AS SELECT cards.language, example.value AS j FROM cards CROSS JOIN LATERAL jsonb_array_elements(cards.j->'examples') AS example;
SELECT pg_temp.ok((SELECT bool_and(left(j->>'text', length(j->>'before') + length(j->>'word')) = (j->>'before') || (j->>'word')
    AND j->>'author' <> '' AND (j->>'id')::INTEGER > 0) FROM shown), 'an example shows its word, number and author');
SELECT pg_temp.ok((SELECT bool_and(j#>>'{translation,language}' IN ('vi','en') AND j#>>'{translation,language}' <> language AND j#>>'{translation,author}' <> ''
    AND (j#>>'{translation,id}')::INTEGER > 0) FROM shown WHERE jsonb_typeof(j->'translation') = 'object'), 'a translation names its language, number and author');
SELECT pg_temp.ok((SELECT bool_and(j#>>'{translation,language}' IS DISTINCT FROM 'en') FROM shown WHERE language = 'en'), 'English is not translated into English');

-- Own words.
SELECT pg_temp.ok((SELECT count(*) = 3 AND count(DISTINCT value - 'word') = 1 FROM
    jsonb_array_elements(public.get_word_examples('de', ARRAY['der Hund','hund','ein  Hund.']))), 'an article or a capital does not matter');
SELECT pg_temp.ok(jsonb_array_length(public.get_word_examples('fr', ARRAY['l’arbre','l''arbre','arbre'])) = 3, 'both apostrophes are understood');
SELECT pg_temp.ok((SELECT value->>'word' = 'der Hund' FROM jsonb_array_elements(public.get_word_examples('de', ARRAY['der Hund','qwertz']))), 'a word comes back as it was sent, an unknown one not at all');
SELECT pg_temp.ok(jsonb_array_length(public.get_word_examples('en', ARRAY['%','_',''';--','dog%'])) = 0, 'signs are only text');
SELECT pg_temp.ok((SELECT bool_and(jsonb_array_length(public.get_word_examples(twice.language, ARRAY[twice.key])) = 0) FROM (
    SELECT language, private.flashcard_key(language, label) AS key FROM private.arena_terms GROUP BY 1, 2 HAVING count(*) > 1 LIMIT 50) AS twice), 'a word with two meanings has no example');
SELECT pg_temp.act_as(:e);
SELECT pg_temp.ok((SELECT bool_and(card.value->>'meaning' = meaning.label) FROM jsonb_array_elements(public.get_dictionary_flashcards('de','mix',30)) card
    JOIN private.arena_terms meaning ON meaning.concept_id = (card.value->>'id')::SMALLINT AND meaning.language = 'en'), 'an English speaker reads English meanings');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM generate_series(1, 5), jsonb_array_elements(public.get_dictionary_flashcards('fr','mix',30)) card, jsonb_array_elements(card.value->'examples') example
    WHERE example.value#>>'{translation,language}' = 'vi'), 'an English speaker is never shown a Vietnamese translation');
ROLLBACK;
