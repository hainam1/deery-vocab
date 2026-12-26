-- Ten scanned photos a day, fifty with Deery Pro. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.scan(p_person INTEGER, p_photo INTEGER) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    RETURN (SELECT decision FROM public.reserve_ai_scan_request(
        pg_temp.person(p_person), pg_temp.person(p_photo), 'free'));
EXCEPTION WHEN raise_exception THEN RETURN SQLERRM;
END $$;
CREATE FUNCTION pg_temp.finish(p_photo INTEGER, p_status TEXT) RETURNS VOID LANGUAGE sql AS $$
    UPDATE public.ai_scan_requests SET status = p_status, attempt_count = attempt_count + 1,
        completed_at = now(), result_json = CASE WHEN p_status = 'succeeded' THEN '{}'::JSONB END,
        result_expires_at = now() + INTERVAL '1 day'
    WHERE client_request_id = pg_temp.person(p_photo);
$$;
CREATE FUNCTION pg_temp.quota(p_person INTEGER) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE v JSONB;
BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_person), 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', pg_temp.person(p_person)::TEXT, true);
    SET LOCAL ROLE authenticated;
    v := public.get_my_scan_quota();
    RESET ROLE;
    RETURN v;
END $$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'quota' || n || '@quota.test', now() FROM generate_series(1, 4) AS n;

SELECT pg_temp.ok(pg_temp.quota(1) = '{"limit":10,"remaining":10}', 'a day starts with ten turns');
SELECT count(pg_temp.scan(1, n)), count(pg_temp.finish(n, 'failed')) FROM generate_series(100, 104) AS n;
SELECT pg_temp.ok((pg_temp.quota(1)->>'remaining')::INT = 10, 'a photo that failed costs no turn');
SELECT pg_temp.ok(pg_temp.scan(1, 200) = 'reserved', 'a scan starts');
SELECT pg_temp.ok((pg_temp.quota(1)->>'remaining')::INT = 9, 'a running scan holds its turn');
SELECT pg_temp.finish(200, 'succeeded');
SELECT pg_temp.ok(bool_and(pg_temp.scan(1, n) = 'reserved'), 'ten photos pass') FROM generate_series(201, 209) AS n;
SELECT pg_temp.ok(pg_temp.scan(1, 300) = 'scan_daily_limit', 'running scans cannot go past the limit');
SELECT pg_temp.finish(n, 'succeeded') FROM generate_series(201, 209) AS n;
SELECT pg_temp.ok(pg_temp.scan(1, 300) = 'scan_daily_limit', 'the eleventh photo waits');
SELECT pg_temp.ok(pg_temp.scan(1, 100) = 'scan_daily_limit', 'trying an old failed photo again is no way around');
SELECT pg_temp.ok(pg_temp.scan(1, 200) = 'replay', 'a finished photo can still be read again');
SELECT pg_temp.ok((pg_temp.quota(1)->>'remaining')::INT = 0, 'no turns are left');
SELECT pg_temp.ok(pg_temp.scan(2, 400) = 'reserved' AND (pg_temp.quota(2)->>'remaining')::INT = 9, 'another person is not affected');

UPDATE public.ai_scan_requests SET started_at = started_at - INTERVAL '25 hours',
    completed_at = completed_at - INTERVAL '25 hours' WHERE user_id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.scan(1, 300) = 'reserved', 'the next day is free again');
UPDATE public.ai_scan_requests SET started_at = now() - INTERVAL '6 minutes' WHERE client_request_id = pg_temp.person(400);
SELECT pg_temp.ok((pg_temp.quota(2)->>'remaining')::INT = 10, 'a scan that never came back gives up its turn');

INSERT INTO public.ai_scan_requests (user_id, client_request_id, service_tier, status, attempt_count, completed_at)
SELECT pg_temp.person(3), pg_temp.person(n), 'free', 'processing', 2, NULL FROM generate_series(500, 509) AS n;
UPDATE public.ai_scan_requests SET status = 'failed', attempt_count = 4, completed_at = now() WHERE user_id = pg_temp.person(3);
SELECT pg_temp.ok((pg_temp.quota(3)->>'remaining')::INT = 10, 'ten photos lost to a broken AI service cost no turn');
UPDATE public.ai_scan_requests SET status = 'failed', attempt_count = 12, completed_at = now() WHERE user_id = pg_temp.person(3);
SELECT pg_temp.ok(pg_temp.scan(3, 600) = 'scan_daily_limit' AND (pg_temp.quota(3)->>'remaining')::INT = 0,
    'a hundred and twenty paid calls end the day even without a result');

-- Deery Pro: fifty photos while the plan is open.
SELECT private.add_pro_days(pg_temp.person(4), 30);
SELECT pg_temp.ok(pg_temp.quota(4) = '{"limit":50,"remaining":50}', 'Pro has fifty turns');
SELECT pg_temp.ok(bool_and(pg_temp.scan(4, n) = 'reserved'), 'Pro passes fifty photos') FROM generate_series(700, 749) AS n;
SELECT pg_temp.finish(n, 'succeeded') FROM generate_series(700, 749) AS n;
SELECT pg_temp.ok(pg_temp.scan(4, 750) = 'scan_daily_limit' AND (pg_temp.quota(4)->>'remaining')::INT = 0,
    'the fifty-first Pro photo waits');
UPDATE public.ai_scan_requests SET status = 'failed', attempt_count = 11 WHERE user_id = pg_temp.person(4);
SELECT pg_temp.ok(pg_temp.scan(4, 750) = 'reserved', '550 paid calls do not stop Pro');
UPDATE public.ai_scan_requests SET status = 'failed', attempt_count = 12, completed_at = now() WHERE user_id = pg_temp.person(4);
SELECT pg_temp.ok(pg_temp.scan(4, 751) = 'scan_daily_limit' AND (pg_temp.quota(4)->>'remaining')::INT = 0,
    'six hundred paid calls end the day for Pro');
UPDATE public.ai_scan_requests SET status = 'succeeded', attempt_count = 1, result_json = '{}' WHERE user_id = pg_temp.person(4)
    AND client_request_id IN (SELECT pg_temp.person(n) FROM generate_series(700, 711) AS n);
UPDATE public.ai_scan_requests SET attempt_count = 1 WHERE user_id = pg_temp.person(4);
SELECT pg_temp.ok((pg_temp.quota(4)->>'remaining')::INT = 38, 'twelve photos leave thirty-eight');
UPDATE public.subscriptions SET start_date = now() - INTERVAL '31 days', end_date = now() - INTERVAL '1 minute' WHERE user_id = pg_temp.person(4);
SELECT pg_temp.ok(pg_temp.quota(4) = '{"limit":10,"remaining":0}' AND pg_temp.scan(4, 752) = 'scan_daily_limit',
    'a plan that ended is back at ten');
UPDATE public.subscriptions SET end_date = now() + INTERVAL '9 days', status = 'cancelled' WHERE user_id = pg_temp.person(4);
SELECT pg_temp.ok((pg_temp.quota(4)->>'limit')::INT = 10, 'a cancelled plan does not count');
SELECT pg_temp.ok((pg_temp.quota(2)->>'limit')::INT = 10, 'everybody else stays at ten');
SELECT pg_temp.ok(NOT has_function_privilege('authenticated', 'private.scan_daily_limit(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.scan_daily_calls(uuid)', 'EXECUTE')
    AND NOT has_table_privilege('authenticated', 'public.subscriptions', 'INSERT')
    AND NOT has_table_privilege('authenticated', 'public.subscriptions', 'UPDATE'),
    'nobody can give themselves Pro turns');

SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.get_my_scan_quota()', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.scan_usage(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('authenticated', 'private.check_scan_budget()', 'EXECUTE'),
    'the counters cannot be called from the app');
ROLLBACK;
