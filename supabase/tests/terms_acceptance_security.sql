\set ON_ERROR_STOP on
BEGIN;
INSERT INTO auth.users (id, instance_id, aud, role, email, raw_user_meta_data)
VALUES ('aaaaaaaa-9999-4000-8000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'a@terms.test', '{}'),
       ('bbbbbbbb-9999-4000-8000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'b@terms.test', '{}');
CREATE FUNCTION pg_temp.ok(p boolean, m text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN IF p IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', m; END IF; RETURN 'ok - ' || m; END $$;
CREATE FUNCTION pg_temp.act(p uuid) RETURNS void LANGUAGE sql AS $$ SELECT set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true), set_config('request.jwt.claim.sub', p::text, true); $$;

SELECT pg_temp.ok(NOT has_function_privilege('anon', 'public.accept_terms(text)', 'execute') AND NOT has_function_privilege('anon', 'public.has_accepted_terms(text)', 'execute'), 'signed-out callers are refused');
SELECT pg_temp.ok(NOT has_table_privilege('authenticated', 'private.terms_acceptances', 'select, insert, update, delete'), 'nobody reads or writes the table directly');
SELECT pg_temp.act('aaaaaaaa-9999-4000-8000-000000000001');
SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(NOT public.has_accepted_terms('2026-12-27'), 'a new account has not agreed');
SELECT public.accept_terms('2026-12-27');
SELECT public.accept_terms('2026-12-27');
SELECT pg_temp.ok(public.has_accepted_terms('2026-12-27'), 'agreeing is remembered');
SELECT pg_temp.ok(NOT public.has_accepted_terms('2027-01-01'), 'a newer version asks again');
RESET ROLE;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM private.terms_acceptances WHERE user_id = 'aaaaaaaa-9999-4000-8000-000000000001'), 'agreeing twice keeps one row');
SELECT pg_temp.act('bbbbbbbb-9999-4000-8000-000000000002');
SELECT pg_temp.ok(NOT public.has_accepted_terms('2026-12-27'), 'one account does not agree for another');
DO $$ BEGIN
    PERFORM public.accept_terms('yesterday');
    RAISE EXCEPTION 'FAILED: a version must be a date';
EXCEPTION WHEN check_violation THEN NULL; END $$;
DELETE FROM auth.users WHERE id = 'aaaaaaaa-9999-4000-8000-000000000001';
SELECT pg_temp.ok(NOT EXISTS (SELECT FROM private.terms_acceptances WHERE user_id = 'aaaaaaaa-9999-4000-8000-000000000001'), 'deleting the account deletes its record');
ROLLBACK;
