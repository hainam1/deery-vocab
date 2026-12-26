-- A friend stays green for five minutes after leaving the app.
--
-- The app says "left" as soon as it is off the screen, also for a look at another
-- tab or a locked phone, so friends nearly always saw grey. Closing the app and
-- signing out send the same word and get the same five minutes. Who had not
-- touched the app for five minutes before leaving is offline at once.
-- The admin pages still tell at once who left.
CREATE OR REPLACE FUNCTION public.get_friends_presence() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    RETURN COALESCE((SELECT jsonb_object_agg(seen.user_id, CASE WHEN seen.online THEN 'online' ELSE 'idle' END) FROM (
        SELECT visit.user_id, bool_or(private.is_here(visit)) AS here,
            bool_or(word.last_at > statement_timestamp() - INTERVAL '5 minutes'
                AND visit.active_at > word.last_at - INTERVAL '5 minutes') AS online
        FROM public.friends AS mine
        JOIN public.friends AS theirs ON theirs.user_id = mine.friend_id
            AND theirs.friend_id = v_user AND theirs.status = 'accepted'
        JOIN private.app_visits AS visit ON visit.user_id = mine.friend_id
        CROSS JOIN LATERAL (SELECT COALESCE(visit.left_at, visit.seen_at) AS last_at) AS word
        WHERE mine.user_id = v_user AND mine.status = 'accepted'
        GROUP BY visit.user_id
    ) AS seen WHERE seen.online OR seen.here), '{}'::JSONB);
END;
$$;

REVOKE ALL ON FUNCTION public.get_friends_presence() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_friends_presence() TO authenticated;
