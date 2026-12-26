-- Words for photos: other names, plurals, and matches that stay as they were.
-- Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
\set v '''aaaaaaaa-7979-4000-8000-000000000001'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
VALUES (:v, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'van@photowords.test', now(), '{"display_name":"Van"}');
DELETE FROM public.user_language_profiles WHERE user_id = :v;
SELECT set_config('request.jwt.claims', json_build_object('sub', :v, 'role', 'authenticated')::TEXT, true),
       set_config('request.jwt.claim.sub', :v, true);
CREATE FUNCTION pg_temp.card(p_language TEXT, p_word TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT value FROM jsonb_array_elements(public.get_word_examples(p_language, ARRAY[p_word])) $$;

-- The words.
SELECT pg_temp.ok((SELECT count(*) >= 90 FROM private.arena_concepts WHERE NOT in_games)
    AND (SELECT bool_and(in_games = (id < 5001)) FROM private.arena_concepts), 'the new words are for cards only');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.arena_terms term JOIN private.arena_concepts concept ON concept.id = term.concept_id
    WHERE NOT concept.in_games AND (term.spelling IS NOT NULL OR term.in_chain OR term.in_mixed_chain)), 'they are never spelled in a match');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM unnest(ARRAY['vi','en','zh','ja','ko','fr','de','es','it','pt','ru']) AS l(language),
    unnest(ARRAY['vi','en']) AS n(native), LATERAL private.arena_bank(l.language, n.native) AS word WHERE word.id > 5000)
    AND (SELECT count(*) = 2468 FROM private.arena_bank('en', 'vi')), 'matches and dictionary rounds deal the words they had');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.arena_terms one JOIN private.arena_terms two
    ON two.language = one.language AND two.concept_id <> one.concept_id
     AND private.flashcard_key(two.language, two.label) = private.flashcard_key(one.language, one.label)
    WHERE one.concept_id > 5000), 'a new word never makes an old one doubtful');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.arena_terms WHERE concept_id > 5000 AND language IN ('zh','ja')
    AND label !~ ' \(.+\)$' AND label ~ '[一-龥]'), 'Chinese characters come with a reading');

-- The cards.
SELECT pg_temp.ok(pg_temp.card('en', 'chair')->>'meaning' = 'cái ghế' AND pg_temp.card('en', 'Chair')->>'plural' = 'chairs'
    AND jsonb_array_length(pg_temp.card('en', 'chair')->'examples') > 0, 'a chair has a card');
SELECT pg_temp.ok(pg_temp.card('zh', '椅子')->>'reading' = 'yǐzi' AND pg_temp.card('de', 'der Stuhl')->>'meaning' = 'cái ghế', 'in the other languages too');
SELECT pg_temp.ok((SELECT bool_and((pg_temp.card('en', a.word)->>'meaning') = (pg_temp.card('en', a.same)->>'meaning')
        AND pg_temp.card('en', a.word)->'examples' = '[]'::JSONB AND pg_temp.card('en', a.word)->>'plural' IS NULL)
    FROM (VALUES ('refrigerator','fridge'),('Sofa','couch'),('smartphone','telephone'),('hair dryer','hairdryer'),('trash bin','trash can')) AS a(word, same)),
    'another name leads to the same card, without the plural and sentences of the other word');
SELECT pg_temp.ok(pg_temp.card('en', 'phone')->>'pos' = 'noun', 'a phone in a photo is the thing, not the verb');
SELECT pg_temp.ok(pg_temp.card('en', 'shoes')->>'meaning' = pg_temp.card('en', 'shoe')->>'meaning'
    AND pg_temp.card('de', 'die Stühle')->>'meaning' = 'cái ghế' AND pg_temp.card('es', 'sillas')->>'plural' = 'sillas', 'a plural leads to its word');
SELECT pg_temp.ok(pg_temp.card('en', 'glasses')->>'meaning' = 'kính mắt', 'the word itself wins over the plural of another');
SELECT pg_temp.ok((SELECT count(*) FROM private.word_aliases alias JOIN private.arena_terms term
    ON term.language = alias.language AND private.flashcard_key(term.language, term.label) = alias.key) = 1, 'only "phone" is taken from a word of the bank');

-- Every word that had a card has the same one.
CREATE TEMP TABLE kept AS SELECT language, array_agg(label ORDER BY label) AS labels, array_agg(meaning ORDER BY label) AS meanings FROM (
    SELECT term.language, term.label, meaning.label AS meaning, row_number() OVER (PARTITION BY term.language ORDER BY term.concept_id) / 60 AS part
    FROM private.arena_terms term JOIN private.arena_terms meaning ON meaning.concept_id = term.concept_id
     AND meaning.language = CASE WHEN term.language = 'vi' THEN 'en' ELSE 'vi' END
    WHERE term.concept_id < 5001 AND NOT (term.language = 'en' AND term.label = 'phone')
      AND NOT EXISTS (SELECT 1 FROM private.arena_terms other WHERE other.language = term.language AND other.concept_id <> term.concept_id
        AND private.flashcard_key(other.language, other.label) = private.flashcard_key(term.language, term.label))) AS x
    GROUP BY language, part;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM kept CROSS JOIN LATERAL unnest(kept.labels, kept.meanings) AS had(label, meaning)
    LEFT JOIN LATERAL jsonb_array_elements(public.get_word_examples(kept.language, kept.labels)) AS card ON card->>'word' = had.label
    WHERE card->>'meaning' IS DISTINCT FROM had.meaning) AND (SELECT count(*) > 400 FROM kept), 'every word that had a card keeps it');

-- Sentences.
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.word_examples example JOIN private.example_sentences sentence ON sentence.id = example.sentence_id
    WHERE example.concept_id > 5000 AND (example.word_start + example.word_length - 1 > char_length(sentence.text)
        OR (example.language <> 'en' AND example.en_id IS NULL AND example.vi_id IS NULL))), 'every sentence holds its word and has a translation');

-- Privileges.
SELECT pg_temp.ok((SELECT relrowsecurity FROM pg_class WHERE oid = 'private.word_aliases'::regclass)
    AND NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon','authenticated']) AS role, unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) AS p
        WHERE has_table_privilege(role, 'private.word_aliases', p)), 'clients cannot read or change the names');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.get_word_examples(text,text[])', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.get_word_examples(text,text[])', 'EXECUTE'), 'only signed-in learners get cards');
ROLLBACK;
