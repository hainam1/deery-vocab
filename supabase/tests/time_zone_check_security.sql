-- The quick time-zone check gives the same answers as the slow one. Rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
SELECT pg_temp.ok(count(*) > 300 AND bool_and(private.is_supported_iana_time_zone(zone.name)), 'every region is accepted')
FROM pg_catalog.pg_timezone_names AS zone WHERE position('/' IN zone.name) > 1;
SELECT pg_temp.ok(bool_and(NOT private.is_supported_iana_time_zone(name)), 'anything else is refused')
FROM unnest(ARRAY['UTC', '', '/', 'asia/ho_chi_minh', 'Foo/Bar', 'Foo/Bar5', 'Asia/Ho_Chi_Minh; drop']) AS name;
SELECT pg_temp.ok(private.is_supported_iana_time_zone(NULL) = FALSE, 'no name is refused');
DELETE FROM private.time_zone_names WHERE name = 'Asia/Ho_Chi_Minh';
SELECT pg_temp.ok(private.is_supported_iana_time_zone('Asia/Ho_Chi_Minh'), 'a name missing from the table is still found');
SELECT pg_temp.ok(NOT has_table_privilege('authenticated', 'private.time_zone_names', 'SELECT, INSERT, UPDATE, DELETE')
    AND NOT has_table_privilege('anon', 'private.time_zone_names', 'SELECT, INSERT, UPDATE, DELETE')
    AND NOT has_function_privilege('anon', 'private.is_supported_iana_time_zone(text)', 'EXECUTE'), 'the list is out of reach of the app');
ROLLBACK;
