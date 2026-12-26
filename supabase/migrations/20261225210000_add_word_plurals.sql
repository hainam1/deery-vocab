-- Plurals: the word bank knows the plural of its nouns, "der Stuhl" and "die
-- Stühle". Flashcards get it with the word; the arena shows it once a question
-- is answered, and in the review. Before the answer nothing about it is sent.
-- The plurals follow in the next migration. New keys in the answers only:
-- apps from before ignore them.

ALTER TABLE private.arena_terms ADD COLUMN plural TEXT
    CHECK (plural <> '' AND strpos(plural, '|') = 0);
COMMENT ON COLUMN private.arena_terms.plural IS
    'Nouns only: the plural as shown, with die or les where every noun has it. NULL when there is none or it is not certain. From Wiktionary (CC BY-SA 4.0).';

-- The words an answered question was about, with their plurals: an array of
-- {word, plural}, empty when no plural is known. The letter games keep only the
-- bare word, so there the meaning tells apart two words of one spelling.
CREATE FUNCTION private.arena_plurals(
    p_match public.solo_arena_matches, p_question private.arena_questions)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $function$
    SELECT COALESCE(jsonb_agg(jsonb_build_object('word', regexp_replace(term.label, ' \(.*\)$', ''),
                                                 'plural', term.plural) ORDER BY asked.place), '[]'::JSONB)
    FROM (
        SELECT part.label, NULL::TEXT AS spelling, NULL::TEXT AS meaning, part.place
        FROM unnest(string_to_array(CASE
            WHEN p_match.game IN ('pairs', 'listen', 'truefalse') OR p_question.direction = 'en_vi'
            THEN p_question.prompt ELSE p_question.options ->> p_question.correct_index END, '|'))
            WITH ORDINALITY AS part(label, place)
        WHERE p_match.game IN ('quiz', 'pairs', 'listen', 'truefalse')
        UNION ALL
        SELECT NULL, p_question.answer_text, p_question.prompt, 1 WHERE p_match.game = 'scramble'
        UNION ALL
        SELECT NULL, lower(replace(p_question.prompt, '_', p_question.options ->> p_question.correct_index)),
               p_question.note, 1 WHERE p_match.game = 'missing'
    ) AS asked
    JOIN private.arena_terms AS term
      ON term.language = p_match.language AND term.plural IS NOT NULL
     AND (term.label = asked.label
          OR (term.spelling = asked.spelling AND EXISTS (
              SELECT 1 FROM private.arena_terms AS meaning
              WHERE meaning.concept_id = term.concept_id AND meaning.language IN ('vi', 'en')
                AND meaning.label = asked.meaning)));
$function$;
REVOKE ALL ON FUNCTION private.arena_plurals(public.solo_arena_matches, private.arena_questions)
    FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.answer_arena_question(p_match_id uuid, p_position integer, p_choice integer DEFAULT NULL::integer, p_text text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_turn private.arena_turns%ROWTYPE;
    v_correct INTEGER;
    v_choice INTEGER := p_choice;
    v_answer TEXT;
    v_text TEXT := lower(btrim(p_text));
    v_is_correct BOOLEAN;
    v_points INTEGER := 0;
    v_options INTEGER;
    -- The plural of the word, and in true or false its real meaning.
    v_extra JSONB;
BEGIN
    IF p_choice IS NOT NULL AND p_choice NOT BETWEEN 0 AND 3 OR length(p_text) > 40 THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;
    v_match := private.lock_arena_match(p_match_id, v_user);
    SELECT turn.* INTO v_turn FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.position = p_position;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    SELECT question.correct_index, question.answer_text, jsonb_array_length(question.options),
           CASE WHEN question.solution IS NULL THEN '{}'::JSONB
                ELSE jsonb_build_object('meaning', question.solution) END
           || jsonb_build_object('plurals', private.arena_plurals(v_match, question))
    INTO v_correct, v_answer, v_options, v_extra
    FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;
    IF (v_answer IS NULL AND p_text IS NOT NULL) OR (v_answer IS NOT NULL AND p_choice IS NOT NULL)
       OR (v_answer IS NULL AND p_choice >= v_options) THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;

    -- Back after leaving: nothing is graded, and the app moves on to the result.
    IF v_turn.answered_at IS NULL AND private.arena_done(v_match, v_user) THEN
        RETURN jsonb_build_object('retry', FALSE, 'is_correct', FALSE,
            'choice', NULL, 'correct_index', v_correct,
            'answer', v_answer, 'timed_out', TRUE, 'points', 0,
            'score', private.arena_user_score(p_match_id, v_user), 'finished', TRUE) || v_extra;
    END IF;

    IF v_turn.answered_at IS NULL THEN
        IF v_match.status <> 'in_progress' THEN
            RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
        END IF;
        -- Two seconds of grace cover network travel, never extra bonus points.
        IF v_turn.deadline_at + INTERVAL '2 seconds' < clock_timestamp() THEN
            v_choice := NULL;
            v_text := NULL;
        END IF;
        v_is_correct := COALESCE(CASE WHEN v_answer IS NULL
            THEN v_choice = v_correct ELSE v_text = v_answer END, FALSE);
        IF NOT v_is_correct AND (v_choice IS NOT NULL OR v_text IS NOT NULL)
           AND v_turn.shield_ready AND v_match.game <> 'truefalse' THEN
            UPDATE private.arena_turns SET shield_ready = FALSE,
                removed = CASE WHEN v_choice IS NULL THEN removed
                    ELSE array_append(removed, v_choice) END
            WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
            RETURN jsonb_build_object('retry', TRUE,
                'turn', private.arena_turn_json(v_match, v_user, p_position));
        END IF;
        IF v_is_correct THEN
            -- The bonus covers the first 15 seconds in every game.
            v_points := 100 + LEAST(50, GREATEST(0, floor(50 * (EXTRACT(EPOCH FROM
                (v_turn.deadline_at - clock_timestamp()))
                + 15 - private.arena_seconds(v_match.game)) / 15)::INTEGER));
            IF v_turn.doubled THEN v_points := v_points * 2; END IF;
        -- A second try would give the answer away, so here a shield only takes
        -- the penalty.
        ELSIF v_match.game = 'truefalse' AND v_choice IS NOT NULL AND NOT v_turn.shield_ready THEN
            v_points := -100;
        END IF;
        UPDATE private.arena_turns SET answered_at = clock_timestamp(),
            choice = v_choice, answer_text = v_text, is_correct = v_is_correct, points = v_points
        WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
        IF p_position = v_match.question_count THEN
            UPDATE public.solo_arena_matches SET
                host_finished_at = CASE WHEN host_user_id = v_user
                    THEN clock_timestamp() ELSE host_finished_at END,
                guest_finished_at = CASE WHEN guest_user_id = v_user
                    THEN clock_timestamp() ELSE guest_finished_at END
            WHERE id = p_match_id;
            PERFORM private.resolve_arena_match(p_match_id);
        END IF;
    ELSE
        -- A repeated submission returns the recorded verdict.
        v_is_correct := v_turn.is_correct;
        v_points := v_turn.points;
        v_choice := v_turn.choice;
        v_text := v_turn.answer_text;
    END IF;
    RETURN jsonb_build_object('retry', FALSE, 'is_correct', v_is_correct,
        'choice', v_choice, 'correct_index', v_correct,
        'answer', v_answer, 'timed_out', v_choice IS NULL AND v_text IS NULL, 'points', v_points,
        'score', private.arena_user_score(p_match_id, v_user),
        'finished', p_position = v_match.question_count) || v_extra;
END;
$function$;

CREATE OR REPLACE FUNCTION private.arena_match_json(p_match solo_arena_matches, p_viewer uuid, p_detail boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_is_host BOOLEAN := p_match.host_user_id = p_viewer;
    v_opponent UUID := CASE WHEN p_match.host_user_id = p_viewer
        THEN p_match.guest_user_id ELSE p_match.host_user_id END;
    v_done BOOLEAN := p_match.status = 'completed';
    v_result JSONB;
BEGIN
    v_result := jsonb_build_object(
        'id', p_match.id, 'mode', p_match.mode, 'game', p_match.game,
        'language', p_match.language, 'level', p_match.level, 'status', p_match.status,
        'end_reason', p_match.end_reason, 'is_host', v_is_host,
        'bet', p_match.bet_amount, 'question_count', p_match.question_count,
        'created_at', p_match.created_at, 'expires_at', p_match.expires_at,
        'finished_at', p_match.finished_at,
        'answered', (SELECT count(*) FROM private.arena_turns AS turn
            WHERE turn.match_id = p_match.id AND turn.user_id = p_viewer
              AND turn.answered_at IS NOT NULL),
        'my_score', private.arena_user_score(p_match.id, p_viewer),
        'my_finished', private.arena_done(p_match, p_viewer),
        'opponent_finished', private.arena_done(p_match, v_opponent),
        'opponent_score', CASE WHEN v_done THEN
            CASE WHEN v_is_host THEN p_match.guest_score ELSE p_match.host_score END END,
        'outcome', CASE WHEN NOT v_done THEN NULL
            WHEN p_match.winner_id = p_viewer THEN 'win'
            WHEN p_match.winner_id IS NULL
                 AND p_match.host_score = p_match.guest_score THEN 'draw'
            ELSE 'loss' END,
        'opponent', CASE WHEN p_match.mode = 'practice' THEN
            jsonb_build_object('id', NULL, 'name', 'Capy máy', 'avatar_url', '',
                'loadout', jsonb_build_object('pet', 'pet_capy', 'background', 'bg_meadow',
                                              'face', 'acc_round_glasses'))
        ELSE (SELECT jsonb_build_object('id', profile.id, 'name', profile.display_name,
                'avatar_url', COALESCE(profile.avatar_url, ''),
                'loadout', private.equipped_loadout(profile.id))
              FROM public.users AS profile WHERE profile.id = v_opponent) END
    );
    IF p_detail THEN
        v_result := v_result || jsonb_build_object('review', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'position', question.position, 'prompt', replace(question.prompt, '|', ', '),
                'answer', COALESCE(question.solution, question.options ->> question.correct_index,
                    private.arena_answer_label(p_match.game, question.options, question.answer_text)),
                'choice', COALESCE(question.options ->> turn.choice,
                    private.arena_answer_label(p_match.game, question.options, turn.answer_text)),
                'is_correct', turn.is_correct, 'points', turn.points,
                'plurals', private.arena_plurals(p_match, question)
            ) || CASE WHEN question.solution IS NULL THEN '{}'::JSONB
                      ELSE jsonb_build_object('shown', question.note) END
            ORDER BY question.position)
            FROM private.arena_turns AS turn
            JOIN private.arena_questions AS question
              ON question.match_id = turn.match_id AND question.position = turn.position
            WHERE turn.match_id = p_match.id AND turn.user_id = p_viewer
              AND turn.answered_at IS NOT NULL
        ), '[]'::JSONB));
    END IF;
    RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_dictionary_flashcards(p_language text, p_level text DEFAULT 'easy'::text, p_count integer DEFAULT 10)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
            'plural', (SELECT term.plural FROM private.arena_terms AS term
                       WHERE term.language = p_language AND term.concept_id = card.id),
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

-- The gender a word shows by its article, NULL when it shows none. Scans write
-- "un livre", the word bank "le livre"; "l'eau" does not tell.
CREATE FUNCTION private.flashcard_gender(p_language TEXT, p_word TEXT)
RETURNS TEXT LANGUAGE sql IMMUTABLE SET search_path = '' AS $function$
    SELECT CASE p_language
        WHEN 'de' THEN CASE word.article WHEN 'der' THEN 'm' WHEN 'die' THEN 'f' WHEN 'eine' THEN 'f' WHEN 'das' THEN 'n' END
        WHEN 'fr' THEN CASE word.article WHEN 'le' THEN 'm' WHEN 'un' THEN 'm' WHEN 'la' THEN 'f' WHEN 'une' THEN 'f' END
        WHEN 'es' THEN CASE word.article WHEN 'el' THEN 'm' WHEN 'un' THEN 'm' WHEN 'la' THEN 'f' WHEN 'una' THEN 'f' END
        WHEN 'it' THEN CASE word.article WHEN 'il' THEN 'm' WHEN 'lo' THEN 'm' WHEN 'un' THEN 'm' WHEN 'uno' THEN 'm'
                                         WHEN 'la' THEN 'f' WHEN 'una' THEN 'f' END
        WHEN 'pt' THEN CASE word.article WHEN 'o' THEN 'm' WHEN 'um' THEN 'm' WHEN 'a' THEN 'f' WHEN 'uma' THEN 'f' END
    END
    FROM (SELECT substring(lower(btrim(p_word)) FROM '^(\S+)\s+\S') AS article) AS word;
$function$;
REVOKE ALL ON FUNCTION private.flashcard_gender(TEXT, TEXT) FROM PUBLIC, anon, authenticated;

-- "das Schild" is a sign, "der Schild" a shield: another gender is another word.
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
            'reading', substring(found.label FROM ' \((.*)\)$'),
            'meaning', meaning.label, 'pos', concept.pos,
            'plural', (SELECT term.plural FROM private.arena_terms AS term
                       WHERE term.language = p_language AND term.concept_id = found.concept_id),
            'examples', private.flashcard_examples(p_language, v_native, found.concept_id))), '[]'::JSONB)
        FROM (
            SELECT sent.word, min(term.concept_id) AS concept_id, min(term.label) AS label
            FROM (SELECT DISTINCT word FROM unnest(p_words) AS sent(word)) AS sent
            JOIN private.arena_terms AS term ON term.language = p_language
             AND private.flashcard_key(term.language, term.label)
                 = private.flashcard_key(p_language, sent.word)
             AND (private.flashcard_gender(term.language, term.label)
                  <> private.flashcard_gender(p_language, sent.word)) IS NOT TRUE
            GROUP BY sent.word HAVING count(*) = 1
        ) AS found
        JOIN private.arena_concepts AS concept ON concept.id = found.concept_id
        JOIN private.arena_terms AS meaning ON meaning.concept_id = found.concept_id
         AND meaning.language = CASE
             WHEN p_language = 'vi' OR (v_native = 'en' AND p_language <> 'en') THEN 'en' ELSE 'vi' END
    );
END;
$function$;
