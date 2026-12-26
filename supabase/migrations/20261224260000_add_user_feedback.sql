-- Bug reports and ideas sent from Settings. The edge function send-feedback is
-- the only writer: it stores the report first, then mails it to the publisher,
-- so a report survives when the mail service is down.
CREATE TABLE private.user_feedback (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    kind TEXT NOT NULL CHECK (kind IN ('bug', 'idea')),
    message TEXT NOT NULL CHECK (char_length(message) BETWEEN 10 AND 2000),
    app_version TEXT NOT NULL CHECK (char_length(app_version) <= 40),
    platform TEXT NOT NULL CHECK (char_length(platform) <= 20),
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    mail_reserved BOOLEAN NOT NULL DEFAULT FALSE,
    mailed_at TIMESTAMPTZ
);
CREATE INDEX user_feedback_user_created_idx ON private.user_feedback (user_id, created_at DESC);
CREATE INDEX user_feedback_created_idx ON private.user_feedback (created_at DESC);
ALTER TABLE private.user_feedback ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.user_feedback FROM PUBLIC, anon, authenticated;

-- Five reports a person and forty mails in all per 24 hours. The mail service
-- also carries sign-up and password mails, so reports may not use it up. Above
-- the second limit a report is stored without a mail.
CREATE FUNCTION public.reserve_user_feedback(
    p_user_id UUID, p_kind TEXT, p_message TEXT, p_app_version TEXT, p_platform TEXT
) RETURNS TABLE (feedback_id UUID, send_mail BOOLEAN, sender_email TEXT, sender_username TEXT)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_since TIMESTAMPTZ := statement_timestamp() - INTERVAL '24 hours';
    v_id UUID;
    v_send BOOLEAN;
BEGIN
    PERFORM pg_advisory_xact_lock(hashtextextended('user_feedback', 0));

    DELETE FROM private.user_feedback AS old
    WHERE old.created_at < statement_timestamp() - INTERVAL '180 days';

    IF (SELECT count(*) FROM private.user_feedback AS mine
        WHERE mine.user_id = p_user_id AND mine.created_at > v_since) >= 5 THEN
        RAISE EXCEPTION 'feedback_daily_limit' USING ERRCODE = 'P0001';
    END IF;

    v_send := (SELECT count(*) FROM private.user_feedback AS line
        WHERE line.mail_reserved AND line.created_at > v_since) < 40;

    INSERT INTO private.user_feedback AS line
        (user_id, kind, message, app_version, platform, mail_reserved)
    VALUES (p_user_id, p_kind, p_message, p_app_version, p_platform, v_send)
    RETURNING line.id INTO v_id;

    RETURN QUERY
    SELECT v_id, v_send,
        CASE WHEN account.email_confirmed_at IS NOT NULL THEN account.email::TEXT END,
        profile.username::TEXT
    FROM auth.users AS account
    LEFT JOIN public.users AS profile ON profile.id = account.id
    WHERE account.id = p_user_id;
END;
$$;

CREATE FUNCTION public.mark_user_feedback_mailed(p_feedback_id UUID)
RETURNS VOID LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
    UPDATE private.user_feedback SET mailed_at = statement_timestamp()
    WHERE id = p_feedback_id AND mailed_at IS NULL;
$$;

REVOKE ALL ON FUNCTION public.reserve_user_feedback(UUID, TEXT, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mark_user_feedback_mailed(UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_user_feedback(UUID, TEXT, TEXT, TEXT, TEXT) TO service_role;
GRANT EXECUTE ON FUNCTION public.mark_user_feedback_mailed(UUID) TO service_role;
