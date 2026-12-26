-- Two friends play at the same time. Before, each answered the questions alone
-- within a day, so a match stayed open for as long as one of them did not come.
-- Now an invitation is short, both see the same question on the same clock, and
-- a match ends when it is played, when somebody leaves, or when nobody is there.

-- Changes with every answer and every new question, so both phones hear of it.
ALTER TABLE public.solo_arena_matches
    ADD COLUMN live_version INTEGER NOT NULL DEFAULT 0,
    -- The last feeling each player sent after the match, and how many so far:
    -- the same one twice in a row has to show twice.
    ADD COLUMN host_emote TEXT, ADD COLUMN host_emotes INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN guest_emote TEXT, ADD COLUMN guest_emotes INTEGER NOT NULL DEFAULT 0,
    DROP CONSTRAINT solo_arena_matches_end_reason_check,
    ADD CONSTRAINT solo_arena_matches_end_reason_check CHECK (end_reason IN (
        'finished', 'forfeit', 'declined', 'withdrawn', 'expired', 'replaced',
        'left', 'no_show', 'closed'));

-- One question of a live match, the same moment for both players.
CREATE TABLE private.arena_rounds (
    match_id UUID NOT NULL REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    position INTEGER NOT NULL,
    starts_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (match_id, position)
);
ALTER TABLE private.arena_rounds ENABLE ROW LEVEL SECURITY;

-- When a player last asked for the match. Not a column of the match: that would
-- tell both phones about every question they ask.
CREATE TABLE private.arena_presence (
    match_id UUID NOT NULL REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    seen_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (match_id, user_id)
);
CREATE INDEX idx_arena_presence_user ON private.arena_presence (user_id);
ALTER TABLE private.arena_presence ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.arena_rounds, private.arena_presence FROM PUBLIC, anon, authenticated;

CREATE INDEX idx_arena_open ON public.solo_arena_matches (id)
    WHERE status IN ('waiting', 'in_progress');

CREATE FUNCTION private.touch_arena(p_match_id UUID, p_user UUID)
RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $function$
    INSERT INTO private.arena_presence (match_id, user_id, seen_at)
    VALUES (p_match_id, p_user, clock_timestamp())
    ON CONFLICT (match_id, user_id) DO UPDATE SET seen_at = EXCLUDED.seen_at;
$function$;

CREATE FUNCTION private.arena_seen(p_match_id UUID, p_user UUID, p_within INTERVAL)
RETURNS BOOLEAN
LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = ''
AS $function$
    SELECT EXISTS (SELECT 1 FROM private.arena_presence AS seen
        WHERE seen.match_id = p_match_id AND seen.user_id = p_user
          AND seen.seen_at > clock_timestamp() - p_within);
$function$;

-- A question is a secret until its round starts.
CREATE FUNCTION private.assert_round_open(p_match_id UUID, p_position INTEGER)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM private.arena_rounds AS round
                   WHERE round.match_id = p_match_id AND round.position = p_position
                     AND round.starts_at <= clock_timestamp()) THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
END;
$function$;

-- Nobody can leave and still be "not done" any more: leaving ends the match.
CREATE OR REPLACE FUNCTION private.arena_done(p_match public.solo_arena_matches, p_user UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
    SELECT CASE WHEN p_user = p_match.host_user_id THEN p_match.host_finished_at
                ELSE p_match.guest_finished_at END IS NOT NULL;
$function$;

CREATE OR REPLACE FUNCTION private.close_arena_match(p_match_id uuid, p_status text, p_reason text, p_winner uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
    v_player UUID;
    v_name TEXT;
    v_host_score INTEGER;
    v_guest_score INTEGER;
BEGIN
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    IF v_match.status IN ('completed', 'cancelled') THEN RETURN; END IF;

    v_host_score := private.arena_user_score(p_match_id, v_match.host_user_id);
    v_guest_score := CASE WHEN v_match.mode = 'practice'
        THEN (SELECT bot.score FROM private.arena_bot_scores AS bot WHERE bot.match_id = p_match_id)
        ELSE private.arena_user_score(p_match_id, v_match.guest_user_id) END;

    IF v_match.bet_amount > 0 THEN
        IF p_winner IS NOT NULL THEN
            PERFORM private.apply_coin_event(p_winner, v_match.bet_amount * 2,
                'arena_payout', 'arena:' || p_match_id || ':payout', 'Thắng Solo Arena');
        ELSE
            -- Refund exactly the players who actually paid, in a stable lock order.
            FOR v_player IN
                SELECT event.user_id FROM public.coin_ledger AS event
                WHERE event.source_key = 'arena:' || p_match_id || ':stake'
                  AND event.user_id IN (v_match.host_user_id, v_match.guest_user_id)
                ORDER BY event.user_id
            LOOP
                PERFORM private.apply_coin_event(v_player, v_match.bet_amount,
                    'arena_refund', 'arena:' || p_match_id || ':refund', 'Hoàn cược Solo Arena');
            END LOOP;
        END IF;
    END IF;

    UPDATE public.solo_arena_matches SET
        status = p_status, end_reason = p_reason, winner_id = p_winner,
        host_score = CASE WHEN p_status = 'completed' THEN v_host_score ELSE 0 END,
        guest_score = CASE WHEN p_status = 'completed' THEN COALESCE(v_guest_score, 0) ELSE 0 END,
        finished_at = statement_timestamp()
    WHERE id = p_match_id;

    -- Whoever is in the match sees the result there. Somebody who pressed leave
    -- (seen "never") knows as well.
    IF v_match.mode = 'friend' AND p_status = 'completed' THEN
        FOREACH v_player IN ARRAY ARRAY[v_match.host_user_id, v_match.guest_user_id] LOOP
            CONTINUE WHEN EXISTS (SELECT 1 FROM private.arena_presence AS seen
                WHERE seen.match_id = p_match_id AND seen.user_id = v_player
                  AND (seen.seen_at = '-infinity'
                       OR seen.seen_at > clock_timestamp() - INTERVAL '30 seconds'));
            SELECT profile.display_name INTO v_name FROM public.users AS profile
            WHERE profile.id = CASE WHEN v_player = v_match.host_user_id
                THEN v_match.guest_user_id ELSE v_match.host_user_id END;
            PERFORM private.notify_user(v_player, 'arena',
                CASE WHEN p_winner IS NULL THEN 'Trận Solo hòa'
                     WHEN p_winner = v_player THEN 'Bạn đã thắng Solo!'
                     ELSE 'Trận Solo đã kết thúc' END,
                'Trận với ' || v_name || ' đã có kết quả.',
                '/solo-arena/' || p_match_id, 'arena-result:' || p_match_id);
        END LOOP;
    END IF;
END;
$function$;

-- Caller must hold the match row lock.
CREATE FUNCTION private.open_arena_round(
    p_match public.solo_arena_matches, p_position INTEGER, p_starts_at TIMESTAMPTZ)
RETURNS VOID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
    INSERT INTO private.arena_rounds (match_id, position, starts_at)
    VALUES (p_match.id, p_position, p_starts_at);
    INSERT INTO private.arena_turns (match_id, user_id, position, deadline_at)
    SELECT p_match.id, player, p_position,
           p_starts_at + private.arena_seconds(p_match.game) * INTERVAL '1 second'
    FROM unnest(ARRAY[p_match.host_user_id, p_match.guest_user_id]) AS player;
    UPDATE public.solo_arena_matches SET live_version = live_version + 1
    WHERE id = p_match.id;
END;
$function$;

-- Caller must hold the match row lock. Moves a match as far as the clock says;
-- runs whenever somebody looks, and every minute for matches nobody looks at.
CREATE OR REPLACE FUNCTION private.resolve_arena_match(p_match_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
    v_round private.arena_rounds%ROWTYPE;
    v_now TIMESTAMPTZ := clock_timestamp();
    v_host INTEGER;
    v_guest INTEGER;
    v_host_here BOOLEAN;
    v_guest_here BOOLEAN;
    v_leader UUID;
BEGIN
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    IF v_match.status NOT IN ('waiting', 'in_progress') THEN RETURN; END IF;

    IF v_match.status = 'waiting' THEN
        IF v_match.expires_at <= v_now THEN
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
        END IF;
        RETURN;
    END IF;

    v_host := private.arena_user_score(p_match_id, v_match.host_user_id);
    IF v_match.mode = 'practice' THEN
        IF v_match.host_finished_at IS NOT NULL THEN
            SELECT bot.score INTO v_guest FROM private.arena_bot_scores AS bot
            WHERE bot.match_id = p_match_id;
            PERFORM private.close_arena_match(p_match_id, 'completed', 'finished',
                CASE WHEN v_host > v_guest THEN v_match.host_user_id END);
        ELSIF GREATEST(v_match.created_at, (SELECT max(GREATEST(turn.deadline_at, turn.answered_at))
                FROM private.arena_turns AS turn WHERE turn.match_id = p_match_id))
              + INTERVAL '10 minutes' <= v_now THEN
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
        END IF;
        RETURN;
    END IF;

    SELECT round.* INTO v_round FROM private.arena_rounds AS round
    WHERE round.match_id = p_match_id ORDER BY round.position DESC LIMIT 1;
    IF NOT FOUND THEN
        -- The room: the first question waits until both are really there.
        IF private.arena_seen(p_match_id, v_match.host_user_id, INTERVAL '10 seconds')
           AND private.arena_seen(p_match_id, v_match.guest_user_id, INTERVAL '10 seconds') THEN
            PERFORM private.open_arena_round(v_match, 1, v_now + INTERVAL '4 seconds');
        ELSIF COALESCE(v_match.accepted_at, v_match.created_at) + INTERVAL '1 minute' <= v_now THEN
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'no_show', NULL);
        END IF;
        RETURN;
    END IF;

    -- Whoever has answered the last question may go.
    SELECT private.arena_seen(p_match_id, v_match.host_user_id, INTERVAL '30 seconds')
               OR COALESCE(bool_or(turn.user_id = v_match.host_user_id), FALSE),
           private.arena_seen(p_match_id, v_match.guest_user_id, INTERVAL '30 seconds')
               OR COALESCE(bool_or(turn.user_id = v_match.guest_user_id), FALSE)
    INTO v_host_here, v_guest_here
    FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.position = v_match.question_count
      AND turn.answered_at IS NOT NULL;
    v_guest := private.arena_user_score(p_match_id, v_match.guest_user_id);
    v_leader := CASE WHEN v_host > v_guest THEN v_match.host_user_id
                     WHEN v_guest > v_host THEN v_match.guest_user_id END;

    IF NOT (v_host_here AND v_guest_here) OR v_match.expires_at <= v_now THEN
        IF v_match.bet_amount > 0 THEN
            PERFORM private.lock_arena_players(ARRAY[p_match_id]);
        END IF;
        IF v_round.position = 1 THEN
            -- Nothing was played yet, so nobody wins and stakes go back.
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'no_show', NULL);
        ELSE
            PERFORM private.close_arena_match(p_match_id, 'completed', 'left',
                CASE WHEN v_host_here AND NOT v_guest_here THEN v_match.host_user_id
                     WHEN v_guest_here AND NOT v_host_here THEN v_match.guest_user_id
                     ELSE v_leader END);
        END IF;
        RETURN;
    END IF;

    -- Two seconds of grace for an answer that is still on its way.
    IF v_round.starts_at > v_now OR EXISTS (
        SELECT 1 FROM private.arena_turns AS turn
        WHERE turn.match_id = p_match_id AND turn.position = v_round.position
          AND turn.answered_at IS NULL AND turn.deadline_at + INTERVAL '2 seconds' >= v_now) THEN
        RETURN;
    END IF;
    UPDATE private.arena_turns SET answered_at = v_now, is_correct = FALSE, points = 0
    WHERE match_id = p_match_id AND position = v_round.position AND answered_at IS NULL;
    IF v_round.position < v_match.question_count THEN
        -- Time to read the right answer; a real meaning takes a little longer.
        PERFORM private.open_arena_round(v_match, v_round.position + 1, v_now
            + CASE WHEN v_match.game = 'truefalse' THEN INTERVAL '3.2 seconds'
                   ELSE INTERVAL '2.4 seconds' END);
    ELSE
        IF v_match.bet_amount > 0 THEN
            PERFORM private.lock_arena_players(ARRAY[p_match_id]);
        END IF;
        UPDATE public.solo_arena_matches SET host_finished_at = v_now, guest_finished_at = v_now
        WHERE id = p_match_id;
        PERFORM private.close_arena_match(p_match_id, 'completed', 'finished', v_leader);
    END IF;
END;
$function$;

-- Locks every open match of one or two players and settles what is over. Rows
-- are locked before any coin moves, so two settlements cannot wait in a circle.
CREATE OR REPLACE FUNCTION private.settle_arena_matches(p_user UUID, p_friend UUID DEFAULT NULL)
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
        WHERE (match.host_user_id IN (p_user, p_friend) OR match.guest_user_id IN (p_user, p_friend))
          AND match.status IN ('waiting', 'in_progress')
        ORDER BY match.id FOR UPDATE
    LOOP
        v_ids := v_ids || v_id;
    END LOOP;
    IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
               WHERE match.id = ANY (v_ids) AND match.bet_amount > 0) THEN
        PERFORM private.lock_arena_players(v_ids);
    END IF;
    FOREACH v_id IN ARRAY v_ids LOOP
        PERFORM private.resolve_arena_match(v_id);
    END LOOP;
END;
$function$;

-- For a phone that was switched off: nothing stays open because nobody looks.
CREATE FUNCTION private.sweep_arena_matches()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_id UUID;
    v_ids UUID[] := '{}';
BEGIN
    FOR v_id IN SELECT match.id FROM public.solo_arena_matches AS match
        WHERE match.status IN ('waiting', 'in_progress')
        ORDER BY match.id LIMIT 500 FOR UPDATE SKIP LOCKED
    LOOP
        v_ids := v_ids || v_id;
    END LOOP;
    IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
               WHERE match.id = ANY (v_ids) AND match.bet_amount > 0) THEN
        PERFORM private.lock_arena_players(v_ids);
    END IF;
    FOREACH v_id IN ARRAY v_ids LOOP
        PERFORM private.resolve_arena_match(v_id);
    END LOOP;
    RETURN cardinality(v_ids);
END;
$function$;

-- One waiting room at a time. The caller has locked the open matches of p_user.
CREATE FUNCTION private.withdraw_arena_invites(p_user UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_id UUID;
BEGIN
    FOR v_id IN SELECT match.id FROM public.solo_arena_matches AS match
        WHERE match.host_user_id = p_user AND match.status = 'waiting' ORDER BY match.id
    LOOP
        PERFORM private.close_arena_match(v_id, 'cancelled', 'withdrawn', NULL);
    END LOOP;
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
    IF p_match.mode = 'friend' AND v_done THEN
        v_result := v_result || jsonb_build_object(
            'can_emote', p_match.finished_at > statement_timestamp() - INTERVAL '10 minutes',
            'my_emote', CASE WHEN v_is_host THEN p_match.host_emote ELSE p_match.guest_emote END,
            'my_emotes', CASE WHEN v_is_host THEN p_match.host_emotes ELSE p_match.guest_emotes END,
            'opponent_emote', CASE WHEN v_is_host THEN p_match.guest_emote ELSE p_match.host_emote END,
            'opponent_emotes', CASE WHEN v_is_host THEN p_match.guest_emotes ELSE p_match.host_emotes END);
    END IF;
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

CREATE OR REPLACE FUNCTION public.list_arena_matches()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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
                AND match.status <> 'cancelled'
              ORDER BY match.created_at DESC LIMIT 50) AS recent
    ), '[]'::JSONB);
END;
$function$;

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
        IF p_bet > 0 THEN
            PERFORM private.apply_coin_event(v_user, -p_bet, 'arena_stake',
                'arena:' || v_match.id || ':stake', 'Đặt cược Solo Arena');
        END IF;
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
            IF v_match.bet_amount > 0 THEN
                PERFORM private.lock_arena_players(ARRAY[p_match_id]);
                PERFORM private.assert_can_stake(v_user);
                PERFORM private.apply_coin_event(v_user, -v_match.bet_amount, 'arena_stake',
                    'arena:' || p_match_id || ':stake', 'Đặt cược Solo Arena');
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

CREATE OR REPLACE FUNCTION public.next_arena_question(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_position INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    -- Two friends share one clock now: see get_arena_live.
    IF v_match.mode = 'friend' THEN
        RAISE EXCEPTION 'update_required' USING ERRCODE = 'P0001';
    END IF;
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
    IF v_match.mode = 'friend' THEN
        PERFORM private.touch_arena(p_match_id, v_user);
        PERFORM private.assert_round_open(p_match_id, p_position);
    END IF;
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
        IF v_match.mode = 'friend' THEN
            -- The friend sees at once that this answer is in, and the round
            -- closes when it was the second one.
            UPDATE public.solo_arena_matches SET live_version = live_version + 1
            WHERE id = p_match_id;
            PERFORM private.resolve_arena_match(p_match_id);
        ELSIF p_position = v_match.question_count THEN
            UPDATE public.solo_arena_matches SET host_finished_at = clock_timestamp()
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

CREATE OR REPLACE FUNCTION public.use_arena_skill(p_match_id uuid, p_position integer, p_skill text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_turn private.arena_turns%ROWTYPE;
    v_used private.arena_skill_uses%ROWTYPE;
    v_correct INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.mode = 'friend' THEN
        PERFORM private.touch_arena(p_match_id, v_user);
        PERFORM private.assert_round_open(p_match_id, p_position);
    END IF;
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

-- Everything a phone needs to draw a match between friends. Asking for it is
-- also how the server knows that the player is there.
CREATE FUNCTION public.get_arena_live(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_round private.arena_rounds%ROWTYPE;
    v_opponent UUID;
    v_answered BOOLEAN;
    v_phase TEXT;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.mode <> 'friend' THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    v_opponent := CASE WHEN v_match.host_user_id = v_user
        THEN v_match.guest_user_id ELSE v_match.host_user_id END;
    IF v_match.status IN ('waiting', 'in_progress') THEN
        PERFORM private.touch_arena(p_match_id, v_user);
        -- This may be the second player to enter the room.
        PERFORM private.resolve_arena_match(p_match_id);
        SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
        WHERE match.id = p_match_id;
    END IF;
    SELECT round.* INTO v_round FROM private.arena_rounds AS round
    WHERE round.match_id = p_match_id ORDER BY round.position DESC LIMIT 1;
    v_answered := EXISTS (SELECT 1 FROM private.arena_turns AS turn
        WHERE turn.match_id = p_match_id AND turn.user_id = v_user
          AND turn.position = v_round.position AND turn.answered_at IS NOT NULL);
    v_phase := CASE
        WHEN v_match.status = 'waiting' THEN 'waiting'
        WHEN v_match.status <> 'in_progress' THEN 'over'
        WHEN v_round.position IS NULL THEN 'lobby'
        WHEN v_round.starts_at > clock_timestamp() THEN
            CASE WHEN v_round.position = 1 THEN 'countdown' ELSE 'reveal' END
        WHEN v_answered THEN 'answered'
        ELSE 'question' END;
    RETURN jsonb_build_object(
        'match', private.arena_match_json(v_match, v_user, FALSE),
        'phase', v_phase,
        'position', v_round.position,
        'starts_in_ms', CASE WHEN v_phase IN ('countdown', 'reveal') THEN
            GREATEST(0, ceil(EXTRACT(EPOCH FROM v_round.starts_at - clock_timestamp()) * 1000))::INTEGER END,
        'expires_in_ms', CASE WHEN v_phase = 'waiting' THEN
            GREATEST(0, floor(EXTRACT(EPOCH FROM v_match.expires_at - clock_timestamp()) * 1000))::INTEGER END,
        'turn', CASE WHEN v_phase = 'question'
            THEN private.arena_turn_json(v_match, v_user, v_round.position) END,
        'opponent', jsonb_build_object(
            'score', private.arena_user_score(p_match_id, v_opponent),
            'answered', EXISTS (SELECT 1 FROM private.arena_turns AS turn
                WHERE turn.match_id = p_match_id AND turn.user_id = v_opponent
                  AND turn.position = v_round.position AND turn.answered_at IS NOT NULL),
            -- About the question before: this one may still be open for the viewer.
            'last_correct', (SELECT turn.is_correct FROM private.arena_turns AS turn
                WHERE turn.match_id = p_match_id AND turn.user_id = v_opponent
                  AND turn.position = v_round.position - 1),
            'here', private.arena_seen(p_match_id, v_opponent, INTERVAL '10 seconds')));
END;
$function$;

-- Invitations to show in the middle of the screen. Changes nothing.
CREATE FUNCTION public.get_arena_invites()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
               WHERE v_user IN (match.host_user_id, match.guest_user_id)
                 AND match.mode = 'friend' AND match.status = 'in_progress'
                 AND match.expires_at > statement_timestamp()) THEN
        RETURN '[]'::JSONB;
    END IF;
    RETURN COALESCE((
        SELECT jsonb_agg(jsonb_build_object(
            'match', private.arena_match_json(match, v_user, FALSE),
            'expires_in_ms', floor(EXTRACT(EPOCH FROM match.expires_at - statement_timestamp()) * 1000)::INTEGER)
            ORDER BY match.created_at)
        FROM public.solo_arena_matches AS match
        WHERE match.guest_user_id = v_user AND match.status = 'waiting'
          AND match.expires_at > statement_timestamp()), '[]'::JSONB);
END;
$function$;

-- Leaving closes the match at once. The other one wins if anything was played.
CREATE FUNCTION public.leave_arena_match(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.status = 'waiting' THEN
        PERFORM private.close_arena_match(p_match_id, 'cancelled',
            CASE WHEN v_match.host_user_id = v_user THEN 'withdrawn' ELSE 'declined' END, NULL);
    ELSIF v_match.status = 'in_progress' AND v_match.mode = 'practice' THEN
        PERFORM private.close_arena_match(p_match_id, 'cancelled', 'left', NULL);
    ELSIF v_match.status = 'in_progress' THEN
        INSERT INTO private.arena_presence (match_id, user_id, seen_at)
        VALUES (p_match_id, v_user, '-infinity')
        ON CONFLICT (match_id, user_id) DO UPDATE SET seen_at = EXCLUDED.seen_at;
        IF v_match.bet_amount > 0 THEN
            PERFORM private.lock_arena_players(ARRAY[p_match_id]);
        END IF;
        IF EXISTS (SELECT 1 FROM private.arena_rounds AS round
                   WHERE round.match_id = p_match_id AND round.position > 1) THEN
            PERFORM private.close_arena_match(p_match_id, 'completed', 'left',
                CASE WHEN v_match.host_user_id = v_user
                    THEN v_match.guest_user_id ELSE v_match.host_user_id END);
        ELSE
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'no_show', NULL);
        END IF;
    END IF;
    SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

-- A feeling for the other player once the result is there. A fixed set, so no
-- text can be sent this way.
CREATE FUNCTION public.send_arena_emote(p_match_id UUID, p_emote TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
BEGIN
    IF p_emote IS NULL OR p_emote NOT IN ('laugh', 'love', 'wow', 'cry', 'angry', 'clap', 'fire', 'good') THEN
        RAISE EXCEPTION 'invalid_emote' USING ERRCODE = '22023';
    END IF;
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.mode <> 'friend' OR v_match.status <> 'completed'
       OR v_match.finished_at < statement_timestamp() - INTERVAL '10 minutes' THEN
        RAISE EXCEPTION 'emote_closed' USING ERRCODE = 'P0001';
    END IF;
    -- Past the limit nothing happens: no message is worth it.
    UPDATE public.solo_arena_matches AS match SET
        host_emote = CASE WHEN match.host_user_id = v_user THEN p_emote ELSE match.host_emote END,
        host_emotes = match.host_emotes + (match.host_user_id = v_user)::INTEGER,
        guest_emote = CASE WHEN match.guest_user_id = v_user THEN p_emote ELSE match.guest_emote END,
        guest_emotes = match.guest_emotes + (match.guest_user_id = v_user)::INTEGER,
        live_version = match.live_version + 1
    WHERE match.id = p_match_id
      AND CASE WHEN match.host_user_id = v_user THEN match.host_emotes ELSE match.guest_emotes END < 30
    RETURNING match.* INTO v_match;
    IF NOT FOUND THEN
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

REVOKE ALL ON FUNCTION
    private.touch_arena(UUID, UUID),
    private.arena_seen(UUID, UUID, INTERVAL),
    private.assert_round_open(UUID, INTEGER),
    private.open_arena_round(public.solo_arena_matches, INTEGER, TIMESTAMPTZ),
    private.sweep_arena_matches(),
    private.withdraw_arena_invites(UUID),
    public.get_arena_live(UUID),
    public.get_arena_invites(),
    public.leave_arena_match(UUID),
    public.send_arena_emote(UUID, TEXT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.get_arena_live(UUID),
    public.get_arena_invites(),
    public.leave_arena_match(UUID),
    public.send_arena_emote(UUID, TEXT)
TO authenticated;

-- Close everything that is still open under the old rules. Somebody who has
-- answered every question wins; every other match is called off and stakes go
-- back.
DO $block$
DECLARE
    v_ids UUID[];
    v_match public.solo_arena_matches%ROWTYPE;
BEGIN
    PERFORM 1 FROM public.solo_arena_matches AS match
    WHERE match.status IN ('waiting', 'in_progress') ORDER BY match.id FOR UPDATE;
    SELECT array_agg(match.id ORDER BY match.id) INTO v_ids FROM public.solo_arena_matches AS match
    WHERE match.status IN ('waiting', 'in_progress');
    IF v_ids IS NULL THEN RETURN; END IF;
    PERFORM private.lock_arena_players(v_ids);
    FOR v_match IN SELECT match.* FROM public.solo_arena_matches AS match
        WHERE match.id = ANY (v_ids) ORDER BY match.id
    LOOP
        IF v_match.mode = 'friend' AND v_match.status = 'in_progress'
           AND (v_match.host_finished_at IS NULL) <> (v_match.guest_finished_at IS NULL) THEN
            PERFORM private.close_arena_match(v_match.id, 'completed', 'forfeit',
                CASE WHEN v_match.host_finished_at IS NOT NULL
                    THEN v_match.host_user_id ELSE v_match.guest_user_id END);
        ELSE
            PERFORM private.close_arena_match(v_match.id, 'cancelled', 'closed', NULL);
        END IF;
    END LOOP;
END;
$block$;

-- Invitations are on the screen now. The old lines lead to closed matches.
DELETE FROM public.notifications
WHERE type = 'arena' AND (source_key LIKE 'arena-invite:%' OR source_key LIKE 'arena-start:%');

SELECT cron.schedule('arena-sweep', '* * * * *', 'SELECT private.sweep_arena_matches();');
