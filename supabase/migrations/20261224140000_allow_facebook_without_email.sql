-- Facebook accounts opened with a phone number have no email to share. They may
-- join without one; every other sign-in still needs a verified email, and so do
-- subscriptions and promotions.

ALTER TABLE public.users ALTER COLUMN email DROP NOT NULL;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_email TEXT := NULLIF(btrim(NEW.email), '');
BEGIN
    INSERT INTO public.users (id, email, display_name, avatar_url)
    VALUES (
        NEW.id,
        v_email,
        COALESCE(
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'display_name'), ''),
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'full_name'), ''),
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
            split_part(v_email, '@', 1),
            'Học viên'
        ),
        private.provider_avatar(NEW.raw_user_meta_data)
    );
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION private.complete_verified_onboarding(p_display_name text, p_username text, p_age integer, p_phone text, p_account_role text, p_interface_locale text, p_learning_locale text, p_reminder_time text, p_study_end_time text, p_daily_target_words integer, p_native_language_code text, p_learning_language_code text, p_proficiency_level text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF BTRIM(COALESCE(p_display_name, '')) = ''
       OR BTRIM(COALESCE(p_username, '')) !~ '^[a-zA-Z0-9_]{3,20}$'
       OR p_age IS NULL OR p_age NOT BETWEEN 1 AND 120
       OR p_account_role IS NULL
       OR p_account_role NOT IN ('personal', 'parent', 'teacher')
       OR p_interface_locale !~ '^[a-z]{2,3}-[A-Z]{2}$'
       OR p_learning_locale !~ '^[a-z]{2,3}-[A-Z]{2}$'
       OR p_reminder_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       OR p_study_end_time !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
       OR p_reminder_time::TIME = p_study_end_time::TIME
       OR p_daily_target_words IS NULL OR p_daily_target_words <= 0
       OR p_native_language_code NOT IN ('vi', 'en')
       OR p_learning_language_code NOT IN ('vi', 'en')
       OR p_native_language_code = p_learning_language_code
       OR p_proficiency_level NOT IN ('beginner', 'intermediate', 'advanced') THEN
        RAISE EXCEPTION 'invalid_onboarding_data' USING ERRCODE = '22023';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM auth.users
        WHERE id = v_user
          AND email_confirmed_at IS NOT NULL
          AND NULLIF(BTRIM(email), '') IS NOT NULL
    ) THEN
        PERFORM public.sync_my_verified_email();
    ELSIF NOT EXISTS (
        SELECT 1
        FROM auth.users AS account
        JOIN auth.identities AS identity ON identity.user_id = account.id
        WHERE account.id = v_user
          AND NULLIF(BTRIM(account.email), '') IS NULL
          AND identity.provider = 'facebook'
    ) THEN
        RAISE EXCEPTION 'verified_email_required' USING ERRCODE = '22023';
    END IF;

    UPDATE public.users
    SET display_name = BTRIM(p_display_name),
        username = LOWER(BTRIM(p_username)),
        age = p_age,
        account_role = p_account_role,
        onboarding_completed = TRUE,
        updated_at = NOW()
    WHERE id = v_user;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;

    INSERT INTO public.user_settings (
        user_id, interface_locale, learning_locale, reminder_time,
        study_end_time, daily_target_words
    ) VALUES (
        v_user, p_interface_locale, p_learning_locale, p_reminder_time,
        p_study_end_time, p_daily_target_words
    ) ON CONFLICT (user_id) DO UPDATE
    SET interface_locale = EXCLUDED.interface_locale,
        learning_locale = EXCLUDED.learning_locale,
        reminder_time = EXCLUDED.reminder_time,
        study_end_time = EXCLUDED.study_end_time,
        daily_target_words = EXCLUDED.daily_target_words;

    INSERT INTO public.user_language_profiles (
        user_id, native_language_code, learning_language_code, proficiency_level
    ) VALUES (
        v_user, p_native_language_code, p_learning_language_code,
        p_proficiency_level
    ) ON CONFLICT (user_id) DO UPDATE
    SET native_language_code = EXCLUDED.native_language_code,
        learning_language_code = EXCLUDED.learning_language_code,
        proficiency_level = EXCLUDED.proficiency_level,
        updated_at = NOW();
    RETURN TRUE;
END;
$function$;

-- Without an email the comparison is NULL; clients need a plain true or false.

CREATE OR REPLACE FUNCTION public.get_my_account_contact_settings()
 RETURNS TABLE(email text, phone text, email_confirmed boolean, phone_confirmed boolean, show_email_to_friends boolean, show_phone_to_friends boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT
        u.email,
        u.phone,
        COALESCE(au.email_confirmed_at IS NOT NULL
            AND LOWER(BTRIM(au.email)) = LOWER(BTRIM(u.email)), FALSE),
        CASE
            WHEN au.phone_confirmed_at IS NOT NULL AND au.phone IS NOT NULL
            THEN private.normalize_account_phone(au.phone) = u.phone
            ELSE FALSE
        END,
        COALESCE(s.show_email_to_friends, FALSE),
        COALESCE(s.show_phone_to_friends, FALSE)
    FROM public.users AS u
    JOIN auth.users AS au ON au.id = u.id
    LEFT JOIN private.account_contact_settings AS s ON s.user_id = u.id
    WHERE u.id = v_user;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_my_friend_discovery_settings()
 RETURNS TABLE(discoverable_by_email boolean, discoverable_by_phone boolean, email_confirmed boolean, phone_verified boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.users AS u WHERE u.id = v_user) THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        COALESCE(s.discoverable_by_email, FALSE),
        COALESCE(s.discoverable_by_phone, FALSE),
        COALESCE(
            au.email_confirmed_at IS NOT NULL
            AND LOWER(BTRIM(au.email)) = LOWER(BTRIM(u.email)),
            FALSE
        ),
        (
            s.phone_verified_at IS NOT NULL
            AND au.phone_confirmed_at IS NOT NULL
            AND u.phone ~ '^0[0-9]{9}$'
            AND au.phone IN (
                u.phone,
                '+84' || SUBSTRING(u.phone FROM 2),
                '84' || SUBSTRING(u.phone FROM 2)
            )
        )
    FROM public.users AS u
    JOIN auth.users AS au ON au.id = u.id
    LEFT JOIN private.friend_discovery_settings AS s ON s.user_id = u.id
    WHERE u.id = v_user;
END;
$function$;

CREATE OR REPLACE FUNCTION public.update_my_friend_discovery_settings(p_discoverable_by_email boolean, p_discoverable_by_phone boolean)
 RETURNS TABLE(discoverable_by_email boolean, discoverable_by_phone boolean, email_confirmed boolean, phone_verified boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_email_confirmed BOOLEAN;
    v_phone_verified BOOLEAN;
    v_old_email BOOLEAN := FALSE;
    v_old_phone BOOLEAN := FALSE;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_discoverable_by_email IS NULL OR p_discoverable_by_phone IS NULL THEN
        RAISE EXCEPTION 'invalid_discovery_settings' USING ERRCODE = '22023';
    END IF;

    SELECT
        COALESCE(au.email_confirmed_at IS NOT NULL
            AND LOWER(BTRIM(au.email)) = LOWER(BTRIM(u.email)), FALSE),
        s.phone_verified_at IS NOT NULL
            AND au.phone_confirmed_at IS NOT NULL
            AND u.phone ~ '^0[0-9]{9}$'
            AND au.phone IN (
                u.phone,
                '+84' || SUBSTRING(u.phone FROM 2),
                '84' || SUBSTRING(u.phone FROM 2)
            ),
        COALESCE(s.discoverable_by_email, FALSE),
        COALESCE(s.discoverable_by_phone, FALSE)
    INTO v_email_confirmed, v_phone_verified, v_old_email, v_old_phone
    FROM public.users AS u
    JOIN auth.users AS au ON au.id = u.id
    LEFT JOIN private.friend_discovery_settings AS s ON s.user_id = u.id
    WHERE u.id = v_user;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = '42501';
    END IF;
    IF p_discoverable_by_email AND NOT v_email_confirmed THEN
        RAISE EXCEPTION 'contact_not_verified' USING ERRCODE = '22023';
    END IF;
    IF p_discoverable_by_phone AND NOT v_phone_verified THEN
        RAISE EXCEPTION 'contact_not_verified' USING ERRCODE = '22023';
    END IF;

    INSERT INTO private.friend_discovery_settings (
        user_id,
        discoverable_by_email,
        discoverable_by_phone,
        updated_at
    ) VALUES (
        v_user,
        p_discoverable_by_email,
        p_discoverable_by_phone,
        NOW()
    )
    ON CONFLICT (user_id) DO UPDATE
    SET discoverable_by_email = EXCLUDED.discoverable_by_email,
        discoverable_by_phone = EXCLUDED.discoverable_by_phone,
        updated_at = NOW();

    IF v_old_email IS DISTINCT FROM p_discoverable_by_email THEN
        INSERT INTO private.friend_discovery_events (
            user_id, method, old_value, new_value, reason
        ) VALUES (
            v_user, 'email', v_old_email, p_discoverable_by_email, 'owner_update'
        );
    END IF;
    IF v_old_phone IS DISTINCT FROM p_discoverable_by_phone THEN
        INSERT INTO private.friend_discovery_events (
            user_id, method, old_value, new_value, reason
        ) VALUES (
            v_user, 'phone', v_old_phone, p_discoverable_by_phone, 'owner_update'
        );
    END IF;

    RETURN QUERY SELECT * FROM public.get_my_friend_discovery_settings();
END;
$function$;

REVOKE ALL ON FUNCTION
    public.handle_new_user(),
    private.complete_verified_onboarding(
        TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION
    public.get_my_account_contact_settings(),
    public.get_my_friend_discovery_settings(),
    public.update_my_friend_discovery_settings(BOOLEAN, BOOLEAN)
FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
    public.get_my_account_contact_settings(),
    public.get_my_friend_discovery_settings(),
    public.update_my_friend_discovery_settings(BOOLEAN, BOOLEAN)
TO authenticated;
