\set ON_ERROR_STOP on
BEGIN;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::uuid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', n || '@quests.test', now(), jsonb_build_object('display_name', n)
FROM (VALUES ('aaaaaaaa-6666-4000-8000-000000000001','an'),('bbbbbbbb-6666-4000-8000-000000000002','binh'),('cccccccc-6666-4000-8000-000000000003','chi'),('dddddddd-6666-4000-8000-000000000004','dung')) v(id,n);
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
SELECT id, 'vi', 'en' FROM public.users WHERE id::text LIKE '%-6666-%'
ON CONFLICT (user_id) DO UPDATE SET native_language_code = 'vi', learning_language_code = 'en';
CREATE FUNCTION pg_temp.ok(p boolean, m text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', m; END IF; RETURN 'ok - ' || m; END $$;
CREATE FUNCTION pg_temp.act(p uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true), set_config('request.jwt.claim.sub', p::text, true); $$;
CREATE FUNCTION pg_temp.fails(q text, expected text, m text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE q; RAISE EXCEPTION 'FAILED: % (no error)', m;
EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%' || expected || '%' THEN RAISE EXCEPTION 'FAILED: % (%)', m, SQLERRM; END IF; RETURN 'ok - ' || m; END $$;
CREATE FUNCTION pg_temp.quest(q text) RETURNS jsonb LANGUAGE sql AS $$
    SELECT line FROM jsonb_array_elements(public.get_quest_board()->'quests') line WHERE line->>'id' = q $$;
CREATE FUNCTION pg_temp.befriend(a uuid, b uuid) RETURNS void LANGUAGE sql AS $$
    INSERT INTO public.friends (user_id, friend_id, status) VALUES (a, b, 'accepted'), (b, a, 'accepted') $$;

SELECT pg_temp.act('aaaaaaaa-6666-4000-8000-000000000001');
SELECT pg_temp.ok((pg_temp.quest('a_friends3')->>'coins')::int = 5000 AND (pg_temp.quest('a_first_message')->>'coins')::int = 1000, 'both quests are offered with their full reward');
SELECT pg_temp.befriend(auth.uid(), 'bbbbbbbb-6666-4000-8000-000000000002');
SELECT pg_temp.befriend(auth.uid(), 'cccccccc-6666-4000-8000-000000000003');
INSERT INTO public.friends (user_id, friend_id, status) VALUES (auth.uid(), 'dddddddd-6666-4000-8000-000000000004', 'pending');
SELECT pg_temp.ok((pg_temp.quest('a_friends3')->>'progress')::int = 2, 'a request that is not accepted does not count');
SELECT pg_temp.fails('SELECT public.claim_quest(''a_friends3'', ''2000-01-01'')', 'quest_not_ready', 'two friends are not enough');
UPDATE public.friends SET status = 'accepted' WHERE friend_id = 'dddddddd-6666-4000-8000-000000000004';
INSERT INTO public.friends (user_id, friend_id, status) VALUES ('dddddddd-6666-4000-8000-000000000004', auth.uid(), 'accepted');
CREATE TEMP TABLE before AS SELECT total_coins AS coins FROM public.users WHERE id = auth.uid();
SELECT public.claim_quest('a_friends3', '2000-01-01');
SELECT public.claim_quest('a_friends3', '2000-01-01');
SELECT pg_temp.ok((SELECT u.total_coins - b.coins = 5000 FROM public.users u, before b WHERE u.id = auth.uid()), 'three friends pay 5000 once');

SELECT pg_temp.ok((pg_temp.quest('a_first_message')->>'progress')::int = 0, 'no message yet');
CREATE TEMP TABLE c AS SELECT public.open_direct_chat('bbbbbbbb-6666-4000-8000-000000000002') AS id;
INSERT INTO public.chat_operational_messages (conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at)
SELECT id, auth.uid(), 'chào bạn', 'vi', gen_random_uuid(), now() FROM c;
SELECT pg_temp.act('bbbbbbbb-6666-4000-8000-000000000002');
SELECT pg_temp.ok((pg_temp.quest('a_first_message')->>'progress')::int = 0, 'receiving a message does not count');
SELECT pg_temp.act('aaaaaaaa-6666-4000-8000-000000000001');
SELECT public.claim_quest('a_first_message', '2000-01-01');
SELECT public.claim_quest('a_first_message', '2000-01-01');
SELECT pg_temp.ok((SELECT u.total_coins - b.coins = 6000 FROM public.users u, before b WHERE u.id = auth.uid()), 'the first message pays 1000 once');
ROLLBACK;
