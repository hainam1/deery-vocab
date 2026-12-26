-- Flashcards: example sentences for the words of the arena's word bank, and two
-- read-only functions for the app. The sentences follow in the next migration.
--
-- Sentences and translations come from Tatoeba (https://tatoeba.org), weekly
-- export of 2026-12-19, under CC BY 2.0 FR. Each keeps its Tatoeba number and
-- the name of its author, which the app shows below the sentence:
-- https://tatoeba.org/sentences/show/<id>. The text is unchanged.
-- How they were chosen: docs/flashcards.md and tool/word_examples.

CREATE TABLE private.example_authors (
    id SMALLINT PRIMARY KEY,
    name TEXT NOT NULL UNIQUE CHECK (name <> '')
);

CREATE TABLE private.example_sentences (
    id INTEGER PRIMARY KEY,
    language TEXT NOT NULL CHECK (language IN (
        'vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')),
    author_id SMALLINT NOT NULL REFERENCES private.example_authors (id),
    text TEXT NOT NULL CHECK (char_length(text) BETWEEN 1 AND 90),
    UNIQUE (id, language)
);

CREATE TABLE private.word_examples (
    language TEXT NOT NULL,
    concept_id SMALLINT NOT NULL,
    sentence_id INTEGER NOT NULL,
    -- Where the word stands in the sentence, counted from 1 as in substr().
    word_start SMALLINT NOT NULL CHECK (word_start >= 1),
    word_length SMALLINT NOT NULL CHECK (word_length >= 1),
    -- Direct translations from Tatoeba; never machine made.
    en_id INTEGER REFERENCES private.example_sentences (id),
    vi_id INTEGER REFERENCES private.example_sentences (id),
    PRIMARY KEY (language, concept_id, sentence_id),
    FOREIGN KEY (language, concept_id)
        REFERENCES private.arena_terms (language, concept_id) ON DELETE CASCADE,
    FOREIGN KEY (sentence_id, language) REFERENCES private.example_sentences (id, language)
);

COMMENT ON TABLE private.example_sentences IS
    'Sentences from Tatoeba.org, CC BY 2.0 FR. id is the Tatoeba number; show it with the author.';
COMMENT ON TABLE private.word_examples IS
    'At most two example sentences for a word. A word without a good sentence has none.';

ALTER TABLE private.example_authors ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.example_sentences ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.word_examples ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.example_authors, private.example_sentences, private.word_examples
    FROM PUBLIC, anon, authenticated;

-- The bare word of a label or of a scanned word: without the reading in
-- brackets and without the article. "der Hund", "Hund" and "ein Hund" match.
CREATE FUNCTION private.flashcard_key(p_language TEXT, p_word TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $function$
    SELECT regexp_replace(word.bare, CASE p_language
        WHEN 'en' THEN '^(the|a|an) '
        WHEN 'fr' THEN '^((le|la|les|un|une|des) |l'')'
        WHEN 'de' THEN '^(der|die|das|ein|eine) '
        WHEN 'es' THEN '^(el|la|los|las|un|una|unos|unas) '
        WHEN 'it' THEN '^((il|lo|la|i|gli|le|un|uno|una) |(l|un)'')'
        WHEN 'pt' THEN '^(o|a|os|as|um|uma) '
        ELSE '^$' END, '')
    FROM (SELECT btrim(regexp_replace(regexp_replace(translate(
        lower(normalize(p_word, NFC)), '’', ''''), ' \(.*\)$', ''), '\s+', ' ', 'g'), ' .,!?') AS bare) AS word;
$function$;
REVOKE ALL ON FUNCTION private.flashcard_key(TEXT, TEXT) FROM PUBLIC, anon, authenticated;
CREATE INDEX arena_terms_flashcard_key_idx
    ON private.arena_terms (language, private.flashcard_key(language, label));

-- The sentences of one word. An English translation stands in when there is no
-- Vietnamese one; somebody who speaks English is never shown Vietnamese.
CREATE FUNCTION private.flashcard_examples(p_language TEXT, p_native TEXT, p_concept SMALLINT)
RETURNS JSONB LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'id', sentence.id, 'text', sentence.text, 'author', author.name,
        'word', substr(sentence.text, example.word_start, example.word_length),
        'before', left(sentence.text, example.word_start - 1),
        'translation', CASE WHEN translation.id IS NULL THEN NULL ELSE jsonb_build_object(
            'id', translation.id, 'language', translation.language,
            'text', translation.text, 'author', translator.name) END
    ) ORDER BY translation.language IS NOT DISTINCT FROM p_native DESC,
               translation.id IS NULL, sentence.id), '[]'::JSONB)
    FROM private.word_examples AS example
    JOIN private.example_sentences AS sentence ON sentence.id = example.sentence_id
    JOIN private.example_authors AS author ON author.id = sentence.author_id
    LEFT JOIN private.example_sentences AS translation ON translation.id = CASE
        WHEN p_native = 'en' AND p_language <> 'en' THEN example.en_id
        ELSE COALESCE(example.vi_id, example.en_id) END
    LEFT JOIN private.example_authors AS translator ON translator.id = translation.author_id
    WHERE example.language = p_language AND example.concept_id = p_concept;
$function$;
REVOKE ALL ON FUNCTION private.flashcard_examples(TEXT, TEXT, SMALLINT) FROM PUBLIC, anon, authenticated;

-- One round of cards from the word bank. Read only.
CREATE FUNCTION public.get_dictionary_flashcards(
    p_language TEXT, p_level TEXT DEFAULT 'easy', p_count INTEGER DEFAULT 10)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_native TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF p_language IS NULL OR p_level IS NULL OR p_count IS NULL
       OR p_language NOT IN ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
       OR p_level NOT IN ('easy', 'medium', 'hard', 'extreme', 'mix')
       OR p_count NOT BETWEEN 1 AND 30 THEN
        RAISE EXCEPTION 'invalid_flashcards' USING ERRCODE = '22023';
    END IF;
    SELECT player.native INTO v_native FROM private.arena_player(v_user) AS player;
    RETURN (
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'id', card.id,
            'word', regexp_replace(card.label, ' \(.*\)$', ''),
            'reading', substring(card.label FROM ' \((.*)\)$'),
            'meaning', card.meaning, 'pos', card.pos,
            'examples', private.flashcard_examples(p_language, v_native, card.id))), '[]'::JSONB)
        FROM (
            SELECT word.id, word.label, word.meaning, word.pos
            FROM private.arena_bank(p_language, v_native) AS word
            WHERE p_level = 'mix' OR word.level = private.arena_step(p_level, 1, 1)
            ORDER BY random() LIMIT p_count
        ) AS card
    );
END;
$function$;

-- What the word bank knows about the caller's own words, such as the words of a
-- photo. Words it does not know, or knows with two meanings, are left out.
-- Nothing the caller sends is stored.
CREATE FUNCTION public.get_word_examples(p_language TEXT, p_words TEXT[])
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_native TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF p_language IS NULL OR p_words IS NULL
       OR p_language NOT IN ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
       OR cardinality(p_words) > 60 OR array_ndims(p_words) > 1
       OR EXISTS (SELECT 1 FROM unnest(p_words) AS sent(word)
                  WHERE sent.word IS NULL OR char_length(sent.word) > 100) THEN
        RAISE EXCEPTION 'invalid_flashcards' USING ERRCODE = '22023';
    END IF;
    SELECT player.native INTO v_native FROM private.arena_player(v_user) AS player;
    RETURN (
        SELECT COALESCE(jsonb_agg(jsonb_build_object(
            'word', found.word,
            'reading', substring(found.label FROM ' \((.*)\)$'),
            'meaning', meaning.label, 'pos', concept.pos,
            'examples', private.flashcard_examples(p_language, v_native, found.concept_id))), '[]'::JSONB)
        FROM (
            SELECT sent.word, min(term.concept_id) AS concept_id, min(term.label) AS label
            FROM (SELECT DISTINCT word FROM unnest(p_words) AS sent(word)) AS sent
            JOIN private.arena_terms AS term ON term.language = p_language
             AND private.flashcard_key(term.language, term.label)
                 = private.flashcard_key(p_language, sent.word)
            GROUP BY sent.word HAVING count(*) = 1
        ) AS found
        JOIN private.arena_concepts AS concept ON concept.id = found.concept_id
        JOIN private.arena_terms AS meaning ON meaning.concept_id = found.concept_id
         AND meaning.language = CASE
             WHEN p_language = 'vi' OR (v_native = 'en' AND p_language <> 'en') THEN 'en' ELSE 'vi' END
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_dictionary_flashcards(TEXT, TEXT, INTEGER),
    public.get_word_examples(TEXT, TEXT[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_dictionary_flashcards(TEXT, TEXT, INTEGER),
    public.get_word_examples(TEXT, TEXT[]) TO authenticated;
