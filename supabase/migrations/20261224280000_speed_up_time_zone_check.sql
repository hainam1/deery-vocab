-- Reading pg_timezone_names opens hundreds of files: close to a second on
-- Production, on every new daily mission and every change of a setting. The
-- names are kept in a table; a name missing there is still looked up the slow
-- way, so what counts as valid does not change.
CREATE TABLE private.time_zone_names (name TEXT PRIMARY KEY);
ALTER TABLE private.time_zone_names ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.time_zone_names FROM PUBLIC, anon, authenticated;
INSERT INTO private.time_zone_names (name)
SELECT zone.name FROM pg_catalog.pg_timezone_names AS zone
WHERE position('/' IN zone.name) > 1;

CREATE OR REPLACE FUNCTION private.is_supported_iana_time_zone(p_name TEXT)
RETURNS BOOLEAN LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF p_name IS NULL OR position('/' IN p_name) <= 1 THEN RETURN FALSE; END IF;
    RETURN EXISTS (SELECT 1 FROM private.time_zone_names AS known WHERE known.name = p_name)
        OR EXISTS (SELECT 1 FROM pg_catalog.pg_timezone_names AS zone WHERE zone.name = p_name);
END;
$$;
