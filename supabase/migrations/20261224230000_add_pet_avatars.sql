-- A profile picture can be any pet of the app, stored as 'pet:<item id>' in
-- the column every list already reads. Older app versions show their default
-- picture for it. Without a pet it is the picture of the Google or Facebook
-- account, which keeps following that account at sign-in.
CREATE FUNCTION public.set_my_avatar(p_pet_id TEXT DEFAULT NULL)
RETURNS TEXT LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_avatar TEXT;
BEGIN
    IF p_pet_id IS NULL THEN
        SELECT private.provider_avatar(account.raw_user_meta_data) INTO v_avatar
        FROM auth.users AS account WHERE account.id = v_user;
    ELSIF EXISTS (SELECT 1 FROM public.pet_items AS item
        WHERE item.id = p_pet_id AND item.slot = 'pet' AND item.is_active) THEN
        v_avatar := 'pet:' || p_pet_id;
    ELSE
        RAISE EXCEPTION 'item_unavailable' USING ERRCODE = '22023';
    END IF;
    UPDATE public.users SET avatar_url = COALESCE(v_avatar, ''), updated_at = statement_timestamp()
    WHERE id = v_user;
    RETURN COALESCE(v_avatar, '');
END;
$$;
REVOKE ALL ON FUNCTION public.set_my_avatar(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_my_avatar(TEXT) TO authenticated;
