-- Hosted Supabase grants every new public table to anon and authenticated.
-- RLS already blocks the unwanted writes; this removes the unused privileges so
-- one missing policy cannot expose a table. Reads and owner writes are unchanged.
DO $$
DECLARE
    v_table REGCLASS;
BEGIN
    FOR v_table IN
        SELECT c.oid::REGCLASS
        FROM pg_catalog.pg_class AS c
        WHERE c.relnamespace = 'public'::REGNAMESPACE
          AND c.relkind IN ('r', 'p')
          AND pg_catalog.pg_get_userbyid(c.relowner) = CURRENT_USER
    LOOP
        EXECUTE pg_catalog.format(
            'REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON %s FROM PUBLIC, anon',
            v_table
        );
        EXECUTE pg_catalog.format(
            'REVOKE TRUNCATE, REFERENCES, TRIGGER ON %s FROM authenticated',
            v_table
        );
    END LOOP;
END;
$$;
