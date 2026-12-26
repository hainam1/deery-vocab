-- Coins, shop, notifications and Solo Arena. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.fails(p_sql TEXT, p_message TEXT, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    BEGIN EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE p_message THEN RETURN 'ok - ' || p_name; END IF;
        RAISE EXCEPTION 'FAILED: % (got: %)', p_name, SQLERRM;
    END;
    RAISE EXCEPTION 'FAILED: % (no error)', p_name;
END $$;
CREATE FUNCTION pg_temp.act_as(p_user UUID) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims',
        json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', p_user::TEXT, true);
$$;
-- Admin helper: plays every question, answering the first p_right correctly.
CREATE FUNCTION pg_temp.play(p_match UUID, p_user UUID, p_right INT) RETURNS INT LANGUAGE plpgsql AS $$
DECLARE v_turn JSONB; v_correct INT; v_last JSONB;
BEGIN
    PERFORM pg_temp.act_as(p_user);
    LOOP
        v_turn := public.next_arena_question(p_match);
        EXIT WHEN v_turn IS NULL;
        SELECT correct_index INTO v_correct FROM private.arena_questions
        WHERE match_id = p_match AND position = (v_turn->>'position')::INT;
        v_last := public.answer_arena_question(p_match, (v_turn->>'position')::INT,
            CASE WHEN (v_turn->>'position')::INT <= p_right THEN v_correct ELSE (v_correct + 1) % 4 END);
    END LOOP;
    RETURN (v_last->>'score')::INT;
END $$;
-- An accepted match between friends, question by question. A plan has one letter
-- per question: r right, w wrong, - no answer. Returns what each was shown.
CREATE FUNCTION pg_temp.both(p_match UUID, p_host TEXT, p_guest TEXT) RETURNS TABLE (who TEXT, turn JSONB, verdict JSONB) LANGUAGE plpgsql AS $$
DECLARE v_m public.solo_arena_matches%ROWTYPE; v_q private.arena_questions%ROWTYPE; v_live JSONB; v_do TEXT; v_time INTERVAL := '5 seconds';
BEGIN
    SELECT * INTO v_m FROM public.solo_arena_matches WHERE id = p_match;
    PERFORM pg_temp.act_as(v_m.host_user_id); PERFORM public.get_arena_live(p_match);
    PERFORM pg_temp.act_as(v_m.guest_user_id); PERFORM public.get_arena_live(p_match);
    FOR i IN 1..length(p_host) LOOP
        UPDATE private.arena_rounds SET starts_at = starts_at - v_time WHERE match_id = p_match;
        UPDATE private.arena_turns SET deadline_at = deadline_at - v_time, answered_at = answered_at - v_time WHERE match_id = p_match;
        SELECT * INTO v_q FROM private.arena_questions WHERE match_id = p_match AND position = i;
        FOREACH who IN ARRAY ARRAY['host','guest'] LOOP
            PERFORM pg_temp.act_as(CASE who WHEN 'host' THEN v_m.host_user_id ELSE v_m.guest_user_id END);
            v_live := public.get_arena_live(p_match); turn := v_live->'turn';
            IF (turn->>'position')::INT IS DISTINCT FROM i THEN RAISE EXCEPTION 'question % is not on: %', i, v_live; END IF;
            IF turn ?| ARRAY['answer','answer_text','correct_index','solution','meaning'] OR turn->'hint' <> 'null'::JSONB
               OR v_q.solution IS NOT NULL AND strpos((turn - 'note')::TEXT, v_q.solution) > 0 THEN
                RAISE EXCEPTION 'answer leaked: %', turn;
            END IF;
            v_do := substr(CASE who WHEN 'host' THEN p_host ELSE p_guest END, i, 1);
            verdict := public.answer_arena_question(p_match, i,
                CASE v_do WHEN 'r' THEN v_q.correct_index WHEN 'w' THEN (v_q.correct_index + 1) % jsonb_array_length(v_q.options) END,
                CASE v_do WHEN 'r' THEN v_q.answer_text WHEN 'w' THEN right(v_q.answer_text, -1) || left(v_q.answer_text, 1) END);
            RETURN NEXT;
        END LOOP;
    END LOOP;
END $$;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO authenticated', pg_my_temp_schema()::regnamespace); END $$;
-- Prices below are the normal ones; deals have their own test.
CREATE OR REPLACE FUNCTION private.shop_deals(p_day DATE) RETURNS TABLE (item_id TEXT, deal_price INTEGER)
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS 'SELECT NULL::TEXT, 0 WHERE FALSE';
\set a '''aaaaaaaa-1111-4000-8000-000000000001'''
\set b '''bbbbbbbb-1111-4000-8000-000000000002'''
\set c '''cccccccc-1111-4000-8000-000000000003'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@economy.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi')) AS v(id, name);
UPDATE public.users SET age = CASE WHEN id = :c THEN 10 ELSE 20 END WHERE id IN (:a,:b,:c);

SELECT pg_temp.ok((SELECT count(*) = 3 AND bool_and(amount = 100 AND balance_after = 100)
    FROM public.coin_ledger WHERE user_id IN (:a,:b,:c) AND kind = 'opening'),
    'each new account has exactly one opening event');
SELECT private.apply_coin_event(id, 1000, 'lesson_reward', 'seed', 'seed') FROM public.users WHERE id IN (:a,:b,:c);
SELECT private.apply_coin_event(:a, 1000, 'lesson_reward', 'seed', 'seed');
SELECT pg_temp.ok((SELECT total_coins FROM public.users WHERE id = :a) = 1100, 'repeating a coin source changes nothing');
SELECT pg_temp.fails($$SELECT private.apply_coin_event('aaaaaaaa-1111-4000-8000-000000000001', 5, 'lesson_reward', 'seed', 'x')$$,
    'coin_event_conflict', 'same source with another amount is rejected');
SELECT pg_temp.fails($$SELECT private.apply_coin_event('aaaaaaaa-1111-4000-8000-000000000001', 2147483647, 'adjustment', 'big', 'x')$$,
    'coin_balance_limit', 'integer overflow is rejected');
SELECT pg_temp.fails($$UPDATE public.coin_ledger SET amount = 1$$, '%immutable%', 'ledger rows cannot be edited');

-- Shop
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(jsonb_array_length(public.get_shop_state()->'items') = 243
    AND public.get_shop_state()->'loadout'->>'pet' = 'pet_capy', 'catalog and starter loadout load');
SELECT pg_temp.ok((public.purchase_shop_item('00000000-0000-4000-8000-0000000000a1','pet_miu',500)->>'balance')::INT = 600, 'purchase debits the server price');
SELECT pg_temp.ok((public.purchase_shop_item('00000000-0000-4000-8000-0000000000a1','pet_miu',500)->>'balance')::INT = 600, 'retrying an operation charges once');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item('00000000-0000-4000-8000-0000000000a1','acc_bow_tie',140)$$, 'operation_conflict', 'an operation cannot be reused for another item');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(),'pet_miu',500)$$, 'already_owned', 'unique items cannot be bought twice');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(),'acc_bow_tie',1)$$, 'price_changed', 'client price is never trusted');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(),'pet_ryu',2500)$$, 'insufficient_coins', 'short balance is rejected');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(),'pet_capy',0)$$, 'item_unavailable', 'starter items are not sold');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(),'skill_time',30,0)$$, 'invalid_purchase', 'zero quantity is rejected');
SELECT pg_temp.ok((SELECT total_coins FROM public.users) = 600 AND (SELECT count(*) FROM public.shop_purchases) = 1
    AND (SELECT count(*) FROM public.user_pet_inventory) = 1, 'failed purchases leave no partial state');
SELECT pg_temp.ok(public.equip_shop_item('pet_miu', true)->'loadout'->>'pet' = 'pet_miu', 'owned pet equips');
SELECT pg_temp.ok(public.equip_shop_item('pet_capy', true)->'loadout'->>'pet' = 'pet_capy', 'starter pet can be restored');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('acc_crown', true)$$, 'item_not_owned', 'unowned items cannot be equipped');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('pet_miu', false)$$, 'slot_required', 'a pet can only be swapped');
SELECT public.purchase_shop_item(gen_random_uuid(),'acc_bow_tie',140), public.purchase_shop_item(gen_random_uuid(),'acc_scarf',180);
SELECT public.equip_shop_item('acc_bow_tie', true), public.equip_shop_item('acc_scarf', true);
SELECT pg_temp.ok((SELECT count(*) FROM public.user_pet_inventory WHERE is_equipped AND slot = 'neck') = 1, 'one accessory per slot');
SELECT public.purchase_shop_item(gen_random_uuid(),'skill_fifty',40,2), public.purchase_shop_item(gen_random_uuid(),'skill_shield',60), public.purchase_shop_item(gen_random_uuid(),'skill_time',30);
SELECT pg_temp.fails($$INSERT INTO public.user_pet_inventory(user_id,item_id) VALUES (auth.uid(),'pet_ryu')$$, 'permission denied%', 'client cannot grant itself an item');
SELECT pg_temp.fails($$UPDATE public.user_pet_inventory SET quantity = 99$$, 'permission denied%', 'client cannot change quantity');
SELECT pg_temp.fails($$INSERT INTO public.shop_purchases(user_id,item_id,amount,payment_method,transaction_id) VALUES (auth.uid(),'pet_ryu',0,'x','x')$$, 'permission denied%', 'client cannot forge a receipt');
SELECT pg_temp.fails($$DELETE FROM public.coin_ledger$$, 'permission denied%', 'client cannot delete wallet history');
SELECT pg_temp.fails($$INSERT INTO public.notifications(user_id,title,body) VALUES (auth.uid(),'x','x')$$, 'permission denied%', 'client cannot forge a notification');
SELECT pg_temp.fails($$SELECT private.apply_coin_event(auth.uid(), 5, 'adjustment', 'x', 'x')$$, 'permission denied%', 'wallet writer is not callable by clients');
SELECT pg_temp.fails($$INSERT INTO public.solo_arena_matches(host_user_id,bet_amount) VALUES (auth.uid(),0)$$, 'permission denied%', 'client cannot insert a match');
SELECT pg_temp.fails($$SELECT * FROM private.arena_questions$$, 'permission denied%', 'client cannot read the answer key');
RESET ROLE;
SELECT pg_temp.ok((SELECT bool_and(NOT has_function_privilege('anon', p.oid, 'EXECUTE')) FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace AND p.proname IN ('get_shop_state','purchase_shop_item','equip_shop_item',
    'create_arena_match','respond_arena_match','cancel_arena_match','list_arena_matches','get_arena_match','next_arena_question','use_arena_skill','answer_arena_question','get_arena_live','get_arena_invites','leave_arena_match','send_arena_emote')),
    'signed-out callers have no economy access');

-- Practice match and skills
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
CREATE TEMP TABLE practice AS SELECT (public.create_arena_match('00000000-0000-4000-8000-0000000000b1')->>'id')::UUID AS id;
RESET ROLE; GRANT SELECT ON practice TO authenticated; SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((public.create_arena_match('00000000-0000-4000-8000-0000000000b1')->>'id')::UUID = (SELECT id FROM practice), 'creating a match is idempotent');
SELECT pg_temp.ok((SELECT NOT (q ? 'correct_index') AND jsonb_array_length(q->'options') = 4 AND (q->>'remaining_ms')::INT BETWEEN 14000 AND 15000
    FROM (SELECT public.next_arena_question((SELECT id FROM practice)) AS q) s), 'question hides the answer and starts a 15 second clock');
SELECT pg_temp.ok(jsonb_array_length(public.use_arena_skill((SELECT id FROM practice),1,'fifty')->'removed') = 2, 'fifty removes two options');
SELECT pg_temp.ok((public.use_arena_skill((SELECT id FROM practice),1,'fifty')->'skills'->>'fifty')::INT = 1, 'a retried skill is spent once');
SELECT pg_temp.ok((public.use_arena_skill((SELECT id FROM practice),1,'shield')->>'shield_ready')::BOOLEAN, 'shield arms');
SELECT pg_temp.fails($$SELECT public.use_arena_skill((SELECT id FROM practice),1,'time')$$, 'skill_limit', 'two skills per match');
SELECT pg_temp.fails($$SELECT public.use_arena_skill((SELECT id FROM practice),1,'double')$$, 'skill_limit', 'limit is checked before inventory');
RESET ROLE;
SELECT pg_temp.ok((SELECT bool_and(NOT q.correct_index = ANY(t.removed)) FROM private.arena_turns t JOIN private.arena_questions q USING (match_id, position)
    WHERE match_id = (SELECT id FROM practice)), 'fifty never removes the right answer');
SELECT pg_temp.ok((SELECT (public.answer_arena_question(match_id, 1, (correct_index + 1) % 4)->>'retry')::BOOLEAN FROM private.arena_questions
    WHERE match_id = (SELECT id FROM practice) AND position = 1), 'shield gives one retry');
UPDATE private.arena_turns SET deadline_at = clock_timestamp() - INTERVAL '3 seconds' WHERE match_id = (SELECT id FROM practice);
SELECT pg_temp.ok((SELECT r->>'is_correct' = 'false' AND r->>'points' = '0' AND r->'choice' = 'null'::JSONB FROM
    (SELECT public.answer_arena_question(match_id, 1, correct_index) AS r FROM private.arena_questions WHERE match_id = (SELECT id FROM practice) AND position = 1) s),
    'a late correct answer scores nothing');
SELECT pg_temp.ok((SELECT (public.answer_arena_question(match_id, 1, correct_index)->>'is_correct') = 'false' FROM private.arena_questions
    WHERE match_id = (SELECT id FROM practice) AND position = 1), 'an answer cannot be resubmitted');
SELECT pg_temp.fails($$SELECT public.answer_arena_question((SELECT id FROM practice), 5, 0)$$, 'turn_closed', 'unserved questions cannot be answered');
-- BETWEEN would evaluate the volatile helper twice, so bind it first.
SELECT pg_temp.ok((SELECT played.score BETWEEN 900 AND 1350 FROM (SELECT pg_temp.play((SELECT id FROM practice), :a, 10) AS score OFFSET 0) AS played), 'nine right answers score within range');
SELECT pg_temp.ok((SELECT status = 'completed' AND host_score > 0 FROM public.solo_arena_matches WHERE id = (SELECT id FROM practice)), 'practice completes');
SELECT pg_temp.ok((SELECT jsonb_array_length(public.get_arena_match((SELECT id FROM practice))->'review')) = 10, 'review lists every question');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.coin_ledger WHERE user_id = :a AND kind LIKE 'arena%'), 'practice never moves coins');

-- Friend matches
SELECT pg_temp.act_as(:a);
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'bbbbbbbb-1111-4000-8000-000000000002',50)$$, 'friend_required', 'only accepted friends can be challenged');
INSERT INTO public.friends(user_id,friend_id,status) VALUES (:a,:b,'pending');
SELECT pg_temp.ok((SELECT count(*) FROM public.notifications WHERE user_id = :b AND type = 'friend') = 1, 'friend request notifies the recipient');
UPDATE public.friends SET status = 'accepted' WHERE user_id = :a AND friend_id = :b;
INSERT INTO public.friends(user_id,friend_id,status) VALUES (:b,:a,'accepted'),(:a,:c,'accepted'),(:c,:a,'accepted');
SELECT pg_temp.ok((SELECT count(*) FROM public.notifications WHERE user_id = :a AND type = 'friend') = 1, 'acceptance notifies the requester once');
CREATE TEMP TABLE money AS SELECT sum(total_coins) AS total FROM public.users WHERE id IN (:a,:b,:c);
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'bbbbbbbb-1111-4000-8000-000000000002',55)$$, 'invalid_match', 'stakes use steps of ten');
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'bbbbbbbb-1111-4000-8000-000000000002',210)$$, 'invalid_match', 'stakes are capped');
CREATE TEMP TABLE duel AS SELECT (public.create_arena_match(gen_random_uuid(),:b,50)->>'id')::UUID AS id;
SELECT pg_temp.act_as(:c);
SELECT pg_temp.fails($$SELECT public.get_arena_match((SELECT id FROM duel))$$, 'match_not_found', 'outsiders cannot open a match');
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok(public.respond_arena_match((SELECT id FROM duel), true)->>'status' = 'in_progress'
    AND public.respond_arena_match((SELECT id FROM duel), true)->>'status' = 'in_progress', 'accepting twice stakes once');
SELECT pg_temp.ok((SELECT count(*) FROM public.coin_ledger WHERE source_key = 'arena:' || (SELECT id FROM duel) || ':stake') = 2, 'both players paid one stake');
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'aaaaaaaa-1111-4000-8000-000000000001',0)$$, 'match_already_open', 'one running match at a time');
SELECT count(*) FROM pg_temp.both((SELECT id FROM duel), 'rrrrrrrrww', 'rrrwwwwwww');
SELECT pg_temp.ok((SELECT status = 'completed' AND winner_id = :a AND host_score > guest_score FROM public.solo_arena_matches WHERE id = (SELECT id FROM duel)), 'higher score wins');
SELECT pg_temp.ok((SELECT sum(amount) FROM public.coin_ledger WHERE user_id = :a AND kind LIKE 'arena%') = 50
    AND (SELECT sum(amount) FROM public.coin_ledger WHERE user_id = :b AND kind LIKE 'arena%') = -50, 'winner gains exactly what the loser staked');
DO $$ BEGIN PERFORM private.resolve_arena_match((SELECT id FROM duel)); PERFORM private.close_arena_match((SELECT id FROM duel),'completed','finished',(SELECT winner_id FROM public.solo_arena_matches WHERE id=(SELECT id FROM duel))); END $$;
SELECT pg_temp.ok((SELECT sum(total_coins) FROM public.users WHERE id IN (:a,:b,:c)) = (SELECT total FROM money), 'settling again pays nothing extra');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok((SELECT period_yuzu FROM public.list_period_yuzu_leaderboard('day') WHERE user_id = :a) = 50
    AND (SELECT period_yuzu FROM public.list_period_yuzu_leaderboard('day') WHERE user_id = :b) = 0, 'period ranking includes arena results without going negative');

-- Draw, decline, withdrawal, expiry, forfeit
CREATE TEMP TABLE m2 AS SELECT (public.create_arena_match(gen_random_uuid(),:b,20)->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b); SELECT public.respond_arena_match((SELECT id FROM m2), true);
SELECT count(*) FROM pg_temp.both((SELECT id FROM m2), 'wwwwwwwwww', '----------');
SELECT pg_temp.ok((SELECT status = 'completed' AND winner_id IS NULL FROM public.solo_arena_matches WHERE id = (SELECT id FROM m2))
    AND (SELECT sum(total_coins) FROM public.users WHERE id IN (:a,:b,:c)) = (SELECT total FROM money)
    AND (SELECT count(*) FROM public.coin_ledger WHERE source_key = 'arena:' || (SELECT id FROM m2) || ':refund') = 2, 'a draw refunds both');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE m3 AS SELECT (public.create_arena_match(gen_random_uuid(),:b,30)->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b); SELECT public.respond_arena_match((SELECT id FROM m3), false);
SELECT pg_temp.ok((SELECT count(*) FROM public.coin_ledger WHERE source_key = 'arena:' || (SELECT id FROM m3) || ':refund') = 1, 'declining refunds only the host');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE m4 AS SELECT (public.create_arena_match(gen_random_uuid(),:b,30)->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b);
SELECT pg_temp.fails($$SELECT public.cancel_arena_match((SELECT id FROM m4))$$, 'match_not_found', 'a guest cannot withdraw the challenge');
UPDATE public.solo_arena_matches SET expires_at = now() - INTERVAL '1 minute' WHERE id = (SELECT id FROM m4);
SELECT public.list_arena_matches(), public.list_arena_matches();
SELECT pg_temp.ok((SELECT end_reason = 'expired' FROM public.solo_arena_matches WHERE id = (SELECT id FROM m4))
    AND (SELECT sum(total_coins) FROM public.users WHERE id IN (:a,:b,:c)) = (SELECT total FROM money), 'an expired invite refunds once');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE m5 AS SELECT (public.create_arena_match(gen_random_uuid(),:b,40)->>'id')::UUID AS id;
SELECT pg_temp.act_as(:b); SELECT public.respond_arena_match((SELECT id FROM m5), true);
SELECT pg_temp.fails($$SELECT public.cancel_arena_match((SELECT id FROM m5))$$, 'match_not_found', 'guest cannot cancel a running match');
SELECT count(*) FROM pg_temp.both((SELECT id FROM m5), '--', 'r-');
UPDATE public.solo_arena_matches SET expires_at = now() - INTERVAL '1 minute' WHERE id = (SELECT id FROM m5);
SELECT public.list_arena_matches();
SELECT pg_temp.ok((SELECT end_reason = 'left' AND winner_id = :b FROM public.solo_arena_matches WHERE id = (SELECT id FROM m5)), 'a match that runs out of time is decided by the points');
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE m6 AS SELECT (public.create_arena_match(gen_random_uuid(),:b,10)->>'id')::UUID AS id;
SELECT pg_temp.ok(public.cancel_arena_match((SELECT id FROM m6))->>'end_reason' = 'withdrawn' AND public.cancel_arena_match((SELECT id FROM m6))->>'end_reason' = 'withdrawn', 'withdrawing twice refunds once');
SELECT private.assert_can_stake(:a);
SELECT private.apply_coin_event(:a, -10, 'arena_stake', 'arena:cap' || n || ':stake', 'cap') FROM generate_series(1,3) n;
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'bbbbbbbb-1111-4000-8000-000000000002',10)$$, 'stake_daily_limit', 'five unrefunded stakes per day');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(),'aaaaaaaa-1111-4000-8000-000000000001',10)$$, 'stake_age_restricted', 'children cannot stake coins');
SELECT pg_temp.ok(public.create_arena_match(gen_random_uuid(),:a,0)->>'status' = 'waiting', 'children can still play for fun');

-- Streak milestones
INSERT INTO public.daily_missions (user_id, mission_date, time_zone, target_words, starts_at, ends_at, next_day_ends_at)
SELECT :c, (d AT TIME ZONE 'Etc/UTC')::DATE, 'Etc/UTC', 1, d, d + INTERVAL '1 day', d + INTERVAL '2 days' FROM generate_series(TIMESTAMPTZ '2026-03-01 00:00Z', '2026-03-07 00:00Z', '1 day') d;
INSERT INTO public.lesson_completion_receipts (result_id, session_id, user_id, mission_date, total_items, completed_items, source_revision_hash, rule_version, normalizer_version, evidence, completed_at, completion_ordinal)
SELECT 's' || n || ':completion', 's' || n, :c, DATE '2026-03-01' + n, 1, 1, repeat('a',64), 'v', 'v', '{}', TIMESTAMPTZ '2026-03-01 08:00Z' + n * INTERVAL '1 day', 1 FROM generate_series(0,6) n;
SELECT private.settle_lesson_completion('s' || n || ':completion') FROM unnest(ARRAY[0,1,3,4,5,6]) n;
SELECT pg_temp.ok((SELECT array_agg(amount ORDER BY amount) FROM public.coin_ledger WHERE user_id = :c AND kind = 'streak_milestone') = ARRAY[30], 'a gap stops the run at the three day milestone');
SELECT private.settle_lesson_completion('s2:completion');
SELECT pg_temp.ok((SELECT array_agg(amount ORDER BY amount) FROM public.coin_ledger WHERE user_id = :c AND kind = 'streak_milestone') = ARRAY[30,70], 'a late sync that joins two runs awards seven days once');

SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT bool_and(user_id = :b) FROM public.coin_ledger) AND (SELECT bool_and(user_id = :b) FROM public.notifications)
    AND NOT EXISTS (SELECT 1 FROM public.user_pet_inventory), 'wallet, inbox and inventory are private');
UPDATE public.notifications SET is_read = TRUE;
SELECT pg_temp.fails($$UPDATE public.notifications SET title = 'x'$$, 'permission denied%', 'notification text cannot be edited');
RESET ROLE;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id = :a AND is_read), 'marking read affects only the owner');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.coin_balance_drift), 'every wallet equals its ledger');
SELECT pg_temp.ok((SELECT count(*) FROM private.arena_concepts) >= 2000 AND (SELECT count(*) = 44 AND min(words) >= 8 FROM (SELECT count(*) AS words FROM private.arena_terms term JOIN private.arena_concepts concept ON concept.id = term.concept_id GROUP BY term.language, concept.pos) x), 'every kind of word has enough distractors in every language');
DELETE FROM auth.users WHERE id = :b;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.coin_ledger WHERE user_id = :b), 'account deletion still cascades');
ROLLBACK;
