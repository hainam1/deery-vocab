-- Every account that finished onboarding has a language profile.
-- Accounts from before language profiles had none, and chat, groups and
-- corrections refuse a person without one. The defaults follow the account's
-- saved locales and can be changed in Settings; existing profiles stay.
SET lock_timeout = '5s';

CREATE FUNCTION private.ensure_language_profile(p_user UUID) RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
    WITH wanted AS (
        SELECT CASE WHEN s.interface_locale LIKE 'en-%' THEN 'en' ELSE 'vi' END AS native,
               split_part(s.learning_locale, '-', 1) AS learning
        FROM (SELECT p_user AS id) AS person
        LEFT JOIN public.user_settings AS s ON s.user_id = person.id
    )
    INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
    SELECT p_user, native,
           CASE WHEN learning <> native AND learning IN
                    ('vi', 'en', 'zh', 'ja', 'ko', 'fr', 'de', 'es', 'it', 'pt', 'ru')
                THEN learning
                WHEN native = 'vi' THEN 'en' ELSE 'vi' END
    FROM wanted
    ON CONFLICT (user_id) DO NOTHING;
$$;

CREATE FUNCTION private.ensure_language_profile_after_onboarding() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    PERFORM private.ensure_language_profile(NEW.id);
    RETURN NULL;
END $$;

REVOKE ALL ON FUNCTION private.ensure_language_profile(UUID),
    private.ensure_language_profile_after_onboarding()
    FROM PUBLIC, anon, authenticated, service_role;

CREATE TRIGGER trg_ensure_language_profile
AFTER INSERT OR UPDATE OF onboarding_completed ON public.users
FOR EACH ROW WHEN (NEW.onboarding_completed)
EXECUTE FUNCTION private.ensure_language_profile_after_onboarding();

SELECT count(private.ensure_language_profile(id)) FROM public.users WHERE onboarding_completed;
