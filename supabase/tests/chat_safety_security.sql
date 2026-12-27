\set ON_ERROR_STOP on
BEGIN;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::uuid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', n || '@safety.test', now(), jsonb_build_object('display_name', n)
FROM (VALUES ('aaaaaaaa-7777-4000-8000-000000000001','an'),('bbbbbbbb-7777-4000-8000-000000000002','binh'),('cccccccc-7777-4000-8000-000000000003','admin')) v(id,n);
INSERT INTO private.admin_emails (email) VALUES ('admin@safety.test') ON CONFLICT DO NOTHING;
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
SELECT id, 'vi', 'en' FROM public.users WHERE id::text LIKE '%-7777-%'
ON CONFLICT (user_id) DO UPDATE SET native_language_code = 'vi', learning_language_code = 'en';
INSERT INTO public.friends (user_id, friend_id, status) VALUES
 ('aaaaaaaa-7777-4000-8000-000000000001','bbbbbbbb-7777-4000-8000-000000000002','accepted'),
 ('bbbbbbbb-7777-4000-8000-000000000002','aaaaaaaa-7777-4000-8000-000000000001','accepted');

CREATE FUNCTION pg_temp.ok(p boolean, m text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', m; END IF; RETURN 'ok - ' || m; END $$;
CREATE FUNCTION pg_temp.act(p uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true), set_config('request.jwt.claim.sub', p::text, true); $$;
CREATE FUNCTION pg_temp.fails(q text, expected text, m text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN EXECUTE q; RAISE EXCEPTION 'FAILED: % (no error)', m;
EXCEPTION WHEN OTHERS THEN IF SQLERRM NOT LIKE '%' || expected || '%' THEN RAISE EXCEPTION 'FAILED: % (%)', m, SQLERRM; END IF; RETURN 'ok - ' || m; END $$;
CREATE FUNCTION pg_temp.say(c uuid, t text) RETURNS uuid LANGUAGE sql AS $$
    INSERT INTO public.chat_operational_messages (conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at)
    VALUES (c, auth.uid(), t, 'vi', gen_random_uuid(), now()) RETURNING id $$;

SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.set_user_block(uuid, boolean)', 'execute')
    AND NOT has_function_privilege('anon', 'public.report_chat(text, uuid, uuid)', 'execute'), 'signed-out callers are refused');
SELECT pg_temp.ok(NOT has_table_privilege('authenticated', 'private.chat_reports', 'select, insert, update, delete')
    AND NOT has_table_privilege('authenticated', 'private.user_blocks', 'select, insert, update, delete'), 'the safety tables are closed');

SELECT pg_temp.act('aaaaaaaa-7777-4000-8000-000000000001');
CREATE TEMP TABLE c AS SELECT public.open_direct_chat('bbbbbbbb-7777-4000-8000-000000000002') AS id;
GRANT SELECT ON c TO authenticated;
SET LOCAL ROLE authenticated;
CREATE TEMP TABLE m AS SELECT pg_temp.say(id, 'chào bạn, mình thích lon nước này') AS id FROM c;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM m), 'friends can write, and ordinary words pass');
SELECT pg_temp.fails('SELECT pg_temp.say(id, ''đồ ĐỊT!'') FROM c', 'chat_content_blocked', 'an insult is refused');
SELECT pg_temp.ok(NOT public.chat_text_allowed('what the FUCK') AND public.chat_text_allowed('Scunthorpe'), 'whole words only');

SELECT pg_temp.act('bbbbbbbb-7777-4000-8000-000000000002');
SELECT public.set_direct_messages(false);
SELECT pg_temp.ok(NOT (public.get_chat_safety()->>'direct_messages')::boolean, 'the switch is remembered');
SELECT pg_temp.act('aaaaaaaa-7777-4000-8000-000000000001');
SELECT pg_temp.fails('SELECT pg_temp.say(id, ''còn đó không'') FROM c', 'row-level security', 'nobody writes to someone who turned messages off');
SELECT pg_temp.act('bbbbbbbb-7777-4000-8000-000000000002');
SELECT public.set_direct_messages(true);

SELECT public.report_chat('harassment', NULL, id) FROM m;
SELECT public.report_chat('harassment', NULL, id) FROM m;
SELECT public.report_chat('spam', 'aaaaaaaa-7777-4000-8000-000000000001');
SELECT pg_temp.fails('SELECT public.report_chat(''spam'', auth.uid())', 'invalid_request', 'nobody reports themselves');
SELECT public.set_user_block('aaaaaaaa-7777-4000-8000-000000000001', true);
SELECT pg_temp.ok(jsonb_array_length(public.get_chat_safety()->'blocked') = 1, 'the blocked account is listed');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.chat_operational_messages WHERE id IN (SELECT id FROM m)), 'the blocker no longer sees the messages');
SELECT pg_temp.act('aaaaaaaa-7777-4000-8000-000000000001');
SELECT pg_temp.fails('SELECT pg_temp.say(id, ''sao chặn mình'') FROM c', 'row-level security', 'the blocked account cannot write');
SELECT pg_temp.fails('SELECT public.send_friend_request(''bbbbbbbb-7777-4000-8000-000000000002'')', 'user_blocked', 'or ask to be friends again');
RESET ROLE;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.friends WHERE user_id::text LIKE '%-7777-%'), 'blocking ends the friendship');

SELECT pg_temp.act('cccccccc-7777-4000-8000-000000000003');
SELECT pg_temp.ok((SELECT count(*) = 2 FROM jsonb_array_elements(public.admin_reports()) r WHERE r->>'owner_id' LIKE '%-7777-%'), 'the admin sees one line for the message and one for the account');
SELECT public.admin_hide_content('chat', id, true) FROM m;
SELECT public.admin_hide_content('chat_ban', 'aaaaaaaa-7777-4000-8000-000000000001', true);
SELECT pg_temp.ok((SELECT moderation_state = 'removed' FROM public.chat_operational_messages WHERE id IN (SELECT id FROM m)), 'the message is removed');
SELECT public.set_user_block('aaaaaaaa-7777-4000-8000-000000000001', false);
SELECT pg_temp.act('bbbbbbbb-7777-4000-8000-000000000002');
SELECT public.set_user_block('aaaaaaaa-7777-4000-8000-000000000001', false);
INSERT INTO public.friends (user_id, friend_id, status) VALUES
 ('aaaaaaaa-7777-4000-8000-000000000001','bbbbbbbb-7777-4000-8000-000000000002','accepted'),
 ('bbbbbbbb-7777-4000-8000-000000000002','aaaaaaaa-7777-4000-8000-000000000001','accepted');
SELECT pg_temp.act('aaaaaaaa-7777-4000-8000-000000000001');
SET LOCAL ROLE authenticated;
SELECT pg_temp.fails('SELECT pg_temp.say(id, ''xin lỗi nhé'') FROM c', 'row-level security', 'a banned account cannot chat');
SELECT pg_temp.fails('SELECT public.admin_reports()', 'admin', 'only admins read reports');
RESET ROLE;
SELECT pg_temp.act('cccccccc-7777-4000-8000-000000000003');
SELECT public.admin_hide_content('user', 'aaaaaaaa-7777-4000-8000-000000000001', false);
SELECT pg_temp.act('aaaaaaaa-7777-4000-8000-000000000001');
SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(pg_temp.say(id, 'xin lỗi nhé') IS NOT NULL, 'lifting the ban lets them write again') FROM c;
RESET ROLE;
ROLLBACK;
