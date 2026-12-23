BEGIN TRANSACTION READ ONLY;
SELECT 'column' AS kind, table_schema AS schema_name, table_name AS object_name, to_jsonb(c) AS metadata FROM information_schema.columns c WHERE table_schema IN ('public','private','auth','storage')

UNION ALL SELECT 'relation_rls', n.nspname, r.relname, jsonb_build_object('kind',r.relkind,'rls',r.relrowsecurity,'forced',r.relforcerowsecurity,'anon_select',has_table_privilege('anon',r.oid,'SELECT'),'anon_insert',has_table_privilege('anon',r.oid,'INSERT'),'anon_update',has_table_privilege('anon',r.oid,'UPDATE'),'anon_delete',has_table_privilege('anon',r.oid,'DELETE')) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage') AND r.relkind IN ('r','p','v','m','f')
UNION ALL SELECT 'constraint', n.nspname, r.relname, jsonb_build_object('name',c.conname,'type',c.contype,'definition',pg_get_constraintdef(c.oid)) FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'index',schemaname,tablename,to_jsonb(i) FROM pg_indexes i WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'policy',schemaname,tablename,to_jsonb(p) FROM pg_policies p WHERE schemaname IN ('public','private','auth','storage')
UNION ALL SELECT 'trigger',n.nspname,r.relname,jsonb_build_object('name',t.tgname,'enabled',t.tgenabled,'definition',pg_get_triggerdef(t.oid)) FROM pg_trigger t JOIN pg_class r ON r.oid=t.tgrelid JOIN pg_namespace n ON n.oid=r.relnamespace WHERE NOT t.tgisinternal AND n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'routine',n.nspname,p.proname,jsonb_build_object('arguments',pg_get_function_arguments(p.oid),'identity',pg_get_function_identity_arguments(p.oid),'returns',pg_get_function_result(p.oid),'language',l.lanname,'security_definer',p.prosecdef,'anon_execute',has_function_privilege('anon',p.oid,'EXECUTE')) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace JOIN pg_language l ON l.oid=p.prolang WHERE n.nspname IN ('public','private','auth','storage') AND p.prokind IN ('f','p')
UNION ALL SELECT 'enum',n.nspname,t.typname,jsonb_build_object('label',e.enumlabel,'order',e.enumsortorder) FROM pg_enum e JOIN pg_type t ON t.oid=e.enumtypid JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname IN ('public','private','auth','storage')
UNION ALL SELECT 'view',n.nspname,r.relname,jsonb_build_object('definition',pg_get_viewdef(r.oid)) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE r.relkind IN ('v','m') AND n.nspname IN ('public','private','auth','storage')
ORDER BY 1,2,3,4;
SELECT id, name, public, file_size_limit, allowed_mime_types FROM storage.buckets ORDER BY id;
SELECT jobid, jobname, schedule, active FROM cron.job ORDER BY jobid;
SELECT version, name FROM supabase_migrations.schema_migrations ORDER BY version;
ROLLBACK;
