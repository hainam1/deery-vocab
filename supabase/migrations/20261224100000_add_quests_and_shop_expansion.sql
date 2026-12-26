-- Quests, a larger shop and daily deals.
-- Every quest is measured from rows the server already trusts, so the client
-- can only ask for a reward, never report progress. No new coin path exists:
-- rewards go through private.apply_coin_event like every other wallet change.

ALTER TABLE public.coin_ledger
    DROP CONSTRAINT coin_ledger_kind_check,
    ADD CONSTRAINT coin_ledger_kind_check CHECK (kind IN (
        'opening', 'lesson_reward', 'streak_milestone', 'shop_purchase',
        'arena_stake', 'arena_refund', 'arena_payout', 'adjustment', 'quest_reward'
    ));

ALTER TABLE public.pet_items
    ADD COLUMN is_reward BOOLEAN NOT NULL DEFAULT FALSE,
    DROP CONSTRAINT pet_items_slot_check,
    ADD CONSTRAINT pet_items_slot_check CHECK (
        slot IS NULL OR slot IN ('pet', 'head', 'face', 'neck', 'back', 'hand',
                                 'companion', 'effect', 'background')
    ),
    DROP CONSTRAINT pet_items_active_shape,
    ADD CONSTRAINT pet_items_active_shape CHECK (
        NOT is_active OR (
            rarity IN ('common', 'rare', 'epic', 'legendary')
            AND NOT (is_reward AND is_starter)
            AND CASE category
                WHEN 'pet' THEN slot = 'pet' AND effect_code IS NULL
                WHEN 'accessory' THEN slot IN ('head', 'face', 'neck', 'back', 'hand')
                    AND effect_code IS NULL
                WHEN 'companion' THEN slot = 'companion' AND effect_code IS NULL
                WHEN 'effect' THEN slot = 'effect' AND effect_code IS NULL
                WHEN 'background' THEN slot = 'background' AND effect_code IS NULL
                WHEN 'skill' THEN slot IS NULL AND effect_code IS NOT NULL
                ELSE FALSE
            END
        )
    );
COMMENT ON COLUMN public.pet_items.is_reward IS
    'Earned from a quest and never sold.';

INSERT INTO public.pet_items (
    id, item_name, price, rarity, category, slot, description, sort_order, is_reward, is_active
)
SELECT v.id, v.item_name, v.price, v.rarity, v.category, v.slot, v.description,
       v.sort_order, v.price = 0, TRUE
FROM (VALUES
    ('pet_frog', 'Ộp', 450, 'common', 'pet', 'pet', 'Ếch xanh lạc quan, trời mưa càng thích học.', 61),
    ('pet_bunny', 'Bông', 550, 'common', 'pet', 'pet', 'Thỏ trắng tai dài, nghe một lần là nhớ.', 62),
    ('pet_koala', 'Koa', 750, 'rare', 'pet', 'pet', 'Gấu túi mê ngủ nhưng chưa bao giờ quên ôn bài.', 63),
    ('pet_nghe', 'Nghé', 850, 'rare', 'pet', 'pet', 'Nghé con chăm chỉ của đồng quê Việt Nam.', 64),
    ('pet_fox', 'Foxy', 900, 'rare', 'pet', 'pet', 'Cáo lém lỉnh, đoán nghĩa từ rất nhanh.', 65),
    ('pet_panda', 'Mochi', 950, 'rare', 'pet', 'pet', 'Gấu trúc tròn xoe, vừa ăn tre vừa học từ.', 66),
    ('pet_owl', 'Cú Mèo', 1100, 'epic', 'pet', 'pet', 'Cú thông thái trông coi thư viện.', 67),
    ('pet_axo', 'Axo', 1400, 'epic', 'pet', 'pet', 'Kỳ giông hồng lúc nào cũng mỉm cười.', 68),
    ('pet_unicorn', 'Luna', 2200, 'legendary', 'pet', 'pet', 'Kỳ lân nhỏ có chiếc bờm bảy sắc.', 69),
    ('pet_phoenix', 'Phượng', 2800, 'legendary', 'pet', 'pet', 'Chim lửa bừng sáng sau mỗi lần trả lời sai.', 70),
    ('pet_goldie', 'Capy Vàng', 0, 'legendary', 'pet', 'pet', 'Chú Capy huyền thoại chỉ dành cho người đi hết hành trình.', 71),

    ('acc_sprout', 'Mầm non', 90, 'common', 'accessory', 'head', 'Mỗi từ mới là một chiếc lá.', 111),
    ('acc_beanie', 'Mũ len', 160, 'common', 'accessory', 'head', 'Mũ len có quả bông tròn, ấm cả mùa đông.', 112),
    ('acc_chef', 'Mũ đầu bếp', 200, 'common', 'accessory', 'head', 'Nấu từ vựng chín kỹ, nhớ thật lâu.', 113),
    ('acc_headphones', 'Tai nghe', 300, 'rare', 'accessory', 'head', 'Luyện nghe mọi lúc mọi nơi.', 114),
    ('acc_pirate', 'Mũ hải tặc', 350, 'rare', 'accessory', 'head', 'Giong buồm đi tìm kho báu từ vựng.', 115),
    ('acc_wizard', 'Mũ phù thủy', 450, 'epic', 'accessory', 'head', 'Đọc đúng thần chú là nhớ ngay.', 116),
    ('acc_halo', 'Vòng hào quang', 0, 'legendary', 'accessory', 'head', 'Ánh sáng của người đã lên tới Đỉnh mây.', 117),
    ('acc_heart_glasses', 'Kính trái tim', 220, 'rare', 'accessory', 'face', 'Nhìn đâu cũng thấy yêu.', 131),
    ('acc_goggles', 'Kính lặn', 240, 'rare', 'accessory', 'face', 'Lặn sâu xuống biển từ vựng.', 132),
    ('acc_hero_mask', 'Mặt nạ siêu nhân', 260, 'rare', 'accessory', 'face', 'Danh tính bí mật của người học giỏi.', 133),
    ('acc_monocle', 'Kính một mắt', 320, 'epic', 'accessory', 'face', 'Soi kỹ từng chữ cái.', 134),
    ('acc_bell', 'Chuông vàng', 160, 'common', 'accessory', 'neck', 'Leng keng mỗi khi bạn nhớ thêm một từ.', 161),
    ('acc_lei', 'Vòng hoa biển', 240, 'rare', 'accessory', 'neck', 'Mang cả mùa hè trên cổ.', 162),
    ('acc_backpack', 'Ba lô', 260, 'common', 'accessory', 'back', 'Đựng vừa cả một cuốn từ điển.', 163),
    ('acc_surfboard', 'Ván lướt sóng', 320, 'rare', 'accessory', 'back', 'Lướt qua mọi câu hỏi khó.', 164),
    ('acc_cape', 'Áo choàng', 480, 'epic', 'accessory', 'back', 'Bay phấp phới như một nhà vô địch.', 165),
    ('acc_butterfly_wings', 'Cánh bướm', 650, 'epic', 'accessory', 'back', 'Đôi cánh mỏng khẽ rung theo nhịp thở.', 166),
    ('acc_angel_wings', 'Cánh thiên thần', 950, 'legendary', 'accessory', 'back', 'Lông vũ trắng nâng bạn lên cao.', 167),
    ('acc_ice_cream', 'Kem ốc quế', 100, 'common', 'accessory', 'hand', 'Phần thưởng mát lạnh sau giờ học.', 168),
    ('acc_balloon', 'Bóng bay', 120, 'common', 'accessory', 'hand', 'Giữ chặt kẻo bay mất nhé.', 169),
    ('acc_book', 'Sách phép', 150, 'common', 'accessory', 'hand', 'Mở trang nào cũng có từ mới.', 170),
    ('acc_boba', 'Trà sữa', 180, 'common', 'accessory', 'hand', 'Thêm trân châu, thêm năng lượng.', 171),
    ('acc_star_lantern', 'Đèn ông sao', 260, 'rare', 'accessory', 'hand', 'Rước đèn dưới trăng Trung thu.', 172),
    ('acc_wand', 'Đũa thần', 380, 'epic', 'accessory', 'hand', 'Vẫy một cái, từ khó hóa dễ.', 173),
    ('acc_compass', 'La bàn', 0, 'rare', 'accessory', 'hand', 'Luôn chỉ về phía bài học tiếp theo.', 174),
    ('acc_trophy', 'Cúp vàng', 0, 'epic', 'accessory', 'hand', 'Chiến lợi phẩm từ Đảo tranh tài.', 175),

    ('buddy_butterfly', 'Bướm xanh', 250, 'common', 'companion', 'companion', 'Bay lượn quanh thú cưng của bạn.', 301),
    ('buddy_bee', 'Ong mật', 280, 'common', 'companion', 'companion', 'Chăm chỉ từng bông hoa, từng từ mới.', 302),
    ('buddy_chick', 'Gà con', 350, 'rare', 'companion', 'companion', 'Lon ton theo bạn khắp nơi.', 303),
    ('buddy_ghost', 'Ma nhỏ', 480, 'rare', 'companion', 'companion', 'Hay cười và chẳng dọa được ai.', 304),
    ('buddy_robot', 'Rô bốt Bíp', 700, 'epic', 'companion', 'companion', 'Trợ lý nhỏ biết nháy đèn khi vui.', 305),
    ('buddy_star', 'Sao nhỏ', 900, 'legendary', 'companion', 'companion', 'Ngôi sao rơi xuống để làm bạn với bạn.', 306),
    ('buddy_spark', 'Đốm lửa', 0, 'epic', 'companion', 'companion', 'Ngọn lửa nhỏ thắp lên từ chuỗi ngày học.', 307),

    ('fx_bubbles', 'Bong bóng', 180, 'common', 'effect', 'effect', 'Bong bóng xà phòng bay lên nhẹ nhàng.', 321),
    ('fx_snow', 'Tuyết rơi', 240, 'common', 'effect', 'effect', 'Bông tuyết nhỏ rơi quanh thú cưng.', 322),
    ('fx_hearts', 'Mưa trái tim', 280, 'rare', 'effect', 'effect', 'Yêu thương bay khắp màn hình.', 323),
    ('fx_notes', 'Nốt nhạc', 300, 'rare', 'effect', 'effect', 'Giai điệu vui theo từng câu trả lời.', 324),
    ('fx_fireflies', 'Đom đóm', 380, 'epic', 'effect', 'effect', 'Đốm sáng lập lòe của đêm hè.', 325),
    ('fx_magic', 'Vòng phép', 700, 'legendary', 'effect', 'effect', 'Những vì sao xoay quanh thú cưng.', 326),

    ('bg_autumn', 'Rừng thu', 400, 'common', 'background', 'background', 'Lá vàng rơi trên lối đi quen.', 211),
    ('bg_rice', 'Ruộng bậc thang', 450, 'rare', 'background', 'background', 'Mùa lúa chín trên triền núi.', 212),
    ('bg_library', 'Thư viện cổ', 500, 'rare', 'background', 'background', 'Hàng nghìn cuốn sách chờ bạn mở ra.', 213),
    ('bg_snow', 'Làng tuyết', 550, 'rare', 'background', 'background', 'Ô cửa sáng đèn giữa trời tuyết.', 214),
    ('bg_candy', 'Xứ kẹo ngọt', 600, 'rare', 'background', 'background', 'Kẹo mút, bánh quy và những ngọn đồi kem.', 215),
    ('bg_ocean', 'Đáy đại dương', 750, 'epic', 'background', 'background', 'Cá bơi qua rặng san hô rực rỡ.', 216),
    ('bg_lantern', 'Phố đèn lồng', 850, 'epic', 'background', 'background', 'Phố cổ lung linh bên dòng sông.', 217),
    ('bg_castle', 'Lâu đài trên mây', 1200, 'legendary', 'background', 'background', 'Tòa tháp nổi giữa biển mây.', 218),
    ('bg_aurora', 'Cực quang', 0, 'legendary', 'background', 'background', 'Dải sáng phương Bắc dành cho người kiên trì.', 219)
) AS v(id, item_name, price, rarity, category, slot, description, sort_order);

-- ── Daily deals ─────────────────────────────────────────────────────────────
-- The same four items for everyone, one per shelf group, chosen from the date
-- alone so no job or stored state is needed. Everyone shares one shop day.
CREATE OR REPLACE FUNCTION private.shop_deals(p_day DATE)
RETURNS TABLE (item_id TEXT, deal_price INTEGER)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT ranked.id, ranked.price * 3 / 4 / 10 * 10
    FROM (
        SELECT item.id, item.price, row_number() OVER (
            PARTITION BY CASE
                WHEN item.category = 'pet' THEN 1
                WHEN item.category = 'background' THEN 2
                WHEN item.slot IN ('head', 'face', 'neck') THEN 3
                ELSE 4 END
            ORDER BY md5(p_day::TEXT || item.id), item.id) AS position
        FROM public.pet_items AS item
        WHERE item.is_active AND NOT item.is_starter AND NOT item.is_reward
          AND item.category <> 'skill' AND item.price >= 90
    ) AS ranked
    WHERE ranked.position = 1;
$function$;

CREATE OR REPLACE FUNCTION private.shop_day()
RETURNS DATE
LANGUAGE sql
STABLE
SET search_path = ''
AS $function$
    SELECT (statement_timestamp() AT TIME ZONE 'Asia/Ho_Chi_Minh')::DATE;
$function$;

-- price is what the buyer pays now; list_price is the normal price.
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
    v_day DATE := private.shop_day();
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
        'deals_end_at', (v_day + 1)::TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh',
        'items', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'id', item.id, 'name', item.item_name, 'description', item.description,
                'price', COALESCE(deal.deal_price, item.price), 'list_price', item.price,
                'rarity', item.rarity, 'category', item.category,
                'slot', item.slot, 'effect', item.effect_code,
                'is_reward', item.is_reward,
                'max_quantity', item.max_quantity,
                'quantity', CASE WHEN item.is_starter THEN 1
                                 ELSE COALESCE(owned.quantity, 0) END
            ) ORDER BY item.sort_order, item.id)
            FROM public.pet_items AS item
            LEFT JOIN private.shop_deals(v_day) AS deal ON deal.item_id = item.id
            LEFT JOIN public.user_pet_inventory AS owned
              ON owned.item_id = item.id AND owned.user_id = v_user
            WHERE item.is_active OR COALESCE(owned.quantity, 0) > 0 AND item.slot IS NOT NULL
        ), '[]'::JSONB)
    );
END;
$function$;

-- Same contract as before; the price check now uses today's deal, and quest
-- rewards cannot be bought.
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
    v_price INTEGER;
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
    IF NOT FOUND OR v_item.is_starter OR v_item.is_reward THEN
        RAISE EXCEPTION 'item_unavailable' USING ERRCODE = 'P0002';
    END IF;
    v_price := COALESCE((SELECT deal.deal_price
                         FROM private.shop_deals(private.shop_day()) AS deal
                         WHERE deal.item_id = p_item_id), v_item.price);
    IF v_price IS DISTINCT FROM p_expected_price THEN
        RAISE EXCEPTION 'price_changed' USING ERRCODE = 'P0001';
    END IF;
    SELECT owned.quantity INTO v_owned FROM public.user_pet_inventory AS owned
    WHERE owned.user_id = v_user AND owned.item_id = p_item_id;
    IF COALESCE(v_owned, 0) + p_quantity > v_item.max_quantity THEN
        RAISE EXCEPTION 'already_owned' USING ERRCODE = 'P0001';
    END IF;

    PERFORM private.apply_coin_event(v_user, -(v_price * p_quantity),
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
        v_user, v_item.id, v_price * p_quantity, 'coins',
        p_operation_id::TEXT, p_operation_id, p_quantity
    );
    RETURN public.get_shop_state();
END;
$function$;

-- ── Quests ──────────────────────────────────────────────────────────────────
CREATE TABLE private.quests (
    id TEXT PRIMARY KEY CHECK (id ~ '^[a-z][a-z0-9_]{2,39}$'),
    board TEXT NOT NULL CHECK (
        board IN ('daily', 'weekly', 'journey', 'achievement', 'collection')
    ),
    -- Only one quest of a pool is offered per period. NULL is always offered.
    pool SMALLINT CHECK (pool IS NULL OR board IN ('daily', 'weekly')),
    chapter SMALLINT CHECK ((chapter IS NOT NULL) = (board = 'journey')),
    metric TEXT NOT NULL CHECK (metric IN (
        'lessons', 'replays', 'words', 'lesson_days', 'best_streak', 'weekend', 'early',
        'arena_matches', 'arena_wins', 'arena_correct', 'arena_fast', 'arena_combo',
        'arena_best', 'arena_score', 'scans', 'scan_words',
        'items_owned', 'pets_owned', 'set_owned', 'claimed'
    )),
    goal INTEGER NOT NULL CHECK (goal > 0),
    title TEXT NOT NULL,
    detail TEXT NOT NULL,
    coins INTEGER NOT NULL DEFAULT 0 CHECK (coins BETWEEN 0 AND 1000),
    reward_item_id TEXT REFERENCES public.pet_items(id),
    set_items TEXT[] CHECK ((set_items IS NOT NULL) = (metric = 'set_owned')),
    sort_order INTEGER NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    CHECK (coins > 0 OR reward_item_id IS NOT NULL),
    CHECK (set_items IS NULL OR cardinality(set_items) = goal)
);
CREATE INDEX idx_quests_reward_item ON private.quests(reward_item_id);
COMMENT ON COLUMN private.quests.metric IS
    'claimed counts the other claims of the same board, period and chapter: a chest.';

CREATE TABLE private.quest_claims (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    quest_id TEXT NOT NULL REFERENCES private.quests(id),
    -- The day, the Monday of the week, or a fixed date for one-time quests.
    period_start DATE NOT NULL,
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (user_id, quest_id, period_start)
);
CREATE INDEX idx_quest_claims_quest ON private.quest_claims(quest_id);
ALTER TABLE private.quests ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.quest_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.quests, private.quest_claims FROM PUBLIC, anon, authenticated;

CREATE INDEX idx_ai_scan_requests_owner_done
ON public.ai_scan_requests(user_id, completed_at) WHERE status = 'succeeded';

INSERT INTO private.quests
    (id, board, pool, chapter, metric, goal, title, detail, coins, reward_item_id, sort_order)
VALUES
    ('d_lesson', 'daily', 1, NULL, 'lessons', 1, 'Bài học hôm nay', 'Hoàn thành 1 bài học.', 15, NULL, 10),
    ('d_replay', 'daily', 1, NULL, 'replays', 1, 'Thêm một vòng nữa', 'Chơi lại 1 bài học.', 20, NULL, 10),
    ('d_words', 'daily', 1, NULL, 'words', 8, 'Nhớ lâu hơn', 'Ôn 8 từ trong bài học.', 15, NULL, 10),
    ('d_combo', 'daily', 2, NULL, 'arena_combo', 5, 'Chuỗi lửa', 'Trả lời đúng 5 câu liên tiếp trong một trận.', 15, NULL, 20),
    ('d_correct', 'daily', 2, NULL, 'arena_correct', 15, 'Mưa đáp án', 'Trả lời đúng 15 câu trong đấu trường.', 15, NULL, 20),
    ('d_fast', 'daily', 2, NULL, 'arena_fast', 6, 'Nhanh như chớp', 'Trả lời đúng 6 câu, mỗi câu trong 6 giây.', 15, NULL, 20),
    ('d_matches', 'daily', 2, NULL, 'arena_matches', 2, 'Khởi động đôi', 'Chơi xong 2 trận đấu.', 15, NULL, 20),
    ('d_win', 'daily', 2, NULL, 'arena_wins', 1, 'Chiến thắng trong ngày', 'Thắng 1 trận đấu.', 15, NULL, 20),
    ('d_best', 'daily', 3, NULL, 'arena_best', 8, 'Gần như hoàn hảo', 'Trả lời đúng 8 câu trong một trận.', 20, NULL, 30),
    ('d_scan', 'daily', 3, NULL, 'scans', 1, 'Thợ săn từ vựng', 'Quét 1 bức ảnh.', 15, NULL, 30),
    ('d_scan_words', 'daily', 3, NULL, 'scan_words', 6, 'Thế giới quanh bạn', 'Tìm ra 6 từ từ ảnh quét.', 15, NULL, 30),
    ('d_score', 'daily', 3, NULL, 'arena_score', 900, 'Phá kỷ lục', 'Đạt 900 điểm trong một trận.', 20, NULL, 30),
    ('d_chest', 'daily', NULL, NULL, 'claimed', 3, 'Rương hằng ngày', 'Nhận thưởng đủ 3 nhiệm vụ trong ngày.', 10, 'skill_time', 40),

    ('w_days', 'weekly', NULL, NULL, 'lesson_days', 5, 'Tuần chăm chỉ', 'Học đúng ngày 5 ngày.', 40, NULL, 10),
    ('w_words', 'weekly', NULL, NULL, 'words', 40, 'Kho từ của tuần', 'Ôn 40 từ trong bài học.', 30, NULL, 20),
    ('w_scan', 'weekly', NULL, NULL, 'scans', 3, 'Nhà thám hiểm', 'Quét 3 bức ảnh.', 25, NULL, 30),
    ('wc_combo', 'weekly', 1, NULL, 'arena_combo', 8, 'Không thể cản phá', 'Trả lời đúng 8 câu liên tiếp trong một trận.', 40, NULL, 40),
    ('wc_correct', 'weekly', 1, NULL, 'arena_correct', 80, 'Bậc thầy đáp án', 'Trả lời đúng 80 câu trong đấu trường.', 40, NULL, 40),
    ('wc_score', 'weekly', 1, NULL, 'arena_score', 1200, 'Vượt vũ môn', 'Đạt 1200 điểm trong một trận.', 40, NULL, 40),
    ('wc_wins', 'weekly', 1, NULL, 'arena_wins', 5, 'Đại chiến cuối tuần', 'Thắng 5 trận đấu.', 40, NULL, 40),
    ('w_chest', 'weekly', NULL, NULL, 'claimed', 4, 'Rương tuần', 'Nhận thưởng đủ 4 nhiệm vụ trong tuần.', 40, 'skill_shield', 50),

    ('j1_lesson', 'journey', NULL, 1, 'lessons', 1, 'Bước chân đầu tiên', 'Hoàn thành 1 bài học.', 20, NULL, 10),
    ('j1_scan', 'journey', NULL, 1, 'scans', 1, 'Mở mắt nhìn quanh', 'Quét 1 bức ảnh.', 20, NULL, 20),
    ('j1_match', 'journey', NULL, 1, 'arena_matches', 1, 'Bước vào đấu trường', 'Chơi xong 1 trận đấu.', 20, NULL, 30),
    ('j1_item', 'journey', NULL, 1, 'items_owned', 1, 'Món đồ đầu tiên', 'Sở hữu 1 vật phẩm từ cửa hàng.', 20, NULL, 40),
    ('j1_gift', 'journey', NULL, 1, 'claimed', 4, 'Khởi hành', 'Hoàn thành mọi chặng của chương.', 0, 'acc_compass', 50),
    ('j2_words', 'journey', NULL, 2, 'words', 50, 'Gieo năm mươi hạt', 'Ôn 50 từ trong bài học.', 40, NULL, 10),
    ('j2_streak', 'journey', NULL, 2, 'best_streak', 3, 'Nhóm lửa', 'Giữ chuỗi bài học 3 ngày.', 40, NULL, 20),
    ('j2_correct', 'journey', NULL, 2, 'arena_correct', 40, 'Mở lối trong rừng', 'Trả lời đúng 40 câu trong đấu trường.', 30, NULL, 30),
    ('j2_gift', 'journey', NULL, 2, 'claimed', 3, 'Rừng từ vựng', 'Hoàn thành mọi chặng của chương.', 0, 'buddy_spark', 40),
    ('j3_wins', 'journey', NULL, 3, 'arena_wins', 5, 'Năm lần chiến thắng', 'Thắng 5 trận đấu.', 50, NULL, 10),
    ('j3_combo', 'journey', NULL, 3, 'arena_combo', 7, 'Cơn sóng lớn', 'Trả lời đúng 7 câu liên tiếp trong một trận.', 50, NULL, 20),
    ('j3_score', 'journey', NULL, 3, 'arena_score', 1100, 'Đỉnh hải đăng', 'Đạt 1100 điểm trong một trận.', 50, NULL, 30),
    ('j3_gift', 'journey', NULL, 3, 'claimed', 3, 'Đảo tranh tài', 'Hoàn thành mọi chặng của chương.', 0, 'acc_trophy', 40),
    ('j4_scans', 'journey', NULL, 4, 'scans', 15, 'Người kể chuyện bằng ảnh', 'Quét 15 bức ảnh.', 60, NULL, 10),
    ('j4_found', 'journey', NULL, 4, 'scan_words', 80, 'Đèn sáng khắp phố', 'Tìm ra 80 từ từ ảnh quét.', 60, NULL, 20),
    ('j4_words', 'journey', NULL, 4, 'words', 200, 'Hai trăm ngọn đèn', 'Ôn 200 từ trong bài học.', 60, NULL, 30),
    ('j4_gift', 'journey', NULL, 4, 'claimed', 3, 'Thành phố ánh sáng', 'Hoàn thành mọi chặng của chương.', 0, 'bg_aurora', 40),
    ('j5_streak', 'journey', NULL, 5, 'best_streak', 14, 'Hai tuần leo núi', 'Giữ chuỗi bài học 14 ngày.', 100, NULL, 10),
    ('j5_correct', 'journey', NULL, 5, 'arena_correct', 300, 'Ba trăm bậc đá', 'Trả lời đúng 300 câu trong đấu trường.', 80, NULL, 20),
    ('j5_items', 'journey', NULL, 5, 'items_owned', 8, 'Hành lý đầy đủ', 'Sở hữu 8 vật phẩm từ cửa hàng.', 80, NULL, 30),
    ('j5_gift', 'journey', NULL, 5, 'claimed', 3, 'Đỉnh mây', 'Hoàn thành mọi chặng của chương.', 0, 'acc_halo', 40),
    ('j6_streak', 'journey', NULL, 6, 'best_streak', 30, 'Một tháng không nghỉ', 'Giữ chuỗi bài học 30 ngày.', 150, NULL, 10),
    ('j6_words', 'journey', NULL, 6, 'words', 800, 'Người giữ kho chữ', 'Ôn 800 từ trong bài học.', 150, NULL, 20),
    ('j6_wins', 'journey', NULL, 6, 'arena_wins', 30, 'Nhà vô địch', 'Thắng 30 trận đấu.', 120, NULL, 30),
    ('j6_gift', 'journey', NULL, 6, 'claimed', 3, 'Miền huyền thoại', 'Hoàn thành mọi chặng của chương.', 0, 'pet_goldie', 40),

    ('a_early', 'achievement', NULL, NULL, 'early', 1, 'Chim sớm', 'Hoàn thành bài học trong khoảng 4 đến 8 giờ sáng.', 30, NULL, 10),
    ('a_weekend', 'achievement', NULL, NULL, 'weekend', 1, 'Cuối tuần không nghỉ', 'Học đúng ngày cả thứ Bảy lẫn Chủ nhật.', 40, NULL, 20),
    ('a_perfect', 'achievement', NULL, NULL, 'arena_best', 10, 'Mười điểm tròn', 'Trả lời đúng 10 câu trong một trận.', 60, NULL, 30),
    ('a_fast', 'achievement', NULL, NULL, 'arena_fast', 50, 'Tia chớp', 'Trả lời đúng 50 câu, mỗi câu trong 6 giây.', 60, NULL, 40),
    ('a_replay', 'achievement', NULL, NULL, 'replays', 20, 'Học đi học lại', 'Chơi lại 20 bài học.', 60, NULL, 50),
    ('a_matches', 'achievement', NULL, NULL, 'arena_matches', 50, 'Chiến binh bền bỉ', 'Chơi xong 50 trận đấu.', 100, NULL, 60),
    ('a_pets', 'achievement', NULL, NULL, 'pets_owned', 5, 'Bạn của muôn loài', 'Có 5 thú cưng.', 120, NULL, 70),
    ('a_items', 'achievement', NULL, NULL, 'items_owned', 20, 'Nhà sưu tầm', 'Sở hữu 20 vật phẩm từ cửa hàng.', 150, NULL, 80),
    ('a_words', 'achievement', NULL, NULL, 'words', 1500, 'Từ điển sống', 'Ôn 1500 từ trong bài học.', 200, NULL, 90),
    ('a_days', 'achievement', NULL, NULL, 'lesson_days', 100, 'Trăm ngày đèn sách', 'Học đúng ngày 100 ngày.', 300, NULL, 100);

-- A finished set pays back about a tenth of its normal price.
INSERT INTO private.quests (
    id, board, metric, goal, title, detail, coins, set_items, sort_order
)
SELECT v.id, 'collection', 'set_owned', cardinality(v.items), v.title,
       'Sở hữu đủ ' || cardinality(v.items) || ' món trong bộ.', v.coins, v.items, v.sort_order
FROM (VALUES
    ('c_party', 'Đêm tiệc vui', 90, ARRAY['acc_party_hat', 'acc_headphones', 'acc_balloon', 'fx_notes'], 10),
    ('c_summer', 'Mùa hè rực rỡ', 110, ARRAY['bg_beach', 'acc_sunglasses', 'acc_lei', 'acc_surfboard'], 20),
    ('c_scholar', 'Học giả uyên bác', 120, ARRAY['bg_library', 'acc_grad_cap', 'acc_round_glasses', 'acc_book'], 30),
    ('c_fairy', 'Khu rừng cổ tích', 150, ARRAY['acc_flower', 'acc_butterfly_wings', 'buddy_butterfly', 'fx_fireflies'], 40),
    ('c_vietnam', 'Việt Nam mến yêu', 170, ARRAY['bg_rice', 'pet_nghe', 'acc_straw_hat', 'acc_star_lantern'], 50),
    ('c_winter', 'Mùa đông ấm áp', 230, ARRAY['bg_snow', 'pet_pingo', 'acc_beanie', 'acc_scarf', 'fx_snow'], 60),
    ('c_magic', 'Học viện phép thuật', 260, ARRAY['pet_owl', 'acc_wizard', 'acc_wand', 'fx_magic'], 70),
    ('c_royal', 'Hoàng gia', 310, ARRAY['bg_castle', 'acc_crown', 'acc_cape', 'acc_medal'], 80)
) AS v(id, title, coins, items, sort_order);

CREATE OR REPLACE FUNCTION private.quest_time_zone(p_user UUID)
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT COALESCE((SELECT NULLIF(settings.time_zone, '') FROM public.user_settings AS settings
                     WHERE settings.user_id = p_user), 'Asia/Ho_Chi_Minh');
$function$;

CREATE OR REPLACE FUNCTION private.quest_period_start(p_board TEXT, p_today DATE)
RETURNS DATE
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
    SELECT CASE p_board
        WHEN 'daily' THEN p_today
        WHEN 'weekly' THEN p_today - (EXTRACT(ISODOW FROM p_today)::INTEGER - 1)
        ELSE DATE '2000-01-01' END;
$function$;

-- Pools step by one each period from a personal offset, so a pool never offers
-- the same quest twice in a row and two friends usually see different ones.
CREATE OR REPLACE FUNCTION private.offered_quests(p_user UUID, p_today DATE)
RETURNS SETOF private.quests
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    WITH numbered AS (
        SELECT quest.id,
            row_number() OVER pool - 1 AS place,
            count(*) OVER (PARTITION BY quest.board, quest.pool) AS pool_size
        FROM private.quests AS quest WHERE quest.is_active
        WINDOW pool AS (PARTITION BY quest.board, quest.pool ORDER BY quest.id)
    )
    SELECT quest.* FROM private.quests AS quest
    JOIN numbered USING (id)
    WHERE quest.pool IS NULL OR numbered.place = (
        (private.quest_period_start(quest.board, p_today) - DATE '2000-01-03')
            / CASE quest.board WHEN 'weekly' THEN 7 ELSE 1 END
        + ('x' || substr(md5(p_user::TEXT || quest.pool), 1, 6))::BIT(24)::INTEGER
    ) % numbered.pool_size;
$function$;

-- Progress inside [p_from, p_until) local days.
CREATE OR REPLACE FUNCTION private.quest_progress(
    p_user UUID, p_quest private.quests, p_from DATE, p_until DATE, p_time_zone TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_start TIMESTAMPTZ := p_from::TIMESTAMP AT TIME ZONE p_time_zone;
    v_end TIMESTAMPTZ := p_until::TIMESTAMP AT TIME ZONE p_time_zone;
    v_result BIGINT;
BEGIN
    CASE
    WHEN p_quest.metric IN ('lessons', 'replays', 'words', 'early') THEN
        SELECT CASE p_quest.metric
            WHEN 'words' THEN COALESCE(sum(receipt.total_items), 0)
            WHEN 'replays' THEN count(*) FILTER (WHERE receipt.completion_ordinal = 2)
            WHEN 'early' THEN count(*) FILTER (WHERE receipt.completion_ordinal = 1
                AND EXTRACT(HOUR FROM receipt.accepted_at AT TIME ZONE p_time_zone) BETWEEN 4 AND 7)
            ELSE count(*) FILTER (WHERE receipt.completion_ordinal = 1) END
        INTO v_result
        FROM public.lesson_completion_receipts AS receipt
        WHERE receipt.user_id = p_user AND receipt.reward_status = 'awarded'
          AND receipt.mission_date >= p_from AND receipt.mission_date < p_until;
    WHEN p_quest.metric = 'lesson_days' THEN
        SELECT count(*) INTO v_result FROM public.lesson_streak_days AS day
        WHERE day.user_id = p_user
          AND day.mission_date >= p_from AND day.mission_date < p_until;
    WHEN p_quest.metric = 'best_streak' THEN
        SELECT COALESCE(max(run.days), 0) INTO v_result FROM (
            SELECT count(*) AS days FROM (
                SELECT day.mission_date
                    - row_number() OVER (ORDER BY day.mission_date)::INTEGER AS island
                FROM public.lesson_streak_days AS day WHERE day.user_id = p_user
            ) AS marked GROUP BY marked.island
        ) AS run;
    WHEN p_quest.metric = 'weekend' THEN
        SELECT count(*) INTO v_result FROM public.lesson_streak_days AS saturday
        JOIN public.lesson_streak_days AS sunday
          ON sunday.user_id = saturday.user_id
         AND sunday.mission_date = saturday.mission_date + 1
        WHERE saturday.user_id = p_user AND EXTRACT(ISODOW FROM saturday.mission_date) = 6;
    WHEN p_quest.metric = 'arena_matches' THEN
        SELECT count(*) INTO v_result FROM public.solo_arena_matches AS match
        WHERE match.host_user_id = p_user AND match.host_finished_at >= v_start
              AND match.host_finished_at < v_end
           OR match.guest_user_id = p_user AND match.guest_finished_at >= v_start
              AND match.guest_finished_at < v_end;
    WHEN p_quest.metric = 'arena_wins' THEN
        SELECT count(*) INTO v_result FROM public.solo_arena_matches AS match
        WHERE match.winner_id = p_user AND match.status = 'completed'
          AND match.finished_at >= v_start AND match.finished_at < v_end;
    WHEN p_quest.metric IN ('arena_correct', 'arena_fast') THEN
        -- The speed bonus is 50 points over 15 seconds, so 130 means 6 seconds.
        SELECT count(*) FILTER (WHERE p_quest.metric = 'arena_correct'
            OR turn.points / CASE WHEN turn.doubled THEN 2 ELSE 1 END >= 130)
        INTO v_result FROM private.arena_turns AS turn
        WHERE turn.user_id = p_user AND turn.is_correct
          AND turn.answered_at >= v_start AND turn.answered_at < v_end;
    WHEN p_quest.metric IN ('arena_best', 'arena_score') THEN
        SELECT COALESCE(max(CASE p_quest.metric WHEN 'arena_best'
            THEN played.correct ELSE played.score END), 0)
        INTO v_result FROM (
            SELECT count(*) FILTER (WHERE turn.is_correct) AS correct, sum(turn.points) AS score
            FROM private.arena_turns AS turn
            WHERE turn.user_id = p_user
              AND turn.answered_at >= v_start AND turn.answered_at < v_end
            GROUP BY turn.match_id
        ) AS played;
    WHEN p_quest.metric = 'arena_combo' THEN
        SELECT COALESCE(max(run.answers), 0) INTO v_result FROM (
            SELECT count(*) AS answers FROM (
                SELECT turn.match_id, turn.position - row_number() OVER (
                    PARTITION BY turn.match_id ORDER BY turn.position) AS island
                FROM private.arena_turns AS turn
                WHERE turn.user_id = p_user AND turn.is_correct
                  AND turn.answered_at >= v_start AND turn.answered_at < v_end
            ) AS marked GROUP BY marked.match_id, marked.island
        ) AS run;
    WHEN p_quest.metric IN ('scans', 'scan_words') THEN
        SELECT CASE p_quest.metric WHEN 'scans' THEN count(*)
            ELSE COALESCE(sum(scan.word_count), 0) END
        INTO v_result FROM public.ai_scan_requests AS scan
        WHERE scan.user_id = p_user AND scan.status = 'succeeded' AND scan.word_count > 0
          AND scan.completed_at >= v_start AND scan.completed_at < v_end;
    WHEN p_quest.metric IN ('items_owned', 'pets_owned') THEN
        SELECT count(*) FILTER (WHERE p_quest.metric = 'pets_owned' AND item.category = 'pet'
                OR p_quest.metric = 'items_owned' AND NOT item.is_reward)
            -- The starter pet has no inventory row.
            + CASE p_quest.metric WHEN 'pets_owned' THEN 1 ELSE 0 END
        INTO v_result FROM public.user_pet_inventory AS owned
        JOIN public.pet_items AS item ON item.id = owned.item_id
        WHERE owned.user_id = p_user AND owned.quantity > 0 AND item.slot IS NOT NULL;
    WHEN p_quest.metric = 'set_owned' THEN
        SELECT count(*) INTO v_result FROM public.user_pet_inventory AS owned
        WHERE owned.user_id = p_user AND owned.quantity > 0
          AND owned.item_id = ANY (p_quest.set_items);
    WHEN p_quest.metric = 'claimed' THEN
        SELECT count(*) INTO v_result FROM private.quest_claims AS claim
        JOIN private.quests AS quest ON quest.id = claim.quest_id
        WHERE claim.user_id = p_user AND claim.period_start = p_from
          AND quest.board = p_quest.board
          AND quest.chapter IS NOT DISTINCT FROM p_quest.chapter
          AND quest.metric <> 'claimed';
    END CASE;
    RETURN LEAST(v_result, p_quest.goal);
END;
$function$;

-- A chapter opens after the gift of the chapter before it was collected.
CREATE OR REPLACE FUNCTION private.quest_unlocked(p_user UUID, p_quest private.quests)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT COALESCE(p_quest.chapter, 1) = 1 OR EXISTS (
        SELECT 1 FROM private.quest_claims AS claim
        JOIN private.quests AS gift ON gift.id = claim.quest_id
        WHERE claim.user_id = p_user AND gift.chapter = p_quest.chapter - 1
          AND gift.metric = 'claimed');
$function$;

CREATE OR REPLACE FUNCTION private.quest_item_json(p_user UUID, p_item_id TEXT)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT jsonb_build_object(
        'id', item.id, 'name', item.item_name, 'description', item.description,
        'price', item.price, 'rarity', item.rarity, 'category', item.category,
        'slot', item.slot, 'effect', item.effect_code, 'max_quantity', item.max_quantity,
        'quantity', CASE WHEN item.is_starter THEN 1 ELSE COALESCE((
            SELECT owned.quantity FROM public.user_pet_inventory AS owned
            WHERE owned.user_id = p_user AND owned.item_id = item.id), 0) END)
    FROM public.pet_items AS item WHERE item.id = p_item_id;
$function$;

CREATE OR REPLACE FUNCTION public.get_quest_board()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_zone TEXT;
    v_today DATE;
    v_week DATE;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.users AS profile WHERE profile.id = v_user) THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;
    v_zone := private.quest_time_zone(v_user);
    v_today := (statement_timestamp() AT TIME ZONE v_zone)::DATE;
    v_week := private.quest_period_start('weekly', v_today);
    RETURN jsonb_build_object(
        'user_id', v_user,
        'day_ends_at', (v_today + 1)::TIMESTAMP AT TIME ZONE v_zone,
        'week_ends_at', (v_week + 7)::TIMESTAMP AT TIME ZONE v_zone,
        'quests', (
            SELECT jsonb_agg(jsonb_build_object(
                'id', offer.id, 'board', offer.board, 'chapter', offer.chapter,
                'metric', offer.metric, 'title', offer.title, 'detail', offer.detail,
                'goal', offer.goal, 'coins', offer.coins, 'period', offer.period,
                'unlocked', offer.unlocked, 'claimed', offer.claimed,
                'progress', CASE WHEN offer.claimed THEN offer.goal
                    WHEN NOT offer.unlocked THEN 0
                    ELSE private.quest_progress(v_user, offer.quest, offer.period,
                        CASE offer.board WHEN 'daily' THEN v_today + 1
                            WHEN 'weekly' THEN v_week + 7
                            -- Far enough for every time zone, past any real event.
                            ELSE v_today + 2 END, v_zone) END,
                'reward', private.quest_item_json(v_user, offer.reward_item_id),
                'items', (SELECT jsonb_agg(private.quest_item_json(v_user, piece.id)
                                           ORDER BY piece.place)
                          FROM unnest(offer.set_items) WITH ORDINALITY AS piece(id, place))
            ) ORDER BY array_position(
                    ARRAY['daily', 'weekly', 'journey', 'achievement', 'collection'], offer.board),
                offer.chapter, offer.sort_order)
            FROM (
                SELECT quest.*, quest, private.quest_period_start(quest.board, v_today) AS period,
                    private.quest_unlocked(v_user, quest) AS unlocked,
                    EXISTS (SELECT 1 FROM private.quest_claims AS claim
                        WHERE claim.user_id = v_user AND claim.quest_id = quest.id
                          AND claim.period_start = private.quest_period_start(quest.board, v_today)
                    ) AS claimed
                FROM private.offered_quests(v_user, v_today) AS quest
            ) AS offer
        )
    );
END;
$function$;

-- Idempotent: the claim row is the receipt, so a repeated tap pays once.
CREATE OR REPLACE FUNCTION public.claim_quest(p_quest_id TEXT, p_period DATE)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_zone TEXT;
    v_today DATE;
    v_quest private.quests%ROWTYPE;
    v_until DATE;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    -- The same lock as every wallet operation of this owner.
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF EXISTS (SELECT 1 FROM private.quest_claims AS claim
               WHERE claim.user_id = v_user AND claim.quest_id = p_quest_id
                 AND claim.period_start = p_period) THEN
        RETURN public.get_quest_board();
    END IF;

    v_zone := private.quest_time_zone(v_user);
    v_today := (statement_timestamp() AT TIME ZONE v_zone)::DATE;
    SELECT quest.* INTO v_quest FROM private.offered_quests(v_user, v_today) AS quest
    WHERE quest.id = p_quest_id;
    IF NOT FOUND
       OR private.quest_period_start(v_quest.board, v_today) IS DISTINCT FROM p_period THEN
        RAISE EXCEPTION 'quest_expired' USING ERRCODE = 'P0001';
    END IF;
    IF NOT private.quest_unlocked(v_user, v_quest) THEN
        RAISE EXCEPTION 'quest_locked' USING ERRCODE = 'P0001';
    END IF;
    v_until := CASE v_quest.board WHEN 'daily' THEN v_today + 1
        WHEN 'weekly' THEN p_period + 7 ELSE v_today + 2 END;
    IF private.quest_progress(v_user, v_quest, p_period, v_until, v_zone) < v_quest.goal THEN
        RAISE EXCEPTION 'quest_not_ready' USING ERRCODE = 'P0001';
    END IF;

    INSERT INTO private.quest_claims (user_id, quest_id, period_start)
    VALUES (v_user, v_quest.id, p_period);
    IF v_quest.coins > 0 THEN
        PERFORM private.apply_coin_event(v_user, v_quest.coins, 'quest_reward',
            'quest:' || v_quest.id || ':' || p_period, 'Nhiệm vụ: ' || v_quest.title);
    END IF;
    IF v_quest.reward_item_id IS NOT NULL THEN
        INSERT INTO public.user_pet_inventory AS owned (user_id, item_id, slot, quantity, is_equipped)
        SELECT v_user, item.id, item.slot, 1, FALSE
        FROM public.pet_items AS item WHERE item.id = v_quest.reward_item_id
        ON CONFLICT (user_id, item_id) DO UPDATE
        SET quantity = LEAST(owned.quantity + 1, (SELECT item.max_quantity
            FROM public.pet_items AS item WHERE item.id = owned.item_id));
    END IF;
    RETURN public.get_quest_board();
END;
$function$;

REVOKE ALL ON FUNCTION
    private.shop_deals(DATE), private.shop_day(),
    private.quest_time_zone(UUID), private.quest_period_start(TEXT, DATE),
    private.offered_quests(UUID, DATE),
    private.quest_progress(UUID, private.quests, DATE, DATE, TEXT),
    private.quest_unlocked(UUID, private.quests), private.quest_item_json(UUID, TEXT),
    public.get_shop_state(), public.purchase_shop_item(UUID, TEXT, INTEGER, INTEGER),
    public.get_quest_board(), public.claim_quest(TEXT, DATE)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.get_shop_state(), public.purchase_shop_item(UUID, TEXT, INTEGER, INTEGER),
    public.get_quest_board(), public.claim_quest(TEXT, DATE)
TO authenticated;
