-- The pet two friends raise. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.study(p_user UUID, p_ago INTEGER) RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.lesson_streak_days (user_id, mission_date, receipt_id)
    VALUES (p_user, private.shop_day() - p_ago, 'duo-test-' || p_ago || p_user);
$$;
\set a '''aaaaaaaa-4444-4000-8000-000000000001'''
\set b '''bbbbbbbb-4444-4000-8000-000000000002'''
\set c '''cccccccc-4444-4000-8000-000000000003'''
\set d '''dddddddd-4444-4000-8000-000000000004'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@duo.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi'),(:d,'Dung')) AS v(id, name);
INSERT INTO public.friends (user_id, friend_id, status)
SELECT x::UUID, y::UUID, 'accepted' FROM (VALUES (:a,:b),(:b,:a),(:a,:c),(:c,:a),(:b,:c),(:c,:b)) AS v(x, y) ON CONFLICT DO NOTHING;
-- The receipts behind these days are not part of this test.
ALTER TABLE public.lesson_streak_days DROP CONSTRAINT IF EXISTS lesson_streak_days_receipt_id_fkey;
ALTER TABLE public.lesson_streak_days DISABLE TRIGGER trg_award_lesson_streak_milestones;

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails('SELECT public.get_duo_pet()', 'unauthenticated', 'an account is required');
SELECT pg_temp.act_as(:a);
SELECT pg_temp.fails(format('SELECT public.invite_duo_pet(%L, ''Bơ'')', :d), 'friend_required', 'only friends can be invited');
SELECT pg_temp.fails(format('SELECT public.invite_duo_pet(%L, ''<b>x</b>'')', :b), 'invalid_name', 'names are letters and digits');
SELECT pg_temp.ok(jsonb_array_length(public.invite_duo_pet(:c, 'Bơ')->'invites') = 1, 'an invitation waits');
SELECT pg_temp.ok((SELECT jsonb_array_length(j->'invites') = 1 AND j->'invites'->0->'partner'->>'name' = 'Binh'
    FROM (SELECT public.invite_duo_pet(:b, '  Bơ   Béo ') AS j) s), 'a new invitation replaces the old one');
SELECT id AS duo FROM private.duo_pets WHERE inviter_id = :a \gset
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications WHERE user_id = :b AND type = 'duo' AND route = '/duo'), 'the friend is told');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.fails(format('SELECT public.respond_duo_invite(%L, true)', :'duo'), 'duo_not_found', 'an outsider cannot answer');
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok((public.respond_duo_invite(:'duo', TRUE)->'duo'->>'name') = 'Bơ Béo', 'accepting starts the pet');
SELECT pg_temp.fails(format('SELECT public.invite_duo_pet(%L, ''Bơ'')', :c), 'duo_exists', 'one shared pet per person');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.fails(format('SELECT public.invite_duo_pet(%L, ''Bơ'')', :b), 'duo_friend_busy', 'a busy friend cannot be invited');

-- Growth.
UPDATE private.duo_pets SET started_day = private.shop_day() - 5 WHERE id = :'duo';
SELECT pg_temp.study(:a, 6), pg_temp.study(:b, 6), pg_temp.study(:a, 5), pg_temp.study(:b, 5), pg_temp.study(:a, 4);
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok((public.get_duo_pet()->'duo'->>'days')::INTEGER = 1, 'only shared days since the start count');
SELECT pg_temp.ok((public.get_duo_pet()->'duo'->>'sulking')::BOOLEAN, 'a missed day makes the pet sulk');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM public.notifications WHERE user_id IN (:a, :b) AND source_key LIKE 'duo-sulk:%'), 'and it tells both of them');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM private.social_nudges WHERE user_id IN (:a, :b)), 'which uses the one reminder of the day');
SELECT pg_temp.study(:a, 0);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE user_id = :b AND source_key LIKE 'duo-half:%'), 'so no second reminder follows the same day');
DELETE FROM private.social_nudges;
SELECT pg_temp.study(:b, 1), pg_temp.study(:a, 1);
SELECT pg_temp.ok((public.get_duo_pet()->'duo'->>'sulking')::BOOLEAN IS FALSE, 'studying together yesterday makes up for it');
SELECT pg_temp.ok((public.get_duo_pet()->'duo'->'me'->>'studied_today')::BOOLEAN AND NOT (public.get_duo_pet()->'duo'->'partner'->>'studied_today')::BOOLEAN, 'each side of today is shown');
SELECT pg_temp.fails('SELECT public.claim_duo_reward(3)', 'reward_not_ready', 'two days are not three');
SELECT pg_temp.fails('SELECT public.hit_duo_egg()', 'egg_not_ready', 'and do not open the egg');
SELECT pg_temp.study(:b, 0);
SELECT pg_temp.ok((public.claim_duo_reward(3)->'duo'->'rewards'->0->>'claimed')::BOOLEAN, 'three shared days pay');
SELECT public.claim_duo_reward(3) IS NOT NULL;
SELECT pg_temp.ok((SELECT sum(amount) = 20 FROM public.coin_ledger WHERE user_id = :a AND kind = 'social_reward'), 'once');
SELECT pg_temp.fails('SELECT public.claim_duo_reward(4)', 'reward_not_ready', 'only the listed milestones');

-- The egg.
SELECT pg_temp.ok((SELECT j->'duo'->>'pet_id' IS NULL AND j->'duo'->'gold' = 'null' AND j->'duo'->>'rarity' IS NULL FROM (SELECT public.get_duo_pet() AS j) s), 'nobody knows who is inside');
SELECT pg_temp.ok((SELECT (j->'duo'->>'hit_by_me')::BOOLEAN AND j->'duo'->>'pet_id' IS NULL FROM (SELECT public.hit_duo_egg() AS j) s), 'one hit is not enough');
SELECT pg_temp.ok(public.hit_duo_egg()->'duo'->>'pet_id' IS NULL, 'nor is hitting twice');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications WHERE user_id = :b AND source_key LIKE 'duo-hit:%'), 'the partner is called once');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.fails('SELECT public.hit_duo_egg()', 'duo_not_found', 'an outsider has no egg to hit');
SELECT pg_temp.act_as(:b);
SELECT pg_temp.ok(public.hit_duo_egg()->'duo'->>'pet_id' IS NOT NULL, 'the second one opens it');
SELECT pet_id AS pet FROM private.duo_pets WHERE id = :'duo' \gset
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok(public.hit_duo_egg()->'duo'->>'pet_id' = :'pet', 'an open egg cannot be drawn again');
SELECT pg_temp.ok((SELECT sum(percent) = 100 FROM private.duo_odds()), 'the odds add up');
SELECT setseed(0.42);
CREATE TEMP TABLE draws AS SELECT private.draw_duo_pet() AS id FROM generate_series(1, 4000);
SELECT pg_temp.ok(bool_and(abs(100.0 * n / 4000 - odds.percent) < 3), 'draws follow the published odds')
FROM private.duo_odds() AS odds JOIN (SELECT item.rarity, count(*) AS n FROM draws JOIN public.pet_items AS item USING (id) GROUP BY 1) AS seen USING (rarity);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM draws LEFT JOIN public.pet_items AS item USING (id) WHERE item.id IS NULL OR item.is_starter OR item.is_reward OR NOT item.is_active), 'and never give a starter or a reward pet');

-- Gold.
SELECT pg_temp.ok(private.duo_gold_chance('pet_goose', 3) = 20 AND private.duo_gold_chance('pet_goose', 30) = 50
    AND private.duo_gold_chance('pet_shark', 3) = 60 AND private.duo_gold_chance('pet_shark', 30) = 90, 'rarer and bigger pets lay more often');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.duo_gold), 'nothing is laid before the hatching');
UPDATE private.duo_pets SET hatched_day = private.shop_day() - 2 WHERE id = :'duo';
SELECT public.get_duo_pet() IS NOT NULL;
SELECT pg_temp.ok((SELECT count(*) = 2 FROM private.duo_gold), 'one draw for each shared day after it');
CREATE TEMP TABLE first_draw AS SELECT * FROM private.duo_gold;
SELECT count(public.get_duo_pet()) FROM generate_series(1, 20);
SELECT pg_temp.ok(NOT EXISTS (SELECT * FROM private.duo_gold EXCEPT SELECT * FROM first_draw), 'asking again does not change the luck');
UPDATE private.duo_gold SET laid = (day = private.shop_day());
SELECT pg_temp.ok((SELECT (j->'duo'->'gold'->>'waiting')::INTEGER = 1 AND (j->'duo'->'gold'->>'laid_today')::BOOLEAN FROM (SELECT public.get_duo_pet() AS j) s), 'gold waits for me');
SELECT pg_temp.ok((SELECT (j->'duo'->'gold'->>'waiting')::INTEGER = 0 FROM (SELECT public.collect_duo_gold() AS j) s), 'and is collected');
SELECT public.collect_duo_gold() IS NOT NULL;
SELECT pg_temp.ok((SELECT sum(amount) = 10 FROM public.coin_ledger WHERE user_id = :a AND source_key LIKE 'duo-gold:%'), 'once');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.coin_ledger WHERE user_id = :b AND source_key LIKE 'duo-gold:%'), 'without touching the share of the partner');

-- A friend's own call.
SELECT public.nudge_duo_partner() IS NOT NULL;
SELECT pg_temp.fails('SELECT public.nudge_duo_partner()', 'duo_nudged_today', 'one call a day');

-- The half-fed message, for the partner who has not studied.
DELETE FROM public.lesson_streak_days WHERE mission_date = private.shop_day();
DELETE FROM private.social_nudges;
SELECT pg_temp.study(:a, 0);
SELECT pg_temp.ok((SELECT body LIKE 'An đã học hôm nay%' FROM public.notifications WHERE user_id = :b AND source_key LIKE 'duo-half:%'), 'the partner hears that the pet is half fed');

-- The end.
UPDATE public.friends SET status = 'rejected', responded_at = now() WHERE user_id = :b AND friend_id = :a;
SELECT pg_temp.ok(public.get_duo_pet()->>'duo' IS NULL, 'no longer friends, no longer a shared pet');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.duo_members WHERE user_id IN (:a, :b)), 'for either of them');
SELECT pg_temp.ok((SELECT sum(amount) = 10 FROM public.coin_ledger WHERE user_id = :b AND source_key LIKE 'duo-gold:%'), 'waiting gold is still paid at the end');
SELECT pg_temp.act_as(:b);
SELECT public.invite_duo_pet(:c, 'Tuyết') IS NOT NULL;
SELECT pg_temp.ok(jsonb_array_length(public.respond_duo_invite((SELECT id FROM private.duo_pets WHERE inviter_id = :b AND status = 'invited'), TRUE)->'invites') = 0, 'the inviter can only take it back');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.duo_members WHERE user_id = :b), 'never accept it alone');

SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname ~ 'duo|social_nudge|are_friends' AND p.pronamespace IN ('public'::regnamespace,'private'::regnamespace)
    AND has_function_privilege('anon', p.oid, 'EXECUTE')), 'visitors can call none of this');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname ~ 'duo|social_nudge|are_friends' AND p.pronamespace = 'private'::regnamespace
    AND has_function_privilege('authenticated', p.oid, 'EXECUTE')), 'helpers stay private');
ROLLBACK;
