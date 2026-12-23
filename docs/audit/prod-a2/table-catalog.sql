WITH relations AS (
    SELECT c.oid, n.oid AS schema_oid, n.nspname AS schema_name, c.relname AS table_name,
           c.relkind AS kind, c.relrowsecurity AS rls, c.relforcerowsecurity AS forced
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE c.relkind IN ('r','p','f') AND n.nspname <> 'information_schema' AND n.nspname !~ '^pg_'
),
privileges(privilege) AS (
    VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE'), ('REFERENCES'), ('TRIGGER'), ('MAINTAIN')
)
SELECT schema_name, table_name, kind, rls, forced,
       has_schema_privilege('anon', schema_oid, 'USAGE') AS anon_schema_usage,
       ARRAY(SELECT privilege FROM privileges WHERE has_table_privilege('anon', r.oid, privilege)) AS anon_table_privileges,
       ARRAY(SELECT privilege FROM privileges
             WHERE privilege IN ('SELECT','INSERT','UPDATE','REFERENCES')
               AND NOT has_table_privilege('anon', r.oid, privilege)
               AND has_any_column_privilege('anon', r.oid, privilege)) AS anon_column_only_privileges,
       COALESCE((SELECT jsonb_agg(to_jsonb(p) - 'schemaname' - 'tablename' ORDER BY p.policyname)
                 FROM pg_policies p WHERE p.schemaname = r.schema_name AND p.tablename = r.table_name),
                '[]'::jsonb) AS policies
FROM relations r ORDER BY schema_name, table_name;
