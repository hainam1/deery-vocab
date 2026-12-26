-- Journey portraits, the weekly taper, stakes per pair. Synthetic users only; rolls back.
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
    SELECT set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', COALESCE(p_user::TEXT, ''), true);
$$;
CREATE FUNCTION pg_temp.quest(p_id TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT quest FROM jsonb_array_elements(public.get_quest_board()->'quests') AS quest
    WHERE quest->>'id' = p_id;
$$;
CREATE FUNCTION pg_temp.claim(p_id TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT public.claim_quest(p_id, (pg_temp.quest(p_id)->>'period')::DATE);
$$;
CREATE FUNCTION pg_temp.avatar(p_id TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT item FROM jsonb_array_elements(public.get_my_avatars()) AS item WHERE item->>'id' = p_id;
$$;
CREATE FUNCTION pg_temp.coins(p_user UUID) RETURNS INT LANGUAGE sql AS $$ SELECT total_coins FROM public.users WHERE id = p_user $$;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO authenticated', pg_my_temp_schema()::regnamespace); END $$;
\set a '''aaaaaaaa-9999-4000-8000-000000000001'''
\set b '''bbbbbbbb-9999-4000-8000-000000000002'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@journey.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh')) AS v(id, name);
UPDATE public.users SET age = 20 WHERE id IN (:a, :b);

-- Catalogue
SELECT pg_temp.ok((SELECT array_agg(id || ':' || rarity ORDER BY sort_order) = ARRAY[
    'avt_sprout:common','avt_chef:common','avt_rain:rare','avt_detective:rare','avt_pirate:rare','avt_ninja:epic',
    'avt_wizard:epic','avt_idol:epic','avt_astronaut:epic','avt_angel:legendary','avt_dragonking:legendary','avt_rainbow:legendary']
    AND bool_and(slot = 'avatar' AND is_reward AND is_active AND price = 0) FROM public.pet_items WHERE category = 'avatar'), 'twelve portraits, all earned');
SELECT pg_temp.ok((SELECT count(*) = 12 AND count(DISTINCT avatar_id) = 12 AND bool_and(board = 'journey') FROM private.quests WHERE avatar_id IS NOT NULL), 'each portrait has one stop');
SELECT pg_temp.ok((SELECT bool_and(CASE item.rarity WHEN 'common' THEN quest.difficulty <= 2 WHEN 'rare' THEN quest.difficulty = 3 ELSE quest.difficulty = 4 END)
    FROM private.quests AS quest JOIN public.pet_items AS item ON item.id = quest.avatar_id), 'a rarer portrait is always harder');
SELECT pg_temp.ok((SELECT bool_and(gift.goal = (SELECT count(*) FROM private.quests AS stop
        WHERE stop.chapter = gift.chapter AND stop.metric <> 'claimed' AND stop.avatar_id IS NULL)) AND count(*) = 9
    FROM private.quests AS gift WHERE gift.board = 'journey' AND gift.metric = 'claimed'), 'nine chapters, and no gift waits for a side challenge');
SELECT pg_temp.fails($$UPDATE public.pet_items SET price = 10 WHERE id = 'avt_idol'$$, '%pet_items_active_shape%', 'a portrait can never get a price');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM generate_series(0, 365) AS d CROSS JOIN LATERAL private.shop_deals(DATE '2027-01-01' + d) AS deal
    WHERE deal.item_id LIKE 'avt%'), 'no deal ever holds a portrait');

-- What an older app receives
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.get_shop_state()->'items') AS item WHERE item->>'category' = 'avatar'), 'the shop never lists a portrait');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.get_quest_board()->'quests') AS quest WHERE quest->'reward'->>'category' = 'avatar'), 'nor does the reward an older app reads');
SELECT pg_temp.ok(pg_temp.quest('j1_replay')->'avatar'->>'id' = 'avt_chef' AND (pg_temp.quest('j1_replay')->>'difficulty')::INT = 2
    AND pg_temp.quest('j1_lesson')->'avatar' = 'null'::JSONB, 'a stop shows its difficulty and its portrait');
SELECT pg_temp.fails($$SELECT public.purchase_shop_item(gen_random_uuid(), 'avt_rainbow', 0)$$, 'item_unavailable', 'a portrait is not for sale');
SELECT pg_temp.fails($$SELECT public.equip_shop_item('avt_rainbow', true)$$, 'item_not_equippable', 'a portrait is not clothing');

-- Pictures one can choose
SELECT pg_temp.ok(jsonb_array_length(public.get_my_avatars()) = (SELECT count(*) FROM public.pet_items WHERE is_active AND slot IN ('pet', 'avatar')), 'every pet and portrait is listed');
SELECT pg_temp.ok(pg_temp.avatar('pet_capy') = '{"id":"pet_capy","name":"Capy","rarity":"common","owned":true,"source":"starter"}', 'the starter pet is free');
SELECT pg_temp.ok(pg_temp.avatar('pet_fox')->>'source' = 'shop' AND (pg_temp.avatar('pet_fox')->>'price')::INT > 0 AND NOT (pg_temp.avatar('pet_fox')->>'owned')::BOOLEAN, 'a shop pet has a price');
SELECT pg_temp.ok(pg_temp.avatar('avt_sprout') @> '{"owned":false,"source":"journey"}' AND NOT pg_temp.avatar('avt_sprout') ? 'price'
    AND pg_temp.avatar('pet_goldie')->>'source' = 'journey', 'portraits and the golden Capy come from the journey');
SELECT pg_temp.fails($$SELECT public.set_my_avatar('avt_sprout')$$, 'avatar_locked', 'an unearned portrait is locked');
SELECT pg_temp.fails($$SELECT public.set_my_avatar('pet_fox')$$, 'avatar_locked', 'so is a pet that was not bought');
SELECT pg_temp.fails($$INSERT INTO public.user_pet_inventory (user_id, item_id, slot) VALUES (auth.uid(), 'avt_rainbow', 'avatar')$$, '%', 'a portrait cannot be forged');
RESET ROLE;

-- Earning one: a finished chapter one, then its side challenge
INSERT INTO private.quest_claims (user_id, quest_id, period_start)
SELECT :a, id, '2000-01-01' FROM private.quests WHERE chapter = 1 AND metric <> 'claimed' AND avatar_id IS NULL;
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((pg_temp.quest('j1_gift')->>'progress')::INT = 4, 'the gift is ready without the side challenge');
SELECT pg_temp.claim('j1_gift'), pg_temp.claim('j1_gift');
SELECT pg_temp.ok((SELECT count(*) FROM public.user_pet_inventory WHERE item_id IN ('acc_compass', 'avt_sprout') AND quantity = 1) = 2, 'the gift gives its item and its portrait once');
SELECT pg_temp.ok((pg_temp.avatar('avt_sprout')->>'owned')::BOOLEAN AND public.set_my_avatar('avt_sprout') = 'pet:avt_sprout', 'an earned portrait is worn');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM jsonb_array_elements(public.get_shop_state()->'items') AS item WHERE item->>'category' = 'avatar')
    AND (pg_temp.quest('a_items')->>'progress')::INT = 0 AND (pg_temp.quest('a_pets')->>'progress')::INT = 1, 'an owned portrait stays out of the shop and the counts');
SELECT pg_temp.ok((pg_temp.quest('j2_words')->>'unlocked')::BOOLEAN AND NOT (pg_temp.quest('j1_replay')->>'claimed')::BOOLEAN, 'the next chapter opens and the challenge stays open');
SELECT pg_temp.fails($$SELECT pg_temp.claim('j1_replay')$$, 'quest_not_ready', 'which still has to be done');
RESET ROLE;
UPDATE private.quests SET metric = 'items_owned', goal = 1 WHERE id = 'j1_replay';
INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity) VALUES (:a, 'acc_sprout', 'head', 1);
CREATE TEMP TABLE wallet AS SELECT pg_temp.coins(:a) AS before; GRANT SELECT ON wallet TO authenticated;
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.claim('j1_replay');
SELECT pg_temp.ok(public.set_my_avatar('avt_chef') = 'pet:avt_chef' AND pg_temp.coins(auth.uid()) = (SELECT before + 20 FROM wallet), 'the challenge gives its portrait and its coins');
RESET ROLE;

-- Weekly taper. The quests on offer rotate, so the goals are made trivial.
SELECT pg_temp.ok(private.weekly_extra_coins(:a) = 0, 'journey coins do not use up the week');
UPDATE private.quests SET metric = 'items_owned', goal = 1 WHERE board IN ('daily', 'weekly') AND metric <> 'claimed';
SELECT private.apply_coin_event(:a, 900, 'lesson_reward', 'lesson:x', 'x'), private.apply_coin_event(:a, 200, 'social_reward', 'duo:30', 'x'),
    private.apply_coin_event(:a, 300, 'quest_reward', 'quest:c_party:2000-01-01', 'x');
SELECT pg_temp.ok(private.weekly_extra_coins(:a) = 0, 'nor do lessons, milestones and collections');
SELECT private.apply_coin_event(:a, 5, 'social_reward', 'hunt:x', 'x'), private.apply_coin_event(:a, 10, 'social_reward', 'duo-gold:x:y', 'x'),
    private.apply_coin_event(:a, 50, 'social_reward', 'class-week:x', 'x'), private.apply_coin_event(:a, 184, 'quest_reward', 'quest:w_days:2020-01-06', 'x');
SELECT pg_temp.ok(private.weekly_extra_coins(:a) = 249, 'hunt, eggs, class prize and quests do');
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((pg_temp.quest('w_words')->>'coins')::INT = 30 AND public.get_quest_board()->'extra' = '{"earned":249,"rate":100}', 'below 250 a quest pays in full');
SELECT pg_temp.claim('w_words');
SELECT pg_temp.ok((SELECT amount FROM public.coin_ledger WHERE source_key LIKE 'quest:w_words:%') = 30 AND public.get_quest_board()->'extra' = '{"earned":279,"rate":50}', 'the quest that crosses it too');
SELECT pg_temp.ok((pg_temp.quest('w_scan')->>'coins')::INT = 13 AND (pg_temp.quest('w_words')->>'coins')::INT = 30
    AND (pg_temp.quest('j2_words')->>'coins')::INT = 40, 'then daily and weekly quests show half, the journey stays');
SELECT pg_temp.claim('w_scan'), pg_temp.claim('w_scan');
SELECT pg_temp.ok((SELECT amount FROM public.coin_ledger WHERE source_key LIKE 'quest:w_scan:%') = 13, 'and pay exactly what they show');
RESET ROLE;
SELECT private.apply_coin_event(:a, 200, 'quest_reward', 'quest:d_lesson:2020-01-01', 'x');
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((pg_temp.quest('w_days')->>'coins')::INT = 10 AND (public.get_quest_board()->'extra'->>'rate')::INT = 25, 'past 400 a quarter');
SELECT pg_temp.claim(quest->>'id') FROM jsonb_array_elements(public.get_quest_board()->'quests') AS quest WHERE quest->>'board' = 'daily' AND quest->>'metric' <> 'claimed';
SELECT pg_temp.claim('d_chest');
SELECT pg_temp.ok((SELECT quantity FROM public.user_pet_inventory WHERE item_id = 'skill_time') = 1
    AND (SELECT amount FROM public.coin_ledger WHERE source_key LIKE 'quest:d_chest:%') = 3, 'a chest never loses its item and always pays something');
RESET ROLE;
SELECT pg_temp.ok(private.quest_coins('daily', 1, 25) = 1 AND private.quest_coins('achievement', 300, 25) = 300, 'one coin stays one coin');
SELECT pg_temp.ok(private.weekly_extra_coins(:b) = 0, 'one learner''s week is not another''s');

-- Stakes between the same two people
INSERT INTO public.friends (user_id, friend_id, status) VALUES (:a, :b, 'accepted'), (:b, :a, 'accepted');
SELECT private.apply_coin_event(:b, 900, 'lesson_reward', 'lesson:y', 'y');
CREATE FUNCTION pg_temp.played(p_host UUID, p_guest UUID, p_bet INT, p_winner UUID, p_age INTERVAL) RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.solo_arena_matches (host_user_id, guest_user_id, bet_amount, mode, game, status, operation_id, created_at, accepted_at,
        expires_at, finished_at, host_finished_at, guest_finished_at, winner_id, end_reason)
    VALUES (p_host, p_guest, p_bet, 'friend', 'quiz', 'completed', gen_random_uuid(), now() - p_age, now() - p_age,
        now(), now() - p_age, now() - p_age, now() - p_age, p_winner, 'finished');
$$;
SELECT pg_temp.played(:a, :b, 200, :a, '2 days'), pg_temp.played(:b, :a, 200, :a, '3 days');
SELECT pg_temp.played(:a, :b, 200, NULL, '1 day'), pg_temp.played(:a, :b, 0, :b, '1 day'), pg_temp.played(:a, :b, 200, :b, '8 days');
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
CREATE TEMP TABLE third AS SELECT (public.create_arena_match(gen_random_uuid(), :b, 10)->>'id')::UUID AS id;
SELECT pg_temp.ok((SELECT count(*) FROM third) = 1, 'draws, fun matches and old weeks do not count');
SELECT public.cancel_arena_match((SELECT id FROM third));
RESET ROLE;
SELECT pg_temp.played(:b, :a, 10, :b, '1 hour');
SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.fails($$SELECT public.create_arena_match(gen_random_uuid(), 'aaaaaaaa-9999-4000-8000-000000000001', 10)$$, 'stake_pair_limit', 'a fourth stake of one pair in a week is refused, whoever invites');
SELECT pg_temp.ok(public.create_arena_match(gen_random_uuid(), :a, 0)->>'status' = 'waiting', 'they still play for fun');
SELECT pg_temp.fails($$SELECT private.weekly_extra_coins(auth.uid())$$, 'permission denied%', 'helpers are server only');
RESET ROLE;

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails($$SELECT public.get_my_avatars()$$, 'unauthenticated', 'an account is required');
SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.get_my_avatars()', 'EXECUTE'), 'not for visitors');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.coin_balance_drift AS drift WHERE drift.user_id IN (:a, :b)), 'both wallets equal their ledgers');
ROLLBACK;
