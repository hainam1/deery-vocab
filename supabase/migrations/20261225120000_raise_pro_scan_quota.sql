-- Deery Pro scans fifty photos a day. The limit of ten was one number for
-- everybody, so an open Pro plan changed nothing. Other accounts stay at ten.
CREATE FUNCTION private.scan_daily_limit_pro()
RETURNS INTEGER LANGUAGE sql IMMUTABLE SET search_path = '' AS $$ SELECT 50; $$;

-- The same meaning of "Pro is open" as in the app and the scan function.
CREATE FUNCTION private.scan_daily_limit(p_user_id UUID)
RETURNS INTEGER LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT CASE WHEN EXISTS (SELECT 1 FROM public.subscriptions AS plan
            WHERE plan.user_id = p_user_id AND plan.plan_type = 'capy_pro_monthly'
              AND plan.status = 'active' AND plan.end_date > statement_timestamp())
        THEN private.scan_daily_limit_pro() ELSE private.scan_daily_limit() END;
$$;

-- Requests to the paid AI service that end the day even without a result:
-- twelve for each photo, so still 120 for ten photos and 600 for fifty.
CREATE FUNCTION private.scan_daily_calls(p_user_id UUID)
RETURNS INTEGER LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT 12 * private.scan_daily_limit(p_user_id);
$$;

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
            WHERE used.photos >= private.scan_daily_limit(NEW.user_id)
               OR used.calls >= private.scan_daily_calls(NEW.user_id)) THEN
        RAISE EXCEPTION 'scan_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_my_scan_quota()
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'limit', plan.photos,
        'remaining', CASE WHEN used.calls >= plan.calls THEN 0
            ELSE GREATEST(plan.photos - used.photos, 0) END)
    FROM private.scan_usage((SELECT auth.uid())) AS used,
        (SELECT private.scan_daily_limit((SELECT auth.uid())) AS photos,
            private.scan_daily_calls((SELECT auth.uid())) AS calls) AS plan
    WHERE (SELECT auth.uid()) IS NOT NULL;
$$;

-- The console shows both limits and counts who used up their own one.
CREATE OR REPLACE FUNCTION public.admin_scans(p_days integer DEFAULT 30)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_admin UUID := private.require_admin();
    v_from TIMESTAMPTZ := private.since_days(p_days);
    v_first DATE := private.vn_day(v_from);
BEGIN
    RETURN (WITH scan AS (SELECT * FROM public.ai_scan_requests WHERE started_at >= v_from)
    SELECT jsonb_build_object(
        'total', count(*), 'ok', count(*) FILTER (WHERE status = 'succeeded'),
        'failed', count(*) FILTER (WHERE status = 'failed'),
        'people', count(DISTINCT user_id),
        'p50_ms', percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE status = 'succeeded'),
        'p95_ms', percentile_cont(0.95) WITHIN GROUP (ORDER BY latency_ms) FILTER (WHERE status = 'succeeded'),
        'input_tokens', COALESCE(sum(input_token_count), 0),
        'output_tokens', COALESCE(sum(output_token_count), 0),
        'words', COALESCE(sum(word_count), 0),
        'retried', count(*) FILTER (WHERE attempt_count > 1),
        'daily_limit', private.scan_daily_limit(),
        'daily_limit_pro', private.scan_daily_limit_pro(),
        'at_limit_today', (SELECT count(*) FROM (SELECT 1 FROM public.ai_scan_requests AS today
            WHERE today.status = 'succeeded' AND today.completed_at >= private.since_days(1)
            GROUP BY today.user_id HAVING count(*) >= private.scan_daily_limit(today.user_id)) AS full_day),
        'days', (SELECT jsonb_agg(jsonb_build_object('day', d::DATE, 'ok', COALESCE(line.ok, 0),
                'failed', COALESCE(line.failed, 0)) ORDER BY d)
            FROM generate_series(v_first::TIMESTAMP, private.shop_day()::TIMESTAMP, INTERVAL '1 day') AS d
            LEFT JOIN (SELECT private.vn_day(started_at) AS day, count(*) FILTER (WHERE status = 'succeeded') AS ok,
                count(*) FILTER (WHERE status = 'failed') AS failed FROM scan GROUP BY 1) AS line
                ON line.day = d::DATE),
        'errors', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n) ORDER BY n DESC), '[]')
            FROM (SELECT COALESCE(error_code, 'unknown') AS name, count(*) AS n FROM scan
                WHERE status = 'failed' GROUP BY 1 ORDER BY 2 DESC LIMIT 8) AS line),
        'models', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n, 'p50_ms', p50) ORDER BY n DESC), '[]')
            FROM (SELECT COALESCE(model_used, '?') AS name, count(*) AS n,
                percentile_cont(0.5) WITHIN GROUP (ORDER BY latency_ms) AS p50 FROM scan
                WHERE status = 'succeeded' GROUP BY 1 ORDER BY 2 DESC LIMIT 8) AS line),
        'words_top', (SELECT COALESCE(jsonb_agg(jsonb_build_object('name', name, 'n', n) ORDER BY n DESC, name), '[]')
            FROM (SELECT word_normalized AS name, count(DISTINCT user_id) AS n FROM public.vocab_detections
                WHERE created_at >= v_from GROUP BY 1 ORDER BY 2 DESC, 1 LIMIT 12) AS line),
        'health', (SELECT COALESCE(jsonb_agg(jsonb_build_object('model', model_name, 'state', circuit_state,
                'healthy', is_healthy, 'last_success_at', last_success_at, 'failures', system_failure_count,
                'quota_errors', quota_rpm_error_count + quota_tpm_error_count + quota_rpd_error_count
                    + quota_unknown_error_count, 'last_quota_error_at', last_quota_error_at)
                ORDER BY last_success_at DESC NULLS LAST), '[]') FROM public.gemini_model_health))
    FROM scan);
END;
$function$;

REVOKE ALL ON FUNCTION private.scan_daily_limit_pro(), private.scan_daily_limit(UUID),
    private.scan_daily_calls(UUID)
FROM PUBLIC, anon, authenticated;
