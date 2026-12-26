-- Quests, daily deals and quest rewards. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.quest(p_id TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT quest FROM jsonb_array_elements(public.get_quest_board()->'quests') AS quest
    WHERE quest->>'id' = p_id;
$$;
CREATE FUNCTION pg_temp.claim(p_id TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT public.claim_quest(p_id, (pg_temp.quest(p_id)->>'period')::DATE);
$$;
-- Raw progress of any quest, offered today or not.
CREATE FUNCTION pg_temp.progress(p_user UUID, p_id TEXT) RETURNS INT LANGUAGE sql AS $$
    SELECT private.quest_progress(p_user, quest,
        private.quest_period_start(quest.board, today.d),
        CASE quest.board WHEN 'daily' THEN today.d + 1
            WHEN 'weekly' THEN private.quest_period_start('weekly', today.d) + 7
            ELSE today.d + 2 END, 'Asia/Ho_Chi_Minh')
    FROM private.quests AS quest,
        (SELECT (statement_timestamp() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE AS d) AS today
    WHERE quest.id = p_id;
$$;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO authenticated', pg_my_temp_schema()::regnamespace); END $$;
\set a '''aaaaaaaa-3333-4000-8000-000000000001'''
\set b '''bbbbbbbb-3333-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@quest.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh')) AS v(id, name);
INSERT INTO public.user_settings (user_id, time_zone, daily_target_words)
VALUES (:a, 'Asia/Ho_Chi_Minh', 5), (:b, 'Asia/Ho_Chi_Minh', 5)
ON CONFLICT (user_id) DO UPDATE SET time_zone = EXCLUDED.time_zone, daily_target_words = 5;
CREATE TEMP TABLE today AS SELECT (statement_timestamp() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE AS d;
GRANT SELECT ON today TO authenticated;

-- Catalog and deals
SELECT pg_temp.ok((SELECT count(*) FROM public.pet_items WHERE is_active AND category <> 'avatar') = 243, 'the catalog has 243 items');
SELECT pg_temp.ok((SELECT count(*) = 9 AND bool_and(price = 0) FROM public.pet_items WHERE is_reward AND category <> 'avatar'), 'nine items can only be earned');
SELECT pg_temp.ok((SELECT bool_and(EXISTS (SELECT 1 FROM private.quests AS q WHERE item.id IN (q.reward_item_id, q.avatar_id)))
    FROM public.pet_items AS item WHERE item.is_reward AND item.id <> 'bg_champion'), 'every reward has a quest that grants it, except the class prize');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.quests AS q, unnest(q.set_items) AS piece
    LEFT JOIN public.pet_items AS item ON item.id = piece
    WHERE item.id IS NULL OR item.is_reward OR item.is_starter OR NOT item.is_active), 'every set piece is on sale');
SELECT pg_temp.ok((SELECT bool_and(n = 4) FROM (SELECT (SELECT count(DISTINCT item_id) FROM private.shop_deals(DATE '2027-01-01' + d)) AS n
    FROM generate_series(0, 365) AS d) AS x), 'each day of a year has four different deals');
SELECT pg_temp.ok((SELECT bool_and(deal.deal_price % 10 = 0 AND deal.deal_price < item.price
        AND deal.deal_price >= item.price * 6 / 10 AND NOT item.is_reward AND NOT item.is_starter AND item.category <> 'skill')
    FROM generate_series(0, 365) AS d CROSS JOIN LATERAL private.shop_deals(DATE '2027-01-01' + d) AS deal
    JOIN public.pet_items AS item ON item.id = deal.item_id), 'a deal is always a real discount on a sellable item');
SELECT pg_temp.ok((SELECT count(DISTINCT deal.item_id) FROM generate_series(0, 120) AS d
    CROSS JOIN LATERAL private.shop_deals(DATE '2027-01-01' + d) AS deal) > 50, 'deals reach most of the shop');

SELECT private.apply_coin_event(:a, 20000, 'adjustment', 'seed', 'seed');
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
CREATE TEMP TABLE deal AS SELECT item->>'id' AS id, (item->>'price')::INT AS price, (item->>'list_price')::INT AS list_price
    FROM jsonb_array_elements(public.get_shop_state()->'items') AS item WHERE (item->>'price')::INT < (item->>'list_price')::INT;
SELECT pg_temp.ok((SELECT count(*) FROM deal) = 4 AND (public.get_shop_state()->>'deals_end_at')::TIMESTAMPTZ > now(), 'the shop shows today''s four deals and when they end');
SELECT pg_temp.fails(format('SELECT public.purchase_shop_item(gen_random_uuid(), %L, %s)', (SELECT id FROM deal ORDER BY id LIMIT 1), (SELECT list_price FROM deal ORDER BY id LIMIT 1)),
    'price_changed', 'the normal price is refused while a deal runs');
SELECT pg_temp.ok((public.purchase_shop_item(gen_random_uuid(), (SELECT id FROM deal ORDER BY id LIMIT 1), (SELECT price FROM deal ORDER BY id LIMIT 1))->>'balance')::INT
    = 20100 - (SELECT price FROM deal ORDER BY id LIMIT 1), 'a deal charges the deal price');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(), 'pet_goldie', 0)$$, 'item_unavailable', 'a reward item cannot be bought for its zero price');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('pet_goldie', true)$$, 'item_not_owned', 'an unearned reward cannot be worn');
RESET ROLE;
DELETE FROM public.user_pet_inventory WHERE user_id = :a;
CREATE OR REPLACE FUNCTION private.shop_deals(p_day DATE) RETURNS TABLE (item_id TEXT, deal_price INTEGER)
    LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS 'SELECT NULL::TEXT, 0 WHERE FALSE';

-- Rotation
SELECT pg_temp.ok((SELECT bool_and(n = 4) FROM (SELECT count(*) AS n FROM generate_series(0, 90) AS d
    CROSS JOIN LATERAL private.offered_quests(:a, DATE '2027-01-01' + d) AS q WHERE q.board = 'daily' GROUP BY d) AS x), 'every day offers three quests and one chest');
SELECT pg_temp.ok((SELECT bool_and(n = 5) FROM (SELECT count(*) AS n FROM generate_series(0, 90) AS d
    CROSS JOIN LATERAL private.offered_quests(:a, DATE '2027-01-01' + d) AS q WHERE q.board = 'weekly' GROUP BY d) AS x), 'every week offers four quests and one chest');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM (SELECT q.id, lag(q.id) OVER (PARTITION BY q.pool ORDER BY d) AS before
    FROM generate_series(0, 90) AS d CROSS JOIN LATERAL private.offered_quests(:a, DATE '2027-01-01' + d) AS q
    WHERE q.board = 'daily' AND q.pool IS NOT NULL) AS x WHERE id = before), 'a daily quest never repeats on the next day');
SELECT pg_temp.ok((SELECT count(DISTINCT q.id) = (SELECT count(*) FROM private.quests WHERE board IN ('daily', 'weekly'))
    FROM generate_series(0, 60) AS d CROSS JOIN LATERAL private.offered_quests(:a, DATE '2027-01-01' + d) AS q
    WHERE q.board IN ('daily', 'weekly')), 'every rotating quest comes up');
SELECT pg_temp.ok((SELECT count(DISTINCT q.id) = 1 FROM generate_series(0, 6) AS d
    CROSS JOIN LATERAL private.offered_quests(:a, DATE '2027-01-04' + d) AS q WHERE q.board = 'weekly' AND q.pool = 1), 'the weekly challenge is stable from Monday to Sunday');
SELECT pg_temp.ok((SELECT sum(coins) FROM private.quests WHERE board = 'daily' AND pool IS NULL)
    + (SELECT sum(top) FROM (SELECT max(coins) AS top FROM private.quests WHERE board = 'daily' AND pool IS NOT NULL GROUP BY pool) AS x) < 100,
    'a full day of quests pays less than one lesson');

-- Nothing done yet
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT bool_and((q->>'progress')::INT = 0 AND NOT (q->>'claimed')::BOOLEAN)
    FROM jsonb_array_elements(public.get_quest_board()->'quests') AS q WHERE q->>'metric' <> 'pets_owned'), 'a new account starts at zero');
SELECT pg_temp.ok((pg_temp.quest('a_pets')->>'progress')::INT = 1, 'the starter pet counts as one pet');
SELECT pg_temp.fails($$SELECT pg_temp.claim('j1_lesson')$$, 'quest_not_ready', 'an unfinished quest pays nothing');
SELECT pg_temp.fails($$SELECT pg_temp.claim('d_chest')$$, 'quest_not_ready', 'a chest needs the other claims');
SELECT pg_temp.fails($$SELECT pg_temp.claim('j2_words')$$, 'quest_locked', 'a later chapter is closed');
SELECT pg_temp.fails($$SELECT public.claim_quest('nope', CURRENT_DATE)$$, 'quest_expired', 'an unknown quest is refused');
SELECT pg_temp.fails($$SELECT public.claim_quest('d_chest', DATE '2027-01-01' - 400)$$, 'quest_expired', 'a past day cannot be claimed');
SELECT pg_temp.fails($$SELECT * FROM private.quests$$, 'permission denied%', 'the quest catalog is server only');
SELECT pg_temp.fails($$INSERT INTO private.quest_claims VALUES (auth.uid(), 'j1_gift', '2000-01-01')$$, 'permission denied%', 'a claim cannot be forged');
SELECT pg_temp.fails($$SELECT private.quest_progress(NULL, NULL, NULL, NULL, NULL)$$, 'permission denied%', 'progress helpers are server only');
RESET ROLE;

-- Lessons: today, yesterday, a rejected third run and a pending one.
INSERT INTO public.daily_missions (user_id, mission_date, time_zone, target_words, starts_at, ends_at, next_day_ends_at)
SELECT :a, day, 'Asia/Ho_Chi_Minh', 5, day::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh',
    (day + 1)::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh', (day + 2)::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
FROM today, LATERAL (SELECT d - n AS day FROM generate_series(0, 40) AS n) AS x;
CREATE FUNCTION pg_temp.lesson(p_user UUID, p_day DATE, p_ordinal INT, p_items INT, p_settle BOOLEAN DEFAULT TRUE) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE v_id TEXT := 'q' || p_day || '-' || p_ordinal;
BEGIN
    INSERT INTO public.lesson_completion_receipts (result_id, session_id, user_id, mission_date, total_items, completed_items,
        source_revision_hash, rule_version, normalizer_version, evidence, completed_at, accepted_at, completion_ordinal)
    VALUES (v_id || ':completion', v_id, p_user, p_day, p_items, p_items, repeat('a', 64), 'v', 'v', '{}',
        p_day::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh' + INTERVAL '5 hours', p_day::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh' + INTERVAL '5 hours', p_ordinal);
    IF p_settle THEN PERFORM private.settle_lesson_completion(v_id || ':completion'); END IF;
END $$;
SELECT pg_temp.lesson(:a, d, 1, 5) FROM today;
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_lesson') = 1 AND pg_temp.progress(:a, 'd_replay') = 0 AND pg_temp.progress(:a, 'd_words') = 5, 'a lesson counts once with its words');
SELECT pg_temp.lesson(:a, d, 2, 5), pg_temp.lesson(:a, d, 3, 5) FROM today;
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_replay') = 1 AND pg_temp.progress(:a, 'd_words') = 8 AND pg_temp.progress(:a, 'j2_words') = 10, 'one replay counts, a third run does not');
SELECT pg_temp.ok(pg_temp.progress(:a, 'a_early') = 1, 'a lesson at five in the morning is early');
SELECT pg_temp.lesson(:a, d - 1, 1, 5, FALSE) FROM today;
SELECT pg_temp.ok(pg_temp.progress(:a, 'j2_streak') = 1, 'an unsettled lesson does not extend a streak');
SELECT private.settle_lesson_completion('q' || (d - 1) || '-1:completion') FROM today;
SELECT pg_temp.lesson(:a, d - 2, 1, 5) FROM today;
SELECT pg_temp.lesson(:a, d - n, 1, 5) FROM today, generate_series(5, 11) AS n;
SELECT pg_temp.ok(pg_temp.progress(:a, 'j2_streak') = 3 AND pg_temp.progress(:a, 'j5_streak') = 7, 'the best streak is the longest run, not the total');
-- How many whole weekends the ten sample days hold depends on today's weekday:
-- the run d-11..d-5 has one unless it starts on a Sunday, d-2..d may add another.
SELECT pg_temp.ok(pg_temp.progress(:a, 'a_days') = 10 AND pg_temp.progress(:a, 'a_weekend') =
    (EXTRACT(ISODOW FROM d - 11) <> 7)::INT + (EXTRACT(ISODOW FROM d) IN (7, 1))::INT,
    'study days and full weekends are counted') FROM today;
SELECT pg_temp.ok(pg_temp.progress(:b, 'a_days') = 0, 'another account''s lessons never count');

-- Arena: a real practice match, then a hand-made history.
SELECT pg_temp.act_as(:a);
CREATE TEMP TABLE practice AS SELECT (public.create_arena_match(gen_random_uuid(), NULL, 0)->>'id')::UUID AS id;
DO $$
DECLARE v_turn JSONB; v_match UUID := (SELECT id FROM practice); v_right INT; v_at INT;
BEGIN
    LOOP
        v_turn := public.next_arena_question(v_match);
        EXIT WHEN v_turn IS NULL;
        v_at := (v_turn->>'position')::INT;
        SELECT correct_index INTO v_right FROM private.arena_questions WHERE match_id = v_match AND position = v_at;
        PERFORM public.answer_arena_question(v_match, v_at, CASE WHEN v_at = 7 THEN (v_right + 1) % 4 ELSE v_right END);
        IF v_at = 9 THEN PERFORM pg_temp.ok(pg_temp.progress('aaaaaaaa-3333-4000-8000-000000000001', 'd_matches') = 0, 'x'); END IF;
    END LOOP;
END $$;
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_matches') = 1, 'a match counts only after its last question');
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_correct') = 9 AND pg_temp.progress(:a, 'd_best') = 8 AND pg_temp.progress(:a, 'a_perfect') = 9, 'right answers are counted, capped at the goal');
SELECT pg_temp.ok(pg_temp.progress(:a, 'wc_combo') = 6 AND pg_temp.progress(:a, 'd_combo') = 5, 'a wrong answer breaks the combo');
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_fast') = 6 AND pg_temp.progress(:a, 'a_fast') = 9, 'instant answers are fast');
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_win') = (SELECT (winner_id IS NOT NULL)::INT FROM public.solo_arena_matches WHERE id = (SELECT id FROM practice)), 'a win over the machine counts as a win');
UPDATE private.arena_turns SET points = 220, doubled = TRUE WHERE match_id = (SELECT id FROM practice) AND position = 1;
SELECT pg_temp.ok(pg_temp.progress(:a, 'a_fast') = 8, 'a doubled slow answer is not fast');
UPDATE private.arena_turns SET answered_at = answered_at - INTERVAL '8 days' WHERE match_id = (SELECT id FROM practice);
UPDATE public.solo_arena_matches SET host_finished_at = host_finished_at - INTERVAL '8 days', finished_at = finished_at - INTERVAL '8 days' WHERE id = (SELECT id FROM practice);
SELECT pg_temp.ok(pg_temp.progress(:a, 'd_correct') = 0 AND pg_temp.progress(:a, 'wc_correct') = 0 AND pg_temp.progress(:a, 'd_matches') = 0
    AND pg_temp.progress(:a, 'j2_correct') = 9 AND pg_temp.progress(:a, 'a_matches') = 1, 'old matches count for the journey, not for today or this week');

-- Scans
INSERT INTO public.ai_scan_requests (client_request_id, user_id, service_tier, status, word_count, completed_at)
VALUES (gen_random_uuid(), :a, 'free', 'succeeded', 4, now()), (gen_random_uuid(), :a, 'free', 'succeeded', 0, now()),
    (gen_random_uuid(), :a, 'free', 'failed', 9, now()), (gen_random_uuid(), :b, 'free', 'succeeded', 9, now());
SELECT pg_temp.ok(pg_temp.progress(:a, 'w_scan') = 1 AND pg_temp.progress(:a, 'd_scan_words') = 4, 'only successful scans that found words count');

-- Claims through the public contract
UPDATE private.quests SET is_active = FALSE WHERE board = 'daily' AND pool IS NOT NULL AND id NOT IN ('d_lesson', 'd_scan', 'd_combo');
UPDATE private.arena_turns SET answered_at = now() WHERE match_id = (SELECT id FROM practice);
CREATE TEMP TABLE wallet AS SELECT total_coins AS before FROM public.users WHERE id = :a;
GRANT SELECT ON wallet TO authenticated;
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT (q->>'claimed')::BOOLEAN FROM jsonb_array_elements(pg_temp.claim('d_lesson')->'quests') AS q WHERE q->>'id' = 'd_lesson'), 'claiming returns the updated board');
SELECT pg_temp.claim('d_lesson'), pg_temp.claim('d_lesson');
SELECT pg_temp.ok((SELECT total_coins FROM public.users WHERE id = auth.uid()) = (SELECT before + 15 FROM wallet), 'claiming three times pays once');
SELECT pg_temp.ok((SELECT description FROM public.coin_ledger WHERE kind = 'quest_reward') = 'Nhiệm vụ: Bài học hôm nay', 'the wallet history names the quest');
SELECT pg_temp.claim('d_scan');
SELECT pg_temp.fails($$SELECT pg_temp.claim('d_chest')$$, 'quest_not_ready', 'two claims do not open the chest');
SELECT pg_temp.claim('d_combo');
SELECT pg_temp.ok((pg_temp.quest('d_chest')->>'progress')::INT = 3 AND pg_temp.quest('d_chest')->'reward'->>'id' = 'skill_time', 'the third claim fills the chest');
SELECT pg_temp.claim('d_chest');
SELECT pg_temp.ok((SELECT quantity FROM public.user_pet_inventory WHERE item_id = 'skill_time') = 1
    AND (SELECT total_coins FROM public.users WHERE id = auth.uid()) = (SELECT before + 15 * 3 + 10 FROM wallet), 'the chest gives its coins and its skill');
RESET ROLE;
UPDATE public.user_pet_inventory SET quantity = 99 WHERE user_id = :a AND item_id = 'skill_time';
DELETE FROM private.quest_claims WHERE user_id = :a AND quest_id = 'd_chest';
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.claim('d_chest');
SELECT pg_temp.ok((SELECT quantity FROM public.user_pet_inventory WHERE item_id = 'skill_time') = 99, 'a full stack stays at its limit instead of blocking the chest');

-- Chapter one, its gift, and the door to chapter two
SELECT pg_temp.claim('j1_lesson'), pg_temp.claim('j1_scan'), pg_temp.claim('j1_match');
SELECT pg_temp.fails($$SELECT pg_temp.claim('j1_item')$$, 'quest_not_ready', 'skills are not wardrobe items');
SELECT pg_temp.fails($$SELECT pg_temp.claim('j1_gift')$$, 'quest_not_ready', 'the gift waits for the whole chapter');
SELECT public.purchase_shop_item(gen_random_uuid(), 'acc_sprout', 90);
SELECT pg_temp.claim('j1_item'), pg_temp.claim('j1_gift');
SELECT pg_temp.ok(public.equip_shop_item('acc_compass', true)->'loadout'->>'hand' = 'acc_compass', 'the chapter gift can be worn');
SELECT pg_temp.ok((pg_temp.quest('j2_streak')->>'unlocked')::BOOLEAN AND NOT (pg_temp.quest('j3_wins')->>'unlocked')::BOOLEAN, 'the gift opens the next chapter only');
SELECT pg_temp.claim('j2_streak');
SELECT pg_temp.ok((pg_temp.quest('a_items')->>'progress')::INT = 1, 'reward items do not count as shop items');

-- Collections
SELECT public.purchase_shop_item(gen_random_uuid(), id, price) FROM (VALUES ('acc_party_hat',150),('acc_headphones',300),('acc_balloon',120)) AS v(id, price);
SELECT pg_temp.ok((pg_temp.quest('c_party')->>'progress')::INT = 3 AND jsonb_array_length(pg_temp.quest('c_party')->'items') = 4, 'a set lists its pieces and what is owned');
SELECT pg_temp.fails($$SELECT pg_temp.claim('c_party')$$, 'quest_not_ready', 'an incomplete set pays nothing');
SELECT public.purchase_shop_item(gen_random_uuid(), 'fx_notes', 300);
SELECT pg_temp.claim('c_party');
SELECT pg_temp.ok(public.equip_shop_item('fx_notes', true)->'loadout'->>'effect' = 'fx_notes', 'effects have their own slot');
SELECT pg_temp.ok((SELECT count(*) FROM public.coin_ledger WHERE source_key = 'quest:c_party:2000-01-01') = 1, 'a finished set pays its bonus once');

-- Learning maps
SELECT pg_temp.ok(public.get_shop_state()->'loadout'->>'map' = 'map_forest', 'everyone starts on the forest map');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(), 'map_forest', 0)$$, 'item_unavailable', 'the starter map is not sold');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(), 'map_sky', 0)$$, 'item_unavailable', 'an earned map is not sold');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('map_sky', true)$$, 'item_not_owned', 'an unearned map cannot be used');
SELECT public.purchase_shop_item(gen_random_uuid(), 'map_desert', 350);
SELECT pg_temp.ok(public.equip_shop_item('map_desert', true)->'loadout' @> '{"map":"map_desert","effect":"fx_notes"}', 'a bought map is used without touching the outfit');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('map_desert', false)$$, 'slot_required', 'a map can only be swapped');
SELECT pg_temp.ok(public.equip_shop_item('map_forest', true)->'loadout'->>'map' = 'map_forest', 'the starter map can be restored');
SELECT pg_temp.fails($$SELECT pg_temp.claim('a_sky')$$, 'quest_not_ready', 'the sky map waits for thirty lesson days');
RESET ROLE;

SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT NOT bool_or((q->>'claimed')::BOOLEAN) FROM jsonb_array_elements(public.get_quest_board()->'quests') AS q), 'claims belong to one account');
RESET ROLE;
SELECT set_config('request.jwt.claims', '', true), set_config('request.jwt.claim.sub', '', true);
SELECT pg_temp.fails($$SELECT public.get_quest_board()$$, 'Authentication required', 'a signed-out reader is refused');
SELECT pg_temp.fails($$SELECT public.claim_quest('d_chest', CURRENT_DATE)$$, 'Authentication required', 'a signed-out claim is refused');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.coin_balance_drift), 'every wallet equals its ledger');
DELETE FROM auth.users WHERE id = :b;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.quest_claims WHERE user_id = :b), 'account deletion still cascades');
ROLLBACK;
