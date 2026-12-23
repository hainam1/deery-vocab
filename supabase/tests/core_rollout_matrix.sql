-- Behaviour gate for the core rollout. Synthetic users only.
-- Run on a disposable database after the core migrations; everything rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.act_as(p_user UUID) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims',
        json_build_object('sub', p_user, 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', p_user::TEXT, true);
$$;
CREATE FUNCTION pg_temp.finish(p_session TEXT, p_day DATE, p_total INT, p_at TIMESTAMPTZ)
RETURNS public.lesson_completion_receipts LANGUAGE sql AS $$
    SELECT public.sync_lesson_completion(p_session || ':completion', p_session, p_day,
        p_total, p_total, repeat('a', 64), 'matrix-v1', 'nfc-v1',
        jsonb_build_object(
            'items', (SELECT jsonb_agg(jsonb_build_object('id', 'i' || n)) FROM generate_series(1, p_total) n),
            'attempts', jsonb_build_array(jsonb_build_object('verdicts',
                (SELECT jsonb_agg(jsonb_build_object('item_id', 'i' || n, 'is_correct', true))
                 FROM generate_series(1, p_total) n)))), p_at);
$$;
DO $$ BEGIN EXECUTE format('GRANT USAGE ON SCHEMA %s TO authenticated', pg_my_temp_schema()::regnamespace); END $$;

INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
VALUES
 ('aaaaaaaa-0000-4000-8000-000000000001','00000000-0000-0000-0000-000000000000','authenticated','authenticated','alpha@example.test',now(),'{"display_name":"Alpha"}'),
 ('bbbbbbbb-0000-4000-8000-000000000002','00000000-0000-0000-0000-000000000000','authenticated','authenticated','beta@example.test',now(),'{"display_name":"Beta"}');
\set a '''aaaaaaaa-0000-4000-8000-000000000001'''
\set b '''bbbbbbbb-0000-4000-8000-000000000002'''

-- Email-only onboarding through every public signature used by old/new clients.
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(public.complete_onboarding(
    p_display_name=>'Alpha', p_username=>'alpha_core', p_age=>20, p_phone=>'',
    p_account_role=>'personal', p_interface_locale=>'vi-VN', p_learning_locale=>'en-US',
    p_reminder_time=>'19:00', p_study_end_time=>'21:00', p_daily_target_words=>2,
    p_native_language_code=>'vi', p_learning_language_code=>'en',
    p_proficiency_level=>'beginner'), '13-argument onboarding accepts a blank phone');
SELECT pg_temp.ok((SELECT onboarding_completed AND phone IS NULL FROM public.users WHERE id=:a),
    'email-only onboarding completes without storing a phone');
RESET ROLE; SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(public.complete_onboarding('Beta','beta_core',21,'','personal','vi-VN','en-US','19:00','21:00',2),
    '10-argument onboarding accepts a blank phone');
SELECT pg_temp.ok(public.complete_onboarding('Beta','beta_core',21,'','personal','19:00','21:00',2),
    '8-argument onboarding accepts a blank phone');
RESET ROLE;

-- Home opens the day through the real RPC, which also records the timezone.
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((public.ensure_daily_mission('Asia/Ho_Chi_Minh')).target_words = 2, 'daily mission freezes the chosen target');
RESET ROLE; SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((public.ensure_daily_mission('Asia/Ho_Chi_Minh')).target_words = 2, 'second owner gets a separate mission');
RESET ROLE;
INSERT INTO public.manual_streak_days (user_id, mission_date)
SELECT :a, (statement_timestamp() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE - n FROM generate_series(1,2) n;
CREATE TEMP TABLE today AS SELECT (statement_timestamp() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE AS d;
CREATE TEMP TABLE start_coins AS SELECT id, total_coins FROM public.users WHERE id IN (:a,:b);
GRANT SELECT ON today, start_coins TO authenticated;

SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((public.light_streak_flame()).streak_days = 3, 'manual check-in extends two earlier manual days');
SELECT pg_temp.ok((pg_temp.finish('alpha-1',(SELECT d FROM today),4,now())).reward_yuzu = 150, 'double target earns 150');
SELECT pg_temp.ok((pg_temp.finish('alpha-1',(SELECT d FROM today),4,now())).reward_yuzu = 150, 'exact duplicate returns the same receipt');
SELECT pg_temp.ok((pg_temp.finish('alpha-2',(SELECT d FROM today),4,now())).reward_yuzu = 50, 'replay earns one third');
SELECT pg_temp.ok((SELECT u.total_coins - s.total_coins FROM public.users u JOIN start_coins s USING(id) WHERE u.id=:a) = 200, 'wallet rises by 150 + 50 exactly');
SELECT pg_temp.ok((SELECT streak_days FROM public.users WHERE id=:a) = 3, 'manual and lesson on one day count once');
SELECT pg_temp.ok((SELECT count(*) FROM public.yuzu_reward_ledger) = 2, 'duplicate adds no ledger row');
RESET ROLE; SELECT pg_temp.act_as(:b); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((pg_temp.finish('beta-1',(SELECT d FROM today),2,now())).reward_yuzu = 100, 'exact target earns 100');
SELECT pg_temp.ok((SELECT streak_days FROM public.users WHERE id=:b) = 1, 'lesson-only day starts a streak');
SELECT pg_temp.ok((SELECT count(*) FROM public.yuzu_reward_ledger) = 1
    AND (SELECT count(*) FROM public.lesson_completion_receipts) = 1
    AND (SELECT count(*) FROM public.daily_missions) = 1
    AND (SELECT count(*) FROM public.lesson_streak_days) = 1
    AND (SELECT count(*) FROM public.user_language_profiles WHERE user_id = :a) = 0,
    'each owner sees only their own rows');
DO $$ BEGIN
    BEGIN
        UPDATE public.users SET total_coins = 999999 WHERE id = auth.uid();
        RAISE EXCEPTION 'FAILED: client changed its wallet';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
    BEGIN
        INSERT INTO public.yuzu_reward_ledger(receipt_id,user_id,mission_date,completion_ordinal,reward_timing,wallet_yuzu,weekly_yuzu,week_start)
        VALUES ('beta-1:completion',auth.uid(),current_date,2,'on_time',9,0,current_date);
        RAISE EXCEPTION 'FAILED: client forged a reward';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
INSERT INTO public.friends(user_id, friend_id, status) VALUES (:a,:b,'accepted'),(:b,:a,'accepted');
SELECT pg_temp.act_as(:a); SET LOCAL ROLE authenticated;
SELECT pg_temp.ok((SELECT array_agg(period_yuzu ORDER BY rank_position) FROM public.list_period_yuzu_leaderboard('day')) = ARRAY[200,100]::BIGINT[], 'day ranking uses confirmed earnings');
SELECT pg_temp.ok((SELECT array_agg(weekly_yuzu ORDER BY rank_position) FROM public.list_weekly_yuzu_leaderboard()) = ARRAY[150,100]::BIGINT[], 'weekly ranking excludes replay earnings');
RESET ROLE;
SELECT pg_temp.ok(NOT has_function_privilege('anon','public.capture_library_change_event()','EXECUTE')
    AND NOT has_function_privilege('authenticated','public.capture_library_change_event()','EXECUTE'),
    'clients cannot execute the Library capture trigger');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='users'),
    'Home profile Realtime is published');
ROLLBACK;
