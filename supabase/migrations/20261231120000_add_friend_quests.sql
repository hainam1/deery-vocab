-- Two one-time quests that bring friends in: befriend three people, write to a friend.
ALTER TABLE private.quests DROP CONSTRAINT quests_coins_check, DROP CONSTRAINT quests_metric_check;
ALTER TABLE private.quests
    ADD CONSTRAINT quests_coins_check CHECK (coins BETWEEN 0 AND 5000),
    ADD CONSTRAINT quests_metric_check CHECK (metric IN (
        'lessons', 'replays', 'words', 'lesson_days', 'best_streak', 'weekend', 'early', 'arena_matches', 'arena_wins', 'arena_correct', 'arena_fast', 'arena_combo', 'arena_best', 'arena_score', 'scans', 'scan_words', 'items_owned', 'pets_owned', 'set_owned', 'claimed', 'friends', 'messages'));

CREATE OR REPLACE FUNCTION private.quest_progress(p_user uuid, p_quest private.quests, p_from date, p_until date, p_time_zone text)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_start TIMESTAMPTZ := p_from::TIMESTAMP AT TIME ZONE p_time_zone;
    v_end TIMESTAMPTZ := p_until::TIMESTAMP AT TIME ZONE p_time_zone;
    v_result BIGINT;
BEGIN
    CASE
    WHEN p_quest.metric IN ('lessons', 'replays', 'words', 'early') THEN
        SELECT CASE p_quest.metric
            WHEN 'words' THEN COALESCE(sum(LEAST(receipt.total_items, 100)), 0)
            WHEN 'replays' THEN count(*) FILTER (WHERE receipt.completion_ordinal = 2)
            WHEN 'early' THEN count(*) FILTER (WHERE receipt.completion_ordinal = 1
                AND EXTRACT(HOUR FROM receipt.accepted_at AT TIME ZONE p_time_zone) BETWEEN 4 AND 7)
            ELSE count(*) FILTER (WHERE receipt.completion_ordinal = 1) END
        INTO v_result
        FROM public.lesson_completion_receipts AS receipt
        WHERE receipt.user_id = p_user AND receipt.reward_status = 'awarded'
          AND receipt.mission_date >= p_from AND receipt.mission_date < p_until;
    WHEN p_quest.metric = 'lesson_days' THEN
        SELECT count(*) INTO v_result FROM public.lesson_streak_days AS day
        WHERE day.user_id = p_user
          AND day.mission_date >= p_from AND day.mission_date < p_until;
    WHEN p_quest.metric = 'best_streak' THEN
        SELECT COALESCE(max(run.days), 0) INTO v_result FROM (
            SELECT count(*) AS days FROM (
                SELECT day.mission_date
                    - row_number() OVER (ORDER BY day.mission_date)::INTEGER AS island
                FROM public.lesson_streak_days AS day WHERE day.user_id = p_user
            ) AS marked GROUP BY marked.island
        ) AS run;
    WHEN p_quest.metric = 'weekend' THEN
        SELECT count(*) INTO v_result FROM public.lesson_streak_days AS saturday
        JOIN public.lesson_streak_days AS sunday
          ON sunday.user_id = saturday.user_id
         AND sunday.mission_date = saturday.mission_date + 1
        WHERE saturday.user_id = p_user AND EXTRACT(ISODOW FROM saturday.mission_date) = 6;
    WHEN p_quest.metric = 'arena_matches' THEN
        SELECT count(*) INTO v_result FROM public.solo_arena_matches AS match
        WHERE match.host_user_id = p_user AND match.host_finished_at >= v_start
              AND match.host_finished_at < v_end
           OR match.guest_user_id = p_user AND match.guest_finished_at >= v_start
              AND match.guest_finished_at < v_end;
    WHEN p_quest.metric = 'arena_wins' THEN
        SELECT count(*) INTO v_result FROM public.solo_arena_matches AS match
        WHERE match.winner_id = p_user AND match.status = 'completed'
          AND match.finished_at >= v_start AND match.finished_at < v_end;
    WHEN p_quest.metric IN ('arena_correct', 'arena_fast') THEN
        -- The speed bonus is 50 points over 15 seconds, so 130 means 6 seconds.
        SELECT count(*) FILTER (WHERE p_quest.metric = 'arena_correct'
            OR turn.points / CASE WHEN turn.doubled THEN 2 ELSE 1 END >= 130)
        INTO v_result FROM private.arena_turns AS turn
        WHERE turn.user_id = p_user AND turn.is_correct
          AND turn.answered_at >= v_start AND turn.answered_at < v_end;
    WHEN p_quest.metric IN ('arena_best', 'arena_score') THEN
        SELECT COALESCE(max(CASE p_quest.metric WHEN 'arena_best'
            THEN played.correct ELSE played.score END), 0)
        INTO v_result FROM (
            SELECT count(*) FILTER (WHERE turn.is_correct) AS correct, sum(turn.points) AS score
            FROM private.arena_turns AS turn
            WHERE turn.user_id = p_user
              AND turn.answered_at >= v_start AND turn.answered_at < v_end
            GROUP BY turn.match_id
        ) AS played;
    WHEN p_quest.metric = 'arena_combo' THEN
        SELECT COALESCE(max(run.answers), 0) INTO v_result FROM (
            SELECT count(*) AS answers FROM (
                SELECT turn.match_id, turn.position - row_number() OVER (
                    PARTITION BY turn.match_id ORDER BY turn.position) AS island
                FROM private.arena_turns AS turn
                WHERE turn.user_id = p_user AND turn.is_correct
                  AND turn.answered_at >= v_start AND turn.answered_at < v_end
            ) AS marked GROUP BY marked.match_id, marked.island
        ) AS run;
    WHEN p_quest.metric IN ('scans', 'scan_words') THEN
        SELECT CASE p_quest.metric WHEN 'scans' THEN count(*)
            ELSE COALESCE(sum(scan.word_count), 0) END
        INTO v_result FROM public.ai_scan_requests AS scan
        WHERE scan.user_id = p_user AND scan.status = 'succeeded' AND scan.word_count > 0
          AND scan.completed_at >= v_start AND scan.completed_at < v_end;
    WHEN p_quest.metric IN ('items_owned', 'pets_owned') THEN
        SELECT count(*) FILTER (WHERE p_quest.metric = 'pets_owned' AND item.category = 'pet'
                OR p_quest.metric = 'items_owned' AND NOT item.is_reward)
            -- The starter pet has no inventory row.
            + CASE p_quest.metric WHEN 'pets_owned' THEN 1 ELSE 0 END
        INTO v_result FROM public.user_pet_inventory AS owned
        JOIN public.pet_items AS item ON item.id = owned.item_id
        WHERE owned.user_id = p_user AND owned.quantity > 0 AND item.slot IS NOT NULL;
    WHEN p_quest.metric = 'set_owned' THEN
        SELECT count(*) INTO v_result FROM public.user_pet_inventory AS owned
        WHERE owned.user_id = p_user AND owned.quantity > 0
          AND owned.item_id = ANY (p_quest.set_items);
    WHEN p_quest.metric = 'claimed' THEN
        SELECT count(*) INTO v_result FROM private.quest_claims AS claim
        JOIN private.quests AS quest ON quest.id = claim.quest_id
        WHERE claim.user_id = p_user AND claim.period_start = p_from
          AND quest.board = p_quest.board
          AND quest.chapter IS NOT DISTINCT FROM p_quest.chapter
          AND quest.metric <> 'claimed';
    WHEN p_quest.metric = 'friends' THEN
        SELECT count(*) INTO v_result FROM public.friends AS mine
        JOIN public.friends AS theirs
          ON theirs.user_id = mine.friend_id AND theirs.friend_id = mine.user_id
        WHERE mine.user_id = p_user AND mine.status = 'accepted' AND theirs.status = 'accepted';
    WHEN p_quest.metric = 'messages' THEN
        SELECT count(*) INTO v_result FROM public.chat_operational_messages AS message
        JOIN public.chat_conversations AS chat ON chat.id = message.conversation_id
        WHERE message.sender_id = p_user AND chat.kind = 'direct';
    END CASE;
    RETURN LEAST(v_result, p_quest.goal);
END;
$function$;

INSERT INTO private.quests (id, board, metric, goal, title, detail, coins, sort_order, difficulty) VALUES
    ('a_friends3', 'achievement', 'friends', 3, 'Rủ bạn cùng học', 'Kết bạn với 3 người bạn', 5000, 1, 1),
    ('a_first_message', 'achievement', 'messages', 1, 'Lời chào đầu tiên', 'Nhắn tin cho một người bạn', 1000, 2, 1);
