-- Two friends on one clock: invitation, room, rounds, leaving, feelings.
-- Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.act_as(p_user UUID) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims',
        json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', p_user::TEXT, true);
$$;
\set a '''aaaaaaaa-5555-4000-8000-000000000001'''
\set b '''bbbbbbbb-5555-4000-8000-000000000002'''
\set c '''cccccccc-5555-4000-8000-000000000003'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@live.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi')) AS v(id, name);
UPDATE public.users SET age = 20 WHERE id IN (:a,:b,:c);
INSERT INTO public.friends (user_id, friend_id, status) VALUES (:a,:b,'accepted'),(:b,:a,'accepted'),
    (:a,:c,'accepted'),(:c,:a,'accepted'),(:b,:c,'accepted'),(:c,:b,'accepted') ON CONFLICT DO NOTHING;
SELECT private.apply_coin_event(id, 1000, 'lesson_reward', 'seed', 'seed') FROM public.users WHERE id IN (:a,:b,:c);

CREATE FUNCTION pg_temp.invite(p_from UUID, p_to UUID, p_bet INT DEFAULT 0, p_game TEXT DEFAULT 'quiz') RETURNS UUID LANGUAGE plpgsql AS $$
BEGIN
    PERFORM pg_temp.act_as(p_from);
    RETURN (public.create_arena_match(gen_random_uuid(), p_to, p_bet, p_game)->>'id')::UUID;
END $$;
-- The error of an invitation, or 'ok'. Leaves nothing behind.
CREATE FUNCTION pg_temp.try_invite(p_from UUID, p_to UUID) RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE v_detail TEXT;
BEGIN
    BEGIN
        PERFORM pg_temp.invite(p_from, p_to);
        RAISE EXCEPTION 'undo';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_detail = PG_EXCEPTION_DETAIL;
        RETURN CASE WHEN SQLERRM = 'undo' THEN 'ok' ELSE concat_ws(' ', SQLERRM, NULLIF(v_detail, '')) END;
    END;
END $$;
CREATE FUNCTION pg_temp.accept(p_user UUID, p_match UUID, p_yes BOOLEAN DEFAULT TRUE) RETURNS JSONB LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); RETURN public.respond_arena_match(p_match, p_yes); END $$;
CREATE FUNCTION pg_temp.live(p_user UUID, p_match UUID) RETURNS JSONB LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); RETURN public.get_arena_live(p_match); END $$;
CREATE FUNCTION pg_temp.invites(p_user UUID) RETURNS JSONB LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); RETURN public.get_arena_invites(); END $$;
CREATE FUNCTION pg_temp.leave(p_user UUID, p_match UUID) RETURNS JSONB LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); RETURN public.leave_arena_match(p_match); END $$;
CREATE FUNCTION pg_temp.emote(p_user UUID, p_match UUID, p_emote TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); PERFORM public.send_arena_emote(p_match, p_emote); RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLERRM; END $$;
CREATE FUNCTION pg_temp.answer(p_user UUID, p_match UUID, p_position INT, p_right BOOLEAN) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE v_q private.arena_questions%ROWTYPE;
BEGIN
    PERFORM pg_temp.act_as(p_user);
    SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = p_position;
    RETURN public.answer_arena_question(p_match, p_position,
        CASE WHEN p_right THEN v_q.correct_index END, CASE WHEN p_right THEN v_q.answer_text END);
END $$;
CREATE FUNCTION pg_temp.fails(p_user UUID, p_sql TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN PERFORM pg_temp.act_as(p_user); EXECUTE p_sql; RETURN 'ok';
EXCEPTION WHEN OTHERS THEN RETURN SQLERRM; END $$;
-- Time passes for this match; p_present players keep asking meanwhile.
CREATE FUNCTION pg_temp.pass(p_match UUID, p_time INTERVAL, p_present UUID[] DEFAULT '{}') RETURNS VOID LANGUAGE sql AS $$
    UPDATE private.arena_rounds SET starts_at = starts_at - p_time WHERE match_id = p_match;
    UPDATE private.arena_turns SET deadline_at = deadline_at - p_time, answered_at = answered_at - p_time WHERE match_id = p_match;
    UPDATE private.arena_presence SET seen_at = seen_at - p_time WHERE match_id = p_match AND user_id <> ALL (p_present);
    UPDATE public.solo_arena_matches SET created_at = created_at - p_time, accepted_at = accepted_at - p_time,
        expires_at = expires_at - p_time, finished_at = finished_at - p_time WHERE id = p_match;
$$;
-- Both answer the round that is open; the next one is on when this returns.
CREATE FUNCTION pg_temp.round(p_match UUID, p_position INT, p_host_right BOOLEAN, p_guest_right BOOLEAN) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE v_m public.solo_arena_matches%ROWTYPE;
BEGIN
    SELECT * INTO v_m FROM public.solo_arena_matches WHERE id = p_match;
    PERFORM pg_temp.answer(v_m.host_user_id, p_match, p_position, p_host_right);
    PERFORM pg_temp.answer(v_m.guest_user_id, p_match, p_position, p_guest_right);
    PERFORM pg_temp.pass(p_match, '4 seconds', ARRAY[v_m.host_user_id, v_m.guest_user_id]);
END $$;
-- Invited, accepted, and question 1 is on.
CREATE FUNCTION pg_temp.duel(p_from UUID, p_to UUID, p_bet INT DEFAULT 0, p_game TEXT DEFAULT 'quiz') RETURNS UUID LANGUAGE plpgsql AS $$
DECLARE v_id UUID := pg_temp.invite(p_from, p_to, p_bet, p_game);
BEGIN
    PERFORM pg_temp.accept(p_to, v_id);
    PERFORM pg_temp.pass(v_id, '5 seconds', ARRAY[p_from, p_to]);
    RETURN v_id;
END $$;
CREATE FUNCTION pg_temp.coins(p_match UUID, p_user UUID) RETURNS BIGINT LANGUAGE sql AS $$
    SELECT COALESCE(sum(amount), 0) FROM public.coin_ledger WHERE user_id = p_user AND source_key LIKE 'arena:' || p_match || ':%';
$$;
CREATE FUNCTION pg_temp.row(p_match UUID) RETURNS public.solo_arena_matches LANGUAGE sql AS $$
    SELECT * FROM public.solo_arena_matches WHERE id = p_match;
$$;

-- The invitation.
CREATE TEMP TABLE m AS SELECT pg_temp.invite(:a, :b) AS id;
SELECT pg_temp.ok((SELECT x->>'phase' = 'waiting' AND (x->>'expires_in_ms')::INT BETWEEN 170000 AND 180000 AND x->'turn' = 'null' FROM m, pg_temp.live(:a, id) x), 'the sender waits in the room for three minutes');
SELECT pg_temp.ok((SELECT jsonb_array_length(x) = 1 AND x->0->'match'->>'id' = id::TEXT AND x->0->'match'->'opponent'->>'name' = 'An' AND x->0->'match'->>'is_host' = 'false' FROM m, pg_temp.invites(:b) x), 'the friend gets it for the middle of the screen');
SELECT pg_temp.ok(pg_temp.invites(:c) = '[]' AND pg_temp.invites(:a) = '[]', 'nobody else does, nor the sender');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id IN (:a,:b) AND type = 'arena'), 'nothing goes to the notification list');
SELECT pg_temp.ok((SELECT pg_temp.fails(:c, format('SELECT public.get_arena_live(%L)', id)) = 'match_not_found' AND pg_temp.fails(:c, format('SELECT public.leave_arena_match(%L)', id)) = 'match_not_found' FROM m), 'a third person can neither look nor end it');
SELECT pg_temp.ok(pg_temp.try_invite(:b, :a) = 'match_already_open invite_received', 'the friend is told that an invitation is already there');
CREATE TEMP TABLE m2 AS SELECT pg_temp.invite(:a, :c) AS id;
SELECT pg_temp.ok((SELECT (pg_temp.row(m.id)).status = 'cancelled' AND (pg_temp.row(m.id)).end_reason = 'withdrawn' FROM m) AND pg_temp.invites(:b) = '[]', 'a new invitation takes back the one before');
SELECT pg_temp.pass(id, '3 minutes 1 second') FROM m2;
SELECT pg_temp.ok(pg_temp.invites(:c) = '[]' AND (SELECT pg_temp.accept(:c, id)->>'end_reason' = 'expired' FROM m2), 'an old invitation is gone and cannot be accepted');
SELECT pg_temp.accept(:c, pg_temp.invite(:a, :c), FALSE);
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.notifications WHERE user_id = :a AND type = 'arena'), 'a refusal is shown in the room, not in the list');
DO $$ BEGIN
    FOR i IN 1..4 LOOP PERFORM pg_temp.invite('aaaaaaaa-5555-4000-8000-000000000001', 'cccccccc-5555-4000-8000-000000000003'); END LOOP;
END $$;
SELECT pg_temp.ok(pg_temp.try_invite(:a, :c) = 'too_many_challenges' AND pg_temp.try_invite(:a, :b) = 'ok', 'six invitations in ten minutes that nobody took are enough for one friend');
SELECT pg_temp.act_as(:a); SELECT private.withdraw_arena_invites(:a);

-- The room.
CREATE TEMP TABLE r AS SELECT pg_temp.invite(:a, :b) AS id;
SELECT pg_temp.pass(id, '20 seconds') FROM r;
SELECT pg_temp.ok((SELECT pg_temp.accept(:b, id)->>'status' = 'in_progress' AND pg_temp.live(:b, id)->>'phase' = 'lobby' FROM r), 'accepting while the sender is away opens the room, not the game');
SELECT pg_temp.ok((SELECT x->>'phase' = 'countdown' AND x->>'position' = '1' AND (x->>'starts_in_ms')::INT BETWEEN 3000 AND 4000 AND x->'turn' = 'null' FROM r, pg_temp.live(:a, id) x), 'the countdown starts when the sender is back');
SELECT pg_temp.ok((SELECT pg_temp.fails(:a, format('SELECT public.answer_arena_question(%L, 1, 0)', id)) = 'turn_closed' AND pg_temp.fails(:a, format('SELECT public.use_arena_skill(%L, 1, ''time'')', id)) = 'turn_closed' FROM r), 'the question cannot be reached before it starts');
SELECT pg_temp.ok((SELECT pg_temp.fails(:a, format('SELECT public.next_arena_question(%L)', id)) = 'update_required' FROM r), 'an old app cannot play alone in a match for two');
SELECT pg_temp.ok(pg_temp.try_invite(:a, :c) LIKE 'match_already_open your_turn%' AND pg_temp.try_invite(:c, :b) = 'friend_busy', 'nobody is invited out of a match');
SELECT pg_temp.pass(id, '5 seconds', ARRAY[:a,:b]::UUID[]) FROM r;
SELECT pg_temp.ok((SELECT xa->>'phase' = 'question' AND xb->>'phase' = 'question' AND xa->'turn'->>'prompt' = xb->'turn'->>'prompt' AND xa->'turn'->'options' = xb->'turn'->'options'
    AND abs((xa->'turn'->>'remaining_ms')::INT - (xb->'turn'->>'remaining_ms')::INT) < 500 FROM r, pg_temp.live(:a, id) xa, pg_temp.live(:b, id) xb), 'both see the same question with the same time left');
SELECT pg_temp.ok((SELECT pg_temp.answer(:a, id, 1, TRUE)->>'is_correct' = 'true' FROM r), 'one answers');
SELECT pg_temp.ok((SELECT xa->>'phase' = 'answered' AND xb->>'phase' = 'question' AND xb->'opponent'->>'answered' = 'true' AND (xb->'opponent'->>'score')::INT > 0 AND xb->'opponent'->'last_correct' = 'null' FROM r, pg_temp.live(:a, id) xa, pg_temp.live(:b, id) xb), 'and waits while the other sees that');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM private.arena_rounds JOIN r ON match_id = id), 'the next question does not start yet');
SELECT pg_temp.answer(:b, id, 1, FALSE) FROM r;
SELECT pg_temp.ok((SELECT xa->>'phase' = 'reveal' AND xb->>'phase' = 'reveal' AND xa->>'position' = '2' AND (xa->>'starts_in_ms')::INT BETWEEN 1500 AND 2400 AND xa->'opponent'->>'last_correct' = 'false' AND xb->'opponent'->>'last_correct' = 'true' FROM r, pg_temp.live(:a, id) xa, pg_temp.live(:b, id) xb), 'the second answer closes the question for both');

-- Time runs out for one of them.
SELECT pg_temp.pass(id, '4 seconds', ARRAY[:a,:b]::UUID[]) FROM r;
SELECT pg_temp.answer(:a, id, 2, TRUE) FROM r; SELECT pg_temp.pass(id, '14 seconds', ARRAY[:a,:b]::UUID[]) FROM r;
SELECT pg_temp.ok((SELECT pg_temp.live(:a, id)->>'phase' = 'answered' FROM r), 'a late answer has two seconds to arrive');
SELECT pg_temp.pass(id, '3 seconds', ARRAY[:a,:b]::UUID[]) FROM r;
SELECT pg_temp.live(:a, id) FROM r;
SELECT pg_temp.ok((SELECT pg_temp.live(:a, id)->>'position' = '3' AND EXISTS (SELECT 1 FROM private.arena_turns WHERE match_id = id AND user_id = :b AND position = 2 AND NOT is_correct AND points = 0 AND answered_at IS NOT NULL) FROM r), 'then the match goes on without it');
SELECT pg_temp.ok((SELECT (pg_temp.answer(:b, id, 2, TRUE)->>'is_correct')::BOOLEAN = FALSE FROM r), 'and an answer after that changes nothing');

-- Played to the end.
SELECT pg_temp.pass(id, '4 seconds', ARRAY[:a,:b]::UUID[]) FROM r;
DO $$ DECLARE v_id UUID := (SELECT id FROM r); BEGIN FOR i IN 3..9 LOOP PERFORM pg_temp.round(v_id, i, i % 2 = 0, FALSE); END LOOP; END $$;
SELECT pg_temp.answer(:a, id, 10, TRUE) FROM r; SELECT pg_temp.pass(id, '5 seconds', ARRAY[:b]::UUID[]) FROM r;
SELECT pg_temp.ok((SELECT pg_temp.live(:b, id)->>'phase' = 'question' FROM r), 'after the last answer of one the other can still think');
SELECT pg_temp.answer(:b, id, 10, TRUE) FROM r;
SELECT pg_temp.ok((SELECT status = 'completed' AND end_reason = 'finished' AND winner_id = :a AND host_score > guest_score AND host_finished_at IS NOT NULL AND guest_finished_at IS NOT NULL FROM r, pg_temp.row(id)), 'the last answer closes the match at once');
SELECT pg_temp.ok((SELECT x->>'phase' = 'over' AND x->'match'->>'outcome' = 'loss' AND x->'match'->>'opponent_score' IS NOT NULL FROM r, pg_temp.live(:b, id) x), 'both get the result');
SELECT pg_temp.ok(pg_temp.try_invite(:a, :b) = 'ok' AND pg_temp.try_invite(:b, :a) = 'ok', 'and either can start a new match right away');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id IN (:a,:b) AND type = 'arena'), 'players who are there need no message about the result');

-- Feelings.
SELECT pg_temp.ok((SELECT pg_temp.emote(:a, id, 'laugh') = 'ok' AND pg_temp.emote(:a, id, 'laugh') = 'ok' AND pg_temp.emote(:b, id, 'cry') = 'ok' FROM r), 'both can send a feeling after the match');
SELECT pg_temp.ok((SELECT x->>'my_emote' = 'cry' AND x->>'my_emotes' = '1' AND x->>'opponent_emote' = 'laugh' AND x->>'opponent_emotes' = '2' AND x->>'can_emote' = 'true' FROM r, LATERAL (SELECT pg_temp.live(:b, id)->'match' AS x) y), 'and each sees what the other sent, also twice');
SELECT pg_temp.ok((SELECT pg_temp.emote(:a, id, 'hello') = 'invalid_emote' AND pg_temp.emote(:a, id, NULL) = 'invalid_emote' AND pg_temp.emote(:c, id, 'laugh') = 'match_not_found' FROM r), 'only the fixed ones, and only the two players');
DO $$ BEGIN FOR i IN 1..40 LOOP PERFORM pg_temp.emote('aaaaaaaa-5555-4000-8000-000000000001', (SELECT id FROM r), 'fire'); END LOOP; END $$;
SELECT pg_temp.ok((SELECT host_emotes = 30 FROM r, pg_temp.row(id)), 'there is a limit');
SELECT pg_temp.pass(id, '11 minutes') FROM r;
SELECT pg_temp.ok((SELECT pg_temp.emote(:b, id, 'good') = 'emote_closed' AND pg_temp.live(:b, id)->'match'->>'can_emote' = 'false' FROM r), 'ten minutes later it is over');

-- Leaving, with coins.
CREATE TEMP TABLE money AS SELECT sum(total_coins) AS total FROM public.users WHERE id IN (:a,:b,:c);
CREATE TEMP TABLE l AS SELECT pg_temp.duel(:a, :b, 50) AS id;
SELECT pg_temp.round(id, 1, TRUE, FALSE) FROM l;
SELECT pg_temp.ok((SELECT x->>'status' = 'completed' AND x->>'end_reason' = 'left' AND x->>'outcome' = 'loss' FROM l, pg_temp.leave(:a, id) x), 'leaving loses the match even with more points');
SELECT pg_temp.ok((SELECT pg_temp.coins(id, :b) = 50 AND pg_temp.coins(id, :a) = -50 FROM l), 'the stake goes to the one who stayed');
SELECT pg_temp.leave(:a, id), pg_temp.leave(:b, id), private.sweep_arena_matches() FROM l;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.coin_ledger, l WHERE source_key = 'arena:' || l.id || ':payout') AND (SELECT sum(total_coins) FROM public.users WHERE id IN (:a,:b,:c)) = (SELECT total FROM money), 'leaving again pays nothing more');
SELECT pg_temp.ok((SELECT host_finished_at IS NULL AND guest_finished_at IS NULL FROM l, pg_temp.row(id)), 'it is no completed match for quests');
CREATE TEMP TABLE e AS SELECT pg_temp.duel(:a, :b, 50) AS id;
SELECT pg_temp.leave(:b, id) FROM e;
SELECT pg_temp.ok((SELECT pg_temp.leave(:b, id)->>'status' = 'cancelled' AND pg_temp.coins(id, :a) = 0 AND pg_temp.coins(id, :b) = 0 FROM e), 'leaving during the first question gives both stakes back');

-- Losing the connection.
CREATE TEMP TABLE g AS SELECT pg_temp.duel(:a, :b, 30) AS id;
SELECT pg_temp.round(id, 1, FALSE, TRUE) FROM g; SELECT pg_temp.pass(id, '25 seconds', ARRAY[:a]::UUID[]) FROM g;
SELECT pg_temp.ok((SELECT pg_temp.live(:a, id)->'match'->>'status' = 'in_progress' FROM g), 'a short break does not end the match');
SELECT pg_temp.pass(id, '6 seconds', ARRAY[:a]::UUID[]) FROM g;
SELECT pg_temp.live(:a, id) FROM g;
SELECT pg_temp.ok((SELECT x->>'phase' = 'over' AND x->'match'->>'end_reason' = 'left' AND x->'match'->>'outcome' = 'win' AND pg_temp.coins(id, :a) = 30 FROM g, pg_temp.live(:a, id) x), 'after thirty seconds the one who is there wins');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications JOIN g ON route = '/solo-arena/' || g.id WHERE user_id = :b) AND NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id = :a AND type = 'arena'), 'only the one who was gone gets a message');

-- Nobody is there any more: no phone has to look for the match to close.
CREATE TEMP TABLE n AS SELECT pg_temp.duel(:a, :b) AS id;
SELECT pg_temp.round(id, 1, TRUE, FALSE) FROM n; SELECT pg_temp.pass(id, '31 seconds') FROM n;
SELECT private.sweep_arena_matches();
SELECT pg_temp.ok((SELECT status = 'completed' AND end_reason = 'left' AND winner_id = :a FROM n, pg_temp.row(id)), 'with both gone the points decide');
CREATE TEMP TABLE w AS SELECT pg_temp.invite(:a, :b, 20) AS id; SELECT pg_temp.pass(id, '3 minutes 1 second') FROM w;
SELECT private.sweep_arena_matches();
SELECT pg_temp.ok((SELECT status = 'cancelled' AND end_reason = 'expired' AND pg_temp.coins(w.id, :a) = 0 FROM w, LATERAL pg_temp.row(w.id)), 'an invitation nobody took is closed and paid back');
CREATE TEMP TABLE s AS SELECT pg_temp.invite(:c, :b, 20) AS id; SELECT pg_temp.pass(id, '20 seconds') FROM s;
SELECT pg_temp.accept(:b, id) FROM s; SELECT pg_temp.pass(id, '61 seconds', ARRAY[:b]::UUID[]) FROM s;
SELECT pg_temp.live(:b, id) FROM s;
SELECT pg_temp.ok((SELECT pg_temp.live(:b, id)->'match'->>'end_reason' = 'no_show' AND pg_temp.coins(id, :c) = 0 AND pg_temp.coins(id, :b) = 0 FROM s), 'a sender who never comes back ends it after a minute');
SELECT pg_temp.act_as(:c);
CREATE TEMP TABLE p AS SELECT (public.create_arena_match(gen_random_uuid())->>'id')::UUID AS id;
SELECT public.next_arena_question(id) FROM p; SELECT pg_temp.pass(id, '9 minutes') FROM p; SELECT private.sweep_arena_matches();
SELECT pg_temp.ok((SELECT status = 'in_progress' FROM p, pg_temp.row(id)), 'practice can be continued for some minutes');
SELECT pg_temp.pass(id, '2 minutes') FROM p; SELECT private.sweep_arena_matches();
SELECT pg_temp.ok((SELECT status = 'cancelled' FROM p, pg_temp.row(id)), 'and is closed after ten');
SELECT pg_temp.act_as(:c); INSERT INTO p SELECT (public.create_arena_match(gen_random_uuid())->>'id')::UUID;
SELECT pg_temp.ok((SELECT bool_or(pg_temp.leave(:c, id)->>'end_reason' = 'left') FROM p) AND public.list_arena_matches() = '[]', 'leaving practice closes it and it is not listed');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.solo_arena_matches WHERE status IN ('waiting','in_progress') AND (host_user_id IN (:a,:b,:c))), 'nothing is left open');

-- Every game can be played for two.
DO $$
DECLARE v_game TEXT; v_id UUID; a UUID := 'bbbbbbbb-5555-4000-8000-000000000002'; b UUID := 'cccccccc-5555-4000-8000-000000000003';
BEGIN
    FOREACH v_game IN ARRAY ARRAY['quiz','pairs','scramble','missing','listen','truefalse'] LOOP
        v_id := pg_temp.duel(a, b, 0, v_game);
        FOR i IN 1..10 LOOP PERFORM pg_temp.round(v_id, i, TRUE, i > 5); END LOOP;
        IF (pg_temp.row(v_id)).end_reason <> 'finished' OR (pg_temp.row(v_id)).winner_id <> a THEN RAISE EXCEPTION 'FAILED: %', v_game; END IF;
    END LOOP;
END $$;

-- Rights.
SELECT pg_temp.ok(bool_and(has_function_privilege('authenticated', f, 'execute') AND NOT has_function_privilege('anon', f, 'execute')), 'only signed-in people reach the new functions')
FROM unnest(ARRAY['public.get_arena_live(uuid)','public.get_arena_invites()','public.leave_arena_match(uuid)','public.send_arena_emote(uuid,text)']) f;
SELECT pg_temp.ok(bool_and(NOT has_function_privilege('authenticated', p.oid, 'execute')), 'no helper can be called')
FROM pg_proc p JOIN pg_namespace n ON n.oid = pronamespace WHERE nspname = 'private' AND proname ~ 'arena|assert_round';
SELECT pg_temp.ok(NOT has_table_privilege('authenticated', 'private.arena_rounds', 'select') AND NOT has_table_privilege('authenticated', 'private.arena_presence', 'select')
    AND NOT has_table_privilege('authenticated', 'public.solo_arena_matches', 'update'), 'nor any table be read or changed');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM cron.job WHERE jobname = 'arena-sweep' AND active), 'the minute job is planned once');
ROLLBACK;
