-- Attacks a modified client could try. Synthetic users only; rolls back.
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
    SELECT set_config('request.jwt.claims', CASE WHEN p_user IS NULL THEN '{"role":"anon"}'
        ELSE json_build_object('sub', p_user, 'role', 'authenticated')::TEXT END, true),
        set_config('request.jwt.claim.sub', COALESCE(p_user::TEXT, ''), true);
$$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-7777-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
-- Runs one statement the way the API does: as the signed-in role.
CREATE FUNCTION pg_temp.api(p_role TEXT, p_sql TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE 'SET LOCAL ROLE ' || p_role;
    BEGIN EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        RESET ROLE; RETURN SQLSTATE;
    END;
    RESET ROLE; RETURN 'done';
END $$;
CREATE FUNCTION pg_temp.name_of(p_n INTEGER) RETURNS TEXT LANGUAGE sql AS $$
    SELECT display_name FROM public.users WHERE id = pg_temp.person(p_n);
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'harden' || n || '@harden.test', now(), CASE n
        WHEN 2 THEN jsonb_build_object('full_name', U&'\202EAdmin\200B  Deery', 'avatar_url', 'https://evil.example/pixel.gif')
        WHEN 3 THEN jsonb_build_object('full_name', U&'\3164\3164')
        WHEN 4 THEN jsonb_build_object('full_name', U&'Lan \+01F469\200D\+01F393')
        ELSE jsonb_build_object('full_name', 'Người ' || n) END
FROM generate_series(1, 4) AS n;

-- Profiles are out of reach of a modified client.
SELECT pg_temp.act_as(pg_temp.person(1));
SELECT pg_temp.ok(pg_temp.api('authenticated', format(
    'UPDATE public.users SET %I = %L WHERE id = auth.uid()', col, val)) = '42501', 'no direct write to users.' || col)
FROM (VALUES ('avatar_url', 'https://evil.example/a.gif'), ('account_role', 'teacher'), ('total_coins', '999999'),
    ('study_points', '9999'), ('streak_days', '999'), ('user_level', '99'), ('email', 'x@y.test'), ('phone', '+84900000001'),
    ('username', 'admin'), ('display_name', 'Admin'), ('age', '30')) AS attack(col, val);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM information_schema.column_privileges
    WHERE table_schema = 'public' AND table_name = 'users' AND privilege_type IN ('INSERT', 'UPDATE')
      AND grantee IN ('anon', 'authenticated', 'PUBLIC')), 'no column of users can be written by a client');
SELECT pg_temp.ok(pg_temp.api('authenticated', 'SELECT display_name FROM public.users WHERE id = auth.uid()') = 'done', 'the own profile can still be read');

-- Pictures come from Google or Facebook, whatever the metadata says.
SELECT pg_temp.ok((SELECT avatar_url FROM public.users WHERE id = pg_temp.person(2)) = '', 'a foreign picture is ignored at sign-up');
UPDATE auth.users SET raw_user_meta_data = raw_user_meta_data || '{"avatar_url":"https://evil.example/two.gif"}' WHERE id = pg_temp.person(1);
SELECT pg_temp.ok(public.set_my_avatar(NULL) = '', 'a foreign picture in the metadata is ignored later too');
SELECT pg_temp.ok((SELECT avatar_url FROM public.users WHERE id = pg_temp.person(1)) = '', 'and never reaches the profile');
SELECT pg_temp.ok(private.provider_avatar(jsonb_build_object('picture', url)) = CASE WHEN good THEN url ELSE '' END, 'picture address ' || url)
FROM (VALUES ('https://lh3.googleusercontent.com/a/x=s96-c', true), ('https://platform-lookaside.fbsbx.com/platform/profilepic/?asid=1', true),
    ('https://scontent.fhan2-1.fna.fbcdn.net/v/t1.jpg', true), ('https://graph.facebook.com/1/picture', true),
    ('https://lh3.googleusercontent.com@evil.example/a', false), ('https://evilgoogleusercontent.com/a', false),
    ('https://googleusercontent.com.evil.example/a', false), ('http://lh3.googleusercontent.com/a', false),
    ('https://evil.example/?https://lh3.googleusercontent.com/a', false), ('javascript:alert(1)', false)) AS t(url, good);

-- Profiles of strangers cannot be listed, phone numbers cannot be probed.
SELECT pg_temp.ok((SELECT count(*) FROM public.get_public_profiles(NULL)) = 0, 'no list, no profiles');
SELECT pg_temp.ok((SELECT count(*) FROM public.get_public_profiles()) = 0, 'no argument, no profiles');
SELECT pg_temp.ok((SELECT count(*) FROM public.get_public_profiles(ARRAY[pg_temp.person(2)])) = 1, 'a known id still works');
UPDATE public.users SET phone = '+84900000009' WHERE id = pg_temp.person(2);
SELECT pg_temp.ok(public.check_phone_available('+84900000009') AND public.check_phone_available('+84900000008'), 'a taken phone number looks like any other');
SELECT pg_temp.ok(NOT public.check_phone_available('abc'), 'a malformed phone number is still refused');

-- Names: cleaned, never refused.
SELECT pg_temp.ok(pg_temp.name_of(2) = 'Admin Deery', 'reversed and zero-width marks leave the name');
SELECT pg_temp.ok(pg_temp.name_of(3) = 'Học viên', 'a blank-looking name gets the default');
SELECT pg_temp.ok(pg_temp.name_of(4) = U&'Lan \+01F469\200D\+01F393', 'an emoji made of several parts survives');
UPDATE public.users SET display_name = repeat('a', 500) WHERE id = pg_temp.person(1);
SELECT pg_temp.ok(char_length(pg_temp.name_of(1)) = 60, 'a name has at most sixty characters');
UPDATE public.users SET display_name = 'Nguyễn Thị Ánh' WHERE id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.name_of(1) = 'Nguyễn Thị Ánh', 'a normal name is untouched');
SELECT pg_temp.fails(format('INSERT INTO private.hunt_posts (user_id, day, object_path, word) VALUES (%L, CURRENT_DATE, %L, %L)',
    pg_temp.person(1), 'x', w), 'invalid_word', 'a hidden word is refused') FROM (VALUES (U&'cat\200B'), (U&'\202Etac'), (U&'\200D')) AS t(w);
SELECT pg_temp.fails(format('SELECT public.create_class_team(%L, ''THPT A'')', U&'\3164\3164'), 'invalid_class_name', 'a blank class name is refused');
INSERT INTO public.friends (user_id, friend_id, status) VALUES (pg_temp.person(1), pg_temp.person(2), 'accepted'), (pg_temp.person(2), pg_temp.person(1), 'accepted');
SELECT pg_temp.fails(format('SELECT public.invite_duo_pet(%L, %L)', pg_temp.person(2), U&'\3164\3164'), 'invalid_name', 'a blank pet name is refused');

-- Repeated invitations are one line that calls once.
SELECT public.invite_duo_pet(pg_temp.person(2), 'Bông') IS NOT NULL;
UPDATE public.notifications SET is_read = TRUE, created_at = now() - INTERVAL '5 minutes' WHERE user_id = pg_temp.person(2) AND type = 'duo';
SELECT public.invite_duo_pet(pg_temp.person(2), 'Mây') IS NOT NULL;
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(is_read) FROM public.notifications
    WHERE user_id = pg_temp.person(2) AND type = 'duo'), 'inviting again right away does not call again');
UPDATE public.notifications SET created_at = now() - INTERVAL '11 minutes' WHERE user_id = pg_temp.person(2) AND type = 'duo';
SELECT public.invite_duo_pet(pg_temp.person(2), 'Mưa') IS NOT NULL;
SELECT pg_temp.ok((SELECT bool_and(NOT is_read) FROM public.notifications
    WHERE user_id = pg_temp.person(2) AND type = 'duo'), 'later it does');
SELECT private.notify_user(pg_temp.person(2), 'arena', 'a', 'a', '/solo-arena', 'arena:t') IS NULL;
UPDATE public.notifications SET is_read = TRUE WHERE user_id = pg_temp.person(2) AND type = 'arena';
SELECT private.notify_user(pg_temp.person(2), 'arena', 'b', 'b', '/solo-arena', 'arena:t') IS NULL;
SELECT pg_temp.ok((SELECT bool_and(NOT is_read) FROM public.notifications
    WHERE user_id = pg_temp.person(2) AND type = 'arena'), 'arena turns call every time as before');

-- A flood of visitors leaves room for people with an account.
SELECT public.create_challenge_link()->>'code' AS code \gset
SELECT public.start_challenge_attempt(:'code')->>'id' AS host \gset
UPDATE private.challenge_attempts SET finished_at = now() WHERE id = :'host';
INSERT INTO private.challenge_attempts (challenge_id, user_id, guest_number)
SELECT id, NULL, 1 FROM private.challenge_links, generate_series(1, 300) WHERE code = :'code';
SELECT pg_temp.act_as(NULL);
SELECT pg_temp.fails(format('SELECT public.start_challenge_attempt(%L)', :'code'), 'challenge_full', 'three hundred visitors at most');
SELECT pg_temp.act_as(pg_temp.person(2));
SELECT pg_temp.ok(public.start_challenge_attempt(:'code') ? 'questions', 'a friend with an account still gets in');
UPDATE private.challenge_attempts SET started_at = now() - INTERVAL '11 minutes' WHERE user_id IS NULL;
SELECT pg_temp.act_as(NULL);
SELECT pg_temp.ok(public.start_challenge_attempt(:'code') ? 'questions', 'empty visits make room again');

-- A class of the race opens with the eight-letter code of its study class.
SELECT pg_temp.act_as(pg_temp.person(3));
SELECT public.create_class_team('12A9', 'THPT Thử')->'mine'->>'code' AS class_code \gset
SELECT pg_temp.ok(length(:'class_code') = 8, 'a new class code has eight characters');

-- The daily scan limit has its own suite: scan_quota_security.sql.

-- Lessons are claims of the device: a forged one earns no more than a real one.
SELECT pg_temp.act_as(pg_temp.person(1));
INSERT INTO public.user_settings (user_id, daily_target_words, time_zone) VALUES (pg_temp.person(1), 10, 'Asia/Ho_Chi_Minh')
ON CONFLICT (user_id) DO UPDATE SET daily_target_words = 10, time_zone = 'Asia/Ho_Chi_Minh';
SELECT (public.ensure_daily_mission('Asia/Ho_Chi_Minh')).target_words;
CREATE FUNCTION pg_temp.lesson(p_session TEXT, p_words INTEGER) RETURNS INTEGER LANGUAGE sql AS $$
    SELECT (public.sync_lesson_completion(p_session || ':completion', p_session, (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE,
        p_words, p_words, repeat('a', 32), 'v1', 'v1', jsonb_build_object(
            'items', (SELECT jsonb_agg(jsonb_build_object('id', 'i' || n)) FROM generate_series(1, p_words) AS n),
            'attempts', jsonb_build_array(jsonb_build_object('verdicts',
                (SELECT jsonb_agg(jsonb_build_object('item_id', 'i' || n, 'is_correct', TRUE)) FROM generate_series(1, p_words) AS n)))),
        now())).reward_yuzu;
$$;
SELECT pg_temp.fails('SELECT pg_temp.lesson(''big'', 501)', 'lesson_too_large', 'a lesson of 501 words is refused');
SELECT pg_temp.ok(pg_temp.lesson('fake', 500) = 150, 'the largest lesson still pays the normal maximum');
SELECT pg_temp.ok((SELECT private.quest_progress(pg_temp.person(1), quest, '-infinity', CURRENT_DATE + 3, 'Asia/Ho_Chi_Minh')
    FROM private.quests AS quest WHERE quest.id = 'j8_words') = 100, 'quests count at most a hundred words of one lesson');

-- A script cannot flood a conversation.
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code, proficiency_level)
VALUES (pg_temp.person(1), 'vi', 'en', 'beginner'), (pg_temp.person(2), 'vi', 'en', 'beginner') ON CONFLICT DO NOTHING;
SELECT public.open_direct_chat(pg_temp.person(2)) AS chat \gset
INSERT INTO public.chat_operational_messages (conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at)
SELECT :'chat', pg_temp.person(1), 'xin chào', 'vi', gen_random_uuid(), now() FROM generate_series(1, 119);
INSERT INTO public.chat_operational_messages (conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at)
VALUES (:'chat', pg_temp.person(1), 'tin 120', 'vi', gen_random_uuid(), now());
SELECT pg_temp.fails(format('INSERT INTO public.chat_operational_messages (conversation_id, sender_id, raw_text, source_language_code, client_generated_id, client_created_at) VALUES (%L, %L, ''x'', ''vi'', gen_random_uuid(), now())',
    :'chat', pg_temp.person(1)), 'chat_rate_limited', 'message 121 within a minute waits');

SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM information_schema.role_table_grants WHERE table_schema = 'public'
    AND grantee IN ('anon', 'authenticated', 'PUBLIC') AND privilege_type IN ('TRUNCATE', 'TRIGGER', 'REFERENCES')), 'no client role can empty a table');
-- The whole database.
SELECT pg_temp.ok((SELECT file_size_limit = 20971520 AND 'image/webp' = ANY(allowed_mime_types)
    FROM storage.buckets WHERE id = 'photo_notes'), 'the photo library takes photos only');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_class WHERE relkind IN ('r', 'p') AND NOT relrowsecurity
    AND relnamespace IN ('public'::regnamespace, 'private'::regnamespace)), 'every table has row security');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc AS p WHERE p.prosecdef
    AND p.pronamespace IN ('public'::regnamespace, 'private'::regnamespace)
    AND NOT EXISTS (SELECT 1 FROM pg_depend AS d WHERE d.objid = p.oid AND d.deptype = 'e')
    AND NOT COALESCE('search_path=""' = ANY(p.proconfig), FALSE)), 'every definer function has an empty search path');
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', f, 'EXECUTE') AND NOT has_function_privilege('anon', f, 'EXECUTE'), f || ' is internal')
FROM unnest(ARRAY['private.hidden_text_pattern()', 'private.clean_display_name()', 'private.reject_hidden_text()',
    'private.check_scan_budget()', 'private.check_lesson_claim()', 'private.limit_chat_flood()', 'private.notify_user(uuid,text,text,text,text,text)', 'private.apply_coin_event(uuid,integer,text,text,text)']) AS f;
ROLLBACK;
