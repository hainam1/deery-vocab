-- A new arena game, "Đúng hay Sai": one word, one meaning, true or false.
-- It takes the place of "Nối từ" in the app. The server still knows chain, so
-- open matches can be finished and apps from before keep working.
--   Right: 100 and the usual speed bonus. Wrong: minus 100. No answer: 0.
-- With minus 50 a blind guesser beat a player who knows half the words and lets
-- the others pass in one match of three; with minus 100 it is one in five.

ALTER TABLE public.solo_arena_matches
    DROP CONSTRAINT solo_arena_matches_game_check,
    ADD CONSTRAINT solo_arena_matches_game_check
        CHECK (game IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen', 'truefalse'));
-- True or false has two options, 0 for true and 1 for false.
ALTER TABLE private.arena_questions
    ADD COLUMN solution TEXT,
    DROP CONSTRAINT arena_questions_answer_check,
    ADD CONSTRAINT arena_questions_answer_check CHECK (CASE WHEN answer_text IS NULL
        THEN jsonb_array_length(options) = CASE WHEN solution IS NULL THEN 4 ELSE 2 END
             AND correct_index IS NOT NULL
             AND correct_index BETWEEN 0 AND jsonb_array_length(options) - 1
        ELSE correct_index IS NULL AND solution IS NULL END);
COMMENT ON COLUMN private.arena_questions.solution IS
    'True or false only: the real meaning. Never sent before the answer.';

-- Keep in step with ArenaGame.seconds in the app.
CREATE OR REPLACE FUNCTION private.arena_seconds(p_game TEXT)
RETURNS INTEGER LANGUAGE sql IMMUTABLE SET search_path = ''
AS $function$
    SELECT CASE WHEN p_game IN ('pairs', 'scramble') THEN 25
                WHEN p_game = 'truefalse' THEN 8 ELSE 15 END;
$function$;

-- Points can be taken away, but a score never drops below zero.
CREATE OR REPLACE FUNCTION private.arena_user_score(p_match_id UUID, p_user_id UUID)
RETURNS INTEGER
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
    SELECT GREATEST(0, COALESCE(sum(turn.points), 0))::INTEGER FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = p_user_id;
$function$;

CREATE OR REPLACE FUNCTION private.create_arena_questions(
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
    v_truths BOOLEAN[];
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

    IF p_game = 'truefalse' THEN
        -- Four, five or six of ten are true, so the last ones cannot be counted out.
        v_at := p_count / 2 - 1 + floor(random() * 3)::INTEGER;
        SELECT array_agg(place <= v_at ORDER BY random()) INTO v_truths
        FROM generate_series(1, p_count) AS place;
        FOR v_position IN 1..p_count LOOP
            v_step := private.arena_step(p_level, v_position, p_count);
            SELECT word.* INTO STRICT v_word FROM private.arena_bank(p_language, p_native) AS word
            WHERE word.level = v_step AND word.id <> ALL (v_used)
              AND lower(word.label) <> lower(word.meaning)
            ORDER BY random() LIMIT 1;
            v_used := v_used || v_word.id;
            v_answer := v_word.meaning;
            IF NOT v_truths[v_position] THEN
                -- The same kind of word, and never one that could also be right.
                SELECT word.* INTO STRICT v_next FROM private.arena_bank(p_language, p_native) AS word
                WHERE word.pos = v_word.pos AND word.id <> ALL (v_used) AND word.id <> ALL (v_word.near)
                  AND lower(word.meaning) NOT IN (lower(v_word.meaning), lower(v_word.label))
                ORDER BY abs(word.level - v_step), random() LIMIT 1;
                v_used := v_used || v_next.id;
                v_answer := v_next.meaning;
            END IF;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, note, options, correct_index, solution
            ) VALUES (p_match_id, v_position, 'en_vi', v_word.label,
                v_answer, '["true", "false"]', CASE WHEN v_truths[v_position] THEN 0 ELSE 1 END, v_word.meaning);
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
            WHERE item.category = 'skill' AND item.is_active
              -- One of two options taken away would be the answer.
              AND NOT (p_match.game = 'truefalse' AND item.effect_code = 'fifty'))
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
                'is_correct', turn.is_correct, 'points', turn.points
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

CREATE OR REPLACE FUNCTION public.use_arena_skill(
    p_match_id UUID, p_position INTEGER, p_skill TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_turn private.arena_turns%ROWTYPE;
    v_used private.arena_skill_uses%ROWTYPE;
    v_correct INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    SELECT turn.* INTO v_turn FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.position = p_position;
    IF NOT FOUND OR v_match.status <> 'in_progress' THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    IF v_match.game = 'truefalse' AND p_skill = 'fifty' THEN
        RAISE EXCEPTION 'skill_unavailable' USING ERRCODE = 'P0001';
    END IF;
    SELECT used.* INTO v_used FROM private.arena_skill_uses AS used
    WHERE used.match_id = p_match_id AND used.user_id = v_user AND used.skill = p_skill;
    IF FOUND THEN
        -- Retry after a lost response must not spend a second item.
        IF v_used.position = p_position THEN
            RETURN private.arena_turn_json(v_match, v_user, p_position);
        END IF;
        RAISE EXCEPTION 'skill_already_used' USING ERRCODE = 'P0001';
    END IF;
    IF v_turn.answered_at IS NOT NULL OR v_turn.deadline_at < clock_timestamp() THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    IF (SELECT count(*) FROM private.arena_skill_uses AS used
        WHERE used.match_id = p_match_id AND used.user_id = v_user) >= 2 THEN
        RAISE EXCEPTION 'skill_limit' USING ERRCODE = 'P0001';
    END IF;

    UPDATE public.user_pet_inventory AS owned SET quantity = owned.quantity - 1
    FROM public.pet_items AS item
    WHERE owned.user_id = v_user AND owned.item_id = item.id
      AND item.category = 'skill' AND item.effect_code = p_skill AND owned.quantity > 0;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'skill_not_owned' USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO private.arena_skill_uses (match_id, user_id, skill, position)
    VALUES (p_match_id, v_user, p_skill, p_position);

    SELECT question.correct_index INTO v_correct FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;
    UPDATE private.arena_turns SET
        deadline_at = deadline_at + CASE WHEN p_skill = 'time'
            THEN INTERVAL '10 seconds' ELSE INTERVAL '0 seconds' END,
        shield_ready = shield_ready OR p_skill = 'shield',
        doubled = doubled OR p_skill = 'double',
        -- Without options, half of the answer is shown instead.
        hinted = hinted OR (p_skill = 'fifty' AND v_correct IS NULL),
        removed = CASE WHEN p_skill = 'fifty' AND v_correct IS NOT NULL THEN (
            SELECT array_agg(wrong.value) FROM (
                SELECT value FROM generate_series(0, 3) AS value
                WHERE value <> v_correct ORDER BY random() LIMIT 2
            ) AS wrong
        ) ELSE removed END
    WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
    RETURN private.arena_turn_json(v_match, v_user, p_position);
END;
$function$;

-- Both answers NULL means the player ran out of time.
CREATE OR REPLACE FUNCTION public.answer_arena_question(
    p_match_id UUID, p_position INTEGER, p_choice INTEGER DEFAULT NULL,
    p_text TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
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
    -- What only true or false adds to a verdict: the real meaning.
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

CREATE OR REPLACE FUNCTION public.create_arena_match(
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
       OR p_game NOT IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen', 'truefalse')
       OR p_language NOT IN ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
       OR p_level NOT IN ('easy', 'medium', 'hard', 'extreme', 'mix') THEN
        RAISE EXCEPTION 'invalid_match' USING ERRCODE = '22023';
    END IF;

    -- Serialises creation per host. Taken before any row and never by a
    -- settlement, so nothing can wait on it in a circle.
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
        -- Two friends inviting each other at once must see each other.
        PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('arena-pair:'
            || LEAST(v_user, p_guest_id)::TEXT || ':' || GREATEST(v_user, p_guest_id)::TEXT, 0));
        PERFORM private.settle_arena_matches(v_user, p_guest_id);
        -- A match that only waits for the friend does not stop a new one.
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match
        WHERE match.status IN ('waiting', 'in_progress')
          AND ((match.host_user_id = v_user AND match.guest_user_id = p_guest_id)
            OR (match.host_user_id = p_guest_id AND match.guest_user_id = v_user))
          AND NOT private.arena_done(match, v_user)
        ORDER BY match.status, match.created_at LIMIT 1;
        IF FOUND THEN
            -- The message stays the same for apps that only know this one.
            RAISE EXCEPTION 'match_already_open' USING ERRCODE = 'P0001',
                DETAIL = CASE WHEN v_match.status = 'in_progress' THEN 'your_turn'
                              WHEN v_match.host_user_id = v_user THEN 'invite_sent'
                              ELSE 'invite_received' END,
                HINT = v_match.id::TEXT;
        END IF;
        IF (SELECT count(*) FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.status = 'waiting'
              AND match.expires_at > statement_timestamp()) >= 10 THEN
            RAISE EXCEPTION 'too_many_challenges' USING ERRCODE = 'P0001';
        END IF;
    END IF;
    IF p_bet > 0 THEN
        PERFORM private.assert_can_stake(v_user);
        -- Both, because the invitation also refers to the friend's row.
        PERFORM 1 FROM public.users AS profile WHERE profile.id IN (v_user, p_guest_id)
        ORDER BY profile.id FOR UPDATE;
    END IF;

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
        -- Capy knows less than half of the words. In true or false it also guesses,
        -- and pays for it like everybody else.
        SELECT v_match.id, GREATEST(0, sum(CASE
            WHEN random() < CASE WHEN p_game = 'truefalse' THEN 0.7 ELSE 0.6 END
            THEN 100 + floor(random() * 41)::INTEGER
            WHEN p_game = 'truefalse' THEN -100 ELSE 0 END))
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
