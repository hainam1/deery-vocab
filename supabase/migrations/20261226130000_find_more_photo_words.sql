-- Everyday words that photos find and the word bank did not know.
--
-- 1. Concepts can be for cards only. The matches keep the words they had: their
--    levels, near synonyms and spellings were chosen by hand.
-- 2. Other names of a word ("refrigerator" for "fridge") and plurals ("shoes")
--    lead to its card.
-- The words themselves are in the next migration.

ALTER TABLE private.arena_concepts ADD COLUMN in_games BOOLEAN NOT NULL DEFAULT TRUE;
COMMENT ON COLUMN private.arena_concepts.in_games IS
    'FALSE: only for cards of the learner''s own words, never dealt in a match or a dictionary round.';

-- A name here wins over a word of the bank with the same spelling: "phone" is
-- the verb there, but the thing in a photo.
CREATE TABLE private.word_aliases (
    language TEXT NOT NULL,
    key TEXT NOT NULL CHECK (key <> '' AND key = private.flashcard_key(language, key)),
    concept_id SMALLINT NOT NULL,
    PRIMARY KEY (language, key),
    FOREIGN KEY (language, concept_id) REFERENCES private.arena_terms (language, concept_id) ON DELETE CASCADE
);
ALTER TABLE private.word_aliases ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.word_aliases FROM PUBLIC, anon, authenticated;

CREATE INDEX arena_terms_plural_key_idx
    ON private.arena_terms (language, private.flashcard_key(language, plural)) WHERE plural IS NOT NULL;

CREATE OR REPLACE FUNCTION private.arena_bank(p_language text, p_native text)
 RETURNS TABLE(id smallint, pos text, level smallint, label text, spelling text, in_chain boolean, in_mixed_chain boolean, meaning text, near smallint[], shown text, lookalikes text[])
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT concept.id, concept.pos, concept.level, term.label, term.spelling,
           term.in_chain, term.in_mixed_chain, meaning.label, concept.near,
           -- The spelling as written: German nouns start with a capital.
           CASE WHEN p_language = 'de' AND concept.pos = 'noun'
                THEN upper(left(term.spelling, 1)) || substr(term.spelling, 2) ELSE term.spelling END,
           term.lookalikes
    FROM private.arena_terms AS term
    JOIN private.arena_concepts AS concept ON concept.id = term.concept_id
    JOIN private.arena_terms AS meaning ON meaning.concept_id = term.concept_id
     AND meaning.language = CASE
         WHEN p_language = 'vi' OR (p_native = 'en' AND p_language <> 'en') THEN 'en' ELSE 'vi' END
    WHERE term.language = p_language AND concept.in_games;
$function$;

-- The one meaning of a word, or no row. The first step that knows the word
-- decides: 1 another name, 2 the word itself, 3 its plural. Two meanings in that
-- step are no answer.
CREATE FUNCTION private.word_concept(p_language TEXT, p_word TEXT)
RETURNS TABLE (concept_id SMALLINT, step INTEGER)
LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT min(hit.concept_id), min(hit.step)
    FROM (
        SELECT any_hit.*, min(any_hit.step) OVER () AS first_step
        FROM (
            SELECT alias.concept_id, 1 AS step
            FROM private.word_aliases AS alias
            WHERE alias.language = p_language AND alias.key = private.flashcard_key(p_language, p_word)
            UNION ALL
            SELECT own.concept_id, 2
            FROM private.arena_terms AS own
            WHERE own.language = p_language
              AND private.flashcard_key(own.language, own.label) = private.flashcard_key(p_language, p_word)
              AND (private.flashcard_gender(own.language, own.label)
                   <> private.flashcard_gender(p_language, p_word)) IS NOT TRUE
            UNION ALL
            SELECT many.concept_id, 3
            FROM private.arena_terms AS many
            WHERE many.language = p_language AND many.plural IS NOT NULL
              AND private.flashcard_key(many.language, many.plural) = private.flashcard_key(p_language, p_word)
        ) AS any_hit
    ) AS hit
    WHERE hit.step = hit.first_step
    HAVING count(*) = 1;
$function$;
REVOKE ALL ON FUNCTION private.word_concept(TEXT, TEXT) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_word_examples(p_language text, p_words text[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
            'reading', CASE WHEN found.step = 2 THEN substring(found.label FROM ' \((.*)\)$') END,
            'meaning', meaning.label, 'pos', concept.pos,
            -- Another name has neither the plural nor the sentences of this word.
            'plural', (SELECT term.plural FROM private.arena_terms AS term
                       WHERE term.language = p_language AND term.concept_id = found.concept_id
                         AND found.step <> 1),
            'examples', CASE WHEN found.step = 1 THEN '[]'::JSONB
                        ELSE private.flashcard_examples(p_language, v_native, found.concept_id) END)), '[]'::JSONB)
        FROM (
            SELECT sent.word, hit.concept_id, hit.step, term.label
            FROM (SELECT DISTINCT word FROM unnest(p_words) AS sent(word)) AS sent
            CROSS JOIN LATERAL private.word_concept(p_language, sent.word) AS hit
            JOIN private.arena_terms AS term
              ON term.language = p_language AND term.concept_id = hit.concept_id
        ) AS found
        JOIN private.arena_concepts AS concept ON concept.id = found.concept_id
        JOIN private.arena_terms AS meaning ON meaning.concept_id = found.concept_id
         AND meaning.language = CASE
             WHEN p_language = 'vi' OR (v_native = 'en' AND p_language <> 'en') THEN 'en' ELSE 'vi' END
    );
END;
$function$;
