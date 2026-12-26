-- A friend match no longer stays open for a day because somebody left it.
-- A player who started and whose question ran out five minutes ago has left:
-- they keep their score, the rest counts zero, and the match settles as usual.

-- Done means every question answered, or left. It is read from the clock, so
-- host_finished_at still means "answered everything" (quests count on that).
-- It never turns back: no question is served or graded once this is true.
CREATE FUNCTION private.arena_done(p_match public.solo_arena_matches, p_user UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
    SELECT CASE WHEN p_user = p_match.host_user_id THEN p_match.host_finished_at
                ELSE p_match.guest_finished_at END IS NOT NULL
        -- At the end of the match everybody who started is done. Keep the five
        -- minutes in step with arenaLeaveMinutes in the app.
        OR p_match.mode = 'friend' AND COALESCE((
            SELECT LEAST(max(GREATEST(turn.deadline_at, turn.answered_at))
                         + INTERVAL '5 minutes', p_match.expires_at) <= statement_timestamp()
            FROM private.arena_turns AS turn
            WHERE turn.match_id = p_match.id AND turn.user_id = p_user
            HAVING count(*) > 0), FALSE);
$function$;

-- Locks go match rows first, then players, each in id order.
CREATE FUNCTION private.lock_arena_players(p_match_ids UUID[])
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    PERFORM 1 FROM public.users AS profile
    WHERE profile.id IN (
        SELECT unnest(ARRAY[match.host_user_id, match.guest_user_id])
        FROM public.solo_arena_matches AS match WHERE match.id = ANY (p_match_ids))
    ORDER BY profile.id FOR UPDATE;
END;
$function$;

-- Caller must hold the match row lock.
CREATE OR REPLACE FUNCTION private.resolve_arena_match(p_match_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
    v_host INTEGER;
    v_guest INTEGER;
    v_host_done BOOLEAN;
    v_guest_done BOOLEAN;
BEGIN
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    IF v_match.status = 'waiting' AND v_match.expires_at <= statement_timestamp() THEN
        PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
    ELSIF v_match.status = 'in_progress' THEN
        v_host_done := private.arena_done(v_match, v_match.host_user_id);
        v_guest_done := v_match.mode = 'friend'
            AND private.arena_done(v_match, v_match.guest_user_id);
        IF v_match.bet_amount > 0 AND (v_match.expires_at <= statement_timestamp()
                                       OR v_host_done AND v_guest_done) THEN
            PERFORM private.lock_arena_players(ARRAY[p_match_id]);
        END IF;
        IF v_host_done AND (v_match.mode = 'practice' OR v_guest_done) THEN
            v_host := private.arena_user_score(p_match_id, v_match.host_user_id);
            v_guest := CASE WHEN v_match.mode = 'practice'
                THEN (SELECT bot.score FROM private.arena_bot_scores AS bot WHERE bot.match_id = p_match_id)
                ELSE private.arena_user_score(p_match_id, v_match.guest_user_id) END;
            PERFORM private.close_arena_match(p_match_id, 'completed', 'finished',
                CASE WHEN v_host > v_guest THEN v_match.host_user_id
                     WHEN v_guest > v_host THEN v_match.guest_user_id END);
        ELSIF v_match.expires_at <= statement_timestamp() THEN
            IF v_host_done THEN
                PERFORM private.close_arena_match(p_match_id, 'completed', 'forfeit', v_match.host_user_id);
            ELSIF v_guest_done THEN
                PERFORM private.close_arena_match(p_match_id, 'completed', 'forfeit', v_match.guest_user_id);
            ELSE
                PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
            END IF;
        END IF;
    END IF;
END;
$function$;

-- Settles what is over for this player, or only between the two when a friend is
-- given. Every row is locked before any coin moves, so settling several matches
-- cannot wait in a circle with another settlement.
CREATE FUNCTION private.settle_arena_matches(p_user UUID, p_friend UUID DEFAULT NULL)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_id UUID;
    v_ids UUID[] := '{}';
BEGIN
    FOR v_id IN SELECT match.id FROM public.solo_arena_matches AS match
        WHERE p_user IN (match.host_user_id, match.guest_user_id)
          AND (p_friend IS NULL OR p_friend IN (match.host_user_id, match.guest_user_id))
          AND match.status IN ('waiting', 'in_progress')
          AND (match.expires_at <= statement_timestamp()
               OR match.mode = 'friend' AND match.status = 'in_progress'
                  AND private.arena_done(match, match.host_user_id)
                  AND private.arena_done(match, match.guest_user_id))
        ORDER BY match.id FOR UPDATE
    LOOP
        v_ids := v_ids || v_id;
    END LOOP;
    IF v_ids = '{}' THEN RETURN; END IF;
    PERFORM private.lock_arena_players(v_ids);
    FOREACH v_id IN ARRAY v_ids LOOP
        PERFORM private.resolve_arena_match(v_id);
    END LOOP;
END;
$function$;

CREATE OR REPLACE FUNCTION public.list_arena_matches()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    -- Settled when either player looks, so no scheduled job is needed.
    PERFORM private.settle_arena_matches(v_user);
    RETURN COALESCE((
        SELECT jsonb_agg(private.arena_match_json(recent, v_user, FALSE)
                         ORDER BY recent.created_at DESC)
        FROM (SELECT match.* FROM public.solo_arena_matches AS match
              WHERE v_user IN (match.host_user_id, match.guest_user_id)
                AND match.operation_id IS NOT NULL
                AND (match.status <> 'cancelled' OR match.mode = 'friend')
              ORDER BY match.created_at DESC LIMIT 50) AS recent
    ), '[]'::JSONB);
END;
$function$;

CREATE OR REPLACE FUNCTION public.respond_arena_match(p_match_id UUID, p_accept BOOLEAN)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_name TEXT;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.guest_user_id IS DISTINCT FROM v_user OR p_accept IS NULL THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    -- A repeated tap or an expired invite simply reports the current state.
    IF v_match.status = 'waiting' THEN
        IF p_accept THEN
            IF v_match.bet_amount > 0 THEN
                PERFORM private.lock_arena_players(ARRAY[p_match_id]);
                PERFORM private.assert_can_stake(v_user);
                PERFORM private.apply_coin_event(v_user, -v_match.bet_amount, 'arena_stake',
                    'arena:' || p_match_id || ':stake', 'Đặt cược Solo Arena');
            END IF;
            UPDATE public.solo_arena_matches SET status = 'in_progress',
                accepted_at = statement_timestamp(), matched_at = statement_timestamp(),
                expires_at = statement_timestamp() + INTERVAL '24 hours'
            WHERE id = p_match_id;
            SELECT profile.display_name INTO v_name FROM public.users AS profile WHERE profile.id = v_user;
            PERFORM private.notify_user(v_match.host_user_id, 'arena', 'Trận đấu bắt đầu!',
                v_name || ' đã nhận lời. Bạn có 24 giờ để hoàn thành.',
                '/solo-arena/' || p_match_id, 'arena-start:' || p_match_id);
        ELSE
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'declined', NULL);
        END IF;
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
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

CREATE OR REPLACE FUNCTION public.next_arena_question(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_position INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.status <> 'in_progress' OR private.arena_done(v_match, v_user) THEN
        RETURN NULL;
    END IF;
    SELECT count(*) + 1 INTO v_position FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.answered_at IS NOT NULL;
    IF v_position > v_match.question_count THEN RETURN NULL; END IF;
    INSERT INTO private.arena_turns (match_id, user_id, position, deadline_at)
    VALUES (p_match_id, v_user, v_position, clock_timestamp()
        + private.arena_seconds(v_match.game) * INTERVAL '1 second')
    ON CONFLICT DO NOTHING;
    RETURN private.arena_turn_json(v_match, v_user, v_position);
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
    SELECT question.correct_index, question.answer_text INTO v_correct, v_answer
    FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;
    IF (v_answer IS NULL AND p_text IS NOT NULL) OR (v_answer IS NOT NULL AND p_choice IS NOT NULL) THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;

    -- Back after leaving: nothing is graded, and the app moves on to the result.
    IF v_turn.answered_at IS NULL AND private.arena_done(v_match, v_user) THEN
        RETURN jsonb_build_object('retry', FALSE, 'is_correct', FALSE,
            'choice', NULL, 'correct_index', v_correct,
            'answer', v_answer, 'timed_out', TRUE, 'points', 0,
            'score', private.arena_user_score(p_match_id, v_user), 'finished', TRUE);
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
           AND v_turn.shield_ready THEN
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
        'finished', p_position = v_match.question_count);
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
       OR p_game NOT IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen')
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

-- A pair can now have more than one running match. Those count as well, so the
-- limit cannot be passed by leaving stakes undecided.
CREATE OR REPLACE FUNCTION private.limit_pair_stakes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF (SELECT count(*) FROM public.solo_arena_matches AS match
        WHERE match.bet_amount > 0
          AND (match.winner_id IS NOT NULL OR match.status = 'in_progress')
          AND match.created_at > statement_timestamp() - INTERVAL '7 days'
          AND (match.host_user_id = NEW.host_user_id AND match.guest_user_id = NEW.guest_user_id
            OR match.host_user_id = NEW.guest_user_id AND match.guest_user_id = NEW.host_user_id)
    ) >= 3 THEN
        RAISE EXCEPTION 'stake_pair_limit' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION
    private.arena_done(public.solo_arena_matches, UUID),
    private.lock_arena_players(UUID[]),
    private.settle_arena_matches(UUID, UUID)
FROM PUBLIC, anon, authenticated;
