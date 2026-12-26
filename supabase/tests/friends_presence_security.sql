-- Which friends are using the app. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-8889-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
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
-- 1 asks. 2 is a friend, 3 has not accepted yet, 4 is a stranger, 5 is a friend who never opened this version.
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'friend' || n || '@presence.test', now()
FROM generate_series(1, 5) AS n;
INSERT INTO public.users (id, email, username, display_name, total_coins)
SELECT pg_temp.person(n), 'friend' || n || '@presence.test', 'person_' || n, 'Người ' || n, 100
FROM generate_series(1, 5) AS n
ON CONFLICT (id) DO UPDATE SET total_coins = 100, username = EXCLUDED.username;
INSERT INTO public.friends (user_id, friend_id, status) VALUES
    (pg_temp.person(1), pg_temp.person(2), 'accepted'), (pg_temp.person(2), pg_temp.person(1), 'accepted'),
    (pg_temp.person(1), pg_temp.person(3), 'accepted'), (pg_temp.person(3), pg_temp.person(1), 'pending'),
    (pg_temp.person(1), pg_temp.person(5), 'accepted'), (pg_temp.person(5), pg_temp.person(1), 'accepted');

CREATE FUNCTION pg_temp.say(p_n INTEGER, p_visit INTEGER, p_no INTEGER, p_here BOOLEAN, p_idle INTEGER DEFAULT 0) RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.report_presence(%L, %s, %L, %s, ''web'', ''1'')', pg_temp.person(900 + p_visit), p_no, p_here, p_idle));
$$;
CREATE FUNCTION pg_temp.seen(p_n INTEGER) RETURNS JSONB LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, 'SELECT public.get_friends_presence()')::JSONB;
$$;
CREATE FUNCTION pg_temp.only(p_n INTEGER, p_state TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT jsonb_build_object(pg_temp.person(p_n), p_state);
$$;
-- Moves everything the person said into the past.
CREATE FUNCTION pg_temp.later(p_n INTEGER, p_by INTERVAL) RETURNS VOID LANGUAGE sql AS $$
    UPDATE private.app_visits SET here_since = here_since - p_by, seen_at = seen_at - p_by,
        active_at = active_at - p_by, left_at = left_at - p_by WHERE user_id = pg_temp.person(p_n);
$$;

SELECT pg_temp.ok(pg_temp.api(0, 'SELECT public.get_friends_presence()') LIKE '42501%', 'a visitor sees nobody');
SELECT pg_temp.ok(pg_temp.api(9, 'SELECT public.get_friends_presence()') LIKE '42501%', 'an account without a profile sees nobody');
SELECT pg_temp.ok(pg_temp.seen(1) = '{}', 'nobody is here yet');

SELECT pg_temp.say(n, n, 1, TRUE) FROM generate_series(1, 4) AS n;
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'only the friend: no pending request, no stranger, not oneself');
SELECT pg_temp.ok(pg_temp.seen(2) = pg_temp.only(1, 'online'), 'the friend sees the same');
SELECT pg_temp.ok(pg_temp.seen(3) = '{}' AND pg_temp.seen(4) = '{}', 'the others do not see the person');

SELECT pg_temp.later(2, '6 minutes'); SELECT pg_temp.say(2, 2, 2, TRUE, 360);
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'idle'), 'six minutes without a touch is away');
SELECT pg_temp.say(2, 20, 1, TRUE);
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'one device in use is enough');
SELECT pg_temp.say(2, 20, 2, FALSE); SELECT pg_temp.say(2, 2, 3, FALSE);
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'a look at another app does not end it');
SELECT pg_temp.later(2, '4 minutes 50 seconds');
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'nearly five minutes after leaving still online');
SELECT pg_temp.later(2, '20 seconds');
SELECT pg_temp.ok(pg_temp.seen(1) = '{}', 'five minutes after leaving is offline');
SELECT pg_temp.say(2, 2, 4, TRUE); SELECT pg_temp.later(2, '80 seconds');
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'a lost message does not end it');
SELECT pg_temp.later(2, '4 minutes');
SELECT pg_temp.ok(pg_temp.seen(1) = '{}', 'five minutes of silence is offline');
SELECT pg_temp.later(2, '10 minutes'); SELECT pg_temp.say(2, 21, 1, TRUE, 360);
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'idle'), 'away while the app is open');
SELECT pg_temp.say(2, 21, 2, FALSE, 361);
SELECT pg_temp.ok(pg_temp.seen(1) = '{}', 'leaving after being away is offline at once');

SELECT pg_temp.say(2, 2, 5, TRUE);
SELECT pg_temp.ok(pg_temp.seen(1) = pg_temp.only(2, 'online'), 'back again');
DELETE FROM public.friends WHERE user_id = pg_temp.person(2) AND friend_id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.seen(1) = '{}' AND pg_temp.seen(2) = '{}', 'ending the friendship ends it for both');
ROLLBACK;
