-- The month of one person in numbers, for pictures they may choose to share.
-- Read only and only about the caller; photos stay in the Library of the app.

CREATE FUNCTION public.get_monthly_recap(p_month DATE)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_from DATE := date_trunc('month', p_month)::DATE;
    v_to DATE := (date_trunc('month', p_month) + INTERVAL '1 month')::DATE;
    v_starts TIMESTAMPTZ;
    v_ends TIMESTAMPTZ;
BEGIN
    IF p_month IS NULL OR v_from > private.shop_day()
        OR v_from < date_trunc('month', private.shop_day())::DATE - INTERVAL '12 months' THEN
        RAISE EXCEPTION 'invalid_month' USING ERRCODE = '22023';
    END IF;
    v_starts := v_from::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh';
    v_ends := v_to::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh';
    RETURN (
        WITH studied AS (
            SELECT receipt.mission_date AS day, sum(receipt.total_items)::INTEGER AS words,
                   count(*)::INTEGER AS lessons
            FROM public.lesson_completion_receipts AS receipt
            WHERE receipt.user_id = v_user AND receipt.reward_status <> 'rejected'
              AND receipt.mission_date >= v_from AND receipt.mission_date < v_to
            GROUP BY receipt.mission_date
        ), played AS (
            SELECT match.winner_id, CASE WHEN match.host_user_id = v_user
                THEN match.guest_user_id ELSE match.host_user_id END AS rival_id
            FROM public.solo_arena_matches AS match
            WHERE match.mode = 'friend' AND match.status = 'completed'
              AND v_user IN (match.host_user_id, match.guest_user_id)
              AND match.finished_at >= v_starts AND match.finished_at < v_ends
        ), rival AS (
            SELECT played.rival_id,
                   count(*) FILTER (WHERE played.winner_id = played.rival_id)::INTEGER AS lost,
                   count(*) FILTER (WHERE played.winner_id = v_user)::INTEGER AS won
            FROM played WHERE played.rival_id IS NOT NULL
            GROUP BY played.rival_id
            HAVING count(*) FILTER (WHERE played.winner_id = played.rival_id) > 0
            ORDER BY 2 DESC, 3, 1 LIMIT 1
        )
        SELECT jsonb_build_object(
            'words', COALESCE((SELECT sum(studied.words) FROM studied), 0),
            'lessons', COALESCE((SELECT sum(studied.lessons) FROM studied), 0),
            'study_days', (SELECT count(*) FROM studied),
            'best_day', (SELECT jsonb_build_object('day', studied.day, 'words', studied.words)
                FROM studied ORDER BY studied.words DESC, studied.day LIMIT 1),
            'wins', (SELECT count(*) FROM played WHERE played.winner_id = v_user),
            'losses', (SELECT count(*) FROM played WHERE played.winner_id <> v_user),
            'rival', (SELECT jsonb_build_object(
                    'name', COALESCE(NULLIF(btrim(person.display_name), ''), '@' || person.username),
                    'avatar_url', person.avatar_url, 'lost', rival.lost, 'won', rival.won)
                FROM rival JOIN public.users AS person ON person.id = rival.rival_id),
            'coins', COALESCE((SELECT sum(event.amount) FROM public.coin_ledger AS event
                WHERE event.user_id = v_user AND event.kind IN
                    ('lesson_reward', 'streak_milestone', 'quest_reward', 'social_reward')
                  AND event.created_at >= v_starts AND event.created_at < v_ends), 0),
            'hunts', (SELECT count(*) FROM public.coin_ledger AS event
                WHERE event.user_id = v_user AND event.source_key LIKE 'hunt:%'
                  AND event.created_at >= v_starts AND event.created_at < v_ends)
        )
    );
END;
$$;
REVOKE ALL ON FUNCTION public.get_monthly_recap(DATE) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_monthly_recap(DATE) TO authenticated;
