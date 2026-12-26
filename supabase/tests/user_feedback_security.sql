-- Reports to the publisher. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.api(p_role TEXT, p_sql TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE 'SET LOCAL ROLE ' || p_role;
    BEGIN EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        RESET ROLE; RETURN SQLSTATE || ' ' || SQLERRM;
    END;
    RESET ROLE; RETURN 'done';
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-8888-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.report(p_n INTEGER, p_kind TEXT DEFAULT 'bug', p_text TEXT DEFAULT 'Nút quét không bấm được')
RETURNS TEXT LANGUAGE sql AS $$
    SELECT pg_temp.api('service_role', format(
        'SELECT * FROM public.reserve_user_feedback(%L, %L, %L, ''1.0.0'', ''web'')',
        pg_temp.person(p_n), p_kind, p_text));
$$;
DELETE FROM private.user_feedback;
INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'feedback' || n || '@feedback.test', CASE WHEN n <> 2 THEN now() END
FROM generate_series(1, 12) AS n;

SELECT pg_temp.ok(bool_and(pg_temp.api(role, call) LIKE '42501%'), 'the app cannot reach reports directly')
FROM unnest(ARRAY['anon', 'authenticated']) AS role,
    unnest(ARRAY[
        format('SELECT * FROM public.reserve_user_feedback(%L, ''bug'', ''Nút quét không bấm được'', '''', '''')', pg_temp.person(1)),
        'SELECT public.mark_user_feedback_mailed(gen_random_uuid())',
        'SELECT * FROM private.user_feedback']) AS call;

SELECT pg_temp.ok(row.send_mail AND row.sender_email = 'feedback1@feedback.test', 'a report brings back the confirmed address')
FROM public.reserve_user_feedback(pg_temp.person(1), 'idea', 'Thêm chế độ tối nhé', '1.0.0', 'web') AS row;
SELECT pg_temp.ok(row.sender_email IS NULL, 'an unconfirmed address is never used for replies')
FROM public.reserve_user_feedback(pg_temp.person(2), 'idea', 'Thêm chế độ tối nhé', '1.0.0', 'web') AS row;
SELECT pg_temp.ok(pg_temp.report(1, 'spam') LIKE '23514%', 'an unknown kind is refused');
SELECT pg_temp.ok(pg_temp.report(1, 'bug', 'ngắn') LIKE '23514%', 'a short text is refused');
SELECT pg_temp.ok(pg_temp.report(1, 'bug', repeat('a', 2001)) LIKE '23514%', 'a long text is refused');

SELECT pg_temp.ok(bool_and(pg_temp.report(1) = 'done'), 'five reports a day pass') FROM generate_series(1, 4);
SELECT pg_temp.ok(pg_temp.report(1) LIKE '%feedback_daily_limit', 'the sixth report is refused');
UPDATE private.user_feedback SET created_at = now() - INTERVAL '25 hours' WHERE user_id = pg_temp.person(1);
SELECT pg_temp.ok(pg_temp.report(1) = 'done', 'the limit ends after a day');

-- One mail for person 1 and one for person 2 are used up in this window.
SELECT count(pg_temp.report(n)) FROM generate_series(3, 10) AS n, generate_series(1, 5);
SELECT pg_temp.ok(count(*) FILTER (WHERE mail_reserved) = 40 AND count(*) = 42,
    'above forty mails a day reports are stored without a mail')
FROM private.user_feedback WHERE created_at > now() - INTERVAL '24 hours';

SELECT public.mark_user_feedback_mailed(id) FROM private.user_feedback WHERE user_id = pg_temp.person(2);
SELECT pg_temp.ok(mailed_at IS NOT NULL, 'a mailed report is marked')
FROM private.user_feedback WHERE user_id = pg_temp.person(2);

UPDATE private.user_feedback SET created_at = now() - INTERVAL '181 days' WHERE user_id = pg_temp.person(3);
SELECT pg_temp.report(11);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.user_feedback WHERE user_id = pg_temp.person(3)),
    'reports are kept for 180 days');
DELETE FROM auth.users WHERE id = pg_temp.person(4);
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.user_feedback WHERE user_id = pg_temp.person(4)),
    'deleting an account deletes its reports');
ROLLBACK;
