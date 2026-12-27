-- Arena matches no longer take stakes and pay nothing: they are played for fun.
-- The stake column and the old ledger rows stay as history.

-- 1. Give back every stake that is still on the table.
DO $$
DECLARE
    v_id UUID;
BEGIN
    FOR v_id IN SELECT match.id FROM public.solo_arena_matches AS match
        WHERE match.status IN ('waiting', 'in_progress') AND match.bet_amount > 0
        ORDER BY match.id FOR UPDATE
    LOOP
        PERFORM private.lock_arena_players(ARRAY[v_id]);
        PERFORM private.close_arena_match(v_id, 'cancelled', 'closed', NULL);
    END LOOP;
END $$;

DROP TRIGGER IF EXISTS limit_pair_stakes ON public.solo_arena_matches;
DROP FUNCTION private.limit_pair_stakes();

-- 2. Creating and accepting without a stake.
CREATE OR REPLACE FUNCTION public.create_arena_match(p_operation_id uuid, p_guest_id uuid DEFAULT NULL::uuid, p_bet integer DEFAULT 0, p_game text DEFAULT 'quiz'::text, p_language text DEFAULT NULL::text, p_level text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_old UUID;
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

    -- A tab from before stakes were removed may still send one; it is ignored.
    p_bet := 0;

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
        -- Also locks every open match of both, in the order all others use.
        PERFORM private.settle_arena_matches(v_user, p_guest_id);
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match
        WHERE match.mode = 'friend'
          AND (match.status = 'in_progress' AND v_user IN (match.host_user_id, match.guest_user_id)
            OR match.status = 'waiting' AND match.host_user_id = p_guest_id
               AND match.guest_user_id = v_user)
        ORDER BY match.status, match.created_at LIMIT 1;
        IF FOUND THEN
            -- The message stays the same for apps that only know this one.
            RAISE EXCEPTION 'match_already_open' USING ERRCODE = 'P0001',
                DETAIL = CASE WHEN v_match.status = 'in_progress' THEN 'your_turn'
                              ELSE 'invite_received' END,
                HINT = v_match.id::TEXT;
        END IF;
        IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
                   WHERE match.mode = 'friend' AND match.status = 'in_progress'
                     AND p_guest_id IN (match.host_user_id, match.guest_user_id)) THEN
            RAISE EXCEPTION 'friend_busy' USING ERRCODE = 'P0001';
        END IF;
        -- An invitation opens in the middle of the friend's screen.
        IF (SELECT count(*) FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.guest_user_id = p_guest_id
              AND match.accepted_at IS NULL
              AND match.created_at > statement_timestamp() - INTERVAL '10 minutes') >= 6 THEN
            RAISE EXCEPTION 'too_many_challenges' USING ERRCODE = 'P0001';
        END IF;
        PERFORM private.withdraw_arena_invites(v_user);
    END IF;
    INSERT INTO public.solo_arena_matches (
        host_user_id, guest_user_id, bet_amount, mode, game, language, level, status, operation_id,
        created_at, accepted_at, expires_at
    ) VALUES (
        v_user, p_guest_id, p_bet, CASE WHEN v_practice THEN 'practice' ELSE 'friend' END, p_game,
        v_language, v_level,
        CASE WHEN v_practice THEN 'in_progress' ELSE 'waiting' END, p_operation_id,
        statement_timestamp(), CASE WHEN v_practice THEN statement_timestamp() END,
        statement_timestamp() + CASE WHEN v_practice THEN INTERVAL '24 hours'
                                     ELSE INTERVAL '3 minutes' END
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
        PERFORM private.touch_arena(v_match.id, v_user);
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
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
    v_running UUID;
BEGIN
    IF v_user IS NOT NULL THEN
        PERFORM private.settle_arena_matches(v_user);
    END IF;
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.guest_user_id IS DISTINCT FROM v_user OR p_accept IS NULL THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    -- A repeated tap or an expired invite simply reports the current state.
    IF v_match.status = 'waiting' THEN
        IF p_accept THEN
            SELECT match.id INTO v_running FROM public.solo_arena_matches AS match
            WHERE match.mode = 'friend' AND match.status = 'in_progress'
              AND v_user IN (match.host_user_id, match.guest_user_id) LIMIT 1;
            IF FOUND THEN
                RAISE EXCEPTION 'match_already_open' USING ERRCODE = 'P0001',
                    DETAIL = 'your_turn', HINT = v_running::TEXT;
            END IF;
            PERFORM private.withdraw_arena_invites(v_user);
            UPDATE public.solo_arena_matches SET status = 'in_progress',
                accepted_at = statement_timestamp(), matched_at = statement_timestamp(),
                expires_at = statement_timestamp() + INTERVAL '30 minutes'
            WHERE id = p_match_id;
            PERFORM private.touch_arena(p_match_id, v_user);
            PERFORM private.resolve_arena_match(p_match_id);
        ELSE
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'declined', NULL);
        END IF;
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

DROP FUNCTION private.assert_can_stake(UUID);
