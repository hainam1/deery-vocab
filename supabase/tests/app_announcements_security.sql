-- Messages to everyone, their gift codes, and who may lead a group. Rolls back.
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
CREATE FUNCTION pg_temp.redeem(p_n INTEGER, p_code TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.redeem_gift_code(%L)', p_code))::JSONB;
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'gift' || n || '@note.test', CASE WHEN n <> 3 THEN now() END
FROM generate_series(1, 4) AS n;
INSERT INTO public.users (id, email, display_name, total_coins)
SELECT pg_temp.person(n), 'gift' || n || '@note.test', 'Quà ' || n, 100 FROM generate_series(1, 4) AS n
ON CONFLICT (id) DO UPDATE SET total_coins = 100;
INSERT INTO private.admin_emails (email) VALUES ('gift1@note.test');
-- Only what this file makes is looked at.
UPDATE private.app_announcements SET is_active = FALSE;
CREATE FUNCTION pg_temp.notes(p_n INTEGER) RETURNS JSONB LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, 'SELECT public.get_app_announcements()')::JSONB;
$$;
CREATE FUNCTION pg_temp.make(p_n INTEGER, p_title TEXT, p_code TEXT, p_from INTERVAL, p_to INTERVAL, p_route TEXT DEFAULT NULL)
RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.admin_create_announcement(%L, %L, %L, %L, %L, %L, %L, %L, %L, 200)',
        p_title, 'Chúc cả nhà vui', 'Hello', '', p_route, now() + p_from, now() + p_to, p_code, 'coins'));
$$;

SELECT pg_temp.ok(bool_and(pg_temp.api(0, call) LIKE '42501%'), 'a visitor gets nothing')
FROM unnest(ARRAY['SELECT public.get_app_announcements()', 'SELECT public.admin_announcements()',
    format('SELECT public.close_app_announcement(%L)', gen_random_uuid())]) AS call;
SELECT pg_temp.ok(bool_and(pg_temp.api(2, call) LIKE '42501%'), 'tables and admin functions are closed to people')
FROM unnest(ARRAY['SELECT title FROM private.app_announcements', 'SELECT user_id FROM private.app_announcement_closes',
    'SELECT public.admin_announcements()', format('SELECT public.admin_set_announcement(%L, FALSE)', gen_random_uuid())]) AS call;
SELECT pg_temp.ok(pg_temp.make(2, 'Giả', 'GIAMAO1', '0', '1 day') LIKE '42501%', 'only an admin can write to everyone');

SELECT pg_temp.ok(pg_temp.make(1, 'Chúc mừng năm mới', 'nam-moi 27', '0', '3 days', '/pet-shop') ~ '^[0-9a-f-]{36}$', 'an admin can');
SELECT pg_temp.ok(jsonb_array_length(notes) = 1 AND notes->0 @> '{"title":"Chúc mừng năm mới","title_en":"Hello","route":"/pet-shop",
    "closed":false,"gift":{"code":"NAMMOI27","kind":"coins","amount":200,"state":"open"}}', 'everyone sees it with its gift')
FROM (SELECT pg_temp.notes(2) AS notes) AS seen;
SELECT pg_temp.ok(max_uses IS NULL AND expires_at = now() + INTERVAL '3 days', 'the code is for everyone and ends with the message')
FROM private.gift_codes WHERE code = 'NAMMOI27';
SELECT pg_temp.ok(pg_temp.redeem(2, 'NAMMOI27')->>'status' = 'ok' AND pg_temp.redeem(4, 'NAMMOI27')->>'status' = 'ok', 'the gift works for several people');
SELECT pg_temp.ok(pg_temp.notes(2)->0->'gift'->>'state' = 'received' AND pg_temp.notes(1)->0->'gift'->>'state' = 'open', 'each person sees their own state');

SELECT pg_temp.api(2, format('SELECT public.close_app_announcement(%L)', pg_temp.notes(2)->0->>'id'));
SELECT pg_temp.api(2, format('SELECT public.close_app_announcement(%L)', pg_temp.notes(2)->0->>'id'));
SELECT pg_temp.ok((pg_temp.notes(2)->0->>'closed')::BOOLEAN AND NOT (pg_temp.notes(4)->0->>'closed')::BOOLEAN, 'closing is personal and may be repeated');

SELECT pg_temp.ok(pg_temp.make(1, 'Sắp tới', NULL, '1 day', '2 days') ~ '^[0-9a-f-]{36}$'
    AND jsonb_array_length(pg_temp.notes(2)) = 1, 'a later one waits for its day');
SELECT pg_temp.ok(bool_and(answer LIKE want || '%'), 'bad messages are refused') FROM (VALUES
    (pg_temp.make(1, ' ', NULL, '0', '1 day'), '22023 invalid_announcement'),
    (pg_temp.make(1, repeat('a', 81), NULL, '0', '1 day'), '22023 invalid_announcement'),
    (pg_temp.make(1, 'Link lạ', NULL, '0', '1 day', 'https://example.com'), '22023 invalid_announcement'),
    (pg_temp.make(1, 'Ngược', NULL, '2 days', '1 day'), '22023 invalid_period'),
    (pg_temp.make(1, 'Quá dài', NULL, '0', '91 days'), '22023 invalid_period'),
    (pg_temp.make(1, 'Trống', ' ', '0', '1 day'), '22023 invalid_code'),
    (pg_temp.make(1, 'Trùng', 'NAMMOI27', '0', '1 day'), '23505 code_taken')) AS tried(answer, want);
SELECT pg_temp.ok(pg_temp.make(1, repeat('a', 81), 'MOCOI1', '0', '1 day') LIKE '22023%'
    AND NOT EXISTS (SELECT 1 FROM private.gift_codes WHERE code = 'MOCOI1'), 'a refused message leaves no code behind');

SELECT pg_temp.api(1, format('SELECT public.admin_set_announcement(%L, FALSE)', pg_temp.notes(1)->0->>'id'));
SELECT pg_temp.ok(jsonb_array_length(pg_temp.notes(4)) = 0 AND pg_temp.redeem(1, 'NAMMOI27')->>'status' = 'not_found', 'stopping it also stops the code');
SELECT pg_temp.ok(answer->>'total' >= '2' AND answer->'rows' @> '[{"title":"Chúc mừng năm mới","received":2,"is_active":false}]', 'the admin list counts gifts')
FROM (SELECT pg_temp.api(1, 'SELECT public.admin_announcements()')::JSONB AS answer) AS call;
SELECT pg_temp.ok(count(*) = 2, 'new and stopped messages are in the log') FROM private.admin_log
WHERE target = 'Chúc mừng năm mới' AND action LIKE 'announcement%';

-- Whoever makes a group is its teacher.
CREATE FUNCTION pg_temp.new_group(p_n INTEGER, p_request UUID DEFAULT gen_random_uuid()) RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.create_learning_group(%L, %L, %L)', 'Lớp 6A', '', p_request));
$$;
SELECT pg_temp.ok(pg_temp.new_group(2) ~ '^[0-9a-f-]{36}$', 'a personal account can make a group');
SELECT pg_temp.ok(member_role = 'owner_teacher' AND can, 'and is its teacher') FROM (
    SELECT (SELECT role FROM public.learning_group_members WHERE user_id = pg_temp.person(2)) AS member_role,
        pg_temp.api(2, 'SELECT can_manage_groups FROM public.get_my_learning_group_capabilities()')::BOOLEAN AS can) AS made;
SELECT pg_temp.ok(pg_temp.api(4, format('SELECT public.archive_learning_group(%L, gen_random_uuid())',
    (SELECT id FROM public.learning_groups WHERE owner_teacher_id = pg_temp.person(2)))) LIKE '42501%', 'nobody else can manage it');
SELECT pg_temp.ok(pg_temp.new_group(0) LIKE '42501%', 'a visitor cannot make one');
INSERT INTO public.teacher_profiles (user_id, verification_status) VALUES (pg_temp.person(3), 'suspended')
ON CONFLICT (user_id) DO UPDATE SET verification_status = 'suspended';
SELECT pg_temp.ok(pg_temp.new_group(3) LIKE '42501%', 'a suspended account cannot');
SELECT pg_temp.new_group(2, md5('g' || n)::UUID) FROM generate_series(1, 19) AS n;
SELECT pg_temp.ok(pg_temp.new_group(2) LIKE '54000 too_many_groups%', 'twenty open groups are the limit');
SELECT pg_temp.ok(pg_temp.new_group(2, md5('g1')::UUID) ~ '^[0-9a-f-]{36}$', 'a repeated request still answers');
ROLLBACK;
