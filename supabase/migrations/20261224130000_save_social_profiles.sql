-- Google and Facebook send the name as full_name/name and the photo as
-- avatar_url/picture; only email sign-up sends display_name.

CREATE FUNCTION private.provider_avatar(p_metadata JSONB)
RETURNS TEXT
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $function$
    SELECT CASE WHEN photo.url ~ '^https://[^[:space:]]+$' AND length(photo.url) <= 2048
        THEN photo.url ELSE '' END
    FROM (SELECT COALESCE(NULLIF(p_metadata ->> 'avatar_url', ''),
                          p_metadata ->> 'picture', '') AS url) AS photo;
$function$;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    INSERT INTO public.users (id, email, display_name, avatar_url)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'display_name'), ''),
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'full_name'), ''),
            NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
            split_part(NEW.email, '@', 1)
        ),
        private.provider_avatar(NEW.raw_user_meta_data)
    );
    RETURN NEW;
END;
$function$;

-- Auth refreshes the metadata at every social sign-in, and photo addresses
-- expire. Follow them only while the profile still shows the provider's photo.
CREATE FUNCTION private.refresh_provider_avatar()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    UPDATE public.users AS profile
    SET avatar_url = private.provider_avatar(NEW.raw_user_meta_data)
    WHERE profile.id = NEW.id
      AND private.provider_avatar(NEW.raw_user_meta_data) <> ''
      AND COALESCE(profile.avatar_url, '') = private.provider_avatar(OLD.raw_user_meta_data);
    RETURN NEW;
END;
$function$;

CREATE TRIGGER on_auth_user_photo_changed
    AFTER UPDATE OF raw_user_meta_data ON auth.users
    FOR EACH ROW
    WHEN (OLD.raw_user_meta_data IS DISTINCT FROM NEW.raw_user_meta_data)
    EXECUTE FUNCTION private.refresh_provider_avatar();

REVOKE ALL ON FUNCTION
    public.handle_new_user(),
    private.provider_avatar(JSONB),
    private.refresh_provider_avatar()
FROM PUBLIC, anon, authenticated;
