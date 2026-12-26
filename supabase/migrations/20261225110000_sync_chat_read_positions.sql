-- How far each person has read each conversation, so that reading on one device
-- clears the unread count on the others. Only the person can see it: it is not a
-- "seen" mark for the other side.
-- Linking to two busy tables needs a short lock. Rather fail than let messages
-- wait behind it.
SET lock_timeout = '5s';
CREATE TABLE public.chat_read_positions (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    conversation_id UUID NOT NULL REFERENCES public.chat_conversations(id) ON DELETE CASCADE,
    last_read_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (user_id, conversation_id)
);
RESET lock_timeout;
CREATE INDEX idx_chat_read_positions_conversation ON public.chat_read_positions(conversation_id);
ALTER TABLE public.chat_read_positions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.chat_read_positions FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.chat_read_positions TO authenticated;
CREATE POLICY chat_read_positions_own ON public.chat_read_positions
    FOR SELECT TO authenticated USING (user_id = (SELECT auth.uid()));

-- Whoever wrote in a conversation had read what came before.
INSERT INTO public.chat_read_positions(user_id, conversation_id, last_read_at)
SELECT message.sender_id, message.conversation_id, max(message.sent_at)
FROM public.chat_operational_messages AS message
JOIN public.users AS person ON person.id = message.sender_id
GROUP BY message.sender_id, message.conversation_id;

CREATE FUNCTION public.mark_chat_read(p_conversation_id UUID, p_read_at TIMESTAMPTZ)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    IF p_conversation_id IS NULL OR p_read_at IS NULL OR NOT isfinite(p_read_at) THEN
        RAISE EXCEPTION 'invalid_read_position' USING ERRCODE = '22023';
    END IF;
    IF NOT private.is_active_chat_member(p_conversation_id) THEN
        RAISE EXCEPTION 'chat_member_required' USING ERRCODE = '42501';
    END IF;
    -- Never past now: a wrong clock must not hide messages still to come. Never
    -- backwards: a device that was offline knows less.
    INSERT INTO public.chat_read_positions AS position (user_id, conversation_id, last_read_at)
    VALUES (v_user, p_conversation_id, LEAST(p_read_at, statement_timestamp()))
    ON CONFLICT (user_id, conversation_id) DO UPDATE
    SET last_read_at = EXCLUDED.last_read_at
    WHERE position.last_read_at < EXCLUDED.last_read_at;
END;
$$;
REVOKE ALL ON FUNCTION public.mark_chat_read(UUID, TIMESTAMPTZ) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_chat_read(UUID, TIMESTAMPTZ) TO authenticated;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_read_positions;
    END IF;
END;
$$;
