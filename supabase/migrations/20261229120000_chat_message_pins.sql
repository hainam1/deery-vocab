-- Store a reference only. Membership and message visibility are checked on every read.
CREATE TABLE private.chat_message_pins (
    message_id uuid PRIMARY KEY REFERENCES public.chat_operational_messages(id) ON DELETE CASCADE,
    pinned_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON private.chat_message_pins FROM PUBLIC, anon, authenticated;
ALTER TABLE private.chat_message_pins ENABLE ROW LEVEL SECURITY;

CREATE FUNCTION private.may_pin_chat(p_chat uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT private.is_active_chat_member(p_chat) AND EXISTS (
        SELECT FROM public.chat_conversations c WHERE c.id = p_chat AND
        CASE c.kind
            WHEN 'group' THEN private.is_learning_group_owner_member(c.learning_group_id, auth.uid())
                AND EXISTS (SELECT FROM public.learning_groups g WHERE g.id = c.learning_group_id AND g.status = 'active')
            WHEN 'social' THEN c.social_status = 'active'
            WHEN 'direct' THEN (SELECT count(*) FROM public.chat_members m
                WHERE m.conversation_id = p_chat AND m.left_at IS NULL) = 2
            ELSE false
        END
    )
$$;

CREATE FUNCTION public.set_chat_message_pin(p_conversation_id uuid, p_message_id uuid, p_pinned boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF p_pinned IS NULL OR NOT private.may_pin_chat(p_conversation_id)
       OR NOT EXISTS (SELECT FROM public.chat_operational_messages m
          WHERE m.id = p_message_id AND m.conversation_id = p_conversation_id
            AND m.deleted_at IS NULL AND m.moderation_state = 'visible'
            AND (m.attachment_available OR NOT p_pinned)) THEN
        RAISE EXCEPTION 'pin_denied' USING ERRCODE = '42501';
    END IF;
    IF p_pinned THEN
        INSERT INTO private.chat_message_pins(message_id) VALUES (p_message_id)
        ON CONFLICT (message_id) DO NOTHING;
    ELSE
        DELETE FROM private.chat_message_pins WHERE message_id = p_message_id;
    END IF;
END $$;

CREATE FUNCTION public.list_chat_pins(p_conversation_id uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    IF NOT private.is_active_chat_member(p_conversation_id) THEN
        RAISE EXCEPTION 'pin_denied' USING ERRCODE = '42501';
    END IF;
    RETURN jsonb_build_object('can_pin', private.may_pin_chat(p_conversation_id),
        'pins', COALESCE((
            SELECT jsonb_agg(to_jsonb(row_data) ORDER BY row_data.pinned_at DESC, row_data.id)
            FROM (
                SELECT p.pinned_at, m.id, m.conversation_id, m.sender_id, m.raw_text,
                    m.source_language_code, m.client_generated_id, m.client_created_at, m.sent_at,
                    m.deleted_at, m.moderation_state,
                    m.attachment_kind, m.attachment_source_photo_note_id, m.attachment_object_path,
                    m.attachment_mime_type, m.attachment_byte_size, m.attachment_available, m.attachment_labels
                FROM public.chat_operational_messages m
                JOIN private.chat_message_pins p ON p.message_id = m.id
                WHERE m.conversation_id = p_conversation_id AND m.deleted_at IS NULL
                    AND m.moderation_state = 'visible' AND m.attachment_available
                ORDER BY p.pinned_at DESC, m.id
                LIMIT 50
            ) row_data
        ), '[]'::jsonb));
END $$;

REVOKE ALL ON FUNCTION private.may_pin_chat(uuid),
    public.set_chat_message_pin(uuid,uuid,boolean), public.list_chat_pins(uuid)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_chat_message_pin(uuid,uuid,boolean),
    public.list_chat_pins(uuid) TO authenticated;
