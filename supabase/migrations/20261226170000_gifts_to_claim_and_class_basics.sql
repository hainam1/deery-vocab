-- Gifts from an admin wait until the person takes them from the notification,
-- and what was missing in classes: an invite code that can be read again, news
-- for the people concerned, taking back a request, deleting an announcement and
-- opening an archived class again.

-- A code only one person can use. -----------------------------------------
ALTER TABLE private.gift_codes
    ADD COLUMN for_user UUID REFERENCES public.users(id) ON DELETE CASCADE;
CREATE INDEX gift_codes_for_user ON private.gift_codes (for_user) WHERE for_user IS NOT NULL;

-- Letters that are not mixed up when typed from a picture.
CREATE FUNCTION private.random_code(p_length INTEGER) RETURNS TEXT
LANGUAGE sql VOLATILE SET search_path TO '' AS $$
    SELECT string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', get_byte(bytes.value, n) % 31 + 1, 1), '')
    FROM (SELECT extensions.gen_random_bytes(p_length) AS value) AS bytes, generate_series(0, p_length - 1) AS n;
$$;
REVOKE ALL ON FUNCTION private.random_code(INTEGER) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_give_reward(p_operation_id uuid, p_user_id uuid, p_kind text, p_amount integer, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_admin UUID := private.require_admin();
    v_note TEXT := left(btrim(COALESCE(p_note, '')), 200);
    v_name TEXT;
    v_gift private.gift_codes;
    v_sent private.admin_log;
BEGIN
    IF p_operation_id IS NULL OR p_amount IS NULL OR p_amount < 1
        OR p_kind IS NULL OR p_kind NOT IN ('coins', 'pro_days')
        OR p_amount > (CASE p_kind WHEN 'coins' THEN 100000 ELSE 366 END) THEN
        RAISE EXCEPTION 'invalid_reward' USING ERRCODE = '22023';
    END IF;
    SELECT person.display_name INTO v_name FROM public.users AS person WHERE person.id = p_user_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'user_not_found' USING ERRCODE = 'P0002';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('admin_reward:' || p_operation_id, 0));
    SELECT * INTO v_sent FROM private.admin_log AS line
    WHERE line.action = 'reward' AND line.detail->>'operation' = p_operation_id::TEXT;
    IF FOUND THEN
        -- The first answer got lost and the gift was changed before sending again.
        IF (v_sent.target, v_sent.detail->>'kind', v_sent.detail->>'amount')
            IS DISTINCT FROM (p_user_id::TEXT, p_kind, p_amount::TEXT) THEN
            RAISE EXCEPTION 'reward_already_sent' USING ERRCODE = '22023';
        END IF;
        RETURN jsonb_build_object('repeated', TRUE);
    END IF;
    -- Nothing is paid yet: the person takes the gift with this code, which the
    -- notification carries. An older app shows it to type in Settings.
    INSERT INTO private.gift_codes (code, reward_kind, reward_amount, max_uses, expires_at, note, created_by, for_user)
    VALUES (private.random_code(10), p_kind, p_amount, 1, statement_timestamp() + INTERVAL '90 days',
        left('Quà cho ' || COALESCE(NULLIF(btrim(v_name), ''), 'một bạn')
            || CASE WHEN v_note <> '' THEN ': ' || v_note ELSE '' END, 200), v_admin, p_user_id)
    RETURNING * INTO v_gift;
    PERFORM private.notify_user(p_user_id, 'gift', 'Bạn có quà từ Deery!',
        p_amount || CASE p_kind WHEN 'coins' THEN ' xu vàng đang chờ bạn. Mã quà: '
            ELSE ' ngày Deery Pro đang chờ bạn. Mã quà: ' END || v_gift.code,
        NULL, 'gift:' || v_gift.id);
    PERFORM private.log_admin('reward', p_user_id::TEXT, jsonb_build_object('operation', p_operation_id,
        'kind', p_kind, 'amount', p_amount, 'note', v_note));
    RETURN jsonb_build_object('repeated', FALSE);
END;
$function$;

CREATE OR REPLACE FUNCTION public.redeem_gift_code(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := private.require_user();
    v_code TEXT := private.clean_gift_code(left(p_code, 100));
    v_gift private.gift_codes;
    v_balance INTEGER;
    v_end TIMESTAMPTZ;
BEGIN
    -- One try at a time per person, so parallel guesses cannot pass the limit.
    PERFORM pg_advisory_xact_lock(hashtextextended('gift_code:' || v_user, 0));
    DELETE FROM private.gift_code_misses AS miss
    WHERE miss.user_id = v_user AND miss.tried_at < clock_timestamp() - INTERVAL '1 hour';
    IF (SELECT count(*) FROM private.gift_code_misses AS miss WHERE miss.user_id = v_user) >= 8 THEN
        RETURN jsonb_build_object('status', 'too_many_tries');
    END IF;

    SELECT * INTO v_gift FROM private.gift_codes AS gift
    WHERE gift.code = v_code AND gift.is_active
        AND (gift.for_user IS NULL OR gift.for_user = v_user) FOR UPDATE;
    IF NOT FOUND THEN
        INSERT INTO private.gift_code_misses (user_id) VALUES (v_user);
        RETURN jsonb_build_object('status', 'not_found');
    END IF;
    IF EXISTS (SELECT 1 FROM private.gift_code_uses AS used
        WHERE used.code_id = v_gift.id AND used.user_id = v_user) THEN
        RETURN jsonb_build_object('status', 'already_used');
    END IF;
    IF v_gift.expires_at <= statement_timestamp() THEN
        RETURN jsonb_build_object('status', 'expired');
    END IF;
    IF v_gift.used_count >= v_gift.max_uses THEN
        RETURN jsonb_build_object('status', 'used_up');
    END IF;
    -- A confirmed address is what makes one person one account. A gift for one
    -- person needs no such check.
    IF v_gift.for_user IS NULL AND NOT EXISTS (SELECT 1 FROM auth.users AS account
        WHERE account.id = v_user AND account.email_confirmed_at IS NOT NULL) THEN
        RETURN jsonb_build_object('status', 'email_required');
    END IF;

    INSERT INTO private.gift_code_uses (code_id, user_id) VALUES (v_gift.id, v_user);
    UPDATE private.gift_codes SET used_count = used_count + 1 WHERE id = v_gift.id;
    IF v_gift.reward_kind = 'coins' THEN
        v_balance := private.apply_coin_event(
            v_user, v_gift.reward_amount, 'gift_code', 'gift_code:' || v_gift.id,
            CASE WHEN v_gift.for_user IS NULL THEN 'Mã quà tặng' ELSE 'Quà từ Deery' END);
    ELSE
        v_end := private.add_pro_days(v_user, v_gift.reward_amount);
    END IF;
    UPDATE public.notifications AS line SET is_read = TRUE
    WHERE v_gift.for_user IS NOT NULL AND line.user_id = v_user
      AND line.source_key = 'gift:' || v_gift.id;
    RETURN jsonb_build_object('status', 'ok', 'kind', v_gift.reward_kind,
        'amount', v_gift.reward_amount, 'balance', v_balance, 'pro_until', v_end);
END;
$function$;

-- What the gift notifications of this person need for their button.
CREATE FUNCTION public.get_my_gifts() RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object('notification_id', line.id, 'code', gift.code,
            'kind', gift.reward_kind, 'amount', gift.reward_amount, 'expires_at', gift.expires_at,
            'state', CASE WHEN gift.used_count > 0 THEN 'received'
                WHEN NOT gift.is_active OR gift.expires_at <= statement_timestamp() THEN 'over'
                ELSE 'open' END) ORDER BY gift.created_at DESC)
        FROM private.gift_codes AS gift
        JOIN public.notifications AS line ON line.user_id = v_user AND line.source_key = 'gift:' || gift.id
        WHERE gift.for_user = v_user), '[]');
END $$;
REVOKE ALL ON FUNCTION public.get_my_gifts() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_gifts() TO authenticated;

-- Classes: an invite code of eight letters, kept so that the teacher can read
-- it again. Only the functions below reach the table. The 64 letters of older
-- app versions keep working; they were stored as a hash and stay unreadable.
ALTER TABLE public.learning_group_invites
    ADD COLUMN code TEXT UNIQUE CHECK (code ~ '^[A-HJKMNP-Z2-9]{8}$');

CREATE FUNCTION public.create_learning_group_invite(p_group_id UUID, p_expires_at TIMESTAMPTZ, p_request_id UUID)
RETURNS JSONB LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_invite public.learning_group_invites;
    v_code TEXT;
BEGIN
    IF p_request_id IS NULL OR p_expires_at IS NULL
       OR p_expires_at <= NOW() OR p_expires_at > NOW() + INTERVAL '90 days' THEN
        RAISE EXCEPTION 'invalid_invite_expiry' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    SELECT * INTO v_invite FROM public.learning_group_invites AS made
    WHERE made.group_id = p_group_id AND made.request_id = p_request_id;
    IF NOT FOUND THEN
        UPDATE public.learning_group_invites SET revoked_at = NOW()
        WHERE group_id = p_group_id AND revoked_at IS NULL;
        v_code := private.random_code(8);
        INSERT INTO public.learning_group_invites (group_id, code, token_hash, expires_at, created_by, request_id)
        VALUES (p_group_id, v_code, ENCODE(extensions.digest(LOWER(v_code), 'sha256'), 'hex'),
            p_expires_at, v_user, p_request_id)
        RETURNING * INTO v_invite;
        INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, request_id)
        VALUES (p_group_id, v_user, 'invite_rotated', p_request_id);
    END IF;
    RETURN jsonb_build_object('code', v_invite.code, 'expires_at', v_invite.expires_at);
END $$;

-- Null when no code works now. The code itself is null for an older one.
CREATE FUNCTION public.get_learning_group_invite(p_group_id UUID) RETURNS JSONB
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    IF NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(p_group_id, v_user) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    RETURN (SELECT jsonb_build_object('code', invite.code, 'expires_at', invite.expires_at)
        FROM public.learning_group_invites AS invite
        WHERE invite.group_id = p_group_id AND invite.revoked_at IS NULL AND invite.expires_at > NOW());
END $$;

-- One notice for every student of a class.
CREATE FUNCTION private.notify_learning_group(p_group_id UUID, p_title TEXT, p_body TEXT, p_source_key TEXT) RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path TO '' AS $$
    SELECT private.notify_user(member.user_id, 'class', p_title || room.title, p_body, '/groups', p_source_key)
    FROM public.learning_group_members AS member
    JOIN public.learning_groups AS room ON room.id = member.group_id
    WHERE member.group_id = p_group_id AND member.role = 'student' AND member.status = 'active';
$$;
REVOKE ALL ON FUNCTION private.notify_learning_group(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon, authenticated;


CREATE OR REPLACE FUNCTION public.request_learning_group_join(p_invite_token text, p_request_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_group UUID;
    v_token_hash TEXT;
    v_code TEXT := LOWER(regexp_replace(COALESCE(p_invite_token, ''), '[\s-]', '', 'g'));
    v_existing public.learning_group_members%ROWTYPE;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL THEN
        RAISE EXCEPTION 'invalid_request_id' USING ERRCODE = '22023';
    END IF;
    INSERT INTO private.learning_group_join_rate_limits (
        user_id, window_started_at, attempt_count
    ) VALUES (v_user, NOW(), 1)
    ON CONFLICT (user_id) DO UPDATE SET
        window_started_at = CASE
            WHEN private.learning_group_join_rate_limits.window_started_at
                <= NOW() - INTERVAL '10 minutes' THEN NOW()
            ELSE private.learning_group_join_rate_limits.window_started_at
        END,
        attempt_count = CASE
            WHEN private.learning_group_join_rate_limits.window_started_at
                <= NOW() - INTERVAL '10 minutes' THEN 1
            ELSE private.learning_group_join_rate_limits.attempt_count + 1
        END;
    IF (SELECT attempt_count FROM private.learning_group_join_rate_limits
        WHERE user_id = v_user) > 10 THEN
        RETURN NULL;
    END IF;
    IF v_code !~ '^([0-9a-f]{64}|[a-hjkmnp-z2-9]{8})$' THEN
        RETURN NULL;
    END IF;
    v_token_hash := ENCODE(
        extensions.digest(v_code, 'sha256'), 'hex'
    );
    SELECT i.group_id INTO v_group
    FROM public.learning_group_invites AS i
    JOIN public.learning_groups AS g ON g.id = i.group_id
    WHERE i.token_hash = v_token_hash
      AND i.revoked_at IS NULL
      AND i.expires_at > NOW()
      AND g.status = 'active'
    FOR UPDATE OF i;
    IF v_group IS NULL THEN
        RETURN NULL;
    END IF;
    SELECT * INTO v_existing
    FROM public.learning_group_members
    WHERE group_id = v_group AND user_id = v_user
    FOR UPDATE;
    IF FOUND AND v_existing.role = 'owner_teacher' THEN
        RAISE EXCEPTION 'already_group_owner' USING ERRCODE = '55000';
    END IF;
    IF FOUND AND v_existing.status = 'active' THEN
        RAISE EXCEPTION 'already_group_member' USING ERRCODE = '55000';
    END IF;
    IF FOUND AND v_existing.status = 'pending' THEN
        RETURN v_group;
    END IF;
    INSERT INTO public.learning_group_members (
        group_id, user_id, role, status, is_muted, last_request_id,
        requested_at, joined_at, ended_at, updated_at
    ) VALUES (
        v_group, v_user, 'student', 'pending', FALSE, p_request_id,
        NOW(), NULL, NULL, NOW()
    ) ON CONFLICT (group_id, user_id) DO UPDATE SET
        role = 'student', status = 'pending', is_muted = FALSE,
        last_request_id = EXCLUDED.last_request_id,
        requested_at = NOW(), joined_at = NULL, ended_at = NULL,
        updated_at = NOW();
    UPDATE public.learning_group_invites
    SET use_count = use_count + 1, last_used_at = NOW()
    WHERE token_hash = v_token_hash;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, target_user_id, action, request_id
    ) VALUES (v_group, v_user, v_user, 'join_requested', p_request_id)
    ON CONFLICT (actor_user_id, request_id) WHERE request_id IS NOT NULL
    DO NOTHING;
    PERFORM private.notify_user(room.owner_teacher_id, 'class', 'Có bạn xin vào lớp: ' || room.title,
        student.display_name || ' đang chờ bạn duyệt.', '/groups', 'group-join:' || v_group || ':' || v_user)
    FROM public.learning_groups AS room, public.users AS student
    WHERE room.id = v_group AND student.id = v_user;
    RETURN v_group;
END;
$function$;

CREATE OR REPLACE FUNCTION public.respond_learning_group_join(p_group_id uuid, p_student_user_id uuid, p_decision text, p_request_id uuid, p_reason_code text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_action TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL OR p_decision NOT IN ('approve', 'reject')
       OR (p_reason_code IS NOT NULL AND p_reason_code !~ '^[a-z0-9_]{1,64}$') THEN
        RAISE EXCEPTION 'invalid_join_decision' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    IF EXISTS (
        SELECT 1 FROM private.learning_group_moderation_events
        WHERE actor_user_id = v_user AND request_id = p_request_id
    ) THEN
        RETURN CASE WHEN p_decision = 'approve' THEN 'active' ELSE 'rejected' END;
    END IF;
    PERFORM 1 FROM public.learning_group_members
    WHERE group_id = p_group_id AND user_id = p_student_user_id
      AND role = 'student' AND status = 'pending'
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'pending_member_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF p_decision = 'approve' AND (
        SELECT COUNT(*) FROM public.learning_group_members
        WHERE group_id = p_group_id AND role = 'student' AND status = 'active'
    ) >= 50 THEN
        RAISE EXCEPTION 'group_student_limit_reached' USING ERRCODE = '55000';
    END IF;
    UPDATE public.learning_group_members
    SET status = CASE WHEN p_decision = 'approve' THEN 'active' ELSE 'rejected' END,
        joined_at = CASE WHEN p_decision = 'approve' THEN NOW() ELSE NULL END,
        ended_at = CASE WHEN p_decision = 'reject' THEN NOW() ELSE NULL END,
        updated_at = NOW(), last_request_id = p_request_id
    WHERE group_id = p_group_id AND user_id = p_student_user_id;
    v_action := CASE WHEN p_decision = 'approve'
        THEN 'join_approved' ELSE 'join_rejected' END;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, target_user_id, action, reason_code, request_id
    ) VALUES (
        p_group_id, v_user, p_student_user_id, v_action, p_reason_code, p_request_id
    );
    PERFORM private.notify_user(p_student_user_id, 'class',
        CASE WHEN p_decision = 'approve' THEN 'Bạn đã vào lớp: ' ELSE 'Yêu cầu vào lớp chưa được duyệt: ' END || room.title,
        CASE WHEN p_decision = 'approve' THEN 'Giáo viên đã duyệt yêu cầu của bạn.'
            ELSE 'Bạn có thể hỏi lại giáo viên.' END,
        '/groups', 'group-member:' || p_group_id)
    FROM public.learning_groups AS room WHERE room.id = p_group_id;
    UPDATE public.notifications SET is_read = TRUE
    WHERE user_id = v_user AND source_key = 'group-join:' || p_group_id || ':' || p_student_user_id;
    RETURN CASE WHEN p_decision = 'approve' THEN 'active' ELSE 'rejected' END;
END;
$function$;

CREATE OR REPLACE FUNCTION public.remove_learning_group_member(p_group_id uuid, p_student_user_id uuid, p_request_id uuid, p_reason_code text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL OR (p_reason_code IS NOT NULL
       AND p_reason_code !~ '^[a-z0-9_]{1,64}$') THEN
        RAISE EXCEPTION 'invalid_member_action' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    IF EXISTS (SELECT 1 FROM private.learning_group_moderation_events
        WHERE actor_user_id = v_user AND request_id = p_request_id) THEN
        RETURN TRUE;
    END IF;
    UPDATE public.learning_group_members
    SET status = 'removed', is_muted = FALSE, ended_at = NOW(),
        updated_at = NOW(), last_request_id = p_request_id
    WHERE group_id = p_group_id AND user_id = p_student_user_id
      AND role = 'student' AND status = 'active';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'active_member_not_found' USING ERRCODE = 'P0002';
    END IF;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, target_user_id, action, reason_code, request_id
    ) VALUES (
        p_group_id, v_user, p_student_user_id, 'member_removed',
        p_reason_code, p_request_id
    );
    PERFORM private.notify_user(p_student_user_id, 'class', 'Bạn không còn trong lớp: ' || room.title,
        'Giáo viên đã đưa bạn ra khỏi lớp.', '/groups', 'group-member:' || p_group_id)
    FROM public.learning_groups AS room WHERE room.id = p_group_id;
    RETURN TRUE;
END;
$function$;

-- Leaving also takes back a request that still waits.
CREATE OR REPLACE FUNCTION public.leave_learning_group(p_group_id uuid, p_request_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_was TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL THEN
        RAISE EXCEPTION 'invalid_request_id' USING ERRCODE = '22023';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    IF EXISTS (SELECT 1 FROM private.learning_group_moderation_events
        WHERE actor_user_id = v_user AND request_id = p_request_id) THEN
        RETURN TRUE;
    END IF;
    SELECT member.status INTO v_was FROM public.learning_group_members AS member
    WHERE member.group_id = p_group_id AND member.user_id = v_user AND member.role = 'student'
    FOR UPDATE;
    UPDATE public.learning_group_members
    SET status = 'left', is_muted = FALSE, ended_at = NOW(),
        updated_at = NOW(), last_request_id = p_request_id
    WHERE group_id = p_group_id AND user_id = v_user
      AND role = 'student' AND status IN ('active', 'pending');
    IF NOT FOUND THEN
        RAISE EXCEPTION 'active_member_not_found' USING ERRCODE = 'P0002';
    END IF;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, target_user_id, action, reason_code, request_id
    ) VALUES (p_group_id, v_user, v_user, 'member_left',
        CASE WHEN v_was = 'pending' THEN 'request_cancelled' END, p_request_id);
    DELETE FROM public.notifications WHERE source_key = 'group-join:' || p_group_id || ':' || v_user;
    RETURN TRUE;
END;
$function$;

CREATE OR REPLACE FUNCTION public.archive_learning_group(p_group_id uuid, p_request_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL THEN
        RAISE EXCEPTION 'invalid_request_id' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended(p_group_id::TEXT, 0));
    IF EXISTS (
        SELECT 1 FROM private.learning_group_moderation_events
        WHERE actor_user_id = v_user AND request_id = p_request_id
    ) THEN RETURN TRUE; END IF;
    UPDATE public.learning_groups
    SET status = 'archived', archived_at = COALESCE(archived_at, NOW()),
        updated_at = NOW()
    WHERE id = p_group_id;
    UPDATE public.learning_group_invites
    SET revoked_at = COALESCE(revoked_at, NOW())
    WHERE group_id = p_group_id AND revoked_at IS NULL;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, action, request_id
    ) VALUES (p_group_id, v_user, 'group_archived', p_request_id);
    PERFORM private.notify_learning_group(p_group_id, 'Lớp đã lưu trữ: ',
        'Bạn vẫn xem lại được bài và tin nhắn.', 'group-state:' || p_group_id);
    RETURN TRUE;
END;
$function$;

-- The action names stay those older apps know; the reason tells the rest.
CREATE FUNCTION public.restore_learning_group(p_group_id UUID, p_request_id UUID) RETURNS BOOLEAN
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    IF p_request_id IS NULL THEN
        RAISE EXCEPTION 'invalid_request_id' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups WHERE id = p_group_id AND owner_teacher_id = v_user
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    -- The lock and the limit of new groups.
    PERFORM pg_advisory_xact_lock(hashtextextended('learning_groups:' || v_user, 0));
    IF (SELECT status FROM public.learning_groups WHERE id = p_group_id) = 'active' THEN RETURN TRUE; END IF;
    IF (SELECT count(*) FROM public.learning_groups WHERE owner_teacher_id = v_user AND status = 'active') >= 20 THEN
        RAISE EXCEPTION 'too_many_groups' USING ERRCODE = '54000';
    END IF;
    UPDATE public.learning_groups SET status = 'active', archived_at = NULL, updated_at = NOW() WHERE id = p_group_id;
    INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, reason_code, request_id)
    VALUES (p_group_id, v_user, 'group_updated', 'restored', p_request_id);
    PERFORM private.notify_learning_group(p_group_id, 'Lớp hoạt động trở lại: ',
        'Vào lớp để xem bài và nhắn tin.', 'group-state:' || p_group_id);
    RETURN TRUE;
END $$;

CREATE FUNCTION public.delete_learning_group_announcement(p_group_id UUID, p_announcement_id UUID, p_request_id UUID)
RETURNS BOOLEAN LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $$
DECLARE v_user UUID := private.require_user();
BEGIN
    IF p_request_id IS NULL OR p_announcement_id IS NULL THEN
        RAISE EXCEPTION 'invalid_announcement_action' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    DELETE FROM public.learning_group_announcements WHERE id = p_announcement_id AND group_id = p_group_id;
    -- Already gone is what was asked for.
    IF NOT FOUND THEN RETURN TRUE; END IF;
    DELETE FROM public.notifications WHERE source_key = 'group-news:' || p_announcement_id;
    INSERT INTO private.learning_group_moderation_events (group_id, actor_user_id, action, reason_code, request_id)
    VALUES (p_group_id, v_user, 'announcement_unpinned', 'deleted', p_request_id);
    RETURN TRUE;
END $$;


CREATE OR REPLACE FUNCTION public.create_learning_group_announcement(p_group_id uuid, p_body text, p_request_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_id UUID;
    v_body TEXT := BTRIM(COALESCE(p_body, ''));
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_request_id IS NULL OR CHAR_LENGTH(v_body) NOT BETWEEN 1 AND 2000 THEN
        RAISE EXCEPTION 'invalid_announcement' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user) OR NOT EXISTS (
        SELECT 1 FROM public.learning_groups
        WHERE id = p_group_id AND owner_teacher_id = v_user AND status = 'active'
    ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;
    INSERT INTO public.learning_group_announcements (
        group_id, author_user_id, body, request_id
    ) VALUES (p_group_id, v_user, v_body, p_request_id)
    ON CONFLICT (group_id, request_id) DO UPDATE SET
        body = public.learning_group_announcements.body
    RETURNING id INTO v_id;
    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, action, request_id
    ) VALUES (p_group_id, v_user, 'announcement_created', p_request_id)
    ON CONFLICT (actor_user_id, request_id) WHERE request_id IS NOT NULL
    DO NOTHING;
    -- Sent again after a lost answer: everybody knows already.
    IF NOT FOUND THEN RETURN v_id; END IF;
    PERFORM private.notify_learning_group(p_group_id, 'Thông báo lớp: ',
        CASE WHEN CHAR_LENGTH(v_body) > 160 THEN left(v_body, 160) || '…' ELSE v_body END, 'group-news:' || v_id);
    RETURN v_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_learning_group_system_task(p_group_id uuid, p_title text, p_target_word_count integer, p_due_at timestamp with time zone, p_request_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_task private.learning_group_system_tasks%ROWTYPE;
BEGIN
    IF v_user IS NULL OR p_group_id IS NULL OR p_request_id IS NULL
       OR p_title IS NULL OR CHAR_LENGTH(BTRIM(p_title)) NOT BETWEEN 1 AND 120
       OR p_target_word_count IS NULL OR p_target_word_count NOT BETWEEN 1 AND 100
       OR p_due_at IS NULL OR p_due_at <= NOW() THEN
        RAISE EXCEPTION 'invalid_system_task' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_verified_teacher(v_user)
       OR NOT private.is_learning_group_owner_member(p_group_id, v_user)
       OR NOT EXISTS (
           SELECT 1 FROM public.learning_groups AS group_row
           WHERE group_row.id = p_group_id AND group_row.status = 'active'
       ) THEN
        RAISE EXCEPTION 'group_not_found_or_denied' USING ERRCODE = '42501';
    END IF;

    INSERT INTO private.learning_group_system_tasks (
        group_id, created_by, title, target_word_count, due_at, request_id
    ) VALUES (
        p_group_id, v_user, BTRIM(p_title), p_target_word_count, p_due_at,
        p_request_id
    )
    ON CONFLICT (group_id, request_id) DO NOTHING
    RETURNING * INTO v_task;

    IF NOT FOUND THEN
        SELECT task.* INTO v_task
        FROM private.learning_group_system_tasks AS task
        WHERE task.group_id = p_group_id AND task.request_id = p_request_id;
        IF NOT FOUND
           OR v_task.created_by IS DISTINCT FROM v_user
           OR v_task.title IS DISTINCT FROM BTRIM(p_title)
           OR v_task.target_word_count IS DISTINCT FROM p_target_word_count
           OR v_task.due_at IS DISTINCT FROM p_due_at THEN
            RAISE EXCEPTION 'system_task_request_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN v_task.id;
    END IF;

    INSERT INTO private.learning_group_moderation_events (
        group_id, actor_user_id, action, reason_code, request_id
    ) VALUES (p_group_id, v_user, 'system_task_created', 'teacher_created', p_request_id);
    PERFORM private.notify_learning_group(p_group_id, 'Bài tập từ mới: ',
        v_task.title || ', ' || p_target_word_count || ' từ, hạn ' || private.homework_due_text(p_due_at) || '.',
        'group-task:' || v_task.id);
    RETURN v_task.id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_learning_group_invite(UUID, TIMESTAMPTZ, UUID),
    public.get_learning_group_invite(UUID), public.restore_learning_group(UUID, UUID),
    public.delete_learning_group_announcement(UUID, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_learning_group_invite(UUID, TIMESTAMPTZ, UUID),
    public.get_learning_group_invite(UUID), public.restore_learning_group(UUID, UUID),
    public.delete_learning_group_announcement(UUID, UUID, UUID) TO authenticated;
