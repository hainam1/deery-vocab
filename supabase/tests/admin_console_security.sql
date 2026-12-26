-- Admin pages and app reports. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-8888-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
-- Runs one statement as a signed-in person (0 = nobody) and returns its value or error.
CREATE FUNCTION pg_temp.api(p_n INTEGER, p_sql TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
DECLARE v_out TEXT;
BEGIN
    PERFORM set_config('request.jwt.claims', CASE WHEN p_n = 0 THEN '' ELSE
        jsonb_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT END, TRUE);
    EXECUTE 'SET LOCAL ROLE ' || CASE WHEN p_n = 0 THEN 'anon' ELSE 'authenticated' END;
    BEGIN EXECUTE p_sql INTO v_out;
    EXCEPTION WHEN OTHERS THEN RESET ROLE; RETURN SQLSTATE || ' ' || SQLERRM;
    END;
    RESET ROLE; RETURN v_out;
END $$;
-- 1 is the admin, 2 has the second admin address unconfirmed, 3 is anyone, 4 is banned.
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, banned_until)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'Admin' || n || '@admin.test', CASE WHEN n <> 2 THEN now() END, CASE WHEN n = 4 THEN now() + INTERVAL '1 day' END
FROM generate_series(1, 4) AS n;
INSERT INTO public.users (id, email, username, display_name, total_coins)
SELECT pg_temp.person(n), 'admin' || n || '@admin.test', 'person_' || n, 'Người ' || n, 100
FROM generate_series(1, 4) AS n
ON CONFLICT (id) DO UPDATE SET total_coins = 100, username = EXCLUDED.username;
INSERT INTO private.admin_emails VALUES ('admin1@admin.test'), ('admin2@admin.test'), ('admin4@admin.test');

-- Rights
CREATE TEMP TABLE page (call TEXT);
INSERT INTO page VALUES
    ('SELECT public.admin_overview()'), ('SELECT public.admin_users()'), ('SELECT public.admin_scans()'),
    ('SELECT public.admin_economy()'), ('SELECT public.admin_learning()'), ('SELECT public.admin_feedback()'),
    ('SELECT public.admin_reports()'), ('SELECT public.admin_gift_codes()'), ('SELECT public.admin_app_health()'),
    ('SELECT public.admin_system()'), ('SELECT public.admin_history()'), ('SELECT public.admin_announcements()'), ('SELECT public.admin_online()'),
    (format('SELECT public.admin_user(%L)', pg_temp.person(3)));
CREATE TEMP TABLE action (call TEXT);
INSERT INTO action VALUES
    ('SELECT public.admin_create_gift_codes(''FREECOINS'', 1, ''coins'', 100, NULL, NULL, '''')'),
    (format('SELECT public.admin_give_reward(%L, %L, ''coins'', 500, '''')', gen_random_uuid(), pg_temp.person(3))),
    (format('SELECT public.admin_hide_content(''hunt'', %L, TRUE)', gen_random_uuid())),
    (format('SELECT public.admin_handle_feedback(%L, TRUE)', gen_random_uuid())),
    (format('SELECT public.admin_set_gift_code(%L, FALSE)', gen_random_uuid())),
    ('SELECT public.admin_fix_error(''x'', TRUE)'),
    ('SELECT public.admin_create_announcement(''Tin'', '''', '''', '''', NULL, NULL, now() + INTERVAL ''1 day'')'),
    (format('SELECT public.admin_set_announcement(%L, FALSE)', gen_random_uuid()));
SELECT pg_temp.ok(count(*) = (SELECT count(*) FROM page) + (SELECT count(*) FROM action),
    'the test knows every admin function')
FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname LIKE 'admin\_%' AND proname <> 'admin_me';
SELECT pg_temp.ok(bool_and(pg_temp.api(0, call) LIKE '42501 permission denied%'), 'a visitor can call no admin function')
FROM (SELECT * FROM page UNION ALL SELECT * FROM action) AS everything;
SELECT pg_temp.ok(bool_and(pg_temp.api(who, call) LIKE '42501 admin_required%'), 'person ' || who || ' is refused everywhere')
FROM (SELECT * FROM page UNION ALL SELECT * FROM action) AS everything, unnest(ARRAY[2, 3, 4]) AS who GROUP BY who;
SELECT pg_temp.ok(total_coins = 100, 'the refused reward paid nothing') FROM public.users WHERE id = pg_temp.person(3);
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT public.admin_me()') = 'true' AND pg_temp.api(3, 'SELECT public.admin_me()') = 'false',
    'only the admin sees the entry');
SELECT pg_temp.ok(bool_and(pg_temp.api(who, call) LIKE '42501%'), 'the admin list and reports are out of reach for person ' || who)
FROM unnest(ARRAY['SELECT count(*) FROM private.admin_emails', 'INSERT INTO private.admin_emails VALUES (''admin3@admin.test'')',
    'SELECT count(*) FROM private.admin_log', 'DELETE FROM private.admin_log', 'SELECT count(*) FROM private.app_days',
    'SELECT count(*) FROM private.app_errors', 'SELECT count(*) FROM private.active_days', 'SELECT private.is_admin()',
    'SELECT private.log_admin(''x'', ''y'')']) AS call, unnest(ARRAY[1, 3]) AS who GROUP BY who;

-- App reports
SELECT pg_temp.ok(pg_temp.api(0, 'SELECT public.log_app_open(''web'', ''1'')') LIKE '42501%'
    AND pg_temp.api(0, 'SELECT public.report_app_error(''a'', ''b'', ''web'', ''1'')') LIKE '42501%', 'a visitor reports nothing');
SELECT pg_temp.ok(count(pg_temp.api(3, 'SELECT public.log_app_open(''web'', ''1.0'', 900)')) = 3, 'three openings')
FROM generate_series(1, 3);
SELECT pg_temp.ok(count(*) = 1 AND max(opens) = 3 AND max(start_ms) = 900, 'openings of one day are one line')
FROM private.app_days WHERE user_id = pg_temp.person(3);
SELECT pg_temp.ok(count(pg_temp.api(3, format('SELECT public.report_app_error(%L, %L, ''web'', ''1.0'')',
    'Boom ' || n || ' for an@mail.test at https://a.test/x?token=abc', '#0 main 0f8fad5b-d9cb-469f-a165-70867728950e'))) = 40,
    'forty errors sent') FROM generate_series(1, 40) AS n;
SELECT pg_temp.ok(count(*) = 1 AND sum(times) = 30, 'one kind of error is one line, thirty a day at most')
FROM private.app_errors WHERE message LIKE 'Boom%';
SELECT pg_temp.ok(message LIKE 'Boom % for [email] at https://a.test/x' AND stack = '#0 main [id]',
    'addresses, ids and link parameters are removed') FROM private.app_errors WHERE message LIKE 'Boom%';

SELECT pg_temp.ok(private.scrub_error(dirty) = clean, 'scrubbed: ' || clean) FROM (VALUES
    ('GoException: /login-callback#access_token=aaa.bbb&refresh_token=v1xyz12345ab&email=linh.tran%40gmail.com end', 'GoException: /login-callback end'),
    ('to linh.tran%40gmail.com now', 'to [email] now'), ('phone +84 912 345 678 or 0912.345.678', 'phone [number] or [number]'),
    ('{"refresh_token":"v1xyz", "a": 1}', '{"refresh_token":"[key]", "a": 1}'),
    ('Key (username)=(linh_tran) already exists.', 'Key (username)=([value]) already exists.'),
    ('type ''Null'' is not a subtype of type ''String?''', 'type ''Null'' is not a subtype of type ''String?'''),
    ('#0 main (package:a/b.dart:12:34)', '#0 main (package:a/b.dart:12:34)'),
    ('No route for /home#/x, overflowed by 12.5 pixels', 'No route for /home#/x, overflowed by 12.5 pixels')) AS line(dirty, clean);
INSERT INTO private.app_errors (fingerprint, message, stack, platform, app_version, last_seen)
SELECT 'made-up-' || n, 'made up', '', 'web', '1', now() - INTERVAL '1 day' FROM generate_series(1, 2000) AS n;
SELECT pg_temp.api(4, 'SELECT public.report_app_error(''A real one'', '''', ''web'', ''1'')');
SELECT pg_temp.ok(count(*) = 1, 'a full table still takes a new error') FROM private.app_errors WHERE message = 'A real one';
DELETE FROM private.app_errors WHERE fingerprint LIKE 'made-up-%';

-- Pages answer
SELECT pg_temp.ok(bool_and(jsonb_typeof(answer) IN ('object', 'array')), 'the admin can open every page')
FROM (SELECT pg_temp.api(1, call)::JSONB AS answer FROM page) AS opened;
SELECT pg_temp.ok(jsonb_array_length(answer->'days') = 7 AND (answer->>'active_today')::INTEGER >= 1
    AND (answer->'now'->>'new_users')::INTEGER >= 4, 'the overview counts today')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_overview(7)')::JSONB AS answer) AS opened;
SELECT pg_temp.ok(answer->>'total' = '1' AND answer->'rows'->0->>'username' = 'person_3', 'search takes _ as a letter')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_users(''PERSON_3'')')::JSONB AS answer) AS opened;
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT public.admin_users(''%'')')::JSONB->>'total' = '0', 'search takes % as a letter');
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_user(%L)', gen_random_uuid())) LIKE 'P0002%', 'an unknown person');

-- Gift codes and rewards
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT public.admin_create_gift_codes(''tet-2027'', 1, ''coins'', 300, 10, NULL, ''Tết'')') = '["TET2027"]',
    'a code with a chosen name');
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT public.admin_create_gift_codes(''TET2027'', 1, ''coins'', 300, 10, NULL, '''')') LIKE '23505 code_taken%',
    'the same name twice');
SELECT pg_temp.ok(count(DISTINCT code) = 50 AND bool_and(code ~ '^[A-HJKMNP-Z2-9]{10}$'), 'fifty random codes')
FROM jsonb_array_elements_text(pg_temp.api(1, 'SELECT public.admin_create_gift_codes('''', 50, ''pro_days'', 30, 1, now() + INTERVAL ''1 day'', ''Lô 1'')')::JSONB) AS code;
SELECT pg_temp.ok(bool_and(pg_temp.api(1, 'SELECT public.admin_create_gift_codes(' || args || ')') LIKE '22023%'), 'wrong gifts are refused')
FROM unnest(ARRAY['''AB'', 1, ''coins'', 5, NULL, NULL, ''''', ''''', 201, ''coins'', 5, NULL, NULL, ''''',
    ''''', 1, ''coins'', 0, NULL, NULL, ''''', ''''', 1, ''pro_days'', 9999, NULL, NULL, ''''',
    ''''', 1, ''gold'', 5, NULL, NULL, ''''', ''''', 1, NULL, 5, NULL, NULL, ''''',
    ''''', 1, ''coins'', 5, NULL, now() - INTERVAL ''1 hour'', ''''']) AS args;
SELECT pg_temp.ok(pg_temp.api(3, 'SELECT public.redeem_gift_code(''TET2027'')')::JSONB->>'status' = 'ok', 'a made code works');
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_set_gift_code(%L, FALSE)', id)) IS NOT NULL, 'stopping a code')
FROM private.gift_codes WHERE code = 'TET2027';
SELECT pg_temp.ok(pg_temp.api(2, 'SELECT public.redeem_gift_code(''TET2027'')')::JSONB->>'status' = 'not_found', 'a stopped code');
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT public.admin_gift_codes(''tet2027'')')::JSONB->>'total' = '1', 'codes can be searched');

SELECT pg_temp.ok(first->>'repeated' = 'false' AND again->>'repeated' = 'true', 'a reward is sent once')
FROM (SELECT pg_temp.api(1, call)::JSONB AS first, pg_temp.api(1, call)::JSONB AS again
    FROM (SELECT format('SELECT public.admin_give_reward(%L, %L, ''coins'', 500, ''đền bù'')',
        pg_temp.person(900), pg_temp.person(3)) AS call) AS one) AS twice;
SELECT pg_temp.ok(bool_and(pg_temp.api(1, format('SELECT public.admin_give_reward(%L, %L, %s, '''')', pg_temp.person(900), who, args))
    LIKE '22023 reward_already_sent%'), 'a changed gift never looks sent')
FROM (VALUES (pg_temp.person(3), '''coins'', 100'), (pg_temp.person(3), '''pro_days'', 500'), (pg_temp.person(4), '''coins'', 500')) AS line(who, args)
WHERE args <> '''pro_days'', 500';
SELECT pg_temp.ok(total_coins = 400, 'nothing is paid before it is taken') FROM public.users WHERE id = pg_temp.person(3);
SELECT gift.code AS gift FROM private.gift_codes AS gift WHERE gift.for_user = pg_temp.person(3) \gset
SELECT pg_temp.ok(count(*) = 1, 'one code was made') FROM private.gift_codes WHERE for_user = pg_temp.person(3);
SELECT pg_temp.ok(line.body LIKE '%' || :'gift' AND line.route IS NULL AND NOT line.is_read, 'the notification carries the code')
FROM public.notifications AS line WHERE line.user_id = pg_temp.person(3) AND line.type = 'gift';
SELECT pg_temp.ok(mine->0->>'state' = 'open' AND mine->0->>'code' = :'gift' AND mine->0->>'amount' = '500' AND jsonb_array_length(mine) = 1, 'the person sees the gift')
FROM (SELECT pg_temp.api(3, 'SELECT public.get_my_gifts()')::JSONB AS mine) AS call;
SELECT pg_temp.ok(pg_temp.api(2, 'SELECT public.get_my_gifts()') = '[]' AND pg_temp.api(0, 'SELECT public.get_my_gifts()') LIKE '42501%', 'nobody else does');
SELECT pg_temp.ok(pg_temp.api(2, format('SELECT public.redeem_gift_code(%L)', :'gift'))::JSONB->>'status' = 'not_found', 'nor can they take it');
UPDATE auth.users SET email_confirmed_at = NULL WHERE id = pg_temp.person(3);
SELECT pg_temp.ok(answer->>'status' = 'ok' AND answer->>'balance' = '900', 'the person takes it, with any address')
FROM (SELECT pg_temp.api(3, format('SELECT public.redeem_gift_code(%L)', :'gift'))::JSONB AS answer) AS call;
UPDATE auth.users SET email_confirmed_at = now() WHERE id = pg_temp.person(3);
SELECT pg_temp.ok(pg_temp.api(3, format('SELECT public.redeem_gift_code(%L)', :'gift'))::JSONB->>'status' = 'already_used', 'once');
SELECT pg_temp.ok(total_coins = 900, 'the balance moved once') FROM public.users WHERE id = pg_temp.person(3);
SELECT pg_temp.ok(line.is_read AND pg_temp.api(3, 'SELECT public.get_my_gifts()')::JSONB->0->>'state' = 'received', 'the notification is done')
FROM public.notifications AS line WHERE line.user_id = pg_temp.person(3) AND line.type = 'gift';
SELECT pg_temp.ok(count(*) = 1, 'and the person is told once') FROM public.notifications
WHERE user_id = pg_temp.person(3) AND type = 'gift';
SELECT pg_temp.ok(bool_and(pg_temp.api(1, format('SELECT public.admin_give_reward(%L, %L, %s, '''')',
    gen_random_uuid(), pg_temp.person(3), args)) LIKE '22023%'), 'wrong rewards are refused')
FROM unnest(ARRAY['''coins'', 0', '''coins'', -5', '''coins'', 100001', '''pro_days'', 367', '''gold'', 5', 'NULL, 5', '''coins'', NULL']) AS args;

-- Reported content
INSERT INTO private.hunt_posts (id, user_id, day, object_path, word, meaning)
SELECT pg_temp.person(500 + n), pg_temp.person(3), private.shop_day() - n, pg_temp.person(3) || '/hunt' || n || '.jpg', 'cup', 'cốc'
FROM generate_series(1, 2) AS n;
INSERT INTO private.hunt_reports (post_id, user_id) VALUES (pg_temp.person(501), pg_temp.person(2));
INSERT INTO storage.objects (bucket_id, name, owner)
SELECT 'daily_hunt', pg_temp.person(3) || '/hunt' || n || '.jpg', pg_temp.person(3) FROM generate_series(1, 2) AS n;
SELECT pg_temp.ok(pg_temp.api(1, 'SELECT string_agg(name, '','') FROM storage.objects WHERE bucket_id = ''daily_hunt'' AND name LIKE ''aaaaaaaa-8888%''')
    = pg_temp.person(3) || '/hunt1.jpg', 'the admin sees only the reported photo');
SELECT pg_temp.ok(pg_temp.api(4, 'SELECT count(*) FROM storage.objects WHERE bucket_id = ''daily_hunt'' AND name LIKE ''aaaaaaaa-8888%''') = '0',
    'a stranger sees neither');
SELECT pg_temp.ok(answer @> '[{"kind":"hunt","reports":1,"owner":"person_3"}]', 'the report is listed')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_reports()')::JSONB AS answer) AS opened;
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_hide_content(''hunt'', %L, TRUE)', pg_temp.person(501))) IS NOT NULL, 'hide it');
SELECT pg_temp.ok(hidden, 'it is hidden') FROM private.hunt_posts WHERE id = pg_temp.person(501);
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_hide_content(''hunt'', %L, FALSE)', pg_temp.person(501))) IS NOT NULL, 'show it again');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.hunt_reports WHERE post_id = pg_temp.person(501)), 'its reports are cleared');

-- Feedback, errors and the history
INSERT INTO private.user_feedback (id, user_id, kind, message, app_version, platform)
VALUES (pg_temp.person(700), pg_temp.person(3), 'bug', 'Không mở được ảnh', '1.0', 'web');
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_handle_feedback(%L, TRUE)', pg_temp.person(700))) IS NOT NULL
    AND EXISTS (SELECT 1 FROM private.user_feedback WHERE id = pg_temp.person(700)), 'a report is marked done');
SELECT pg_temp.ok(handled_at IS NOT NULL, 'and stays done') FROM private.user_feedback WHERE id = pg_temp.person(700);
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.admin_fix_error(%L, TRUE)', fingerprint)) IS NOT NULL, 'an error is marked fixed')
FROM private.app_errors WHERE message LIKE 'Boom%';
SELECT pg_temp.ok(pg_temp.api(4, 'SELECT public.report_app_error(''Boom 7 for an@mail.test at https://a.test/x'', ''#0 main 0f8fad5b-d9cb-469f-a165-70867728950e'', ''web'', ''1.1'')') IS NOT NULL, 'it happens again');
SELECT pg_temp.ok(fixed_at IS NULL AND times = 31, 'and comes back to the list') FROM private.app_errors WHERE message LIKE 'Boom%';
SELECT pg_temp.ok((SELECT count(*) FROM private.admin_log WHERE admin_id = pg_temp.person(1)) = 8
    AND (answer->>'total')::INTEGER >= 8, 'every change by the admin is in the history')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_history()')::JSONB AS answer) AS opened;
SELECT pg_temp.ok(string_agg(DISTINCT line->>'target', ',' ORDER BY line->>'target') FILTER (WHERE line->>'action' = 'content') = 'cup'
    AND string_agg(DISTINCT line->>'target', ',') FILTER (WHERE line->>'action' IN ('reward', 'feedback')) = 'person_3'
    AND bool_or(line->>'action' = 'app_error' AND line->>'target' LIKE 'Boom%'), 'the history names what was changed')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_history()')::JSONB AS answer) AS opened, jsonb_array_elements(answer->'rows') AS line
WHERE line->>'admin' = 'person_1';
ROLLBACK;
