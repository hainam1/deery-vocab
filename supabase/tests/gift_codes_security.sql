-- Gift codes. Synthetic users only; rolls back.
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
CREATE FUNCTION pg_temp.redeem(p_n INTEGER, p_code TEXT) RETURNS JSONB LANGUAGE sql AS $$
    SELECT pg_temp.api(p_n, format('SELECT public.redeem_gift_code(%L)', p_code))::JSONB;
$$;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'gift' || n || '@gift.test', CASE WHEN n <> 3 THEN now() END
FROM generate_series(1, 6) AS n;
INSERT INTO public.users (id, email, display_name, total_coins)
SELECT pg_temp.person(n), 'gift' || n || '@gift.test', 'Quà ' || n, 100 FROM generate_series(1, 6) AS n
ON CONFLICT (id) DO UPDATE SET total_coins = 100;
INSERT INTO private.gift_codes (code, reward_kind, reward_amount, max_uses, expires_at, is_active) VALUES
    ('XU500TEST', 'coins', 500, NULL, NULL, TRUE), ('PRO30TEST', 'pro_days', 30, NULL, NULL, TRUE),
    ('ONEONLYTEST', 'coins', 50, 1, NULL, TRUE), ('OLDTEST', 'coins', 50, NULL, now() - INTERVAL '1 day', TRUE),
    ('OFFTEST', 'coins', 50, NULL, NULL, FALSE);

SELECT pg_temp.ok(pg_temp.api(0, 'SELECT public.redeem_gift_code(''XU500TEST'')') LIKE '42501%', 'a visitor cannot use a code');
SELECT pg_temp.ok(bool_and(pg_temp.api(1, call) LIKE '42501%'), 'codes, uses and rewards are out of reach')
FROM unnest(ARRAY['SELECT code FROM private.gift_codes', 'SELECT count(*) FROM private.gift_code_uses',
    'DELETE FROM private.gift_code_misses', 'INSERT INTO public.subscriptions (user_id, plan_type, end_date) VALUES (auth.uid(), ''capy_pro_monthly'', now())',
    format('SELECT private.add_pro_days(%L, 30)', pg_temp.person(1))]) AS call;

SELECT pg_temp.ok(answer @> '{"status":"ok","kind":"coins","amount":500}'
    AND answer->>'balance' = '600',
    'coins arrive, however the code is typed')
FROM (SELECT pg_temp.redeem(1, ' xu500-test ') AS answer) AS call;
SELECT pg_temp.ok(count(*) = 1 AND sum(amount) = 500, 'the gift is in the coin history once')
FROM public.coin_ledger WHERE user_id = pg_temp.person(1) AND kind = 'gift_code';
SELECT pg_temp.ok(pg_temp.redeem(1, 'XU500TEST')->>'status' = 'already_used', 'one person uses a code once');
SELECT pg_temp.ok(pg_temp.redeem(2, 'XU500TEST')->>'status' = 'ok', 'another person can still use it');
SELECT pg_temp.ok(pg_temp.redeem(1, 'ONEONLYTEST')->>'status' = 'ok' AND
    pg_temp.redeem(2, 'ONEONLYTEST')->>'status' = 'used_up', 'a code stops at its limit');
SELECT pg_temp.ok(pg_temp.redeem(2, 'OLDTEST')->>'status' = 'expired', 'an old code is refused');
SELECT pg_temp.ok(pg_temp.redeem(2, 'OFFTEST')->>'status' = 'not_found', 'a stopped code looks like no code');
SELECT pg_temp.ok(pg_temp.redeem(3, 'XU500TEST')->>'status' = 'email_required', 'an unconfirmed address gets nothing');
SELECT pg_temp.ok(total_coins = 100, 'nothing was paid to that account') FROM public.users WHERE id = pg_temp.person(3);

SELECT pg_temp.ok(pg_temp.redeem(4, 'PRO30TEST')->>'status' = 'ok', 'a Pro code works');
SELECT pg_temp.ok(plan_type = 'capy_pro_monthly' AND status = 'active'
    AND end_date BETWEEN now() + INTERVAL '29 days' AND now() + INTERVAL '31 days', 'it opens Pro for 30 days')
FROM public.subscriptions WHERE user_id = pg_temp.person(4);
SELECT private.add_pro_days(pg_temp.person(4), 10);
SELECT pg_temp.ok(end_date > now() + INTERVAL '39 days', 'more days are added after the current plan')
FROM public.subscriptions WHERE user_id = pg_temp.person(4);
UPDATE public.subscriptions SET end_date = now() - INTERVAL '90 days', status = 'expired' WHERE user_id = pg_temp.person(4);
SELECT private.add_pro_days(pg_temp.person(4), 10);
SELECT pg_temp.ok(status = 'active' AND end_date > now() + INTERVAL '9 days', 'an ended plan starts again today')
FROM public.subscriptions WHERE user_id = pg_temp.person(4);

SELECT pg_temp.ok(bool_and(pg_temp.redeem(5, 'GUESS' || n)->>'status' = 'not_found'), 'eight wrong guesses are answered')
FROM generate_series(1, 8) AS n;
SELECT pg_temp.ok(pg_temp.redeem(5, 'XU500TEST')->>'status' = 'too_many_tries', 'then even a right code has to wait');
UPDATE private.gift_code_misses SET tried_at = now() - INTERVAL '61 minutes' WHERE user_id = pg_temp.person(5);
SELECT pg_temp.ok(pg_temp.redeem(5, 'XU500TEST')->>'status' = 'ok', 'after an hour it works again');
SELECT pg_temp.ok(pg_temp.redeem(6, NULL)->>'status' = 'not_found' AND pg_temp.redeem(6, repeat('A', 5000))->>'status' = 'not_found',
    'empty and huge texts are harmless');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.coin_balance_drift AS drift WHERE drift.user_id = pg_temp.person(1)),
    'balance and history still agree');
ROLLBACK;
