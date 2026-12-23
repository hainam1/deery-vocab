SELECT jsonb_build_object(
 'routines',(SELECT jsonb_agg(jsonb_build_object('schema',n.nspname,'name',p.proname,'args',pg_get_function_arguments(p.oid),'result',pg_get_function_result(p.oid),'authenticated',has_function_privilege('authenticated',p.oid,'EXECUTE'),'anon',has_function_privilege('anon',p.oid,'EXECUTE')) ORDER BY n.nspname,p.proname,p.oid) FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','private') AND p.prokind IN ('f','p')),
 'relations',(SELECT jsonb_agg(jsonb_build_object('schema',n.nspname,'name',r.relname,'kind',r.relkind) ORDER BY n.nspname,r.relname) FROM pg_class r JOIN pg_namespace n ON n.oid=r.relnamespace WHERE n.nspname IN ('public','private','auth','storage') AND r.relkind IN ('r','p','f','v','m')),
 'realtime',(SELECT jsonb_agg(to_jsonb(t) ORDER BY t.schemaname,t.tablename) FROM (SELECT pubname,schemaname,tablename FROM pg_publication_tables WHERE pubname='supabase_realtime') t),
 'publications',(SELECT jsonb_agg(pubname ORDER BY pubname) FROM pg_publication),
 'extensions',(SELECT jsonb_agg(extname ORDER BY extname) FROM pg_extension),
 'columns',(SELECT jsonb_agg(jsonb_build_object('table',c.table_name,'name',c.column_name,'type',c.data_type,'nullable',c.is_nullable,'default',c.column_default) ORDER BY c.table_name,c.ordinal_position) FROM information_schema.columns c WHERE c.table_schema='public' AND c.table_name IN ('users','user_settings','user_language_profiles','friends'))
) AS evidence;
