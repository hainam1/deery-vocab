-- What a teacher and the owner of a chat group were missing: adding people
-- without an invite code, deleting a class or a chat group, reminding who has
-- not finished, seeing who has, opening a class from a chat group, and lists
-- ordered by who used the app last.

ALTER TABLE private.social_chat_group_audit
    DROP CONSTRAINT social_chat_group_audit_action_check,
    ADD CONSTRAINT social_chat_group_audit_action_check
        CHECK (action IN ('rename', 'close', 'leave', 'add', 'remove'));

-- Who used the app last. ----------------------------------------------------
-- 'online' and 'idle' follow the rule of public.get_friends_presence().
CREATE FUNCTION private.people_activity(p_users UUID[])
RETURNS TABLE (user_id UUID, presence TEXT, last_at TIMESTAMPTZ)
LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT person.id,
        CASE WHEN visits.online THEN 'online' WHEN visits.here THEN 'idle' END,
        GREATEST(visits.last_at, days.last_at)
    FROM unnest(p_users) AS person(id)
    LEFT JOIN LATERAL (
        SELECT bool_or(private.is_here(visit)) AS here,
            bool_or(word.last_at > statement_timestamp() - INTERVAL '5 minutes'
                AND visit.active_at > word.last_at - INTERVAL '5 minutes') AS online,
            max(word.last_at) AS last_at
        FROM private.app_visits AS visit
        CROSS JOIN LATERAL (SELECT COALESCE(visit.left_at, visit.seen_at) AS last_at) AS word
        WHERE visit.user_id = person.id
    ) AS visits ON TRUE
    LEFT JOIN LATERAL (
        SELECT max(day.last_open_at) AS last_at FROM private.app_days AS day WHERE day.user_id = person.id
    ) AS days ON TRUE;
$$;
REVOKE ALL ON FUNCTION private.people_activity(UUID[]) FROM PUBLIC, anon, authenticated;

-- Friends, the one who used the app last first. Only the order, no times.
CREATE FUNCTION public.list_friends_by_activity() RETURNS UUID[]
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    RETURN COALESCE((
        SELECT array_agg(seen.user_id ORDER BY (seen.presence = 'online') DESC NULLS LAST,
            seen.last_at DESC NULLS LAST, seen.user_id)
        FROM private.people_activity(ARRAY(
            SELECT mine.friend_id FROM public.friends AS mine
            JOIN public.friends AS theirs ON theirs.user_id = mine.friend_id
                AND theirs.friend_id = v_user AND theirs.status = 'accepted'
            WHERE mine.user_id = v_user AND mine.status = 'accepted')) AS seen
    ), '{}'::UUID[]);
END $$;

-- The teacher sees whole days, never a time of day. NULL: not since we count.
CREATE FUNCTION public.list_learning_group_activity(p_group_id UUID)
RETURNS TABLE (student_user_id UUID, presence TEXT, days_ago INTEGER)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    IF NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT seen.user_id, seen.presence,
        private.shop_day() - (seen.last_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE
    FROM private.people_activity(ARRAY(
        SELECT member.user_id FROM public.learning_group_members AS member
        WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status = 'active')) AS seen
    ORDER BY (seen.presence = 'online') DESC NULLS LAST, seen.last_at DESC NULLS LAST, seen.user_id;
END $$;

-- Adding students. ----------------------------------------------------------
-- Friends, and people who asked to join. Who is in the class already is
-- skipped, so a repeated call changes nothing. The caller checks the teacher.
CREATE FUNCTION private.add_students(p_group UUID, p_teacher UUID, p_users UUID[]) RETURNS INTEGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_new UUID[];
    v_student UUID;
BEGIN
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group::TEXT, 0));
    SELECT COALESCE(array_agg(DISTINCT wanted.id), '{}') INTO v_new
    FROM unnest(p_users) AS wanted(id)
    WHERE NOT EXISTS (SELECT 1 FROM public.learning_group_members AS member
        WHERE member.group_id = p_group AND member.user_id = wanted.id AND member.status = 'active');
    IF EXISTS (
        SELECT 1 FROM unnest(v_new) AS wanted(id)
        WHERE NOT private.are_friends(p_teacher, wanted.id)
          AND NOT EXISTS (SELECT 1 FROM public.learning_group_members AS member
            WHERE member.group_id = p_group AND member.user_id = wanted.id AND member.status = 'pending')
    ) THEN
        RAISE EXCEPTION 'mutually_accepted_friends_required' USING ERRCODE = '42501';
    END IF;
    IF cardinality(v_new) + (SELECT count(*) FROM public.learning_group_members AS member
        WHERE member.group_id = p_group AND member.role = 'student' AND member.status = 'active') > 50 THEN
        RAISE EXCEPTION 'group_student_limit_reached' USING ERRCODE = '55000';
    END IF;
    FOREACH v_student IN ARRAY v_new LOOP
        INSERT INTO public.learning_group_members AS member (group_id, user_id, role, status, joined_at)
        VALUES (p_group, v_student, 'student', 'active', NOW())
        ON CONFLICT (group_id, user_id) DO UPDATE
        SET status = 'active', is_muted = FALSE, joined_at = NOW(), ended_at = NULL,
            updated_at = NOW(), last_request_id = NULL;
        INSERT INTO private.learning_group_moderation_events (
            group_id, actor_user_id, target_user_id, action, reason_code
        ) VALUES (p_group, p_teacher, v_student, 'join_approved', 'added_by_teacher');
        PERFORM private.notify_user(v_student, 'class', 'Bạn đã vào lớp: ' || room.title,
            'Giáo viên đã thêm bạn vào lớp.', '/groups', 'group-member:' || p_group)
        FROM public.learning_groups AS room WHERE room.id = p_group;
        UPDATE public.notifications SET is_read = TRUE
        WHERE user_id = p_teacher AND source_key = 'group-join:' || p_group || ':' || v_student;
    END LOOP;
    RETURN cardinality(v_new);
END $$;
REVOKE ALL ON FUNCTION private.add_students(UUID, UUID, UUID[]) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.add_learning_group_members(p_group_id UUID, p_user_ids UUID[]) RETURNS INTEGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    IF p_user_ids IS NULL OR cardinality(p_user_ids) NOT BETWEEN 1 AND 50
       OR array_position(p_user_ids, NULL) IS NOT NULL THEN
        RAISE EXCEPTION 'invalid_member_action' USING ERRCODE = '22023';
    END IF;
    PERFORM 1 FROM public.learning_groups AS room
    WHERE room.id = p_group_id AND room.owner_teacher_id = v_user AND room.status = 'active'
      AND private.is_verified_teacher(v_user)
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN private.add_students(p_group_id, v_user, p_user_ids);
END $$;

-- Deleting a class takes homework, chat, results and history with it. --------
CREATE FUNCTION public.delete_learning_group(p_group_id UUID) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_title TEXT;
BEGIN
    -- Already gone is what was asked for.
    IF NOT EXISTS (SELECT 1 FROM public.learning_groups AS room WHERE room.id = p_group_id) THEN
        RETURN TRUE;
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups AS room
        WHERE room.id = p_group_id AND room.owner_teacher_id = v_user
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    -- Last week's prizes of the class race are paid before its team goes.
    PERFORM private.close_class_week();
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    SELECT room.title INTO v_title FROM public.learning_groups AS room WHERE room.id = p_group_id FOR UPDATE;
    IF NOT FOUND THEN RETURN TRUE; END IF;
    PERFORM private.notify_user(member.user_id, 'class', 'Lớp đã bị xóa: ' || v_title,
        'Giáo viên đã xóa lớp. Bài tập và tin nhắn của lớp không còn nữa.', '/groups', 'group-state:' || p_group_id)
    FROM public.learning_group_members AS member
    WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status IN ('active', 'pending');
    DELETE FROM public.notifications
    WHERE user_id = v_user AND source_key LIKE 'group-join:' || p_group_id || ':%';
    DELETE FROM public.learning_groups WHERE id = p_group_id;
    RETURN TRUE;
END $$;

-- Homework: who is done, and a reminder for the others. ----------------------
-- NULL words: the student does not share learning results with the teacher.
CREATE FUNCTION public.get_learning_group_task_progress(p_task_id UUID)
RETURNS TABLE (student_user_id UUID, display_name TEXT, learned_word_count INTEGER, is_done BOOLEAN)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task WHERE task.id = p_task_id;
    IF NOT FOUND OR NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(v_task.group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT student.user_id, profile.display_name, progress.words,
        COALESCE(progress.words >= v_task.target_word_count, FALSE)
    FROM public.learning_group_members AS student
    JOIN public.users AS profile ON profile.id = student.user_id
    LEFT JOIN private.learning_group_vocabulary_shares AS share
      ON share.group_id = student.group_id AND share.student_user_id = student.user_id
    CROSS JOIN LATERAL (SELECT CASE WHEN v_task.review_words IS NOT NULL OR v_task.photo_topic IS NOT NULL
        OR COALESCE(share.enabled, FALSE)
        THEN LEAST(private.learning_group_task_words(v_task, student.user_id), v_task.target_word_count) END AS words OFFSET 0) AS progress
    WHERE student.group_id = v_task.group_id AND student.role = 'student' AND student.status = 'active'
    ORDER BY 4, 3 NULLS FIRST, profile.display_name, student.user_id;
END $$;

CREATE FUNCTION public.remind_learning_group_task(p_task_id UUID) RETURNS INTEGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_student RECORD;
    v_count INTEGER := 0;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id FOR UPDATE;
    IF NOT FOUND OR NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups AS room
        WHERE room.id = v_task.group_id AND room.owner_teacher_id = v_user AND room.status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    IF v_task.photo_topic IS NOT NULL THEN
        RETURN public.remind_learning_group_photo_task(p_task_id);
    END IF;
    IF v_task.status <> 'active' OR v_task.due_at <= NOW() THEN
        RAISE EXCEPTION 'task_over' USING ERRCODE = '55000';
    END IF;
    IF v_task.reminded_at > NOW() - INTERVAL '1 hour' THEN
        RAISE EXCEPTION 'reminded_recently' USING ERRCODE = '54000';
    END IF;
    FOR v_student IN
        SELECT * FROM public.get_learning_group_task_progress(p_task_id) AS progress WHERE NOT progress.is_done
    LOOP
        PERFORM private.notify_user(v_student.student_user_id, 'class', 'Nhắc làm bài: ' || v_task.title,
            CASE WHEN v_student.learned_word_count IS NULL
                THEN 'Hạn ' || private.homework_due_text(v_task.due_at) || '. Bật chia sẻ kết quả học trong lớp để bài được tính.'
            WHEN v_task.review_words IS NOT NULL
                THEN v_task.target_word_count || ' từ đang chờ bạn ôn, hạn ' || private.homework_due_text(v_task.due_at) || '.'
            ELSE 'Đã học ' || v_student.learned_word_count || '/' || v_task.target_word_count || ' từ, hạn '
                || private.homework_due_text(v_task.due_at) || '.' END,
            '/groups', 'task-remind:' || v_task.id);
        v_count := v_count + 1;
    END LOOP;
    IF v_count > 0 THEN
        UPDATE private.learning_group_system_tasks SET reminded_at = NOW() WHERE id = p_task_id;
    END IF;
    RETURN v_count;
END $$;

-- Chat groups of friends. ----------------------------------------------------
-- Locks the group for its owner, or refuses.
CREATE FUNCTION private.own_chat_group(p_conversation UUID, p_user UUID, p_active BOOLEAN) RETURNS TEXT
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_chat public.chat_conversations%ROWTYPE;
BEGIN
    SELECT chat.* INTO v_chat FROM public.chat_conversations AS chat
    WHERE chat.id = p_conversation AND chat.kind = 'social' FOR UPDATE;
    IF v_chat.social_owner_id IS DISTINCT FROM p_user THEN
        RAISE EXCEPTION 'social_group_owner_required' USING ERRCODE = '42501';
    END IF;
    IF p_active AND v_chat.social_status <> 'active' THEN
        RAISE EXCEPTION 'social_group_closed' USING ERRCODE = '42501';
    END IF;
    RETURN v_chat.social_title;
END $$;
REVOKE ALL ON FUNCTION private.own_chat_group(UUID, UUID, BOOLEAN) FROM PUBLIC, anon, authenticated;

CREATE FUNCTION public.add_social_chat_group_members(p_conversation_id UUID, p_member_ids UUID[]) RETURNS INTEGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_title TEXT;
    v_new UUID[];
    v_member UUID;
BEGIN
    IF p_member_ids IS NULL OR cardinality(p_member_ids) NOT BETWEEN 1 AND 19
       OR array_position(p_member_ids, NULL) IS NOT NULL THEN
        RAISE EXCEPTION 'invalid_social_group' USING ERRCODE = '22023';
    END IF;
    v_title := private.own_chat_group(p_conversation_id, v_user, TRUE);
    SELECT COALESCE(array_agg(DISTINCT wanted.id), '{}') INTO v_new
    FROM unnest(p_member_ids) AS wanted(id)
    WHERE NOT EXISTS (SELECT 1 FROM public.chat_members AS member
        WHERE member.conversation_id = p_conversation_id AND member.user_id = wanted.id AND member.left_at IS NULL);
    IF EXISTS (SELECT 1 FROM unnest(v_new) AS wanted(id) WHERE NOT private.are_friends(v_user, wanted.id)) THEN
        RAISE EXCEPTION 'mutually_accepted_friends_required' USING ERRCODE = '42501';
    END IF;
    IF EXISTS (SELECT 1 FROM unnest(v_new) AS wanted(id) WHERE NOT EXISTS (
        SELECT 1 FROM public.user_language_profiles AS profile WHERE profile.user_id = wanted.id)) THEN
        RAISE EXCEPTION 'all_language_profiles_required' USING ERRCODE = '22023';
    END IF;
    -- The guard of the table counts new rows only, not who comes back.
    IF cardinality(v_new) + (SELECT count(*) FROM public.chat_members AS member
        WHERE member.conversation_id = p_conversation_id AND member.left_at IS NULL) > 20 THEN
        RAISE EXCEPTION 'social_group_full' USING ERRCODE = '54000';
    END IF;
    FOREACH v_member IN ARRAY v_new LOOP
        INSERT INTO public.chat_members (conversation_id, user_id) VALUES (p_conversation_id, v_member)
        ON CONFLICT (conversation_id, user_id) DO UPDATE SET left_at = NULL;
        INSERT INTO private.social_chat_group_audit (conversation_id, actor_user_id, action, next_value)
        VALUES (p_conversation_id, v_user, 'add', v_member::TEXT);
        PERFORM private.notify_user(v_member, 'friend', 'Bạn đã vào nhóm chat: ' || v_title,
            'Mở tin nhắn để trò chuyện cùng nhóm.', '/friends', 'chat-group:' || p_conversation_id);
    END LOOP;
    RETURN cardinality(v_new);
END $$;

CREATE FUNCTION public.remove_social_chat_group_member(p_conversation_id UUID, p_member_id UUID) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_title TEXT;
BEGIN
    v_title := private.own_chat_group(p_conversation_id, v_user, TRUE);
    IF p_member_id IS NULL OR p_member_id = v_user THEN
        RAISE EXCEPTION 'invalid_social_group' USING ERRCODE = '22023';
    END IF;
    UPDATE public.chat_members SET left_at = clock_timestamp()
    WHERE conversation_id = p_conversation_id AND user_id = p_member_id AND left_at IS NULL;
    IF NOT FOUND THEN RETURN TRUE; END IF;
    INSERT INTO private.social_chat_group_audit (conversation_id, actor_user_id, action, previous_value)
    VALUES (p_conversation_id, v_user, 'remove', p_member_id::TEXT);
    PERFORM private.notify_user(p_member_id, 'friend', 'Bạn không còn trong nhóm chat: ' || v_title,
        'Trưởng nhóm đã đưa bạn ra khỏi nhóm.', '/friends', 'chat-group:' || p_conversation_id);
    RETURN TRUE;
END $$;

CREATE FUNCTION public.delete_social_chat_group(p_conversation_id UUID) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_title TEXT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.chat_conversations AS chat WHERE chat.id = p_conversation_id) THEN
        RETURN TRUE;
    END IF;
    v_title := private.own_chat_group(p_conversation_id, v_user, FALSE);
    PERFORM private.notify_user(member.user_id, 'friend', 'Nhóm chat đã bị xóa: ' || v_title,
        'Trưởng nhóm đã xóa nhóm. Tin nhắn của nhóm không còn nữa.', '/friends', 'chat-group:' || p_conversation_id)
    FROM public.chat_members AS member
    WHERE member.conversation_id = p_conversation_id AND member.left_at IS NULL AND member.user_id <> v_user;
    DELETE FROM public.chat_conversations WHERE id = p_conversation_id;
    RETURN TRUE;
END $$;

-- Homework needs a class. Without p_create the answer is NULL while there is
-- none. The first class takes in the friends of the chat group; later calls
-- find the same class, and add nobody.
CREATE FUNCTION public.open_class_of_chat_group(p_conversation_id UUID, p_create BOOLEAN) RETURNS UUID
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_title TEXT := private.own_chat_group(p_conversation_id, v_user, TRUE);
    v_group UUID;
BEGIN
    SELECT room.id INTO v_group FROM public.learning_groups AS room
    WHERE room.owner_teacher_id = v_user AND room.creation_request_id = p_conversation_id;
    IF FOUND OR p_create IS NOT TRUE THEN RETURN v_group; END IF;
    v_group := public.create_learning_group(v_title, '', p_conversation_id);
    PERFORM private.add_students(v_group, v_user, ARRAY(
        SELECT member.user_id FROM public.chat_members AS member
        WHERE member.conversation_id = p_conversation_id AND member.left_at IS NULL
          AND member.user_id <> v_user AND private.are_friends(v_user, member.user_id)));
    RETURN v_group;
END $$;

REVOKE ALL ON FUNCTION public.list_friends_by_activity(), public.list_learning_group_activity(UUID),
    public.add_learning_group_members(UUID, UUID[]), public.delete_learning_group(UUID),
    public.get_learning_group_task_progress(UUID), public.remind_learning_group_task(UUID),
    public.add_social_chat_group_members(UUID, UUID[]), public.remove_social_chat_group_member(UUID, UUID),
    public.delete_social_chat_group(UUID), public.open_class_of_chat_group(UUID, BOOLEAN)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_friends_by_activity(), public.list_learning_group_activity(UUID),
    public.add_learning_group_members(UUID, UUID[]), public.delete_learning_group(UUID),
    public.get_learning_group_task_progress(UUID), public.remind_learning_group_task(UUID),
    public.add_social_chat_group_members(UUID, UUID[]), public.remove_social_chat_group_member(UUID, UUID),
    public.delete_social_chat_group(UUID), public.open_class_of_chat_group(UUID, BOOLEAN)
TO authenticated;
