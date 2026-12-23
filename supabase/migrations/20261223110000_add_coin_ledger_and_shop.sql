-- Coins: one append-only ledger, one write path, and an atomic shop.
-- Invariant for every owner: users.total_coins = SUM(coin_ledger.amount).
-- The lock keeps opening balances consistent while the ledger is introduced.
LOCK TABLE public.users IN SHARE ROW EXCLUSIVE MODE;

UPDATE public.users SET total_coins = 0 WHERE total_coins IS NULL;
ALTER TABLE public.users ALTER COLUMN total_coins SET NOT NULL;

CREATE TABLE public.coin_ledger (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seq BIGINT GENERATED ALWAYS AS IDENTITY UNIQUE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    amount INTEGER NOT NULL CHECK (amount <> 0),
    balance_after INTEGER NOT NULL CHECK (balance_after >= 0),
    kind TEXT NOT NULL CHECK (kind IN (
        'opening', 'lesson_reward', 'streak_milestone', 'shop_purchase',
        'arena_stake', 'arena_refund', 'arena_payout', 'adjustment'
    )),
    source_key TEXT NOT NULL CHECK (length(source_key) BETWEEN 1 AND 200),
    description TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    UNIQUE (user_id, source_key)
);
COMMENT ON TABLE public.coin_ledger IS
    'Append-only wallet history. Corrections are new events, never edits.';
CREATE INDEX idx_coin_ledger_owner_recent ON public.coin_ledger(user_id, seq DESC);

CREATE TRIGGER trg_coin_ledger_immutable
BEFORE UPDATE ON public.coin_ledger
FOR EACH ROW EXECUTE FUNCTION private.reject_reward_ledger_mutation();

ALTER TABLE public.coin_ledger ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users read their own coin ledger"
ON public.coin_ledger FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);
REVOKE ALL ON public.coin_ledger FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.coin_ledger TO authenticated;

INSERT INTO public.coin_ledger (user_id, amount, balance_after, kind, source_key, description)
SELECT profile.id, profile.total_coins, profile.total_coins, 'opening', 'opening',
       'Số dư ban đầu'
FROM public.users AS profile WHERE profile.total_coins > 0;

CREATE OR REPLACE FUNCTION private.record_opening_coins()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF NEW.total_coins > 0 THEN
        INSERT INTO public.coin_ledger (
            user_id, amount, balance_after, kind, source_key, description
        ) VALUES (
            NEW.id, NEW.total_coins, NEW.total_coins, 'opening', 'opening',
            'Quà chào mừng'
        );
    END IF;
    RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.record_opening_coins() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_record_opening_coins
AFTER INSERT ON public.users
FOR EACH ROW EXECUTE FUNCTION private.record_opening_coins();

-- The only function allowed to change a wallet. Repeating a source is a no-op.
CREATE OR REPLACE FUNCTION private.apply_coin_event(
    p_user_id UUID,
    p_amount INTEGER,
    p_kind TEXT,
    p_source_key TEXT,
    p_description TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_balance INTEGER;
    v_next BIGINT;
    v_existing INTEGER;
BEGIN
    SELECT profile.total_coins INTO v_balance
    FROM public.users AS profile WHERE profile.id = p_user_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;

    SELECT event.amount INTO v_existing
    FROM public.coin_ledger AS event
    WHERE event.user_id = p_user_id AND event.source_key = p_source_key;
    IF FOUND THEN
        IF v_existing IS DISTINCT FROM p_amount THEN
            RAISE EXCEPTION 'coin_event_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN v_balance;
    END IF;

    v_next := v_balance::BIGINT + p_amount;
    IF v_next < 0 THEN
        RAISE EXCEPTION 'insufficient_coins' USING ERRCODE = 'P0001';
    END IF;
    IF v_next > 2147483647 THEN
        RAISE EXCEPTION 'coin_balance_limit' USING ERRCODE = '22003';
    END IF;

    INSERT INTO public.coin_ledger (
        user_id, amount, balance_after, kind, source_key, description
    ) VALUES (p_user_id, p_amount, v_next, p_kind, p_source_key, p_description);
    UPDATE public.users
    SET total_coins = v_next, updated_at = statement_timestamp()
    WHERE id = p_user_id;
    RETURN v_next;
END;
$function$;
REVOKE ALL ON FUNCTION private.apply_coin_event(UUID, INTEGER, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;

CREATE VIEW private.coin_balance_drift AS
SELECT profile.id AS user_id, profile.total_coins,
       COALESCE(sum(event.amount), 0)::BIGINT AS ledger_total
FROM public.users AS profile
LEFT JOIN public.coin_ledger AS event ON event.user_id = profile.id
GROUP BY profile.id, profile.total_coins
HAVING profile.total_coins <> COALESCE(sum(event.amount), 0);
COMMENT ON VIEW private.coin_balance_drift IS
    'Reconciliation: any row is a P0 wallet inconsistency.';
REVOKE ALL ON private.coin_balance_drift FROM PUBLIC, anon, authenticated;

-- Same settlement rules as 20261004120000; only the wallet write is centralised.
CREATE OR REPLACE FUNCTION private.settle_lesson_completion(
    p_result_id TEXT
)
RETURNS public.lesson_completion_receipts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_receipt public.lesson_completion_receipts%ROWTYPE;
    v_mission public.daily_missions%ROWTYPE;
    v_timing TEXT;
    v_wallet_yuzu INTEGER := 0;
    v_weekly_yuzu INTEGER := 0;
    v_first_yuzu INTEGER := 0;
    v_week_start DATE;
BEGIN
    SELECT receipt.*
    INTO STRICT v_receipt
    FROM public.lesson_completion_receipts AS receipt
    WHERE receipt.result_id = p_result_id
    FOR UPDATE;

    IF v_receipt.reward_status <> 'pending' THEN
        RETURN v_receipt;
    END IF;

    SELECT mission.*
    INTO STRICT v_mission
    FROM public.daily_missions AS mission
    WHERE mission.user_id = v_receipt.user_id
      AND mission.mission_date = v_receipt.mission_date;

    v_timing := CASE
        WHEN v_receipt.completed_at >= v_mission.starts_at
         AND v_receipt.completed_at <= v_mission.ends_at THEN 'on_time'
        WHEN v_receipt.completed_at > v_mission.ends_at
         AND v_receipt.completed_at <= v_mission.next_day_ends_at THEN 'late'
        ELSE 'expired'
    END;

    IF v_receipt.completion_ordinal = 1 THEN
        v_wallet_yuzu := private.daily_lesson_reward_yuzu(
            v_receipt.total_items,
            v_mission.target_words,
            v_timing
        );
        v_weekly_yuzu := v_wallet_yuzu;
    ELSIF v_receipt.completion_ordinal = 2 AND v_timing <> 'expired' THEN
        SELECT ledger.wallet_yuzu
        INTO v_first_yuzu
        FROM public.yuzu_reward_ledger AS ledger
        WHERE ledger.user_id = v_receipt.user_id
          AND ledger.mission_date = v_receipt.mission_date
          AND ledger.completion_ordinal = 1;
        v_wallet_yuzu := COALESCE(v_first_yuzu, 0) / 3;
    END IF;

    v_week_start := v_receipt.mission_date
        - (EXTRACT(ISODOW FROM v_receipt.mission_date)::INTEGER - 1);

    INSERT INTO public.yuzu_reward_ledger (
        receipt_id,
        user_id,
        mission_date,
        completion_ordinal,
        reward_timing,
        wallet_yuzu,
        weekly_yuzu,
        week_start
    ) VALUES (
        v_receipt.result_id,
        v_receipt.user_id,
        v_receipt.mission_date,
        v_receipt.completion_ordinal,
        v_timing,
        v_wallet_yuzu,
        v_weekly_yuzu,
        v_week_start
    ) ON CONFLICT (receipt_id) DO NOTHING;

    IF v_wallet_yuzu > 0 THEN
        PERFORM private.apply_coin_event(
            v_receipt.user_id, v_wallet_yuzu, 'lesson_reward',
            'lesson:' || v_receipt.result_id,
            CASE WHEN v_receipt.completion_ordinal = 1
                THEN 'Hoàn thành bài học ' ELSE 'Chơi lại bài học ' END
                || to_char(v_receipt.mission_date, 'DD/MM/YYYY')
        );
    END IF;

    IF v_receipt.completion_ordinal = 1
       AND v_timing = 'on_time'
       AND v_wallet_yuzu > 0 THEN
        INSERT INTO public.lesson_streak_days (
            user_id, mission_date, receipt_id
        ) VALUES (
            v_receipt.user_id, v_receipt.mission_date, v_receipt.result_id
        ) ON CONFLICT (user_id, mission_date) DO NOTHING;
        PERFORM private.recompute_lesson_streak(v_receipt.user_id);
    END IF;

    UPDATE public.lesson_completion_receipts
    SET reward_status = CASE
            WHEN v_wallet_yuzu > 0 THEN 'awarded'
            ELSE 'rejected'
        END,
        reward_yuzu = CASE
            WHEN v_wallet_yuzu > 0 THEN v_wallet_yuzu
            ELSE NULL
        END,
        rewarded_at = CASE
            WHEN v_wallet_yuzu > 0 THEN statement_timestamp()
            ELSE NULL
        END,
        reward_timing = v_timing,
        weekly_yuzu = v_weekly_yuzu
    WHERE result_id = v_receipt.result_id
    RETURNING * INTO v_receipt;

    RETURN v_receipt;
END;
$function$;

REVOKE ALL ON FUNCTION private.settle_lesson_completion(TEXT)
FROM PUBLIC, anon, authenticated;

-- One-time milestones for consecutive lesson days. The manual flame keeps the
-- agreed rule of never producing coins, so only lesson_streak_days counts.
CREATE OR REPLACE FUNCTION private.award_lesson_streak_milestones()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_day DATE := NEW.mission_date;
    v_run INTEGER := 0;
    v_milestone RECORD;
BEGIN
    -- A late sync can join two runs, so measure the whole run around the new day.
    WHILE EXISTS (SELECT 1 FROM public.lesson_streak_days AS day
                  WHERE day.user_id = NEW.user_id AND day.mission_date = v_day + 1) LOOP
        v_day := v_day + 1;
    END LOOP;
    WHILE EXISTS (SELECT 1 FROM public.lesson_streak_days AS day
                  WHERE day.user_id = NEW.user_id AND day.mission_date = v_day) LOOP
        v_run := v_run + 1;
        v_day := v_day - 1;
    END LOOP;

    FOR v_milestone IN
        SELECT * FROM (VALUES (3, 30), (7, 70), (14, 150), (30, 300), (60, 600), (100, 1000))
            AS rule(days, coins)
        WHERE rule.days <= v_run ORDER BY rule.days
    LOOP
        IF NOT EXISTS (SELECT 1 FROM public.coin_ledger AS event
                       WHERE event.user_id = NEW.user_id
                         AND event.source_key = 'streak:' || v_milestone.days) THEN
            PERFORM private.apply_coin_event(NEW.user_id, v_milestone.coins,
                'streak_milestone', 'streak:' || v_milestone.days,
                'Mốc ' || v_milestone.days || ' ngày học liên tiếp');
            PERFORM private.notify_user(NEW.user_id, 'streak',
                'Đạt mốc ' || v_milestone.days || ' ngày!',
                'Bạn nhận ' || v_milestone.coins || ' xu vàng cho chuỗi bài học liên tiếp.',
                '/pet-shop', 'streak:' || v_milestone.days);
        END IF;
    END LOOP;
    RETURN NEW;
END;
$function$;
REVOKE ALL ON FUNCTION private.award_lesson_streak_milestones()
FROM PUBLIC, anon, authenticated;
CREATE TRIGGER trg_award_lesson_streak_milestones
AFTER INSERT ON public.lesson_streak_days
FOR EACH ROW EXECUTE FUNCTION private.award_lesson_streak_milestones();

-- Catalog. Unknown legacy rows stay stored but inactive.
ALTER TABLE public.pet_items
    ADD COLUMN description TEXT NOT NULL DEFAULT '',
    ADD COLUMN slot TEXT CHECK (
        slot IS NULL OR slot IN ('pet', 'head', 'face', 'neck', 'background')
    ),
    ADD COLUMN effect_code TEXT CHECK (
        effect_code IS NULL OR effect_code IN ('fifty', 'time', 'shield', 'double')
    ),
    ADD COLUMN sort_order INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN is_starter BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN max_quantity INTEGER NOT NULL DEFAULT 1 CHECK (max_quantity BETWEEN 1 AND 99),
    ADD COLUMN is_active BOOLEAN NOT NULL DEFAULT FALSE,
    ADD CONSTRAINT pet_items_active_shape CHECK (
        NOT is_active OR (
            rarity IN ('common', 'rare', 'epic', 'legendary')
            AND CASE category
                WHEN 'pet' THEN slot = 'pet' AND effect_code IS NULL
                WHEN 'accessory' THEN slot IN ('head', 'face', 'neck') AND effect_code IS NULL
                WHEN 'background' THEN slot = 'background' AND effect_code IS NULL
                WHEN 'skill' THEN slot IS NULL AND effect_code IS NOT NULL
                ELSE FALSE
            END
        )
    );

INSERT INTO public.pet_items (
    id, item_name, price, rarity, category, slot, description,
    effect_code, sort_order, is_starter, max_quantity, is_active
) VALUES
    ('pet_capy', 'Capy', 0, 'common', 'pet', 'pet', 'Chuột lang nước điềm tĩnh, bạn đồng hành đầu tiên của bạn.', NULL, 10, TRUE, 1, TRUE),
    ('pet_deery', 'Deery', 600, 'rare', 'pet', 'pet', 'Nai con nhút nhát nhưng rất chăm học.', NULL, 20, FALSE, 1, TRUE),
    ('pet_miu', 'Miu', 500, 'common', 'pet', 'pet', 'Mèo mướp tò mò, thích nằm trên sổ từ vựng.', NULL, 30, FALSE, 1, TRUE),
    ('pet_shibo', 'Shibo', 800, 'rare', 'pet', 'pet', 'Shiba vui tính, vẫy đuôi mỗi khi bạn trả lời đúng.', NULL, 40, FALSE, 1, TRUE),
    ('pet_pingo', 'Pingo', 1200, 'epic', 'pet', 'pet', 'Chim cánh cụt lạch bạch mê đồ lạnh và từ mới.', NULL, 50, FALSE, 1, TRUE),
    ('pet_ryu', 'Ryu', 2500, 'legendary', 'pet', 'pet', 'Rồng nhỏ có đôi cánh vỗ và trái tim ấm áp.', NULL, 60, FALSE, 1, TRUE),
    ('acc_straw_hat', 'Nón lá', 120, 'common', 'accessory', 'head', 'Nón lá Việt Nam che nắng cả mùa hè.', NULL, 70, FALSE, 1, TRUE),
    ('acc_party_hat', 'Mũ tiệc', 150, 'common', 'accessory', 'head', 'Mỗi từ mới là một bữa tiệc nhỏ.', NULL, 80, FALSE, 1, TRUE),
    ('acc_flower', 'Vòng hoa', 220, 'rare', 'accessory', 'head', 'Vòng hoa đồng nội năm sắc màu.', NULL, 90, FALSE, 1, TRUE),
    ('acc_grad_cap', 'Mũ cử nhân', 400, 'epic', 'accessory', 'head', 'Dành cho người học đến nơi đến chốn.', NULL, 100, FALSE, 1, TRUE),
    ('acc_crown', 'Vương miện', 900, 'legendary', 'accessory', 'head', 'Vương miện vàng cho nhà vô địch từ vựng.', NULL, 110, FALSE, 1, TRUE),
    ('acc_round_glasses', 'Kính tròn', 150, 'common', 'accessory', 'face', 'Trông thông thái hơn ngay lập tức.', NULL, 120, FALSE, 1, TRUE),
    ('acc_sunglasses', 'Kính râm', 250, 'rare', 'accessory', 'face', 'Ngầu, kể cả khi trả lời sai.', NULL, 130, FALSE, 1, TRUE),
    ('acc_scarf', 'Khăn len', 180, 'common', 'accessory', 'neck', 'Khăn đỏ ấm cho những tối học muộn.', NULL, 140, FALSE, 1, TRUE),
    ('acc_bow_tie', 'Nơ xinh', 140, 'common', 'accessory', 'neck', 'Chỉn chu cho ngày thi.', NULL, 150, FALSE, 1, TRUE),
    ('acc_medal', 'Huy chương', 500, 'epic', 'accessory', 'neck', 'Huy chương vàng lấp lánh trước ngực.', NULL, 160, FALSE, 1, TRUE),
    ('bg_meadow', 'Đồng cỏ', 0, 'common', 'background', 'background', 'Đồi xanh, mây trắng, gió nhẹ.', NULL, 170, TRUE, 1, TRUE),
    ('bg_beach', 'Bãi biển', 300, 'common', 'background', 'background', 'Sóng vỗ theo nhịp học.', NULL, 180, FALSE, 1, TRUE),
    ('bg_sakura', 'Vườn anh đào', 450, 'rare', 'background', 'background', 'Cánh hoa rơi chậm rãi.', NULL, 190, FALSE, 1, TRUE),
    ('bg_onsen', 'Suối nước nóng', 700, 'epic', 'background', 'background', 'Spa từ vựng đúng nghĩa.', NULL, 200, FALSE, 1, TRUE),
    ('bg_galaxy', 'Dải ngân hà', 1000, 'legendary', 'background', 'background', 'Học dưới bầu trời đầy sao băng.', NULL, 210, FALSE, 1, TRUE),
    ('skill_fifty', 'Loại 50%', 40, 'common', 'skill', NULL, 'Xóa hai đáp án sai của câu hiện tại.', 'fifty', 220, FALSE, 99, TRUE),
    ('skill_time', 'Thêm 10 giây', 30, 'common', 'skill', NULL, 'Cộng 10 giây cho câu hiện tại.', 'time', 230, FALSE, 99, TRUE),
    ('skill_shield', 'Khiên chắn', 60, 'rare', 'skill', NULL, 'Trả lời sai một lần vẫn được chọn lại.', 'shield', 240, FALSE, 99, TRUE),
    ('skill_double', 'Nhân đôi điểm', 80, 'epic', 'skill', NULL, 'Câu hiện tại được tính gấp đôi điểm.', 'double', 250, FALSE, 99, TRUE)
ON CONFLICT (id) DO UPDATE SET
    item_name = EXCLUDED.item_name, price = EXCLUDED.price,
    rarity = EXCLUDED.rarity, category = EXCLUDED.category,
    slot = EXCLUDED.slot, description = EXCLUDED.description,
    effect_code = EXCLUDED.effect_code, sort_order = EXCLUDED.sort_order,
    is_starter = EXCLUDED.is_starter, max_quantity = EXCLUDED.max_quantity,
    is_active = EXCLUDED.is_active;

REVOKE ALL ON public.pet_items FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.pet_items TO authenticated;

-- Inventory and receipts become server-written.
ALTER TABLE public.user_pet_inventory
    ADD COLUMN slot TEXT,
    ADD COLUMN quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 0 AND 99);
UPDATE public.user_pet_inventory SET is_equipped = FALSE WHERE is_equipped IS NOT FALSE;
ALTER TABLE public.user_pet_inventory ALTER COLUMN is_equipped SET NOT NULL;
CREATE UNIQUE INDEX user_pet_inventory_one_per_slot
ON public.user_pet_inventory(user_id, slot) WHERE is_equipped;
CREATE INDEX idx_user_pet_inventory_item ON public.user_pet_inventory(item_id);
DROP POLICY IF EXISTS "Users manage their pet inventory" ON public.user_pet_inventory;
CREATE POLICY "Users read their pet inventory"
ON public.user_pet_inventory FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);
REVOKE ALL ON public.user_pet_inventory FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.user_pet_inventory TO authenticated;

ALTER TABLE public.shop_purchases
    ADD COLUMN operation_id UUID,
    ADD COLUMN quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity BETWEEN 1 AND 99),
    ADD CONSTRAINT shop_purchases_owner_operation UNIQUE (user_id, operation_id);
CREATE INDEX idx_shop_purchases_item ON public.shop_purchases(item_id);
DROP POLICY IF EXISTS "Users view their purchases" ON public.shop_purchases;
CREATE POLICY "Users read their purchases"
ON public.shop_purchases FOR SELECT TO authenticated
USING ((SELECT auth.uid()) = user_id);
REVOKE ALL ON public.shop_purchases FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.shop_purchases TO authenticated;

CREATE OR REPLACE FUNCTION private.equipped_loadout(p_user_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT jsonb_build_object('pet', 'pet_capy', 'background', 'bg_meadow')
        || COALESCE(jsonb_object_agg(owned.slot, owned.item_id), '{}'::JSONB)
    FROM public.user_pet_inventory AS owned
    WHERE owned.user_id = p_user_id AND owned.is_equipped AND owned.slot IS NOT NULL;
$function$;
REVOKE ALL ON FUNCTION private.equipped_loadout(UUID) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_shop_state()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_balance INTEGER;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    SELECT profile.total_coins INTO v_balance
    FROM public.users AS profile WHERE profile.id = v_user;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;
    RETURN jsonb_build_object(
        'user_id', v_user,
        'balance', v_balance,
        'loadout', private.equipped_loadout(v_user),
        'items', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', item.id, 'name', item.item_name, 'description', item.description,
                'price', item.price, 'rarity', item.rarity, 'category', item.category,
                'slot', item.slot, 'effect', item.effect_code,
                'max_quantity', item.max_quantity,
                'quantity', CASE WHEN item.is_starter THEN 1
                                 ELSE COALESCE(owned.quantity, 0) END
            ) ORDER BY item.sort_order, item.id)
            FROM public.pet_items AS item
            LEFT JOIN public.user_pet_inventory AS owned
              ON owned.item_id = item.id AND owned.user_id = v_user
            WHERE item.is_active OR COALESCE(owned.quantity, 0) > 0 AND item.slot IS NOT NULL
        ), '[]'::JSONB)
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.purchase_shop_item(
    p_operation_id UUID,
    p_item_id TEXT,
    p_expected_price INTEGER,
    p_quantity INTEGER DEFAULT 1
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_item public.pet_items%ROWTYPE;
    v_receipt public.shop_purchases%ROWTYPE;
    v_owned INTEGER;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF p_operation_id IS NULL OR p_item_id IS NULL
       OR p_quantity IS NULL OR p_quantity NOT BETWEEN 1 AND 10 THEN
        RAISE EXCEPTION 'invalid_purchase' USING ERRCODE = '22023';
    END IF;

    -- Serialises every wallet operation of this owner, including retries.
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;

    SELECT receipt.* INTO v_receipt FROM public.shop_purchases AS receipt
    WHERE receipt.user_id = v_user AND receipt.operation_id = p_operation_id;
    IF FOUND THEN
        IF v_receipt.item_id <> p_item_id OR v_receipt.quantity <> p_quantity THEN
            RAISE EXCEPTION 'operation_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN public.get_shop_state();
    END IF;

    SELECT item.* INTO v_item FROM public.pet_items AS item
    WHERE item.id = p_item_id AND item.is_active FOR SHARE;
    IF NOT FOUND OR v_item.is_starter THEN
        RAISE EXCEPTION 'item_unavailable' USING ERRCODE = 'P0002';
    END IF;
    IF v_item.price IS DISTINCT FROM p_expected_price THEN
        RAISE EXCEPTION 'price_changed' USING ERRCODE = 'P0001';
    END IF;
    SELECT owned.quantity INTO v_owned FROM public.user_pet_inventory AS owned
    WHERE owned.user_id = v_user AND owned.item_id = p_item_id;
    IF COALESCE(v_owned, 0) + p_quantity > v_item.max_quantity THEN
        RAISE EXCEPTION 'already_owned' USING ERRCODE = 'P0001';
    END IF;

    PERFORM private.apply_coin_event(v_user, -(v_item.price * p_quantity),
        'shop_purchase', 'shop:' || p_operation_id,
        'Mua ' || v_item.item_name
            || CASE WHEN p_quantity > 1 THEN ' ×' || p_quantity ELSE '' END);
    INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity, is_equipped)
    VALUES (v_user, v_item.id, v_item.slot, p_quantity, FALSE)
    ON CONFLICT (user_id, item_id) DO UPDATE
    SET quantity = public.user_pet_inventory.quantity + EXCLUDED.quantity,
        slot = EXCLUDED.slot;
    INSERT INTO public.shop_purchases (
        user_id, item_id, amount, payment_method, transaction_id, operation_id, quantity
    ) VALUES (
        v_user, v_item.id, v_item.price * p_quantity, 'coins',
        p_operation_id::TEXT, p_operation_id, p_quantity
    );
    RETURN public.get_shop_state();
END;
$function$;

CREATE OR REPLACE FUNCTION public.equip_shop_item(p_item_id TEXT, p_equipped BOOLEAN)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_item public.pet_items%ROWTYPE;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    SELECT item.* INTO v_item FROM public.pet_items AS item WHERE item.id = p_item_id;
    IF NOT FOUND OR v_item.slot IS NULL OR p_equipped IS NULL THEN
        RAISE EXCEPTION 'item_not_equippable' USING ERRCODE = '22023';
    END IF;
    IF NOT p_equipped AND v_item.slot IN ('pet', 'background') THEN
        RAISE EXCEPTION 'slot_required' USING ERRCODE = '22023';
    END IF;
    IF NOT v_item.is_starter AND NOT EXISTS (
        SELECT 1 FROM public.user_pet_inventory AS owned
        WHERE owned.user_id = v_user AND owned.item_id = p_item_id AND owned.quantity > 0
    ) THEN
        RAISE EXCEPTION 'item_not_owned' USING ERRCODE = '42501';
    END IF;

    UPDATE public.user_pet_inventory SET is_equipped = FALSE
    WHERE user_id = v_user AND slot = v_item.slot AND is_equipped;
    -- A starter needs no row: an empty pet/background slot already means it.
    IF p_equipped AND NOT v_item.is_starter THEN
        UPDATE public.user_pet_inventory SET is_equipped = TRUE, slot = v_item.slot
        WHERE user_id = v_user AND item_id = p_item_id;
    END IF;
    RETURN public.get_shop_state();
END;
$function$;

REVOKE ALL ON FUNCTION public.get_shop_state(),
    public.purchase_shop_item(UUID, TEXT, INTEGER, INTEGER),
    public.equip_shop_item(TEXT, BOOLEAN)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_shop_state(),
    public.purchase_shop_item(UUID, TEXT, INTEGER, INTEGER),
    public.equip_shop_item(TEXT, BOOLEAN)
TO authenticated;
