-- Finding friends by name. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-9999-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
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
CREATE FUNCTION pg_temp.found(p_n INTEGER, p_query TEXT) RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT COALESCE(string_agg(username || '':'' || relationship_state, '','' ORDER BY n), ''nobody'')
        FROM public.search_people(%L) WITH ORDINALITY AS line(id, name, username, avatar, points, streak, level, relationship_state, n)', p_query));
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'find' || n || '@find.test', now() FROM generate_series(1, 20) AS n;
UPDATE public.users AS u SET username = line.username, display_name = line.name FROM (VALUES
    (1, 'zq_seeker', 'Zqseeker'), (2, 'zqnam05', 'Zqnam'), (3, 'daozqnam1', 'daozqnam1'), (4, 'zq_other', 'Đỗ Zq Nẫm'),
    (5, NULL, 'Zqnam')) AS line(n, username, name) WHERE u.id = pg_temp.person(line.n);
UPDATE public.users AS u SET username = 'zqcrowd' || n, display_name = 'Crowd'
FROM generate_series(6, 20) AS n WHERE u.id = pg_temp.person(n);

SELECT pg_temp.ok(pg_temp.found(1, 'Zqnam') = 'zqnam05:none,zq_other:none,daozqnam1:none', 'the shown name finds the person, the closest first');
SELECT pg_temp.ok(pg_temp.found(1, 'zqnam05') = 'zqnam05:none' AND pg_temp.found(1, ' @ZQNAM05 ') = 'zqnam05:none', 'so does the username');
SELECT pg_temp.ok(bool_and(pg_temp.found(1, q) = 'zq_other:none'), 'accents, capitals and spaces do not matter')
FROM unnest(ARRAY['Đỗ Zq Nẫm', 'do zq nam', 'DOZQNAM', 'zq_other']) AS q;
SELECT pg_temp.ok(pg_temp.found(1, 'Zqseeker') = 'nobody', 'nobody finds themselves');
SELECT pg_temp.ok(pg_temp.found(1, 'zq') = 'nobody', 'two letters find only a full name');
SELECT pg_temp.ok(pg_temp.found(1, '%%%') LIKE '22023%' AND pg_temp.found(1, 'a') LIKE '22023%' AND pg_temp.found(1, NULL) LIKE '22023%', 'too short');
SELECT pg_temp.ok(pg_temp.found(1, 'zq%nam_5') = 'nobody', 'signs are not wildcards');
SELECT pg_temp.ok(cardinality(string_to_array(pg_temp.found(1, 'zqcrowd'), ',')) = 8, 'eight people at most');
SELECT pg_temp.ok(pg_temp.api(1, format('SELECT public.send_friend_request(%L)', pg_temp.person(2))) IS NOT NULL
    AND pg_temp.found(1, 'zqnam05') = 'zqnam05:outgoing_pending' AND pg_temp.found(2, 'zq_seeker') = 'zq_seeker:incoming_pending', 'a sent request shows on both sides');
SELECT pg_temp.ok((SELECT string_agg(relationship_state, '') FROM (SELECT set_config('request.jwt.claims',
    jsonb_build_object('sub', pg_temp.person(1))::TEXT, TRUE)) AS signed_in, public.search_friend('username', 'zqnam05')) = 'outgoing_pending', 'the old search still answers the same');
SELECT pg_temp.ok(pg_temp.found(0, 'zqnam05') LIKE '42501%', 'a visitor finds nobody');
SELECT pg_temp.ok(bool_or(pg_temp.found(3, 'zqnam' || n) LIKE 'P0001 rate_limited%'), 'thirty searches a minute') FROM generate_series(1, 31) AS n;
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'private.search_text(text)', 'EXECUTE'), 'the helper is private');
ROLLBACK;
