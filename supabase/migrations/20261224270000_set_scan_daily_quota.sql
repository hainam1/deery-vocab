-- Ten scanned photos a day for every account while the app is tried out by real
-- users. A day starts at midnight in Vietnam. Only photos that gave words count,
-- so a blurry photo or a busy server costs nobody a turn.
CREATE FUNCTION private.scan_daily_limit()
RETURNS INTEGER LANGUAGE sql IMMUTABLE SET search_path = '' AS $$ SELECT 10; $$;

-- photos: turns used today. A scan still running holds its turn, but one that
-- never reported back gives it up after five minutes.
-- calls: requests sent to the paid AI service today, failures included.
CREATE FUNCTION private.scan_usage(p_user_id UUID)
RETURNS TABLE (photos INTEGER, calls INTEGER)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT
        (count(*) FILTER (WHERE request.status = 'succeeded'
            OR (request.status = 'processing'
                AND request.started_at > statement_timestamp() - INTERVAL '5 minutes')))::INTEGER,
        COALESCE(sum(GREATEST(request.attempt_count, 1)), 0)::INTEGER
    FROM public.ai_scan_requests AS request
    WHERE request.user_id = p_user_id
      AND COALESCE(request.completed_at, request.started_at)
          >= private.shop_day()::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh';
$$;

-- Replaces the limit of two hundred photos. One photo can take four
-- calls when the AI service is down, so 120 calls leave room for ten photos and
-- many failed ones, and still stop a script that sends bad photos forever.
CREATE OR REPLACE FUNCTION private.check_scan_budget()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('scan:' || NEW.user_id, 0));
    -- Asking again for a known photo is decided by its own line, not here.
    IF TG_OP = 'INSERT' AND EXISTS (SELECT 1 FROM public.ai_scan_requests AS known
            WHERE known.user_id = NEW.user_id
              AND known.client_request_id = NEW.client_request_id) THEN
        RETURN NEW;
    END IF;
    IF EXISTS (SELECT 1 FROM private.scan_usage(NEW.user_id) AS used
            WHERE used.photos >= private.scan_daily_limit() OR used.calls >= 120) THEN
        RAISE EXCEPTION 'scan_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$$;

CREATE FUNCTION public.get_my_scan_quota()
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'limit', private.scan_daily_limit(),
        'remaining', CASE WHEN used.calls >= 120 THEN 0
            ELSE GREATEST(private.scan_daily_limit() - used.photos, 0) END)
    FROM private.scan_usage((SELECT auth.uid())) AS used
    WHERE (SELECT auth.uid()) IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION private.scan_daily_limit(), private.scan_usage(UUID),
    private.check_scan_budget(), public.get_my_scan_quota()
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_scan_quota() TO authenticated;
