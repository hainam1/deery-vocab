-- Blocking, reporting, turning direct messages off, a word filter and chat bans.
CREATE TABLE private.user_blocks (
    blocker_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    blocked_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (blocker_id, blocked_id), CHECK (blocker_id <> blocked_id)
);
CREATE TABLE private.direct_messages_off (
    user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE
);
CREATE TABLE private.chat_bans (
    user_id uuid PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    banned_until timestamptz NOT NULL
);
CREATE TABLE private.chat_reports (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    reporter_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    reported_id uuid NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    message_id uuid REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
    reason text NOT NULL CHECK (reason IN ('harassment', 'sexual', 'spam', 'other')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE NULLS NOT DISTINCT (reporter_id, reported_id, message_id)
);
CREATE TABLE private.banned_words (word text PRIMARY KEY CHECK (word ~ '^[[:alnum:] ]+$'));
INSERT INTO private.banned_words VALUES
    ('địt'), ('đụ má'), ('đụ mẹ'), ('đmm'), ('vcl'), ('vkl'), ('lồn'), ('cặc'), ('buồi'), ('con đĩ'), ('óc chó'),
    ('fuck'), ('fucking'), ('motherfucker'), ('bitch'), ('asshole'), ('cunt'), ('nigger'), ('porn');
REVOKE ALL ON private.user_blocks, private.direct_messages_off, private.chat_bans, private.chat_reports,
    private.banned_words FROM PUBLIC, anon, authenticated;
ALTER TABLE private.user_blocks ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.direct_messages_off ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.chat_bans ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.chat_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.banned_words ENABLE ROW LEVEL SECURITY;

-- Either side having blocked the other counts.
CREATE FUNCTION private.blocked_with(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (SELECT FROM private.user_blocks b
        WHERE (b.blocker_id = auth.uid() AND b.blocked_id = p_user)
           OR (b.blocker_id = p_user AND b.blocked_id = auth.uid()))
$$;

CREATE FUNCTION private.guard_blocked_friendship() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF EXISTS (SELECT FROM private.user_blocks b
        WHERE (b.blocker_id = NEW.user_id AND b.blocked_id = NEW.friend_id)
           OR (b.blocker_id = NEW.friend_id AND b.blocked_id = NEW.user_id)) THEN
        RAISE EXCEPTION 'user_blocked' USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER guard_blocked_friendship BEFORE INSERT OR UPDATE ON public.friends
FOR EACH ROW EXECUTE FUNCTION private.guard_blocked_friendship();

CREATE FUNCTION private.chat_text_allowed(p_text text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT NOT COALESCE(lower(normalize(p_text, NFC)) ~ (
        SELECT '(^|[^[:alnum:]])(' || string_agg(word, '|') || ')($|[^[:alnum:]])' FROM private.banned_words
    ), false)
$$;
-- The app asks before sending, to say why; the trigger is what enforces it.
CREATE FUNCTION public.chat_text_allowed(p_text text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT private.chat_text_allowed(left(p_text, 4000))
$$;

CREATE FUNCTION private.filter_chat_message() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF NOT private.chat_text_allowed(NEW.raw_text) THEN
        RAISE EXCEPTION 'chat_content_blocked' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER filter_chat_message BEFORE INSERT ON public.chat_operational_messages
FOR EACH ROW EXECUTE FUNCTION private.filter_chat_message();

CREATE OR REPLACE FUNCTION private.can_insert_chat_message(p_conversation uuid, p_source text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT COALESCE((
        SELECT CASE c.kind
            WHEN 'direct' THEN
                private.is_active_chat_member(c.id)
                AND (SELECT count(*) FROM public.chat_members AS cm
                     WHERE cm.conversation_id = c.id AND cm.left_at IS NULL) = 2
                AND private.are_friends(c.participant_low, c.participant_high)
                AND NOT EXISTS (SELECT FROM private.direct_messages_off o
                    WHERE o.user_id IN (c.participant_low, c.participant_high))
            WHEN 'group' THEN EXISTS (
                SELECT 1
                FROM public.learning_groups AS g
                JOIN public.learning_group_members AS m ON m.group_id = g.id
                WHERE g.id = c.learning_group_id AND g.status = 'active'
                  AND m.user_id = (SELECT auth.uid()) AND m.status = 'active' AND NOT m.is_muted
            )
            WHEN 'social' THEN
                c.social_status = 'active'
                AND private.is_active_chat_member(c.id)
                AND (SELECT count(*) FROM public.chat_members AS cm
                     WHERE cm.conversation_id = c.id AND cm.left_at IS NULL) BETWEEN 2 AND 20
            ELSE false
        END
        FROM public.chat_conversations AS c WHERE c.id = p_conversation
    ), false)
    AND NOT EXISTS (SELECT FROM private.chat_bans b
        WHERE b.user_id = (SELECT auth.uid()) AND b.banned_until > now())
    AND EXISTS (SELECT 1 FROM public.user_language_profiles AS p
        WHERE p.user_id = (SELECT auth.uid()) AND p.native_language_code = p_source);
$$;

-- Messages between two accounts with a block are hidden from both, in groups too.
CREATE OR REPLACE FUNCTION private.can_read_chat_message(p_message uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (SELECT 1 FROM public.chat_operational_messages m
        WHERE m.id = p_message AND m.deleted_at IS NULL AND m.moderation_state = 'visible'
          AND private.is_active_chat_member(m.conversation_id)
          AND NOT private.blocked_with(m.sender_id));
$$;
DROP POLICY chat_message_member_read ON public.chat_operational_messages;
CREATE POLICY chat_message_member_read ON public.chat_operational_messages FOR SELECT TO authenticated
USING (deleted_at IS NULL AND moderation_state = 'visible' AND private.is_active_chat_member(conversation_id)
    AND NOT private.blocked_with(sender_id));

CREATE FUNCTION public.set_user_block(p_user uuid, p_blocked boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_me uuid := auth.uid();
BEGIN
    IF v_me IS NULL OR p_user IS NULL OR p_user = v_me OR p_blocked IS NULL THEN
        RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023';
    END IF;
    IF p_blocked THEN
        INSERT INTO private.user_blocks (blocker_id, blocked_id) VALUES (v_me, p_user) ON CONFLICT DO NOTHING;
        DELETE FROM public.friends
        WHERE (user_id = v_me AND friend_id = p_user) OR (user_id = p_user AND friend_id = v_me);
    ELSE
        DELETE FROM private.user_blocks WHERE blocker_id = v_me AND blocked_id = p_user;
    END IF;
END;
$$;

CREATE FUNCTION public.get_chat_safety() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'direct_messages', NOT EXISTS (SELECT FROM private.direct_messages_off WHERE user_id = auth.uid()),
        'blocked', COALESCE((SELECT jsonb_agg(jsonb_build_object('id', u.id,
                'name', COALESCE(NULLIF(u.display_name, ''), u.username, '')) ORDER BY b.created_at DESC)
            FROM private.user_blocks b JOIN public.users u ON u.id = b.blocked_id
            WHERE b.blocker_id = auth.uid()), '[]'))
$$;

CREATE FUNCTION public.set_direct_messages(p_on boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF auth.uid() IS NULL OR p_on IS NULL THEN
        RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023';
    END IF;
    IF p_on THEN DELETE FROM private.direct_messages_off WHERE user_id = auth.uid();
    ELSE INSERT INTO private.direct_messages_off VALUES (auth.uid()) ON CONFLICT DO NOTHING;
    END IF;
END;
$$;

-- A message can be reported by someone who can read it; an account by anyone signed in.
CREATE FUNCTION public.report_chat(p_reason text, p_user uuid DEFAULT NULL, p_message uuid DEFAULT NULL)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_me uuid := auth.uid(); v_reported uuid := p_user;
BEGIN
    IF p_message IS NOT NULL THEN
        SELECT m.sender_id INTO v_reported FROM public.chat_operational_messages m
        WHERE m.id = p_message AND private.can_read_chat_message(m.id);
    END IF;
    IF v_me IS NULL OR v_reported IS NULL OR v_reported = v_me
       OR NOT EXISTS (SELECT FROM public.users WHERE id = v_reported) THEN
        RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023';
    END IF;
    IF (SELECT count(*) FROM private.chat_reports
        WHERE reporter_id = v_me AND created_at > now() - interval '1 day') >= 20 THEN
        RAISE EXCEPTION 'report_limit' USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO private.chat_reports (reporter_id, reported_id, message_id, reason)
    VALUES (v_me, v_reported, p_message, p_reason) ON CONFLICT DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_reports() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin uuid := private.require_admin();
BEGIN
    RETURN COALESCE((SELECT jsonb_agg(to_jsonb(line) ORDER BY line.hidden, line.reports DESC, line.created_at DESC)
        FROM (
            SELECT 'hunt' AS kind, post.id, post.word AS title, post.meaning AS detail, post.object_path,
                post.hidden, post.created_at, post.user_id AS owner_id,
                COALESCE(owner.username, owner.display_name) AS owner,
                (SELECT count(*) FROM private.hunt_reports AS report WHERE report.post_id = post.id) AS reports
            FROM private.hunt_posts AS post JOIN public.users AS owner ON owner.id = post.user_id
            WHERE post.hidden OR EXISTS (SELECT 1 FROM private.hunt_reports AS report WHERE report.post_id = post.id)
            UNION ALL
            SELECT 'class', team.id, team.name, team.school, NULL, team.hidden, team.created_at, team.owner_id,
                COALESCE(owner.username, owner.display_name),
                (SELECT count(*) FROM private.class_reports AS report WHERE report.class_id = team.id)
            FROM private.class_teams AS team LEFT JOIN public.users AS owner ON owner.id = team.owner_id
            WHERE team.hidden OR EXISTS (SELECT 1 FROM private.class_reports AS report WHERE report.class_id = team.id)
            UNION ALL
            SELECT 'chat', message.id, message.raw_text, string_agg(DISTINCT report.reason, ', '), NULL,
                message.moderation_state = 'removed', message.sent_at, message.sender_id,
                COALESCE(owner.username, owner.display_name), count(*)
            FROM private.chat_reports AS report
            JOIN public.chat_operational_messages AS message ON message.id = report.message_id
            JOIN public.users AS owner ON owner.id = message.sender_id
            GROUP BY message.id, owner.id
            UNION ALL
            SELECT 'user', owner.id, COALESCE(owner.username, owner.display_name),
                string_agg(DISTINCT report.reason, ', '), NULL,
                EXISTS (SELECT FROM private.chat_bans b WHERE b.user_id = owner.id AND b.banned_until > now()),
                max(report.created_at), owner.id, COALESCE(owner.username, owner.display_name), count(*)
            FROM private.chat_reports AS report JOIN public.users AS owner ON owner.id = report.reported_id
            WHERE report.message_id IS NULL
            GROUP BY owner.id
            ORDER BY hidden, reports DESC, created_at DESC LIMIT 100
        ) AS line), '[]');
END;
$$;

-- 'chat' removes one message; 'user' and 'chat_ban' stop an account from chatting for 7 days.
CREATE OR REPLACE FUNCTION public.admin_hide_content(p_kind text, p_id uuid, p_hidden boolean) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_admin uuid := private.require_admin();
BEGIN
    IF p_hidden IS NULL THEN RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023'; END IF;
    IF p_kind = 'hunt' THEN
        UPDATE private.hunt_posts SET hidden = p_hidden WHERE id = p_id;
    ELSIF p_kind = 'class' THEN
        UPDATE private.class_teams SET hidden = p_hidden WHERE id = p_id;
    ELSIF p_kind = 'chat' THEN
        UPDATE public.chat_operational_messages
        SET moderation_state = CASE WHEN p_hidden THEN 'removed' ELSE 'visible' END WHERE id = p_id;
    ELSIF p_kind IN ('user', 'chat_ban') THEN
        IF p_hidden THEN
            INSERT INTO private.chat_bans SELECT id, now() + interval '7 days' FROM public.users WHERE id = p_id
            ON CONFLICT (user_id) DO UPDATE SET banned_until = EXCLUDED.banned_until;
        ELSE
            DELETE FROM private.chat_bans WHERE user_id = p_id;
        END IF;
    ELSE
        RAISE EXCEPTION 'invalid_request' USING ERRCODE = '22023';
    END IF;
    IF p_kind NOT IN ('user', 'chat_ban') AND NOT FOUND THEN
        RAISE EXCEPTION 'not_found' USING ERRCODE = 'P0002';
    END IF;
    IF NOT p_hidden THEN
        DELETE FROM private.hunt_reports WHERE p_kind = 'hunt' AND post_id = p_id;
        DELETE FROM private.class_reports WHERE p_kind = 'class' AND class_id = p_id;
        DELETE FROM private.chat_reports WHERE p_kind = 'chat' AND message_id = p_id;
        DELETE FROM private.chat_reports WHERE p_kind = 'user' AND reported_id = p_id AND message_id IS NULL;
    END IF;
    PERFORM private.log_admin('content', p_id::text, jsonb_build_object('kind', p_kind, 'hidden', p_hidden));
END;
$$;

REVOKE ALL ON FUNCTION private.blocked_with(uuid), private.guard_blocked_friendship(), private.chat_text_allowed(text),
    private.filter_chat_message() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.blocked_with(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.chat_text_allowed(text), public.set_user_block(uuid, boolean), public.get_chat_safety(),
    public.set_direct_messages(boolean), public.report_chat(text, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.chat_text_allowed(text), public.set_user_block(uuid, boolean), public.get_chat_safety(),
    public.set_direct_messages(boolean), public.report_chat(text, uuid, uuid) TO authenticated;
