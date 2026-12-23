SELECT jsonb_build_object(
 'onboarding_helper',(SELECT pg_get_functiondef(to_regprocedure('private.complete_onboarding_for_current_user(text,text,integer,text,text,text,text,text,text,integer)'))),
 'settings_constraints',(SELECT jsonb_object_agg(conname,pg_get_constraintdef(oid)) FROM pg_constraint WHERE conrelid='public.user_settings'::regclass),
 'streak_view',pg_get_viewdef('private.streak_activity_days'::regclass),
 'streak_helper',pg_get_functiondef('private.recompute_lesson_streak(uuid)'::regprocedure),
 'auth_user_triggers',(SELECT jsonb_agg(jsonb_build_object('name',tgname,'enabled',tgenabled,'definition',pg_get_triggerdef(oid))) FROM pg_trigger WHERE tgrelid='auth.users'::regclass AND NOT tgisinternal),
 'extension_schemas',(SELECT jsonb_object_agg(e.extname,n.nspname) FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace WHERE e.extname IN ('pgcrypto','pg_cron','supabase_vault','pg_net')),
 'scan_ledger_columns',(SELECT jsonb_agg(column_name ORDER BY ordinal_position) FROM information_schema.columns WHERE table_schema='public' AND table_name='ai_scan_requests')
) AS evidence;
