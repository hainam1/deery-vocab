-- Gift codes typed in Settings: each gives coins or days of Pro. The publisher
-- makes them on the admin page, so no reward is written down here.
-- Takes every busy table at once or none of them, so this file and a person who
-- is using the app can never wait for each other. Gives up after five seconds.
DO $$
BEGIN
    FOR i IN 1 .. 25 LOOP
        BEGIN
            LOCK TABLE public.coin_ledger, public.users IN ACCESS EXCLUSIVE MODE NOWAIT;
            RETURN;
        EXCEPTION WHEN lock_not_available THEN
            PERFORM pg_sleep(0.2);
        END;
    END LOOP;
    RAISE EXCEPTION 'tables_busy' USING ERRCODE = '55P03';
END;
$$;

CREATE TABLE private.gift_codes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT NOT NULL UNIQUE CHECK (code ~ '^[A-Z0-9]{4,24}$'),
    reward_kind TEXT NOT NULL CHECK (reward_kind IN ('coins', 'pro_days')),
    reward_amount INTEGER NOT NULL CHECK (reward_amount > 0),
    max_uses INTEGER CHECK (max_uses BETWEEN 1 AND 1000000),
    used_count INTEGER NOT NULL DEFAULT 0 CHECK (used_count >= 0),
    expires_at TIMESTAMPTZ,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    note TEXT NOT NULL DEFAULT '' CHECK (char_length(note) <= 200),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    CHECK (reward_amount <= CASE reward_kind WHEN 'coins' THEN 100000 ELSE 366 END),
    CHECK (max_uses IS NULL OR used_count <= max_uses)
);
CREATE TABLE private.gift_code_uses (
    code_id UUID NOT NULL REFERENCES private.gift_codes(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    used_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (code_id, user_id)
);
CREATE INDEX gift_code_uses_user_idx ON private.gift_code_uses (user_id);
-- Wrong guesses only, kept for an hour.
CREATE TABLE private.gift_code_misses (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    tried_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX gift_code_misses_user_idx ON private.gift_code_misses (user_id, tried_at);

ALTER TABLE private.gift_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.gift_code_uses ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.gift_code_misses ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.gift_codes, private.gift_code_uses, private.gift_code_misses
FROM PUBLIC, anon, authenticated;

ALTER TABLE public.coin_ledger
    DROP CONSTRAINT coin_ledger_kind_check,
    ADD CONSTRAINT coin_ledger_kind_check CHECK (kind IN (
        'opening', 'lesson_reward', 'streak_milestone', 'shop_purchase', 'arena_stake',
        'arena_refund', 'arena_payout', 'adjustment', 'quest_reward', 'social_reward',
        'gift_code'));

-- "deery-2027 " and "DEERY2027" are the same code.
CREATE FUNCTION private.clean_gift_code(p_code TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    SELECT upper(regexp_replace(COALESCE(p_code, ''), '[\s-]+', '', 'g'));
$$;

-- Adds days after the current plan ends, so a gift never shortens a plan.
CREATE FUNCTION private.add_pro_days(p_user_id UUID, p_days INTEGER) RETURNS TIMESTAMPTZ
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_now TIMESTAMPTZ := statement_timestamp();
    v_end TIMESTAMPTZ;
BEGIN
    INSERT INTO public.subscriptions AS plan (user_id, plan_type, status, start_date, end_date)
    VALUES (p_user_id, 'capy_pro_monthly', 'active', v_now, v_now + make_interval(days => p_days))
    ON CONFLICT (user_id) DO UPDATE SET
        plan_type = 'capy_pro_monthly',
        status = 'active',
        start_date = CASE WHEN plan.status = 'active' AND plan.end_date > v_now
            THEN plan.start_date ELSE v_now END,
        end_date = CASE WHEN plan.status = 'active' AND plan.end_date > v_now
            THEN plan.end_date ELSE v_now END + make_interval(days => p_days)
    RETURNING plan.end_date INTO v_end;
    RETURN v_end;
END;
$$;

-- Answers with a status instead of raising, because an error would also undo
-- the record of the wrong guess.
CREATE FUNCTION public.redeem_gift_code(p_code TEXT) RETURNS JSONB
LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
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
    WHERE gift.code = v_code AND gift.is_active FOR UPDATE;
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
    -- A confirmed address is what makes one person one account.
    IF NOT EXISTS (SELECT 1 FROM auth.users AS account
        WHERE account.id = v_user AND account.email_confirmed_at IS NOT NULL) THEN
        RETURN jsonb_build_object('status', 'email_required');
    END IF;

    INSERT INTO private.gift_code_uses (code_id, user_id) VALUES (v_gift.id, v_user);
    UPDATE private.gift_codes SET used_count = used_count + 1 WHERE id = v_gift.id;
    IF v_gift.reward_kind = 'coins' THEN
        v_balance := private.apply_coin_event(
            v_user, v_gift.reward_amount, 'gift_code', 'gift_code:' || v_gift.id, 'Mã quà tặng');
    ELSE
        v_end := private.add_pro_days(v_user, v_gift.reward_amount);
    END IF;
    RETURN jsonb_build_object('status', 'ok', 'kind', v_gift.reward_kind,
        'amount', v_gift.reward_amount, 'balance', v_balance, 'pro_until', v_end);
END;
$$;

REVOKE ALL ON FUNCTION private.clean_gift_code(TEXT) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.add_pro_days(UUID, INTEGER) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.redeem_gift_code(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.redeem_gift_code(TEXT) TO authenticated;
