-- Notification center: server-written rows, client may only read, mark read, delete.
UPDATE public.notifications SET is_read = FALSE WHERE is_read IS NULL;
UPDATE public.notifications SET type = 'info' WHERE type IS NULL;
UPDATE public.notifications SET created_at = NOW() WHERE created_at IS NULL;

ALTER TABLE public.notifications
    ALTER COLUMN is_read SET NOT NULL,
    ALTER COLUMN type SET NOT NULL,
    ALTER COLUMN created_at SET NOT NULL,
    ADD COLUMN route TEXT CHECK (route IS NULL OR route ~ '^/[a-z0-9/-]{1,80}$'),
    ADD COLUMN source_key TEXT CHECK (
        source_key IS NULL OR length(source_key) BETWEEN 1 AND 200
    );

COMMENT ON COLUMN public.notifications.source_key IS
    'Stable event identity. A repeated event refreshes one row instead of adding another.';

CREATE UNIQUE INDEX notifications_owner_source_key
ON public.notifications(user_id, source_key) WHERE source_key IS NOT NULL;
CREATE INDEX idx_notifications_owner_recent
ON public.notifications(user_id, created_at DESC);

DROP POLICY IF EXISTS "Users manage their notifications" ON public.notifications;
CREATE POLICY "Users read their notifications"
ON public.notifications FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);
CREATE POLICY "Users mark their notifications read"
ON public.notifications FOR UPDATE TO authenticated
USING ((SELECT auth.uid()) = user_id)
WITH CHECK ((SELECT auth.uid()) = user_id);
CREATE POLICY "Users delete their notifications"
ON public.notifications FOR DELETE TO authenticated
USING ((SELECT auth.uid()) = user_id);

REVOKE ALL ON public.notifications FROM PUBLIC, anon, authenticated;
GRANT SELECT, DELETE ON public.notifications TO authenticated;
GRANT UPDATE (is_read) ON public.notifications TO authenticated;

CREATE OR REPLACE FUNCTION private.notify_user(
    p_user_id UUID,
    p_type TEXT,
    p_title TEXT,
    p_body TEXT,
    p_route TEXT,
    p_source_key TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    INSERT INTO public.notifications (user_id, type, title, body, route, source_key)
    VALUES (p_user_id, p_type, p_title, p_body, p_route, p_source_key)
    ON CONFLICT (user_id, source_key) WHERE source_key IS NOT NULL
    DO UPDATE SET type = EXCLUDED.type, title = EXCLUDED.title,
        body = EXCLUDED.body, route = EXCLUDED.route,
        is_read = FALSE, created_at = statement_timestamp();

    -- Bounded history without depending on a scheduled job.
    DELETE FROM public.notifications AS old
    WHERE old.user_id = p_user_id
      AND old.created_at < statement_timestamp() - INTERVAL '90 days';
END;
$function$;
REVOKE ALL ON FUNCTION private.notify_user(UUID, TEXT, TEXT, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;

-- A pending row always points requester -> recipient. The mirrored accepted row
-- inserted by respond_friend_request is deliberately silent.
CREATE OR REPLACE FUNCTION private.notify_friend_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_name TEXT;
BEGIN
    IF NEW.status = 'pending'
       AND (TG_OP = 'INSERT' OR OLD.status IS DISTINCT FROM 'pending') THEN
        SELECT profile.display_name INTO v_name
        FROM public.users AS profile WHERE profile.id = NEW.user_id;
        PERFORM private.notify_user(NEW.friend_id, 'friend', 'Lời mời kết bạn',
            COALESCE(v_name, 'Một người dùng') || ' muốn kết bạn với bạn.',
            '/friends', 'friend-request:' || NEW.user_id);
    ELSIF TG_OP = 'UPDATE' AND OLD.status = 'pending'
       AND NEW.status = 'accepted' THEN
        SELECT profile.display_name INTO v_name
        FROM public.users AS profile WHERE profile.id = NEW.friend_id;
        PERFORM private.notify_user(NEW.user_id, 'friend', 'Đã trở thành bạn bè',
            COALESCE(v_name, 'Bạn của bạn') || ' đã chấp nhận lời mời kết bạn.',
            '/friends', 'friend-accepted:' || NEW.friend_id);
    END IF;
    RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.notify_friend_change()
FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_notify_friend_change
AFTER INSERT OR UPDATE OF status ON public.friends
FOR EACH ROW EXECUTE FUNCTION private.notify_friend_change();
