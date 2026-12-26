-- Words a whole learning group gets wrong, and reviews of them as a task.
--
-- Teachers see numbers, never names: at least three students share their
-- progress, and at least two of them got the word wrong in the last 30 days.

-- Removed with the rest of the row when the student stops sharing or leaves.
ALTER TABLE private.learning_group_vocabulary_progress ADD COLUMN last_wrong_at TIMESTAMPTZ;

-- A review is a task with its own words. It is done when its cards were done.
ALTER TABLE private.learning_group_system_tasks
    ADD COLUMN review_language TEXT,
    ADD COLUMN review_words TEXT[],
    ADD CONSTRAINT learning_group_system_tasks_review_check CHECK (
        (review_words IS NULL AND review_language IS NULL)
        OR (review_words IS NOT NULL AND review_language IS NOT NULL
            AND cardinality(review_words) = target_word_count));

CREATE TABLE private.learning_group_review_done (
    task_id UUID NOT NULL REFERENCES private.learning_group_system_tasks(id) ON DELETE CASCADE,
    student_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    done_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (task_id, student_user_id)
);
CREATE INDEX learning_group_review_done_student_idx ON private.learning_group_review_done (student_user_id);
ALTER TABLE private.learning_group_review_done ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.learning_group_review_done FROM PUBLIC, anon, authenticated;

-- As before, and also remembers when a word was last answered wrongly.
CREATE OR REPLACE FUNCTION private.project_learning_group_vocabulary_receipt(
    p_group_id UUID, p_user_id UUID, p_receipt_id TEXT
) RETURNS INTEGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_count INTEGER := 0;
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM private.learning_group_vocabulary_shares AS share
        JOIN public.learning_group_members AS member
          ON member.group_id = share.group_id AND member.user_id = share.student_user_id
        JOIN public.learning_groups AS group_row ON group_row.id = share.group_id
        WHERE share.group_id = p_group_id AND share.student_user_id = p_user_id AND share.enabled
          AND member.role = 'student' AND member.status = 'active' AND group_row.status = 'active'
    ) THEN
        RETURN 0;
    END IF;

    WITH receipt AS (
        SELECT line.* FROM public.lesson_completion_receipts AS line
        WHERE line.result_id = p_receipt_id AND line.user_id = p_user_id
          AND line.accepted_at IS NOT NULL AND line.completed_items = line.total_items
          AND jsonb_typeof(line.evidence -> 'items') = 'array'
    ), verdicts AS (
        SELECT verdict ->> 'item_id' AS item_id,
               bool_or(verdict ->> 'is_correct' = 'true') AS was_right,
               bool_or(verdict ->> 'is_correct' = 'false') AS was_wrong
        FROM receipt
        CROSS JOIN LATERAL jsonb_array_elements(CASE
            WHEN jsonb_typeof(receipt.evidence -> 'attempts') = 'array'
            THEN receipt.evidence -> 'attempts' ELSE '[]'::JSONB END) AS attempt
        CROSS JOIN LATERAL jsonb_array_elements(CASE
            WHEN jsonb_typeof(attempt -> 'verdicts') = 'array'
            THEN attempt -> 'verdicts' ELSE '[]'::JSONB END) AS verdict
        GROUP BY 1
    )
    INSERT INTO private.learning_group_vocabulary_progress (
        group_id, student_user_id, word_key, word, source_receipt_id, source_item_id,
        first_learned_at, last_learned_at, last_wrong_at
    )
    SELECT p_group_id, p_user_id, LOWER(BTRIM(item ->> 'word')), min(BTRIM(item ->> 'word')),
           p_receipt_id, min(item ->> 'id'), min(receipt.completed_at), min(receipt.completed_at),
           -- The clock of the server: the other one comes from the device.
           max(receipt.accepted_at) FILTER (WHERE verdicts.was_wrong)
    FROM receipt
    CROSS JOIN LATERAL jsonb_array_elements(receipt.evidence -> 'items') AS item
    JOIN verdicts ON verdicts.item_id = item ->> 'id' AND verdicts.was_right
    WHERE jsonb_typeof(item) = 'object'
      AND NULLIF(BTRIM(item ->> 'id'), '') IS NOT NULL AND CHAR_LENGTH(BTRIM(item ->> 'id')) <= 160
      AND NULLIF(BTRIM(item ->> 'word'), '') IS NOT NULL AND CHAR_LENGTH(BTRIM(item ->> 'word')) <= 120
    GROUP BY LOWER(BTRIM(item ->> 'word'))
    ON CONFLICT (group_id, student_user_id, word_key) DO UPDATE
    SET word = EXCLUDED.word,
        source_receipt_id = EXCLUDED.source_receipt_id,
        source_item_id = EXCLUDED.source_item_id,
        first_learned_at = LEAST(
            private.learning_group_vocabulary_progress.first_learned_at, EXCLUDED.first_learned_at),
        last_learned_at = GREATEST(
            private.learning_group_vocabulary_progress.last_learned_at, EXCLUDED.last_learned_at),
        last_wrong_at = GREATEST(
            private.learning_group_vocabulary_progress.last_wrong_at, EXCLUDED.last_wrong_at),
        shared_at = NOW();

    GET DIAGNOSTICS v_count = ROW_COUNT;
    RETURN v_count;
END;
$$;

-- Lessons shared before this migration.
SELECT count(private.project_learning_group_vocabulary_receipt(
    share.group_id, share.student_user_id, receipt.result_id))
FROM private.learning_group_vocabulary_shares AS share
JOIN public.lesson_completion_receipts AS receipt ON receipt.user_id = share.student_user_id
WHERE share.enabled;

CREATE FUNCTION public.list_learning_group_hard_words(p_group_id UUID)
RETURNS TABLE (word TEXT, language TEXT, wrong_student_count INTEGER, student_count INTEGER, in_dictionary BOOLEAN)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL OR NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    WITH sharing AS (
        SELECT member.user_id, player.language AS learning
        FROM public.learning_group_members AS member
        JOIN private.learning_group_vocabulary_shares AS share
          ON share.group_id = member.group_id AND share.student_user_id = member.user_id AND share.enabled
        CROSS JOIN LATERAL private.arena_player(member.user_id) AS player
        WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status = 'active'
    ), hard AS (
        SELECT min(progress.word) AS label, sharing.learning,
               count(*) FILTER (WHERE progress.last_wrong_at > NOW() - INTERVAL '30 days')::INTEGER AS wrong,
               count(*)::INTEGER AS learners
        FROM sharing
        JOIN private.learning_group_vocabulary_progress AS progress
          ON progress.group_id = p_group_id AND progress.student_user_id = sharing.user_id
        WHERE (SELECT count(*) FROM sharing) >= 3
        GROUP BY progress.word_key, sharing.learning
        HAVING count(*) FILTER (WHERE progress.last_wrong_at > NOW() - INTERVAL '30 days') >= 2
        ORDER BY wrong DESC, learners, label
        LIMIT 10
    )
    SELECT hard.label, hard.learning, hard.wrong, hard.learners,
           CASE WHEN char_length(hard.label) <= 100
               THEN jsonb_array_length(public.get_word_examples(hard.learning, ARRAY[hard.label])) = 1
               ELSE FALSE END
    FROM hard ORDER BY hard.wrong DESC, hard.learners, hard.label;
END;
$$;

CREATE FUNCTION public.create_learning_group_review(
    p_group_id UUID, p_title TEXT, p_language TEXT, p_words TEXT[], p_due_at TIMESTAMPTZ, p_request_id UUID
) RETURNS UUID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
    v_group TEXT;
BEGIN
    IF v_user IS NULL OR p_group_id IS NULL OR p_request_id IS NULL
       OR p_title IS NULL OR CHAR_LENGTH(BTRIM(p_title)) NOT BETWEEN 1 AND 120
       OR p_due_at IS NULL OR p_due_at <= NOW() OR p_due_at > NOW() + INTERVAL '60 days'
       OR p_language IS NULL OR p_words IS NULL OR COALESCE(array_ndims(p_words), 0) <> 1
       OR cardinality(p_words) > 10 THEN
        RAISE EXCEPTION 'invalid_system_task' USING ERRCODE = '22023';
    END IF;
    SELECT group_row.title INTO v_group FROM public.learning_groups AS group_row
    WHERE group_row.id = p_group_id AND group_row.status = 'active'
      AND private.is_verified_teacher(v_user)
      AND private.is_learning_group_owner_member(p_group_id, v_user)
    FOR UPDATE;
    IF v_group IS NULL THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;

    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.group_id = p_group_id AND task.request_id = p_request_id;
    IF FOUND THEN
        IF v_task.review_words IS DISTINCT FROM p_words OR v_task.review_language IS DISTINCT FROM p_language
           OR v_task.title IS DISTINCT FROM BTRIM(p_title) OR v_task.due_at IS DISTINCT FROM p_due_at THEN
            RAISE EXCEPTION 'system_task_request_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN v_task.id;
    END IF;
    -- Each word once, and only words with a card. Also checks the language.
    IF jsonb_array_length(public.get_word_examples(p_language, p_words)) <> cardinality(p_words) THEN
        RAISE EXCEPTION 'invalid_system_task' USING ERRCODE = '22023';
    END IF;
    IF (SELECT count(*) FROM private.learning_group_system_tasks AS task
        WHERE task.group_id = p_group_id AND task.review_words IS NOT NULL
          AND task.status = 'active' AND task.due_at > NOW()) >= 5 THEN
        RAISE EXCEPTION 'too_many_reviews' USING ERRCODE = '54000';
    END IF;

    INSERT INTO private.learning_group_system_tasks (
        group_id, created_by, title, target_word_count, due_at, request_id, review_language, review_words
    ) VALUES (
        p_group_id, v_user, BTRIM(p_title), cardinality(p_words), p_due_at, p_request_id, p_language, p_words
    ) RETURNING * INTO v_task;
    INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, reason_code, request_id)
    VALUES (p_group_id, v_user, 'system_task_created', 'teacher_created', p_request_id);
    -- One line per group: a newer review replaces it.
    PERFORM private.notify_user(member.user_id, 'class', 'Bài ôn mới: ' || v_group,
        cardinality(p_words) || ' từ đang chờ bạn ôn lại.', '/groups', 'group-review:' || p_group_id)
    FROM public.learning_group_members AS member
    WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status = 'active';
    RETURN v_task.id;
END;
$$;

-- The cards of a review, for anybody in the group.
CREATE FUNCTION public.get_learning_group_review(p_task_id UUID)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id AND task.review_words IS NOT NULL;
    IF v_user IS NULL OR v_task.id IS NULL
       OR NOT private.is_learning_group_active_member(v_task.group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN jsonb_build_object('language', v_task.review_language,
        'cards', public.get_word_examples(v_task.review_language, v_task.review_words));
END;
$$;

-- True when it counts; false when the review was closed or is over.
CREATE FUNCTION public.finish_learning_group_review(p_task_id UUID)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    SELECT task.* INTO v_task FROM private.learning_group_system_tasks AS task
    WHERE task.id = p_task_id AND task.review_words IS NOT NULL;
    IF v_user IS NULL OR v_task.id IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.learning_group_members AS member
        WHERE member.group_id = v_task.group_id AND member.user_id = v_user
          AND member.role = 'student' AND member.status = 'active') THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    IF v_task.status = 'active' AND v_task.due_at >= NOW() THEN
        INSERT INTO private.learning_group_review_done (task_id, student_user_id)
        VALUES (p_task_id, v_user) ON CONFLICT DO NOTHING;
    END IF;
    RETURN EXISTS (SELECT 1 FROM private.learning_group_review_done AS done
        WHERE done.task_id = p_task_id AND done.student_user_id = v_user);
END;
$$;

-- Words of a task one student has done: all or none for a review.
CREATE FUNCTION private.learning_group_task_words(p_task private.learning_group_system_tasks, p_student UUID)
RETURNS INTEGER LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT CASE WHEN p_task.review_words IS NOT NULL THEN
        CASE WHEN EXISTS (SELECT 1 FROM private.learning_group_review_done AS done
            WHERE done.task_id = p_task.id AND done.student_user_id = p_student)
            THEN p_task.target_word_count ELSE 0 END
    ELSE (SELECT COUNT(*)::INTEGER FROM private.learning_group_vocabulary_progress AS progress
        WHERE progress.group_id = p_task.group_id AND progress.student_user_id = p_student
          AND progress.first_learned_at >= p_task.created_at
          AND progress.first_learned_at <= p_task.due_at) END;
$$;
REVOKE ALL ON FUNCTION private.learning_group_task_words(private.learning_group_system_tasks, UUID)
    FROM PUBLIC, anon, authenticated;

-- One more column, so it cannot be replaced in place.
DROP FUNCTION public.list_learning_group_system_tasks(UUID);
CREATE FUNCTION public.list_learning_group_system_tasks(p_group_id UUID)
RETURNS TABLE (task_id UUID, title TEXT, target_word_count INTEGER, due_at TIMESTAMPTZ, task_status TEXT,
    created_at TIMESTAMPTZ, learned_word_count INTEGER, mastery_percent INTEGER, progress_status TEXT,
    sharing_enabled BOOLEAN, assigned_student_count INTEGER, completed_student_count INTEGER, review_words TEXT[])
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL OR NOT private.is_learning_group_active_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT task.id, task.title, task.target_word_count, task.due_at, task.status, task.created_at,
           CASE WHEN mine.role = 'student' THEN LEAST(my_progress.words, task.target_word_count) ELSE 0 END,
           CASE WHEN mine.role = 'student'
               THEN LEAST(100, FLOOR(100.0 * my_progress.words / task.target_word_count)::INT) ELSE 0 END,
           CASE
               WHEN mine.role <> 'student' THEN 'owner_view'
               WHEN task.review_words IS NULL AND NOT COALESCE(share.enabled, FALSE) THEN 'sharing_off'
               WHEN my_progress.words >= task.target_word_count THEN 'completed'
               WHEN task.status = 'closed' OR task.due_at < NOW() THEN 'overdue'
               WHEN my_progress.words > 0 THEN 'in_progress'
               ELSE 'not_started'
           END,
           CASE WHEN mine.role = 'student' THEN COALESCE(share.enabled, FALSE) ELSE FALSE END,
           totals.assigned_count, totals.completed_count, task.review_words
    FROM private.learning_group_system_tasks AS task
    JOIN public.learning_group_members AS mine
      ON mine.group_id = task.group_id AND mine.user_id = v_user AND mine.status = 'active'
    LEFT JOIN private.learning_group_vocabulary_shares AS share
      ON share.group_id = task.group_id AND share.student_user_id = v_user
    CROSS JOIN LATERAL (SELECT private.learning_group_task_words(task, v_user) AS words) AS my_progress
    CROSS JOIN LATERAL (
        SELECT COUNT(*)::INT AS assigned_count,
               COUNT(*) FILTER (WHERE private.learning_group_task_words(task, student.user_id)
                   >= task.target_word_count)::INT AS completed_count
        FROM public.learning_group_members AS student
        WHERE student.group_id = task.group_id AND student.role = 'student' AND student.status = 'active'
    ) AS totals
    WHERE task.group_id = p_group_id
    ORDER BY CASE WHEN task.status = 'active' THEN 0 ELSE 1 END, task.due_at, task.created_at DESC, task.id;
END;
$$;

-- As before, with reviews. Who does not share is not shown by name here.
CREATE OR REPLACE FUNCTION public.list_learning_group_learning_overview(p_group_id UUID)
RETURNS TABLE (student_user_id UUID, display_name TEXT, sharing_enabled BOOLEAN, total_learned_word_count INTEGER,
    active_task_count INTEGER, completed_task_count INTEGER, average_mastery_percent INTEGER, last_learned_at TIMESTAMPTZ)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL OR NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN QUERY
    SELECT student.user_id, profile.display_name, COALESCE(share.enabled, FALSE),
           COALESCE(vocab.total_words, 0), COALESCE(task_stats.active_tasks, 0),
           COALESCE(task_stats.completed_tasks, 0), COALESCE(task_stats.average_mastery, 0), vocab.last_learned
    FROM public.learning_group_members AS student
    JOIN public.users AS profile ON profile.id = student.user_id
    LEFT JOIN private.learning_group_vocabulary_shares AS share
      ON share.group_id = student.group_id AND share.student_user_id = student.user_id
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS total_words, MAX(progress.last_learned_at) AS last_learned
        FROM private.learning_group_vocabulary_progress AS progress
        WHERE progress.group_id = student.group_id AND progress.student_user_id = student.user_id
          AND COALESCE(share.enabled, FALSE)
    ) AS vocab ON TRUE
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS active_tasks,
               COUNT(*) FILTER (WHERE counts.words >= task.target_word_count)::INT AS completed_tasks,
               COALESCE(AVG(LEAST(100, FLOOR(100.0 * counts.words / task.target_word_count)::INT)), 0)::INT
                   AS average_mastery
        FROM private.learning_group_system_tasks AS task
        CROSS JOIN LATERAL (SELECT CASE WHEN COALESCE(share.enabled, FALSE)
            THEN private.learning_group_task_words(task, student.user_id) ELSE 0 END AS words) AS counts
        WHERE task.group_id = student.group_id AND task.status = 'active'
    ) AS task_stats ON TRUE
    WHERE student.group_id = p_group_id AND student.role = 'student' AND student.status = 'active'
    ORDER BY profile.display_name, student.user_id;
END;
$$;

DO $$
DECLARE v_fn REGPROCEDURE;
BEGIN
    FOR v_fn IN SELECT p.oid::REGPROCEDURE FROM pg_proc AS p
        WHERE p.pronamespace = 'public'::REGNAMESPACE AND p.proname IN ('list_learning_group_hard_words',
            'create_learning_group_review', 'get_learning_group_review', 'finish_learning_group_review',
            'list_learning_group_system_tasks')
    LOOP
        EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', v_fn);
        EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_fn);
    END LOOP;
END $$;
