-- Players choose the language and the level of a match. Both friends answer the
-- same questions; the guest sees both choices before accepting. The questions
-- come from private.arena_terms instead of the first English-only word list.

ALTER TABLE public.solo_arena_matches
    ADD COLUMN language TEXT NOT NULL DEFAULT 'en' CHECK (language IN (
        'vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')),
    ADD COLUMN level TEXT NOT NULL DEFAULT 'easy' CHECK (level IN (
        'easy', 'medium', 'hard', 'extreme', 'mix'));
ALTER TABLE private.challenge_links
    ADD COLUMN language TEXT NOT NULL DEFAULT 'en',
    ADD COLUMN level TEXT NOT NULL DEFAULT 'easy';

-- What a player studies, for the choices left open by the caller. Thai and
-- Indonesian can be learned in the app but have no word bank: English instead.
CREATE FUNCTION private.arena_player(p_user UUID, OUT language TEXT, OUT native TEXT, OUT level TEXT)
LANGUAGE sql STABLE SET search_path = '' AS $function$
    SELECT COALESCE(max(profile.learning_language_code) FILTER (
               WHERE profile.learning_language_code NOT IN ('th', 'id')), 'en'),
           COALESCE(max(profile.native_language_code), 'vi'),
           CASE max(profile.proficiency_level)
               WHEN 'intermediate' THEN 'medium' WHEN 'advanced' THEN 'hard' ELSE 'easy' END
    FROM public.user_language_profiles AS profile WHERE profile.user_id = p_user;
$function$;

-- Letter games need a language written with separate letters. Keep in step with
-- arenaSpellingLanguages in the app.
CREATE FUNCTION private.arena_game_ready(p_game TEXT, p_language TEXT) RETURNS BOOLEAN
LANGUAGE sql IMMUTABLE SET search_path = '' AS $function$
    SELECT p_game NOT IN ('chain', 'scramble', 'missing')
        OR p_language IN ('en', 'fr', 'de', 'es', 'it', 'pt', 'ru');
$function$;

-- One level, or a match that climbs through all four.
CREATE FUNCTION private.arena_step(p_level TEXT, p_position INTEGER, p_count INTEGER)
RETURNS SMALLINT LANGUAGE sql IMMUTABLE SET search_path = '' AS $function$
    SELECT CASE p_level WHEN 'easy' THEN 1 WHEN 'medium' THEN 2 WHEN 'hard' THEN 3
        WHEN 'extreme' THEN 4
        -- Of ten questions: 1-3 easy, 4-6 medium, 7-8 hard, 9-10 extreme.
        ELSE CASE WHEN p_position <= p_count * 0.3 THEN 1 WHEN p_position <= p_count * 0.6 THEN 2
                  WHEN p_position <= p_count * 0.8 THEN 3 ELSE 4 END
    END::SMALLINT;
$function$;

-- The words of one language with their meaning. Vietnamese is explained in
-- English, everything else in the language the player speaks.
CREATE FUNCTION private.arena_bank(p_language TEXT, p_native TEXT)
RETURNS TABLE (id SMALLINT, pos TEXT, level SMALLINT, label TEXT, spelling TEXT,
    in_chain BOOLEAN, in_mixed_chain BOOLEAN, meaning TEXT, near SMALLINT[], shown TEXT,
    lookalikes TEXT[])
LANGUAGE sql STABLE SET search_path = '' AS $function$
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
    WHERE term.language = p_language;
$function$;

DROP FUNCTION private.create_arena_questions(UUID, INTEGER, TEXT);
DROP FUNCTION private.create_arena_quiz(UUID, INTEGER);

-- Quiz questions for the arena and for challenge links.
CREATE FUNCTION private.arena_quiz(p_count INTEGER, p_language TEXT, p_native TEXT, p_level TEXT)
RETURNS TABLE ("position" INTEGER, direction TEXT, prompt TEXT, options JSONB, correct_index INTEGER)
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $function$
#variable_conflict use_column
DECLARE
    v_word RECORD;
    v_used SMALLINT[] := '{}';
    v_options TEXT[];
    v_answer TEXT;
    v_to_meaning BOOLEAN;
BEGIN
    FOR v_position IN 1..p_count LOOP
        SELECT word.* INTO STRICT v_word FROM private.arena_bank(p_language, p_native) AS word
        WHERE word.level = private.arena_step(p_level, v_position, p_count) AND word.id <> ALL (v_used)
          -- "yoga" means "yoga": a word written like its meaning asks nothing.
          AND lower(word.label) <> lower(word.meaning)
        ORDER BY random() LIMIT 1;
        v_used := v_used || v_word.id;
        v_to_meaning := v_position % 2 = 1;
        v_answer := CASE WHEN v_to_meaning THEN v_word.meaning ELSE v_word.label END;
        -- The same kind of word at the same level, so that grammar gives nothing away.
        SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
            SELECT v_answer AS label
            UNION ALL
            (SELECT CASE WHEN v_to_meaning THEN other.meaning ELSE other.label END
             FROM private.arena_bank(p_language, p_native) AS other
             WHERE other.id <> v_word.id AND other.id <> ALL (v_word.near)
             ORDER BY other.pos <> v_word.pos, other.level <> v_word.level, random() LIMIT 3)
        ) AS choice;
        position := v_position;
        direction := CASE WHEN v_to_meaning THEN 'en_vi' ELSE 'vi_en' END;
        prompt := CASE WHEN v_to_meaning THEN v_word.label ELSE v_word.meaning END;
        options := to_jsonb(v_options);
        correct_index := array_position(v_options, v_answer) - 1;
        RETURN NEXT;
    END LOOP;
END;
$function$;
COMMENT ON FUNCTION private.arena_quiz(INTEGER, TEXT, TEXT, TEXT) IS
    'Direction en_vi asks for the meaning, vi_en for the studied word, in any language.';

CREATE FUNCTION private.create_arena_questions(
    p_match_id UUID, p_count INTEGER, p_game TEXT, p_language TEXT, p_native TEXT, p_level TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_word RECORD;
    v_next RECORD;
    v_used SMALLINT[] := '{}';
    v_options TEXT[];
    v_words TEXT[];
    v_meanings TEXT[];
    v_near SMALLINT[];
    v_answer TEXT;
    v_letter TEXT;
    v_letters TEXT[];
    v_heads TEXT[];
    v_at INTEGER;
    v_step SMALLINT;
BEGIN
    IF p_game = 'quiz' THEN
        INSERT INTO private.arena_questions (match_id, position, direction, prompt, options, correct_index)
        SELECT p_match_id, quiz.position, quiz.direction, quiz.prompt, quiz.options, quiz.correct_index
        FROM private.arena_quiz(p_count, p_language, p_native, p_level) AS quiz;
        RETURN;
    END IF;

    IF p_game = 'chain' THEN
        -- in_chain words never lead to a dead end within their level, and
        -- in_mixed_chain words never do across all levels.
        SELECT word.* INTO STRICT v_word FROM private.arena_bank(p_language, p_native) AS word
        WHERE CASE WHEN p_level = 'mix' THEN word.in_mixed_chain ELSE word.in_chain END
          AND word.level = private.arena_step(p_level, 1, p_count)
        ORDER BY random() LIMIT 1;
        SELECT array_agg(DISTINCT left(word.spelling, 1)) INTO v_letters
        FROM private.arena_terms AS word
        WHERE word.language = p_language AND word.spelling IS NOT NULL;
        v_words := '{}';
        FOR v_position IN 1..p_count LOOP
            v_step := private.arena_step(p_level, v_position, p_count);
            v_words := v_words || v_word.spelling;
            -- Every way to write the letter: after "café" both "eau" and "école" fit.
            v_letter := private.arena_letter(right(v_word.spelling, 1));
            SELECT array_agg(letter.label) INTO v_heads FROM unnest(v_letters) AS letter(label)
            WHERE private.arena_letter(letter.label) = v_letter;
            -- A used word, or another meaning written the same, only returns
            -- when its letter has nothing else left.
            SELECT word.* INTO STRICT v_next FROM private.arena_bank(p_language, p_native) AS word
            WHERE CASE WHEN p_level = 'mix' THEN word.in_mixed_chain
                       ELSE word.in_chain AND word.level = v_step END
              AND word.id <> v_word.id
              AND left(word.spelling, 1) = ANY (v_heads)
            ORDER BY word.spelling = ANY (v_words), word.level <> v_step, random() LIMIT 1;
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_next.shown AS label
                UNION ALL
                -- Grouped: two nouns may share a spelling and differ by article only.
                (SELECT min(word.shown) FROM private.arena_bank(p_language, p_native) AS word
                 WHERE word.spelling IS NOT NULL AND word.spelling <> v_word.spelling
                   AND left(word.spelling, 1) <> ALL (v_heads)
                 GROUP BY word.spelling
                 ORDER BY bool_and(word.level <> v_next.level), random() LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, note, options, correct_index
            ) VALUES (p_match_id, v_position, 'en_vi', v_word.shown, v_word.meaning,
                to_jsonb(v_options), array_position(v_options, v_next.shown) - 1);
            v_word := v_next;
        END LOOP;
        RETURN;
    END IF;

    IF p_game = 'missing' THEN
        -- The letters the language really uses, without rare loanword accents.
        SELECT array_agg(letter.label) INTO v_letters FROM (
            SELECT letters.label
            FROM private.arena_terms AS word
            CROSS JOIN LATERAL regexp_split_to_table(word.spelling, '') AS letters(label)
            WHERE word.language = p_language
            GROUP BY letters.label HAVING count(*) >= 20
        ) AS letter;
    END IF;

    FOR v_position IN 1..p_count LOOP
        v_step := private.arena_step(p_level, v_position, p_count);
        IF p_game = 'pairs' THEN
            v_words := '{}';
            v_meanings := '{}';
            v_near := '{}';
            -- One by one, so that no two of the four can be mixed up.
            FOR v_at IN 1..4 LOOP
                SELECT word.* INTO STRICT v_word FROM private.arena_bank(p_language, p_native) AS word
                WHERE word.level = v_step AND word.id <> ALL (v_used) AND word.id <> ALL (v_near)
                  AND lower(word.label) <> lower(word.meaning)
                ORDER BY random() LIMIT 1;
                v_words := v_words || v_word.label;
                v_meanings := v_meanings || v_word.meaning;
                v_used := v_used || v_word.id;
                v_near := v_near || v_word.near;
            END LOOP;
            SELECT array_agg(shuffled.label ORDER BY random()) INTO v_options
            FROM unnest(v_meanings) AS shuffled(label);
            SELECT string_agg((array_position(v_options, meaning.label) - 1)::TEXT, ''
                              ORDER BY meaning.place) INTO v_answer
            FROM unnest(v_meanings) WITH ORDINALITY AS meaning(label, place);
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, answer_text
            ) VALUES (p_match_id, v_position, 'en_vi', array_to_string(v_words, '|'),
                to_jsonb(v_options), v_answer);
            CONTINUE;
        END IF;

        SELECT word.* INTO STRICT v_word FROM private.arena_bank(p_language, p_native) AS word
        WHERE word.level = v_step AND word.id <> ALL (v_used)
          AND (p_game = 'listen' OR (length(word.spelling) BETWEEN 4 AND 8
               AND lower(word.spelling) <> lower(word.meaning)))
        ORDER BY random() LIMIT 1;
        v_used := v_used || v_word.id;

        IF p_game = 'scramble' THEN
            LOOP
                SELECT array_agg(letter.label ORDER BY random()) INTO v_options
                FROM regexp_split_to_table(v_word.spelling, '') AS letter(label);
                EXIT WHEN array_to_string(v_options, '') <> v_word.spelling;
            END LOOP;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, answer_text
            ) VALUES (p_match_id, v_position, 'vi_en', v_word.meaning,
                to_jsonb(v_options), v_word.spelling);
        ELSIF p_game = 'missing' THEN
            -- A letter inside the word: the last one often only marks gender,
            -- number or case (rojo, roja), and so do the last two of a Russian
            -- adjective. "m_on" may stand for moon or for another word, but not
            -- for both in one match.
            SELECT gap.place INTO STRICT v_at
            FROM generate_series(2, length(v_word.spelling) - 1
                - (p_language = 'ru' AND v_word.pos = 'adj')::INTEGER) AS gap(place)
            ORDER BY EXISTS (SELECT 1 FROM private.arena_questions AS asked
                WHERE asked.match_id = p_match_id
                  AND asked.prompt = overlay(v_word.shown PLACING '_' FROM gap.place FOR 1)), random()
            LIMIT 1;
            v_answer := substr(v_word.spelling, v_at, 1);
            v_letter := private.arena_letter(v_answer);
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_answer AS label
                UNION ALL
                -- Letters that would spell another real word stay out,
                -- and no two options are one letter with different accents.
                (SELECT (array_agg(letter.label ORDER BY random()))[1] FROM unnest(v_letters) AS letter(label)
                 WHERE private.arena_letter(letter.label) <> v_letter
                   AND overlay(v_word.spelling PLACING letter.label FROM v_at FOR 1) <> ALL (v_word.lookalikes)
                 GROUP BY private.arena_letter(letter.label)
                 ORDER BY (private.arena_letter(letter.label) ~ '[aeiouyаеиоуыэюя]')
                    = (v_letter ~ '[aeiouyаеиоуыэюя]') DESC, random()
                 LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, note, options, correct_index
            ) VALUES (p_match_id, v_position, 'vi_en',
                overlay(v_word.shown PLACING '_' FROM v_at FOR 1), v_word.meaning,
                to_jsonb(v_options), array_position(v_options, v_answer) - 1);
        ELSE
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_word.meaning AS label
                UNION ALL
                (SELECT word.meaning FROM private.arena_bank(p_language, p_native) AS word
                 WHERE word.id <> v_word.id AND word.id <> ALL (v_word.near)
                 ORDER BY word.pos <> v_word.pos, word.level <> v_word.level, random() LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, correct_index
            ) VALUES (p_match_id, v_position, 'en_vi', v_word.label,
                to_jsonb(v_options), array_position(v_options, v_word.meaning) - 1);
        END IF;
    END LOOP;
END;
$function$;

-- The live functions, telling the player the language and the level.
CREATE OR REPLACE FUNCTION private.arena_turn_json(p_match solo_arena_matches, p_user uuid, p_position integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT jsonb_build_object(
        'game', p_match.game, 'language', p_match.language,
        'position', question.position, 'total', p_match.question_count,
        'direction', question.direction, 'prompt', question.prompt,
        'note', question.note,
        'letter', CASE WHEN p_match.game = 'chain' THEN private.arena_letter(right(question.prompt, 1)) END,
        'options', question.options, 'removed', to_jsonb(turn.removed),
        'hint', CASE WHEN turn.hinted THEN
            left(question.answer_text, (length(question.answer_text) + 1) / 2) END,
        'shield_ready', turn.shield_ready, 'doubled', turn.doubled,
        'remaining_ms', GREATEST(0, floor(EXTRACT(EPOCH FROM
            (turn.deadline_at - clock_timestamp())) * 1000))::INTEGER,
        'score', private.arena_user_score(p_match.id, p_user),
        'used_skills', COALESCE((SELECT jsonb_agg(used.skill) FROM private.arena_skill_uses AS used
            WHERE used.match_id = p_match.id AND used.user_id = p_user), '[]'::JSONB),
        'skills', (SELECT jsonb_object_agg(item.effect_code, COALESCE(owned.quantity, 0))
            FROM public.pet_items AS item
            LEFT JOIN public.user_pet_inventory AS owned
              ON owned.item_id = item.id AND owned.user_id = p_user
            WHERE item.category = 'skill' AND item.is_active)
    )
    FROM private.arena_questions AS question
    JOIN private.arena_turns AS turn
      ON turn.match_id = question.match_id AND turn.position = question.position
     AND turn.user_id = p_user
    WHERE question.match_id = p_match.id AND question.position = p_position;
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
        'my_finished', CASE WHEN v_is_host THEN p_match.host_finished_at
                            ELSE p_match.guest_finished_at END IS NOT NULL,
        'opponent_finished', CASE WHEN v_is_host THEN p_match.guest_finished_at
                                  ELSE p_match.host_finished_at END IS NOT NULL,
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
                'answer', COALESCE(question.options ->> question.correct_index,
                    private.arena_answer_label(p_match.game, question.options, question.answer_text)),
                'choice', COALESCE(question.options ->> turn.choice,
                    private.arena_answer_label(p_match.game, question.options, turn.answer_text)),
                'is_correct', turn.is_correct, 'points', turn.points
            ) ORDER BY question.position)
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

DROP FUNCTION public.create_arena_match(UUID, UUID, INTEGER, TEXT);
CREATE FUNCTION public.create_arena_match(
    p_operation_id UUID, p_guest_id UUID DEFAULT NULL, p_bet INTEGER DEFAULT 0,
    p_game TEXT DEFAULT 'quiz', p_language TEXT DEFAULT NULL, p_level TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_old UUID;
    v_name TEXT;
    v_practice BOOLEAN := p_guest_id IS NULL;
    v_player RECORD;
    v_language TEXT;
    v_level TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF p_operation_id IS NULL OR p_bet IS NULL OR p_bet NOT BETWEEN 0 AND 200
       OR p_bet % 10 <> 0 OR (v_practice AND p_bet <> 0) OR p_guest_id = v_user
       OR p_game IS NULL
       OR p_game NOT IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen')
       OR p_language NOT IN ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
       OR p_level NOT IN ('easy', 'medium', 'hard', 'extreme', 'mix') THEN
        RAISE EXCEPTION 'invalid_match' USING ERRCODE = '22023';
    END IF;

    -- Serialises creation per host. Match rows are only locked while practising
    -- alone, so this never waits on an opponent's settlement.
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('arena-create:' || v_user::TEXT, 0));
    SELECT match.* INTO v_match FROM public.solo_arena_matches AS match
    WHERE match.host_user_id = v_user AND match.operation_id = p_operation_id;
    IF FOUND THEN
        IF v_match.guest_user_id IS DISTINCT FROM p_guest_id OR v_match.bet_amount <> p_bet
           OR v_match.game <> p_game OR v_match.language <> p_language
           OR v_match.level <> p_level THEN
            RAISE EXCEPTION 'operation_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN private.arena_match_json(v_match, v_user, FALSE);
    END IF;

    SELECT * INTO v_player FROM private.arena_player(v_user);
    -- An app that does not send a language yet keeps its English letter games.
    v_language := COALESCE(p_language, CASE WHEN private.arena_game_ready(p_game, v_player.language)
        THEN v_player.language ELSE 'en' END);
    v_level := COALESCE(p_level, v_player.level);
    IF NOT private.arena_game_ready(p_game, v_language) THEN
        RAISE EXCEPTION 'game_not_in_language' USING ERRCODE = 'P0001';
    END IF;

    IF v_practice THEN
        FOR v_old IN SELECT match.id FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.mode = 'practice'
              AND match.status = 'in_progress' FOR UPDATE
        LOOP
            PERFORM private.close_arena_match(v_old, 'cancelled', 'replaced', NULL);
        END LOOP;
    ELSE
        IF NOT EXISTS (
            SELECT 1 FROM public.friends AS outgoing
            JOIN public.friends AS incoming ON incoming.user_id = outgoing.friend_id
             AND incoming.friend_id = outgoing.user_id AND incoming.status = 'accepted'
            WHERE outgoing.user_id = v_user AND outgoing.friend_id = p_guest_id
              AND outgoing.status = 'accepted'
        ) THEN
            RAISE EXCEPTION 'friend_required' USING ERRCODE = '42501';
        END IF;
        IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
                   WHERE match.status IN ('waiting', 'in_progress')
                     AND match.expires_at > statement_timestamp()
                     AND ((match.host_user_id = v_user AND match.guest_user_id = p_guest_id)
                       OR (match.host_user_id = p_guest_id AND match.guest_user_id = v_user))) THEN
            RAISE EXCEPTION 'match_already_open' USING ERRCODE = 'P0001';
        END IF;
        IF (SELECT count(*) FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.status = 'waiting'
              AND match.expires_at > statement_timestamp()) >= 10 THEN
            RAISE EXCEPTION 'too_many_challenges' USING ERRCODE = 'P0001';
        END IF;
    END IF;
    IF p_bet > 0 THEN PERFORM private.assert_can_stake(v_user); END IF;

    INSERT INTO public.solo_arena_matches (
        host_user_id, guest_user_id, bet_amount, mode, game, language, level, status, operation_id,
        created_at, accepted_at, expires_at
    ) VALUES (
        v_user, p_guest_id, p_bet, CASE WHEN v_practice THEN 'practice' ELSE 'friend' END, p_game,
        v_language, v_level,
        CASE WHEN v_practice THEN 'in_progress' ELSE 'waiting' END, p_operation_id,
        statement_timestamp(), CASE WHEN v_practice THEN statement_timestamp() END,
        statement_timestamp() + INTERVAL '24 hours'
    ) RETURNING * INTO v_match;
    PERFORM private.create_arena_questions(v_match.id, v_match.question_count, p_game,
        v_language, v_player.native, v_level);

    IF v_practice THEN
        INSERT INTO private.arena_bot_scores (match_id, score)
        SELECT v_match.id, sum(CASE WHEN random() < 0.6
            THEN 100 + floor(random() * 41)::INTEGER ELSE 0 END)
        FROM generate_series(1, v_match.question_count);
    ELSE
        IF p_bet > 0 THEN
            PERFORM private.apply_coin_event(v_user, -p_bet, 'arena_stake',
                'arena:' || v_match.id || ':stake', 'Đặt cược Solo Arena');
        END IF;
        SELECT profile.display_name INTO v_name FROM public.users AS profile WHERE profile.id = v_user;
        PERFORM private.notify_user(p_guest_id, 'arena', 'Lời thách đấu mới',
            v_name || ' thách bạn đấu từ vựng'
                || CASE WHEN p_bet > 0 THEN ' với ' || p_bet || ' xu vàng.' ELSE '.' END,
            '/solo-arena', 'arena-invite:' || v_match.id);
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

DROP FUNCTION public.create_challenge_link();
CREATE FUNCTION public.create_challenge_link(p_language TEXT DEFAULT NULL, p_level TEXT DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_day DATE := private.shop_day();
    v_link private.challenge_links;
    v_player RECORD;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_language NOT IN ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
       OR p_level NOT IN ('easy', 'medium', 'hard', 'extreme', 'mix') THEN
        RAISE EXCEPTION 'invalid_match' USING ERRCODE = '22023';
    END IF;
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF (SELECT count(*) FROM private.challenge_links AS link
        WHERE link.host_user_id = v_user AND link.created_day = v_day) >= 10 THEN
        RAISE EXCEPTION 'challenge_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    -- Bounded history without depending on a scheduled job.
    DELETE FROM private.challenge_links AS old
    WHERE old.host_user_id = v_user
      AND old.expires_at < statement_timestamp() - INTERVAL '30 days';

    SELECT * INTO v_player FROM private.arena_player(v_user);
    INSERT INTO private.challenge_links (code, language, level, host_user_id, created_day, expires_at)
    VALUES (left(replace(gen_random_uuid()::TEXT, '-', ''), 10),
            COALESCE(p_language, v_player.language), COALESCE(p_level, v_player.level), v_user, v_day,
            statement_timestamp() + INTERVAL '7 days')
    RETURNING * INTO v_link;

    INSERT INTO private.challenge_questions (challenge_id, position, prompt, options, correct_index)
    SELECT v_link.id, quiz.position, quiz.prompt, quiz.options, quiz.correct_index
    FROM private.arena_quiz(10, v_link.language, v_player.native, v_link.level) AS quiz;
    RETURN private.challenge_link_json(v_link, v_user, NULL);
END;
$function$;

CREATE OR REPLACE FUNCTION private.challenge_link_json(p_link private.challenge_links, p_user uuid, p_attempt_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    WITH played AS (
        SELECT attempt.id, attempt.user_id, attempt.guest_number,
               private.challenge_score(attempt.id) AS score, attempt.started_at
        FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = p_link.id
          AND private.challenge_attempt_over(attempt)
          AND EXISTS (SELECT 1 FROM private.challenge_answers AS answer
                      WHERE answer.attempt_id = attempt.id)
    )
    SELECT jsonb_build_object(
        'code', p_link.code,
        'language', p_link.language,
        'level', p_link.level,
        'seconds', private.challenge_seconds(),
        'questions', 10,
        'expires_at', p_link.expires_at,
        'expired', p_link.expires_at <= statement_timestamp(),
        'is_host', p_user IS NOT DISTINCT FROM p_link.host_user_id,
        -- A visitor without an account does not learn who the account is.
        'host_id', CASE WHEN p_user IS NULL THEN NULL ELSE p_link.host_user_id END,
        'host_name', (SELECT profile.display_name FROM public.users AS profile
                      WHERE profile.id = p_link.host_user_id),
        'host_loadout', private.equipped_loadout(p_link.host_user_id),
        'host_score', (SELECT played.score FROM played
                       WHERE played.user_id = p_link.host_user_id),
        'players', (SELECT count(*) FROM played
                    WHERE played.user_id IS DISTINCT FROM p_link.host_user_id),
        'top', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'name', (SELECT profile.display_name FROM public.users AS profile
                         WHERE profile.id = best.user_id),
                'guest_number', best.guest_number,
                'score', best.score,
                'is_host', best.user_id IS NOT DISTINCT FROM p_link.host_user_id,
                'is_me', best.id IS NOT DISTINCT FROM p_attempt_id
                    OR (p_user IS NOT NULL AND best.user_id IS NOT DISTINCT FROM p_user)
            ) ORDER BY best.score DESC, best.started_at)
            FROM (SELECT * FROM played ORDER BY played.score DESC, played.started_at
                  LIMIT 5) AS best
        ), '[]'::JSONB),
        'rank', (SELECT 1 + count(*) FROM played
                 WHERE played.score > private.challenge_score(mine.id)),
        'attempt', CASE WHEN mine.id IS NULL THEN NULL
                        ELSE private.challenge_attempt_json(mine) END
    )
    FROM (SELECT 1) AS one
    LEFT JOIN private.challenge_attempts AS mine
        ON mine.challenge_id = p_link.id AND (
            (p_user IS NOT NULL AND mine.user_id = p_user)
            OR (mine.id = p_attempt_id AND mine.user_id IS NULL)
        )
    ORDER BY mine.user_id NULLS LAST
    LIMIT 1;
$function$;

DROP TABLE private.arena_words;
-- Without statistics the first matches would take twice as long to build.
ANALYZE private.arena_concepts, private.arena_terms;

REVOKE ALL ON FUNCTION private.arena_player(UUID), private.arena_game_ready(TEXT, TEXT),
    private.arena_step(TEXT, INTEGER, INTEGER), private.arena_bank(TEXT, TEXT),
    private.arena_quiz(INTEGER, TEXT, TEXT, TEXT),
    private.create_arena_questions(UUID, INTEGER, TEXT, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.create_arena_match(UUID, UUID, INTEGER, TEXT, TEXT, TEXT),
    public.create_challenge_link(TEXT, TEXT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_arena_match(UUID, UUID, INTEGER, TEXT, TEXT, TEXT),
    public.create_challenge_link(TEXT, TEXT)
TO authenticated;
