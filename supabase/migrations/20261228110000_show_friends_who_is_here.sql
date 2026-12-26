-- Friends see who of them is using the app: a coloured dot, no times.
--
-- Only friends whom both sides accepted, and only those who have the app open.
-- 'online' is in use, 'idle' is open without a touch for five minutes. Who is
-- missing from the answer is offline (or runs an older app that does not tell).
CREATE FUNCTION public.get_friends_presence() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    RETURN COALESCE((SELECT jsonb_object_agg(here.user_id, here.state) FROM (
        SELECT visit.user_id,
            CASE WHEN max(visit.active_at) > statement_timestamp() - INTERVAL '5 minutes'
                THEN 'online' ELSE 'idle' END AS state
        FROM public.friends AS mine
        JOIN public.friends AS theirs ON theirs.user_id = mine.friend_id
            AND theirs.friend_id = v_user AND theirs.status = 'accepted'
        JOIN private.app_visits AS visit ON visit.user_id = mine.friend_id
        WHERE mine.user_id = v_user AND mine.status = 'accepted' AND private.is_here(visit)
        GROUP BY visit.user_id
    ) AS here), '{}'::JSONB);
END;
$$;

REVOKE ALL ON FUNCTION public.get_friends_presence() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_friends_presence() TO authenticated;
