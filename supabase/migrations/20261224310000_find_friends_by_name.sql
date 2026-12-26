-- Finding a friend by the name shown in the app. search_friend() takes only the
-- exact username, so "Hainam" did not find Hainam, whose username is hainam05.
-- It stays for versions of the app that are already installed.

-- "Hải Nam", "hai_nam" and "HAINAM" are the same text.
CREATE FUNCTION private.search_text(p_text TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT regexp_replace(regexp_replace(translate(lower(normalize(COALESCE(p_text, ''), NFKD)), 'đ', 'd'),
        U&'[\0300-\036F]', '', 'g'), '[[:space:][:punct:]]+', '', 'g');
$$;

-- At most eight people, the closest match first. Two letters find only a full
-- name; longer texts also find a part of a name. Shares the limit of thirty
-- searches a minute with search_friend().
CREATE FUNCTION public.search_people(p_query TEXT)
RETURNS TABLE (id UUID, display_name TEXT, username TEXT, avatar_url TEXT, study_points INTEGER,
    streak_days INTEGER, user_level INTEGER, relationship_state TEXT)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_query TEXT := private.search_text(left(p_query, 80));
BEGIN
    IF v_user IS NULL THEN RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501'; END IF;
    IF char_length(v_query) < 2 THEN RAISE EXCEPTION 'invalid_input' USING ERRCODE = '22023'; END IF;
    PERFORM private.consume_friend_search_budget(v_user);

    RETURN QUERY
    SELECT found.id, found.display_name, found.username, found.avatar_url,
        found.study_points, found.streak_days, found.user_level,
        CASE
            WHEN mine.status = 'accepted' AND theirs.status = 'accepted' THEN 'accepted'
            WHEN mine.status = 'pending' THEN 'outgoing_pending'
            WHEN theirs.status = 'pending' THEN 'incoming_pending'
            WHEN 'rejected' IN (mine.status, theirs.status) THEN 'rejected'
            ELSE 'none'
        END
    FROM (
        SELECT person.*, CASE
                WHEN lower(person.username) = lower(btrim(p_query, ' @')) THEN 0
                WHEN v_query IN (text.username, text.name) THEN 1
                WHEN char_length(v_query) < 3 THEN NULL
                WHEN starts_with(text.username, v_query) OR starts_with(text.name, v_query) THEN 2
                WHEN position(v_query IN text.username) > 0 OR position(v_query IN text.name) > 0 THEN 3
            END AS distance
        FROM public.users AS person
        CROSS JOIN LATERAL (SELECT private.search_text(person.username) AS username,
            private.search_text(person.display_name) AS name) AS text
        WHERE person.id <> v_user AND person.username IS NOT NULL
    ) AS found
    LEFT JOIN public.friends AS mine ON mine.user_id = v_user AND mine.friend_id = found.id
    LEFT JOIN public.friends AS theirs ON theirs.user_id = found.id AND theirs.friend_id = v_user
    WHERE found.distance IS NOT NULL
    ORDER BY found.distance, char_length(found.username), found.id
    LIMIT 8;
END;
$$;

REVOKE ALL ON FUNCTION private.search_text(TEXT), public.search_people(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.search_people(TEXT) TO authenticated;
