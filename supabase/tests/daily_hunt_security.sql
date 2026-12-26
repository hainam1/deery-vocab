-- The daily word hunt. Synthetic users only; rolls back.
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
\set a '''aaaaaaaa-5555-4000-8000-000000000001'''
\set b '''bbbbbbbb-5555-4000-8000-000000000002'''
\set c '''cccccccc-5555-4000-8000-000000000003'''
\set d '''dddddddd-5555-4000-8000-000000000004'''
\set e '''eeeeeeee-5555-4000-8000-000000000005'''
\set pa '''aaaaaaaa-5555-4000-8000-000000000001/00000000-0000-4000-8000-00000000000a.webp'''
\set pb '''bbbbbbbb-5555-4000-8000-000000000002/00000000-0000-4000-8000-00000000000b.jpg'''
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT id::UUID, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       name || '@hunt.test', now(), jsonb_build_object('display_name', name)
FROM (VALUES (:a,'An'),(:b,'Binh'),(:c,'Chi'),(:d,'Dung'),(:e,'Em')) AS v(id, name);
INSERT INTO public.friends (user_id, friend_id, status)
SELECT x::UUID, y::UUID, 'accepted' FROM (VALUES (:a,:b),(:b,:a),(:c,:b),(:b,:c),(:e,:b),(:b,:e)) AS v(x, y) ON CONFLICT DO NOTHING;
CREATE FUNCTION pg_temp.can_read(p_path TEXT) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE n INTEGER;
BEGIN
    SET LOCAL ROLE authenticated;
    SELECT count(*) INTO n FROM storage.objects WHERE bucket_id = 'daily_hunt' AND name = p_path;
    RESET ROLE;
    RETURN n;
END $$;

SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails('SELECT public.get_daily_hunt()', 'unauthenticated', 'an account is required');
SELECT pg_temp.ok((SELECT count(*) = 60 AND max(position) = 60 FROM private.hunt_prompts), 'sixty days without a repeat');
SELECT pg_temp.ok((SELECT count(DISTINCT private.hunt_state(:a, private.shop_day() + n)->>'prompt') = 60 FROM generate_series(0, 59) AS n), 'every day has its prompt');

-- Uploading, as the Storage service does it.
SELECT pg_temp.act_as(:b);
SET LOCAL ROLE authenticated;
INSERT INTO storage.objects (bucket_id, name) VALUES ('daily_hunt', :pb);
RESET ROLE;
SELECT pg_temp.fails(format('SET LOCAL ROLE authenticated; INSERT INTO storage.objects (bucket_id, name) VALUES (''daily_hunt'', %L)', :pa), '%row-level security%', 'only into the own folder');
RESET ROLE;
SELECT pg_temp.fails('SELECT public.post_daily_hunt(''nope'', ''cup'')', 'photo_missing', 'a post needs a photo');
SELECT pg_temp.fails(format('SELECT public.post_daily_hunt(%L, ''<b>'')', :pb), 'invalid_word', 'and a clean word');
SELECT pg_temp.ok((public.get_daily_hunt()->>'mine') IS NULL, 'uploading alone posts nothing');
SELECT pg_temp.ok((public.post_daily_hunt(:pb, '  red   cup ', 'cái cốc đỏ')->'mine'->>'word') = 'red cup', 'the owner posts');
SELECT pg_temp.fails(format('SELECT public.post_daily_hunt(%L, ''cup'')', :pb), 'hunt_posted_today', 'one photo a day');
SELECT pg_temp.ok((SELECT sum(amount) = 5 FROM public.coin_ledger WHERE user_id = :b AND source_key LIKE 'hunt:%'), 'which pays a little');
SELECT id AS post FROM private.hunt_posts WHERE user_id = :b \gset

-- Seeing friends.
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok((SELECT (j->>'friends_posted')::INTEGER = 1 AND jsonb_array_length(j->'posts') = 0 FROM (SELECT public.get_daily_hunt() AS j) s), 'before posting only the number shows');
SELECT pg_temp.ok(pg_temp.can_read(:pb) = 0, 'and the file stays closed');
SELECT pg_temp.fails(format('SELECT public.react_daily_hunt(%L, ''love'')', :'post'), 'post_missing', 'nor can it get a sticker');
INSERT INTO storage.objects (bucket_id, name) VALUES ('daily_hunt', :pa);
SELECT pg_temp.fails(format('SELECT public.post_daily_hunt(%L, ''cup'')', :pb), 'photo_missing', 'not with the photo of somebody else');
SELECT pg_temp.ok(jsonb_array_length(public.post_daily_hunt(:pa, 'apple')->'posts') = 1, 'posting opens the photos of friends');
SELECT pg_temp.ok(pg_temp.can_read(:pb) = 1, 'and their files');
SELECT pg_temp.ok((public.react_daily_hunt(:'post', 'love')->'reactions'->>'love')::INTEGER = 1, 'a sticker');
SELECT pg_temp.ok((SELECT j->'reactions' = '{"wow": 1}' AND j->>'my_reaction' = 'wow' FROM (SELECT public.react_daily_hunt(:'post', 'wow') AS j) s), 'one per person');
SELECT pg_temp.ok((public.react_daily_hunt(:'post', NULL)->>'my_reaction') IS NULL, 'which can be taken off');
SELECT pg_temp.fails(format('SELECT public.react_daily_hunt(%L, ''rude'')', :'post'), 'invalid_sticker', 'only the four stickers');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.notifications WHERE user_id = :b AND type = 'hunt'), 'the owner hears once');

-- Not a friend.
SELECT pg_temp.act_as(:d);
INSERT INTO private.hunt_posts (user_id, day, object_path, word) VALUES (:d, private.shop_day(), 'd', 'x'), (:c, private.shop_day(), 'c', 'x'), (:e, private.shop_day(), 'e', 'x');
SELECT pg_temp.ok(jsonb_array_length(public.get_daily_hunt()->'posts') = 0 AND pg_temp.can_read(:pb) = 0, 'strangers see nothing');
SELECT pg_temp.fails(format('SELECT public.report_daily_hunt(%L)', :'post'), 'post_missing', 'and cannot report blindly');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM private.hunt_posts WHERE id = :'post' AND user_id = :b) AND public.withdraw_daily_hunt(:'post') IS NOT NULL
    AND EXISTS (SELECT 1 FROM private.hunt_posts WHERE id = :'post'), 'nor withdraw the photo of another person');

-- Reports.
SELECT pg_temp.act_as(:a);
SELECT public.report_daily_hunt(:'post');
SELECT pg_temp.ok(jsonb_array_length(public.get_daily_hunt()->'posts') = 0 AND pg_temp.can_read(:pb) = 0, 'a report hides it for the reporter');
SELECT pg_temp.act_as(:c);
SELECT pg_temp.ok(jsonb_array_length(public.get_daily_hunt()->'posts') = 1, 'not yet for others');
SELECT public.report_daily_hunt(:'post');
SELECT pg_temp.act_as(:e);
SELECT public.report_daily_hunt(:'post');
SELECT pg_temp.ok((SELECT hidden FROM private.hunt_posts WHERE id = :'post'), 'three reports hide it for everybody');

-- Yesterday, and older.
UPDATE private.hunt_posts SET hidden = FALSE, day = day - 1 WHERE user_id IN (:a, :b);
DELETE FROM private.hunt_reports;
SELECT pg_temp.act_as(:a);
SELECT pg_temp.ok(jsonb_array_length(public.get_daily_hunt(TRUE)->'posts') = 1, 'yesterday can still be seen');
SELECT pg_temp.ok(jsonb_array_length(public.get_daily_hunt()->'posts') = 0, 'today starts closed again');
UPDATE private.hunt_posts SET day = day - 1 WHERE user_id IN (:a, :b);
UPDATE storage.objects SET created_at = now() - INTERVAL '2 days' WHERE bucket_id = 'daily_hunt';
SELECT pg_temp.ok(pg_temp.can_read(:pb) = 0, 'after two days it is closed for good');
SELECT pg_temp.ok(public.get_daily_hunt()->'old_files' ? :pa, 'and the owner''s app is told to delete the file');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.hunt_posts WHERE user_id = :a), 'the post itself is gone');

SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname ~ 'hunt' AND p.pronamespace IN ('public'::regnamespace,'private'::regnamespace)
    AND has_function_privilege('anon', p.oid, 'EXECUTE')), 'visitors can call none of this');
SELECT pg_temp.ok((SELECT array_agg(p.proname ORDER BY p.proname) = ARRAY['can_add_hunt_photo','can_moderate_hunt_photo','can_read_hunt_photo']::NAME[] FROM pg_proc p WHERE p.proname ~ 'hunt' AND p.pronamespace = 'private'::regnamespace
    AND has_function_privilege('authenticated', p.oid, 'EXECUTE')), 'only the three storage rules are reachable');
ROLLBACK;
