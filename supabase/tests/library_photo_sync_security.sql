-- Photo and album sync between the devices of one account. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
-- Runs one statement as a client; returns 'ok' or the SQLSTATE.
CREATE FUNCTION pg_temp.try(p_sql TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN EXECUTE p_sql; RETURN 'ok'; EXCEPTION WHEN OTHERS THEN RETURN SQLSTATE; END $$;
CREATE FUNCTION pg_temp.act_as(p_id UUID) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::uuid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', id || '@sync.test', now(), '{"display_name":"S"}'
FROM unnest(ARRAY['a1111111-1111-4111-8111-111111111111','b2222222-2222-4222-8222-222222222222']) AS id;
INSERT INTO public.photo_notes (id, user_id, image_path, note_title) VALUES
    ('a1111111-1111-4111-8111-00000000000a','a1111111-1111-4111-8111-111111111111','a','A'),
    ('b2222222-2222-4222-8222-00000000000b','b2222222-2222-4222-8222-222222222222','b','B');
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO authenticated, anon;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %I TO authenticated, anon', (SELECT nspname FROM pg_namespace WHERE oid = pg_my_temp_schema())); END $$;

SELECT pg_temp.act_as('a1111111-1111-4111-8111-111111111111');
SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(pg_temp.try($q$INSERT INTO public.library_albums VALUES ('a1111111-1111-4111-8111-0000000000a1','a1111111-1111-4111-8111-111111111111','Bếp','🍳',false,now(),now(),NULL)$q$) = 'ok', 'an owner saves an album');
SELECT pg_temp.ok(pg_temp.try($q$INSERT INTO public.library_album_photo_notes VALUES ('a1111111-1111-4111-8111-0000000000a1','a1111111-1111-4111-8111-00000000000a','a1111111-1111-4111-8111-111111111111',now(),NULL)$q$) = 'ok', 'an owner adds their photo');
SELECT pg_temp.ok(pg_temp.try($q$INSERT INTO public.library_album_photo_notes VALUES ('a1111111-1111-4111-8111-0000000000a1','b2222222-2222-4222-8222-00000000000b','a1111111-1111-4111-8111-111111111111',now(),NULL)$q$) = '42501', 'another person''s photo cannot be added');
SELECT pg_temp.ok(pg_temp.try($q$INSERT INTO public.library_albums VALUES (gen_random_uuid(),'b2222222-2222-4222-8222-222222222222','X','x',false,now(),now(),NULL)$q$) = '42501', 'an album cannot be saved for someone else');
SELECT pg_temp.ok(pg_temp.try($q$DELETE FROM public.library_albums$q$) = '42501', 'clients cannot hard-delete albums');
RESET ROLE;
SELECT pg_temp.act_as('b2222222-2222-4222-8222-222222222222');
SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.library_albums), 'another person cannot read the album');
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.library_album_photo_notes), 'another person cannot read its photos');
SELECT pg_temp.ok((SELECT bool_and(user_id = 'b2222222-2222-4222-8222-222222222222') FROM public.library_change_events), 'the change feed only shows own rows');
SELECT pg_temp.ok(pg_temp.try($q$INSERT INTO public.library_album_photo_notes VALUES ('a1111111-1111-4111-8111-0000000000a1','b2222222-2222-4222-8222-00000000000b','b2222222-2222-4222-8222-222222222222',now(),NULL)$q$) = '23503', 'a photo cannot enter another person''s album');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.ok(pg_temp.try('SELECT 1 FROM public.library_albums') = '42501', 'signed-out visitors have no access');
RESET ROLE;
DELETE FROM public.photo_notes WHERE id = 'a1111111-1111-4111-8111-00000000000a';
SELECT pg_temp.ok((SELECT count(*) = 0 FROM public.library_album_photo_notes WHERE user_id = 'a1111111-1111-4111-8111-111111111111'), 'purging a photo removes it from albums');
SELECT pg_temp.ok((SELECT count(*) = 3 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND tablename IN ('library_change_events','library_albums','library_album_photo_notes')), 'other devices are told at once');
SELECT pg_temp.ok((SELECT column_default = 'false' FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'user_settings' AND column_name = 'photo_sync_enabled'), 'sync is off until the person turns it on');
ROLLBACK;
