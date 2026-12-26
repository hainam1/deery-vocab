-- Run as postgres on a migrated database; everything is rolled back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_what TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN IF p_ok IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', p_what; END IF; RETURN 'ok ' || p_what; END $$;
CREATE FUNCTION pg_temp.fails(p_sql TEXT, p_error TEXT, p_what TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    BEGIN EXECUTE p_sql; EXCEPTION WHEN OTHERS THEN RETURN pg_temp.ok(SQLERRM LIKE p_error, p_what || ' (' || SQLERRM || ')'); END;
    RAISE EXCEPTION 'FAILED: % was allowed', p_what;
END $$;
CREATE FUNCTION pg_temp.act(p_user TEXT) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, TRUE),
           set_config('request.jwt.claim.sub', p_user, TRUE); $$;
\set a '''eeeeeeee-0000-4000-8000-000000000001'''
\set b '''eeeeeeee-0000-4000-8000-000000000002'''
\set c '''eeeeeeee-0000-4000-8000-000000000003'''
\set chat '''eeeeeeee-0000-4000-8000-00000000000a'''
INSERT INTO auth.users (id, instance_id, aud, role, email)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', id || '@read.test' FROM unnest(ARRAY[:a, :b, :c]) AS id;
INSERT INTO public.users (id, email, display_name, username)
SELECT id::UUID, id || '@read.test', 'Reader', 'read_' || right(id, 3) FROM unnest(ARRAY[:a, :b, :c]) AS id ON CONFLICT (id) DO NOTHING;
INSERT INTO public.chat_conversations (id, kind, participant_low, participant_high) VALUES (:chat, 'direct', :a, :b);
INSERT INTO public.chat_members (conversation_id, user_id) VALUES (:chat, :a), (:chat, :b) ON CONFLICT DO NOTHING;

SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.mark_chat_read(uuid,timestamptz)', 'EXECUTE'), 'visitors cannot mark a chat');
SELECT pg_temp.ok(NOT has_table_privilege('anon', 'public.chat_read_positions', 'SELECT'), 'visitors see nothing');
SELECT pg_temp.ok(NOT has_table_privilege('authenticated', 'public.chat_read_positions', 'INSERT, UPDATE, DELETE'), 'members write only through the function');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename = 'chat_read_positions'), 'other devices are told');

SET LOCAL ROLE authenticated;
SELECT pg_temp.act(:a);
SELECT public.mark_chat_read(:chat, NOW() - INTERVAL '1 hour');
SELECT pg_temp.ok((SELECT last_read_at = NOW() - INTERVAL '1 hour' FROM public.chat_read_positions WHERE conversation_id = :chat), 'the first position is kept');
SELECT public.mark_chat_read(:chat, NOW() - INTERVAL '1 day');
SELECT pg_temp.ok((SELECT last_read_at = NOW() - INTERVAL '1 hour' FROM public.chat_read_positions WHERE conversation_id = :chat), 'an older one changes nothing');
SELECT public.mark_chat_read(:chat, NOW() + INTERVAL '1 year');
SELECT pg_temp.ok((SELECT last_read_at <= clock_timestamp() FROM public.chat_read_positions WHERE conversation_id = :chat), 'a wrong clock cannot hide future messages');
SELECT pg_temp.fails(format('SELECT public.mark_chat_read(%L, %s)', :chat, at), 'invalid_read_position', 'time ' || at) FROM unnest(ARRAY['NULL', '''infinity''']) AS at;
SELECT pg_temp.fails('SELECT public.mark_chat_read(NULL, NOW())', 'invalid_read_position', 'no conversation');
SELECT pg_temp.act(:b);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.chat_read_positions WHERE conversation_id = :chat), 'the friend cannot see how far you read');
SELECT pg_temp.act(:c);
SELECT pg_temp.fails(format('SELECT public.mark_chat_read(%L, NOW())', :chat), 'chat_member_required', 'a stranger marking the chat');
SELECT set_config('request.jwt.claims', '{}', TRUE), set_config('request.jwt.claim.sub', '', TRUE);
SELECT pg_temp.fails(format('SELECT public.mark_chat_read(%L, NOW())', :chat), 'unauthenticated', 'nobody');
RESET ROLE;
DELETE FROM public.users WHERE id = :a;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.chat_read_positions WHERE user_id = :a), 'deleting the account removes it');
ROLLBACK;
