-- Run after either rollout order on a DISPOSABLE local database whose default
-- privileges match hosted Supabase (GRANT ALL on new tables to API roles).
\set ON_ERROR_STOP on
SELECT CASE WHEN count(*) = 0 THEN 'ok - anon cannot write any public table'
       ELSE 'FAILED: anon can write ' || string_agg(c.relname, ', ') END
FROM pg_class c CROSS JOIN unnest(ARRAY['INSERT','UPDATE','DELETE','TRUNCATE']) p
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p')
  AND has_table_privilege('anon', c.oid, p);
SELECT CASE WHEN count(*) = 0 THEN 'ok - signed-in users cannot truncate any public table'
       ELSE 'FAILED: authenticated can truncate ' || string_agg(c.relname, ', ') END
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p')
  AND has_table_privilege('authenticated', c.oid, 'TRUNCATE');
SELECT CASE WHEN count(*) = 0 THEN 'ok - server-owned tables reject direct client writes'
       ELSE 'FAILED: direct writes allowed on ' || string_agg(DISTINCT c.relname, ', ') END
FROM pg_class c CROSS JOIN unnest(ARRAY['INSERT','UPDATE','DELETE']) p
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p')
  AND c.relname IN ('users','coin_ledger','yuzu_reward_ledger','lesson_completion_receipts',
    'lesson_streak_days','daily_missions','shop_purchases','user_pet_inventory','pet_items',
    'solo_arena_matches','subscriptions','ai_scan_requests','learning_groups',
    'learning_group_members','learning_group_announcements','learning_group_invites')
  AND has_table_privilege('authenticated', c.oid, p);
SELECT CASE WHEN count(*) = 0 THEN 'ok - every public table has RLS'
       ELSE 'FAILED: RLS off on ' || string_agg(c.relname, ', ') END
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p') AND NOT c.relrowsecurity;
-- A shared challenge link is played without an account.
SELECT CASE WHEN count(*) = 0 THEN 'ok - anon can execute only the link challenge functions'
       ELSE 'FAILED: anon can execute ' || string_agg(p.oid::regprocedure::text, ', ') END
FROM pg_proc p
WHERE p.pronamespace IN ('public'::regnamespace, 'private'::regnamespace)
  AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
  AND has_function_privilege('anon', p.oid, 'EXECUTE')
  AND has_schema_privilege('anon', p.pronamespace, 'USAGE')
  AND p.oid::regprocedure::text NOT IN ('open_challenge_link(text,uuid)',
    'start_challenge_attempt(text)', 'answer_challenge_question(uuid,integer,integer)',
    'finish_challenge_attempt(uuid)');
