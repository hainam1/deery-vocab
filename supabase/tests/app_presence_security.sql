-- Who is using the app. Synthetic users only; rolls back.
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


CREATE FUNCTION pg_temp.say(p_n INTEGER, p_visit INTEGER, p_no INTEGER, p_here BOOLEAN, p_idle INTEGER DEFAULT 0) RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.report_presence(%L, %s, %L, %s, ''web'', ''1'')', pg_temp.person(900 + p_visit), p_no, p_here, p_idle));
$$;
CREATE FUNCTION pg_temp.row_of(p_n INTEGER) RETURNS JSONB LANGUAGE sql AS $$
    SELECT line FROM jsonb_array_elements(pg_temp.api(1, 'SELECT public.admin_online()')::JSONB->'rows') AS line
    WHERE line->>'id' = pg_temp.person(p_n)::TEXT;
$$;
-- Moves everything the person said into the past.
CREATE FUNCTION pg_temp.later(p_n INTEGER, p_by INTERVAL) RETURNS VOID LANGUAGE sql AS $$
    UPDATE private.app_visits SET here_since = here_since - p_by, seen_at = seen_at - p_by,
        active_at = active_at - p_by, left_at = left_at - p_by WHERE user_id = pg_temp.person(p_n);
$$;
DELETE FROM private.app_visits; DELETE FROM private.app_days;

SELECT pg_temp.ok(pg_temp.say(0, 1, 1, TRUE) LIKE '42501%', 'a visitor cannot report');
SELECT pg_temp.ok(pg_temp.api(3, 'SELECT count(*) FROM private.app_visits') LIKE '42501%', 'nobody reads the visits directly');
SELECT pg_temp.ok(pg_temp.api(3, 'SELECT public.admin_online()') LIKE '42501 admin_required%', 'only an admin sees who is here');
SELECT pg_temp.ok(pg_temp.api(3, 'SELECT public.report_presence(NULL, 1, TRUE, 0, ''web'', ''1'')') LIKE '22023%', 'a visit needs an id');

SELECT pg_temp.say(3, 1, 1, TRUE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'using' AND pg_temp.row_of(3)->'platforms' = '["web"]', 'who says here is using the app');
SELECT pg_temp.later(3, '60 seconds');
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'using' AND (pg_temp.row_of(3)->>'here_seconds')::INT = 60, 'one lost message changes nothing');
SELECT pg_temp.later(3, '20 seconds');
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'left' AND (pg_temp.row_of(3)->>'seconds')::INT = 80, 'silence counts from the last word');
SELECT pg_temp.say(3, 1, 2, TRUE);
SELECT pg_temp.ok((pg_temp.row_of(3)->>'here_seconds')::INT = 80, 'a short gap goes on with the same visit');

SELECT pg_temp.say(3, 1, 3, TRUE, 299);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'using', 'the last touch stays the newest one');
SELECT pg_temp.later(3, '6 minutes'); SELECT pg_temp.say(3, 1, 4, TRUE, 360);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'idle' AND (pg_temp.row_of(3)->>'seconds')::INT = 360, 'six minutes without a touch is not using');

SELECT pg_temp.say(3, 1, 6, FALSE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'left' AND (pg_temp.row_of(3)->>'seconds')::INT = 0, 'leaving shows at once');
SELECT pg_temp.say(3, 1, 5, TRUE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'left', 'a late message does not bring the person back');
SELECT pg_temp.later(3, '12 minutes'); SELECT pg_temp.say(3, 1, 7, FALSE);
SELECT pg_temp.ok((pg_temp.row_of(3)->>'seconds')::INT = 720, 'leaving twice keeps the first time');
SELECT pg_temp.say(3, 1, 8, TRUE);
SELECT pg_temp.ok((pg_temp.row_of(3)->>'here_seconds')::INT = 0, 'coming back after twelve minutes is a new visit');

SELECT pg_temp.say(3, 2, 1, TRUE); SELECT pg_temp.say(3, 1, 9, FALSE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'using', 'closing one tab does not end the other');
SELECT pg_temp.say(3, 2, 2, FALSE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'left', 'closing both does');
SELECT pg_temp.say(4, 2, 1, TRUE);
SELECT pg_temp.ok(pg_temp.row_of(3)->>'state' = 'left' AND pg_temp.row_of(4)->>'state' = 'using', 'the same tab with another account is another visit');

-- An older app only tells when it was opened.
INSERT INTO private.app_days (user_id, day, platform, app_version, last_open_at)
VALUES (pg_temp.person(2), private.shop_day(), 'android', '0', statement_timestamp() - INTERVAL '30 minutes');
SELECT pg_temp.ok(pg_temp.row_of(2)->>'state' = 'opened' AND (pg_temp.row_of(2)->>'seconds')::INT = 1800, 'an older app is told apart');
SELECT pg_temp.ok((SELECT a->>'using' = '1' AND a->>'idle' = '0' AND a->>'left_hour' = '2' AND a->>'total' = '3' AND a->'rows'->0->>'state' = 'using'
    FROM (SELECT pg_temp.api(1, 'SELECT public.admin_online()')::JSONB AS a) x), 'the numbers fit the list, who is here comes first');
SELECT pg_temp.ok((SELECT a->>'total' = '1' FROM (SELECT pg_temp.api(1, 'SELECT public.admin_online(''here'')')::JSONB AS a) x), 'only who is here');
SELECT pg_temp.ok((SELECT bool_and((line->>'here')::BOOLEAN = (line->>'id' = pg_temp.person(4)::TEXT)) FROM jsonb_array_elements(
    pg_temp.api(1, 'SELECT public.admin_users(''admin.test'')')::JSONB->'rows') AS line), 'the list of accounts says the same');

SELECT count(pg_temp.say(3, n, 1, TRUE)) FROM generate_series(10, 60) AS n;
SELECT pg_temp.ok((SELECT count(*) = 20 FROM private.app_visits WHERE user_id = pg_temp.person(3)), 'one person cannot fill the table');
SELECT pg_temp.later(3, '3 days'); SELECT pg_temp.say(3, 99, 1, TRUE);
SELECT pg_temp.ok((SELECT count(*) = 1 FROM private.app_visits WHERE user_id = pg_temp.person(3)), 'old visits are deleted');
DELETE FROM public.users WHERE id = pg_temp.person(3);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.app_visits WHERE user_id = pg_temp.person(3)), 'they go with the account');
ROLLBACK;
