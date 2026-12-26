-- Profiles created by Google, Facebook and email sign-in. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.join_with(p_email TEXT, p_meta JSONB) RETURNS UUID LANGUAGE sql AS $$
    INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    VALUES (gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email, now(), p_meta)
    RETURNING id;
$$;
CREATE FUNCTION pg_temp.profile(p_id UUID) RETURNS TEXT LANGUAGE sql AS $$
    SELECT email || '|' || display_name || '|' || avatar_url || '|' || total_coins || '|' || onboarding_completed
    FROM public.users WHERE id = p_id;
$$;
CREATE TEMP TABLE who AS SELECT
    pg_temp.join_with('mai@gmail.test', '{"iss":"https://accounts.google.com","sub":"1","name":"Mai Trần","full_name":"Mai Trần","email":"mai@gmail.test","email_verified":true,"picture":"https://lh3.googleusercontent.com/a/p1","avatar_url":"https://lh3.googleusercontent.com/a/p1"}') AS google,
    pg_temp.join_with('hai@fb.test', '{"iss":"https://graph.facebook.com","sub":"2","name":"Hải Lê","full_name":"Hải Lê","email":"hai@fb.test","picture":"https://platform-lookaside.fbsbx.com/a?b=1"}') AS facebook,
    pg_temp.join_with('an@mail.test', '{"display_name":"An"}') AS email,
    pg_temp.join_with('bare@mail.test', '{}') AS bare,
    pg_temp.join_with('odd@mail.test', '{"display_name":"  ","name":" Odd ","avatar_url":"javascript:alert(1)"}') AS odd;
SELECT pg_temp.ok(pg_temp.profile(google) = 'mai@gmail.test|Mai Trần|https://lh3.googleusercontent.com/a/p1|100|false', 'Google name, email and photo are saved') FROM who;
SELECT pg_temp.ok(pg_temp.profile(facebook) = 'hai@fb.test|Hải Lê|https://platform-lookaside.fbsbx.com/a?b=1|100|false', 'Facebook name, email and photo are saved') FROM who;
SELECT pg_temp.ok(pg_temp.profile(email) = 'an@mail.test|An||100|false', 'email sign-up is unchanged') FROM who;
SELECT pg_temp.ok(pg_temp.profile(bare) = 'bare@mail.test|bare||100|false', 'without a name the email prefix is used') FROM who;
SELECT pg_temp.ok(pg_temp.profile(odd) = 'odd@mail.test|Odd||100|false', 'blank names and unsafe photo links are ignored') FROM who;
SELECT pg_temp.ok((SELECT count(*) = 5 FROM public.coin_ledger WHERE kind = 'opening' AND user_id IN (SELECT unnest(ARRAY[google,facebook,email,bare,odd]) FROM who)), 'each account gets one opening gift');

UPDATE auth.users SET raw_user_meta_data = raw_user_meta_data || '{"picture":"https://lh3.googleusercontent.com/a/p2","avatar_url":"https://lh3.googleusercontent.com/a/p2","name":"Other","full_name":"Other"}' WHERE id = (SELECT google FROM who);
SELECT pg_temp.ok(pg_temp.profile(google) LIKE 'mai@gmail.test|Mai Trần|%/p2|100|false', 'a later sign-in renews the photo, never the name') FROM who;
UPDATE public.users SET avatar_url = 'https://example.test/mine.png' WHERE id = (SELECT google FROM who);
UPDATE auth.users SET raw_user_meta_data = raw_user_meta_data || '{"avatar_url":"https://lh3.googleusercontent.com/a/p3"}' WHERE id = (SELECT google FROM who);
SELECT pg_temp.ok(pg_temp.profile(google) LIKE '%|https://example.test/mine.png|%', 'a photo the person chose is kept') FROM who;
UPDATE auth.users SET raw_user_meta_data = raw_user_meta_data || '{"avatar_url":"https://lh3.googleusercontent.com/a/an"}' WHERE id = (SELECT email FROM who);
SELECT pg_temp.ok(pg_temp.profile(email) LIKE 'an@mail.test|An|%/an|%', 'linking Google to an email account adds the missing photo') FROM who;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.proname IN ('handle_new_user','provider_avatar','refresh_provider_avatar')
    AND (has_function_privilege('authenticated', p.oid, 'EXECUTE') OR has_function_privilege('anon', p.oid, 'EXECUTE'))), 'clients cannot call the profile functions');

-- Facebook accounts without an email.
CREATE FUNCTION pg_temp.join_by(p_provider TEXT, p_email TEXT, p_confirmed BOOLEAN) RETURNS UUID LANGUAGE plpgsql AS $$
DECLARE v_id UUID := gen_random_uuid();
BEGIN
    INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
    VALUES (v_id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', p_email,
            CASE WHEN p_confirmed THEN now() END, '{"name":"Lan Vũ","full_name":"Lan Vũ","picture":"https://platform-lookaside.fbsbx.com/l"}');
    INSERT INTO auth.identities (user_id, provider, provider_id, identity_data)
    VALUES (v_id, p_provider, v_id::text, jsonb_build_object('sub', v_id));
    RETURN v_id;
END $$;
-- Finishes the setup as p_id; returns the error text, or 'done'.
CREATE FUNCTION pg_temp.set_up(p_id UUID) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    PERFORM set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
    PERFORM public.complete_onboarding(
        p_display_name => 'Lan Vũ', p_username => 'u' || left(replace(p_id::text, '-', ''), 12), p_age => 20, p_phone => NULL,
        p_account_role => 'personal', p_interface_locale => 'vi-VN', p_learning_locale => 'en-US',
        p_reminder_time => '20:00', p_study_end_time => '21:00', p_daily_target_words => 5,
        p_native_language_code => 'vi', p_learning_language_code => 'en', p_proficiency_level => 'beginner');
    RETURN 'done';
EXCEPTION WHEN OTHERS THEN RETURN SQLERRM;
END $$;
CREATE TEMP TABLE bare AS SELECT
    pg_temp.join_by('facebook', NULL, false) AS fb, pg_temp.join_by('facebook', NULL, true) AS fb_marked,
    pg_temp.join_by('facebook', 'late@fb.test', false) AS fb_unconfirmed, pg_temp.join_by('google', NULL, true) AS google;
SELECT pg_temp.ok((SELECT email IS NULL AND display_name = 'Lan Vũ' AND avatar_url = 'https://platform-lookaside.fbsbx.com/l' AND total_coins = 100
    FROM public.users WHERE id = fb), 'Facebook without an email is saved with name, photo and coins') FROM bare;
SELECT pg_temp.ok((SELECT count(*) = 1 FROM public.coin_ledger WHERE kind = 'opening' AND user_id = fb), 'and gets one opening gift') FROM bare;
SELECT pg_temp.ok(pg_temp.set_up(fb) = 'done' AND pg_temp.set_up(fb_marked) = 'done', 'two such accounts can both finish the setup') FROM bare;
SELECT pg_temp.ok((SELECT onboarding_completed AND email IS NULL FROM public.users WHERE id = fb), 'the finished setup is saved') FROM bare;
SELECT pg_temp.ok(pg_temp.set_up(fb_unconfirmed) = 'verified_email_required', 'an unconfirmed email is still refused') FROM bare;
SELECT pg_temp.ok(pg_temp.set_up(google) = 'verified_email_required', 'other sign-ins still need an email') FROM bare;
SELECT set_config('request.jwt.claims', json_build_object('sub', fb_marked)::text, true) IS NULL FROM bare;
SELECT pg_temp.ok((SELECT email_confirmed IS FALSE AND email IS NULL FROM public.get_my_account_contact_settings())
    AND (SELECT email_confirmed IS FALSE FROM public.get_my_friend_discovery_settings()), 'the settings report no confirmed email');
DO $$ BEGIN
    BEGIN PERFORM public.update_my_account_contact_visibility(true, false); RAISE EXCEPTION 'allowed';
    EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.ok(SQLERRM = 'contact_not_verified', 'a missing email cannot be shown to friends'); END;
    BEGIN PERFORM public.update_my_friend_discovery_settings(true, false); RAISE EXCEPTION 'allowed';
    EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.ok(SQLERRM = 'contact_not_verified', 'nor used to find the person'); END;
    BEGIN INSERT INTO public.subscriptions (user_id, plan_type, end_date) SELECT fb, 'monthly', now() + interval '1 month' FROM bare; RAISE EXCEPTION 'allowed';
    EXCEPTION WHEN OTHERS THEN PERFORM pg_temp.ok(SQLERRM = 'verified_email_required', 'a plan still needs an email: ' || SQLERRM); END;
END $$;
UPDATE auth.users SET email = 'lan@mail.test', email_confirmed_at = now() WHERE id = (SELECT fb FROM bare);
SELECT set_config('request.jwt.claims', json_build_object('sub', fb)::text, true) IS NULL FROM bare;
SELECT pg_temp.ok(public.sync_my_verified_email(), 'an email added later is accepted');
SELECT pg_temp.ok((SELECT email = 'lan@mail.test' AND total_coins = 100 FROM public.users WHERE id = fb), 'and saved on the same account') FROM bare;
ROLLBACK;
