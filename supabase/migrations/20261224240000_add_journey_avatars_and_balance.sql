-- Portraits to earn on a longer journey, pictures only for pets one owns, and a
-- weekly taper that keeps extra coins from outgrowing the shop.
-- Nothing already paid, bought or claimed changes.

-- ── Portraits ───────────────────────────────────────────────────────────────
ALTER TABLE public.pet_items
    DROP CONSTRAINT pet_items_slot_check,
    DROP CONSTRAINT pet_items_active_shape,
    ADD CONSTRAINT pet_items_slot_check CHECK (slot IS NULL OR slot IN (
        'pet', 'head', 'face', 'neck', 'back', 'hand', 'companion', 'effect',
        'background', 'map', 'avatar')),
    ADD CONSTRAINT pet_items_active_shape CHECK (NOT is_active OR (
        rarity IN ('common', 'rare', 'epic', 'legendary')
        AND NOT (is_reward AND is_starter)
        AND CASE category
            WHEN 'pet' THEN slot = 'pet' AND effect_code IS NULL
            WHEN 'accessory' THEN slot IN ('head', 'face', 'neck', 'back', 'hand')
                AND effect_code IS NULL
            WHEN 'companion' THEN slot = 'companion' AND effect_code IS NULL
            WHEN 'effect' THEN slot = 'effect' AND effect_code IS NULL
            WHEN 'background' THEN slot = 'background' AND effect_code IS NULL
            WHEN 'map' THEN slot = 'map' AND effect_code IS NULL
            WHEN 'skill' THEN slot IS NULL AND effect_code IS NOT NULL
            -- Earned only: a portrait can never be sold.
            WHEN 'avatar' THEN slot = 'avatar' AND effect_code IS NULL
                AND is_reward AND price = 0
            ELSE FALSE END));

INSERT INTO public.pet_items
    (id, item_name, description, price, rarity, category, slot, is_reward, is_active, sort_order)
VALUES
    ('avt_sprout', 'Capy Mầm Non', 'Chiếc lá đầu tiên của hành trình.', 0, 'common', 'avatar', 'avatar', TRUE, TRUE, 1010),
    ('avt_chef', 'Miu Đầu Bếp', 'Món ngon là món được nấu lại nhiều lần.', 0, 'common', 'avatar', 'avatar', TRUE, TRUE, 1020),
    ('avt_rain', 'Ếch Áo Mưa', 'Mưa hay nắng cũng không nghỉ học.', 0, 'rare', 'avatar', 'avatar', TRUE, TRUE, 1030),
    ('avt_detective', 'Cáo Thám Tử', 'Không từ nào trốn được chiếc kính lúp này.', 0, 'rare', 'avatar', 'avatar', TRUE, TRUE, 1040),
    ('avt_pirate', 'Shibo Hải Tặc', 'Kho báu thuộc về người nhanh tay.', 0, 'rare', 'avatar', 'avatar', TRUE, TRUE, 1050),
    ('avt_ninja', 'Gấu Trúc Ninja', 'Mười câu, mười lần trúng đích.', 0, 'epic', 'avatar', 'avatar', TRUE, TRUE, 1060),
    ('avt_wizard', 'Cú Phù Thủy', 'Sáu mươi ngày luyện một câu thần chú.', 0, 'epic', 'avatar', 'avatar', TRUE, TRUE, 1070),
    ('avt_idol', 'Thỏ Idol', 'Ngôi sao của sân khấu ngàn sao.', 0, 'epic', 'avatar', 'avatar', TRUE, TRUE, 1080),
    ('avt_astronaut', 'Cánh Cụt Phi Hành Gia', 'Trả lời nhanh như ánh sáng.', 0, 'epic', 'avatar', 'avatar', TRUE, TRUE, 1090),
    ('avt_angel', 'Kỳ Lân Thiên Thần', 'Chỉ hạ cánh ở trạm không gian xa nhất.', 0, 'legendary', 'avatar', 'avatar', TRUE, TRUE, 1100),
    ('avt_dragonking', 'Rồng Con Đế Vương', 'Thức dậy khi ngọn lửa cháy đủ trăm ngày.', 0, 'legendary', 'avatar', 'avatar', TRUE, TRUE, 1110),
    ('avt_rainbow', 'Deery Cầu Vồng', 'Phần thưởng cuối cùng của cả hành trình.', 0, 'legendary', 'avatar', 'avatar', TRUE, TRUE, 1120);

-- ── Journey: how hard a stop is, and the portrait it gives ──────────────────
ALTER TABLE private.quests
    ADD COLUMN difficulty SMALLINT NOT NULL DEFAULT 1 CHECK (difficulty BETWEEN 1 AND 4),
    ADD COLUMN avatar_id TEXT REFERENCES public.pet_items(id);
CREATE INDEX idx_quests_avatar ON private.quests(avatar_id);
COMMENT ON COLUMN private.quests.avatar_id IS
    'A portrait given besides coins and item. On a journey stop it marks a side challenge: the gift of the chapter never waits for it.';

UPDATE private.quests AS quest SET difficulty = level.difficulty
FROM (VALUES
    ('j2_words', 2), ('j2_streak', 2), ('j2_correct', 2), ('j2_gift', 2),
    ('j3_wins', 2), ('j3_combo', 3), ('j3_score', 3), ('j3_gift', 3),
    ('j4_scans', 2), ('j4_found', 3), ('j4_words', 3), ('j4_gift', 3),
    ('j5_streak', 3), ('j5_correct', 3), ('j5_items', 3), ('j5_gift', 4),
    ('j6_streak', 4), ('j6_words', 4), ('j6_wins', 4), ('j6_gift', 4)
) AS level(id, difficulty) WHERE quest.id = level.id;
-- A skill to try right where it is useful.
UPDATE private.quests SET reward_item_id = 'skill_fifty' WHERE id = 'j1_match';
UPDATE private.quests SET reward_item_id = 'skill_time' WHERE id = 'j2_correct';
UPDATE private.quests SET reward_item_id = 'skill_shield' WHERE id = 'j3_combo';
UPDATE private.quests SET avatar_id = 'avt_sprout' WHERE id = 'j1_gift';

-- Gifts of older chapters keep their goal, so a gift that is ready stays ready.
INSERT INTO private.quests
    (id, board, chapter, metric, goal, title, detail, coins, reward_item_id, avatar_id, difficulty, sort_order)
VALUES
    ('j1_replay', 'journey', 1, 'replays', 3, 'Nấu lại món ngon', 'Chơi lại 3 bài học.', 20, NULL, 'avt_chef', 2, 45),
    ('j2_days', 'journey', 2, 'lesson_days', 10, 'Mưa nắng vẫn học', 'Học đúng ngày 10 ngày.', 40, NULL, 'avt_rain', 3, 35),
    ('j3_fast', 'journey', 3, 'arena_fast', 60, 'Nhanh tay đoạt báu', 'Trả lời đúng 60 câu, mỗi câu trong 6 giây.', 40, NULL, 'avt_pirate', 3, 35),
    ('j4_case', 'journey', 4, 'scans', 40, 'Vụ án bốn mươi bức ảnh', 'Quét 40 bức ảnh.', 40, NULL, 'avt_detective', 3, 35),
    ('j5_combo', 'journey', 5, 'arena_combo', 10, 'Mười nhát không trượt', 'Trả lời đúng 10 câu liên tiếp trong một trận.', 60, NULL, 'avt_ninja', 4, 35),
    ('j6_days', 'journey', 6, 'lesson_days', 60, 'Sáu mươi trang bùa chú', 'Học đúng ngày 60 ngày.', 80, NULL, 'avt_wizard', 4, 35),

    ('j7_replays', 'journey', 7, 'replays', 30, 'Tập đi tập lại', 'Chơi lại 30 bài học.', 60, NULL, NULL, 3, 10),
    ('j7_correct', 'journey', 7, 'arena_correct', 800, 'Tám trăm tràng pháo tay', 'Trả lời đúng 800 câu trong đấu trường.', 80, NULL, NULL, 4, 20),
    ('j7_days', 'journey', 7, 'lesson_days', 90, 'Lịch diễn kín chỗ', 'Học đúng ngày 90 ngày.', 80, NULL, NULL, 4, 30),
    ('j7_gift', 'journey', 7, 'claimed', 3, 'Sân khấu ngàn sao', '', 0, 'skill_double', 'avt_idol', 4, 40),
    ('j8_words', 'journey', 8, 'words', 2000, 'Nhiên liệu từ vựng', 'Ôn 2000 từ trong bài học.', 100, NULL, NULL, 4, 10),
    ('j8_wins', 'journey', 8, 'arena_wins', 60, 'Vượt mưa sao băng', 'Thắng 60 trận đấu.', 100, NULL, NULL, 4, 20),
    ('j8_found', 'journey', 8, 'scan_words', 400, 'Bản đồ các vì sao', 'Tìm ra 400 từ từ ảnh quét.', 80, NULL, NULL, 4, 30),
    ('j8_fast', 'journey', 8, 'arena_fast', 400, 'Tốc độ ánh sáng', 'Trả lời đúng 400 câu, mỗi câu trong 6 giây.', 80, NULL, 'avt_astronaut', 4, 35),
    ('j8_gift', 'journey', 8, 'claimed', 3, 'Trạm không gian', '', 0, 'skill_shield', 'avt_angel', 4, 40),
    ('j9_days', 'journey', 9, 'lesson_days', 200, 'Hai trăm bậc cầu vồng', 'Học đúng ngày 200 ngày.', 100, NULL, NULL, 4, 10),
    ('j9_words', 'journey', 9, 'words', 5000, 'Kho báu năm nghìn từ', 'Ôn 5000 từ trong bài học.', 100, NULL, NULL, 4, 20),
    ('j9_correct', 'journey', 9, 'arena_correct', 3000, 'Ba nghìn viên ngọc', 'Trả lời đúng 3000 câu trong đấu trường.', 100, NULL, NULL, 4, 30),
    ('j9_streak', 'journey', 9, 'best_streak', 100, 'Lửa rồng trăm ngày', 'Giữ chuỗi bài học 100 ngày.', 100, NULL, 'avt_dragonking', 4, 35),
    ('j9_gift', 'journey', 9, 'claimed', 3, 'Cung điện cầu vồng', '', 0, 'skill_double', 'avt_rainbow', 4, 40);
UPDATE private.quests SET detail = 'Nhận thưởng ' || goal || ' chặng bất kỳ trong chương.'
WHERE board = 'journey' AND metric = 'claimed';

-- Whoever already opened the gift of chapter one gets its new portrait too.
INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity)
SELECT claim.user_id, 'avt_sprout', 'avatar', 1
FROM private.quest_claims AS claim WHERE claim.quest_id = 'j1_gift'
ON CONFLICT (user_id, item_id) DO NOTHING;

-- ── Weekly taper ────────────────────────────────────────────────────────────
-- Extra coins are the ones that come back every day or week besides lessons:
-- daily and weekly quests, the word hunt, eggs of a shared pet, class prizes.
CREATE INDEX idx_coin_ledger_extra ON public.coin_ledger(user_id, created_at)
WHERE kind IN ('quest_reward', 'social_reward');

CREATE FUNCTION private.weekly_extra_coins(p_user UUID)
RETURNS INTEGER
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT COALESCE(sum(event.amount), 0)::INTEGER FROM public.coin_ledger AS event
    WHERE event.user_id = p_user AND event.kind IN ('quest_reward', 'social_reward')
      AND event.created_at >= private.quest_period_start('weekly', private.shop_day())::TIMESTAMP
          AT TIME ZONE 'Asia/Ho_Chi_Minh'
      AND CASE event.kind WHEN 'quest_reward' THEN EXISTS (
              SELECT 1 FROM private.quests AS quest
              WHERE quest.id = split_part(event.source_key, ':', 2)
                AND quest.board IN ('daily', 'weekly'))
          ELSE split_part(event.source_key, ':', 1) IN ('hunt', 'duo-gold', 'class-week') END;
$function$;

-- Percent paid for the next daily or weekly quest. Learning five days a week
-- with its quests stays under 250; items in a chest are never reduced.
CREATE FUNCTION private.extra_coin_rate(p_earned INTEGER)
RETURNS INTEGER
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
    SELECT CASE WHEN p_earned < 250 THEN 100 WHEN p_earned < 400 THEN 50 ELSE 25 END;
$function$;

CREATE FUNCTION private.quest_coins(p_board TEXT, p_coins INTEGER, p_rate INTEGER)
RETURNS INTEGER
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $function$
    SELECT CASE WHEN p_board IN ('daily', 'weekly') THEN (p_coins * p_rate + 99) / 100
        ELSE p_coins END;
$function$;

-- A second account must not be a pump: three decided stakes a week per pair.
CREATE FUNCTION private.limit_pair_stakes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF (SELECT count(*) FROM public.solo_arena_matches AS match
        WHERE match.bet_amount > 0 AND match.winner_id IS NOT NULL
          AND match.created_at > statement_timestamp() - INTERVAL '7 days'
          AND (match.host_user_id = NEW.host_user_id AND match.guest_user_id = NEW.guest_user_id
            OR match.host_user_id = NEW.guest_user_id AND match.guest_user_id = NEW.host_user_id)
    ) >= 3 THEN
        RAISE EXCEPTION 'stake_pair_limit' USING ERRCODE = 'P0001';
    END IF;
    RETURN NEW;
END;
$function$;
CREATE TRIGGER limit_pair_stakes BEFORE INSERT ON public.solo_arena_matches
FOR EACH ROW WHEN (NEW.bet_amount > 0) EXECUTE FUNCTION private.limit_pair_stakes();

-- ── Quest board and claims ──────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.get_quest_board()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_zone TEXT;
    v_today DATE;
    v_week DATE;
    v_extra INTEGER;
    v_rate INTEGER;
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
    v_extra := private.weekly_extra_coins(v_user);
    v_rate := private.extra_coin_rate(v_extra);
    RETURN jsonb_build_object(
        'user_id', v_user,
        'extra', jsonb_build_object('earned', v_extra, 'rate', v_rate),
        'day_ends_at', (v_today + 1)::TIMESTAMP AT TIME ZONE v_zone,
        'week_ends_at', (v_week + 7)::TIMESTAMP AT TIME ZONE v_zone,
        'quests', (
            SELECT jsonb_agg(jsonb_build_object(
                'id', offer.id, 'board', offer.board, 'chapter', offer.chapter,
                'metric', offer.metric, 'title', offer.title, 'detail', offer.detail,
                'goal', offer.goal, 'difficulty', offer.difficulty,
                -- What a claim pays right now, so the shown and the paid amount agree.
                'coins', private.quest_coins(offer.board, offer.coins,
                    CASE WHEN offer.claimed THEN 100 ELSE v_rate END),
                'period', offer.period,
                'unlocked', offer.unlocked, 'claimed', offer.claimed,
                'progress', CASE WHEN offer.claimed THEN offer.goal
                    WHEN NOT offer.unlocked THEN 0
                    ELSE private.quest_progress(v_user, offer.quest, offer.period,
                        CASE offer.board WHEN 'daily' THEN v_today + 1
                            WHEN 'weekly' THEN v_week + 7
                            -- Far enough for every time zone, past any real event.
                            ELSE v_today + 2 END, v_zone) END,
                'reward', private.quest_item_json(v_user, offer.reward_item_id),
                -- Its own key: an older app would not know the category in 'reward'.
                'avatar', private.quest_item_json(v_user, offer.avatar_id),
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

CREATE OR REPLACE FUNCTION public.claim_quest(p_quest_id text, p_period date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_zone TEXT;
    v_today DATE;
    v_quest private.quests%ROWTYPE;
    v_until DATE;
    v_coins INTEGER;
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
    v_coins := private.quest_coins(v_quest.board, v_quest.coins,
        private.extra_coin_rate(private.weekly_extra_coins(v_user)));
    IF v_coins > 0 THEN
        PERFORM private.apply_coin_event(v_user, v_coins, 'quest_reward',
            'quest:' || v_quest.id || ':' || p_period, 'Nhiệm vụ: ' || v_quest.title);
    END IF;
    INSERT INTO public.user_pet_inventory AS owned (user_id, item_id, slot, quantity, is_equipped)
    SELECT v_user, item.id, item.slot, 1, FALSE
    FROM public.pet_items AS item WHERE item.id IN (v_quest.reward_item_id, v_quest.avatar_id)
    ON CONFLICT (user_id, item_id) DO UPDATE
    SET quantity = LEAST(owned.quantity + 1, (SELECT item.max_quantity
        FROM public.pet_items AS item WHERE item.id = owned.item_id));
    RETURN public.get_quest_board();
END;
$function$;

-- ── Shop: portraits stay out of the catalog and the wardrobe ────────────────
CREATE OR REPLACE FUNCTION public.get_shop_state()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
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
            -- Portraits are not wardrobe items, and an older app does not know them.
            WHERE item.category <> 'avatar'
              AND (item.is_active OR COALESCE(owned.quantity, 0) > 0 AND item.slot IS NOT NULL)
        ), '[]'::JSONB)
    );
END;
$function$;

CREATE OR REPLACE FUNCTION public.equip_shop_item(p_item_id text, p_equipped boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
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
    IF NOT FOUND OR v_item.slot IS NULL OR v_item.slot = 'avatar' OR p_equipped IS NULL THEN
        RAISE EXCEPTION 'item_not_equippable' USING ERRCODE = '22023';
    END IF;
    IF NOT p_equipped AND v_item.slot IN ('pet', 'background', 'map') THEN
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
    -- A starter needs no row: an empty pet, background or map slot already means it.
    IF p_equipped AND NOT v_item.is_starter THEN
        UPDATE public.user_pet_inventory SET is_equipped = TRUE, slot = v_item.slot
        WHERE user_id = v_user AND item_id = p_item_id;
    END IF;
    RETURN public.get_shop_state();
END;
$function$;

-- ── Profile picture ─────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.set_my_avatar(p_pet_id TEXT DEFAULT NULL)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := private.require_user();
    v_item public.pet_items%ROWTYPE;
    v_avatar TEXT;
BEGIN
    IF p_pet_id IS NULL THEN
        SELECT private.provider_avatar(account.raw_user_meta_data) INTO v_avatar
        FROM auth.users AS account WHERE account.id = v_user;
    ELSE
        SELECT item.* INTO v_item FROM public.pet_items AS item
        WHERE item.id = p_pet_id AND item.slot IN ('pet', 'avatar') AND item.is_active;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'item_unavailable' USING ERRCODE = '22023';
        END IF;
        IF NOT v_item.is_starter AND NOT EXISTS (
            SELECT 1 FROM public.user_pet_inventory AS owned
            WHERE owned.user_id = v_user AND owned.item_id = p_pet_id AND owned.quantity > 0
        ) THEN
            RAISE EXCEPTION 'avatar_locked' USING ERRCODE = 'P0001';
        END IF;
        v_avatar := 'pet:' || p_pet_id;
    END IF;
    UPDATE public.users SET avatar_url = COALESCE(v_avatar, ''), updated_at = statement_timestamp()
    WHERE id = v_user;
    RETURN COALESCE(v_avatar, '');
END;
$function$;

-- Every picture one can have, with the way to get it.
CREATE FUNCTION public.get_my_avatars()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    RETURN (
        SELECT jsonb_agg(jsonb_build_object(
                'id', item.id, 'name', item.item_name, 'rarity', item.rarity,
                'owned', item.is_starter OR COALESCE(owned.quantity, 0) > 0,
                'source', way.source
            ) || CASE way.source WHEN 'shop' THEN
                jsonb_build_object('price', COALESCE(deal.deal_price, item.price))
                ELSE '{}'::JSONB END
            ORDER BY item.sort_order, item.id)
        FROM public.pet_items AS item
        LEFT JOIN public.user_pet_inventory AS owned
          ON owned.item_id = item.id AND owned.user_id = v_user
        LEFT JOIN private.shop_deals(private.shop_day()) AS deal ON deal.item_id = item.id
        CROSS JOIN LATERAL (SELECT CASE
            WHEN item.is_starter THEN 'starter'
            WHEN NOT item.is_reward THEN 'shop'
            WHEN EXISTS (SELECT 1 FROM private.quests AS quest
                WHERE quest.is_active AND item.id IN (quest.reward_item_id, quest.avatar_id))
                THEN 'journey'
            ELSE 'gift' END AS source) AS way
        WHERE item.is_active AND item.slot IN ('pet', 'avatar')
    );
END;
$function$;

REVOKE ALL ON FUNCTION
    private.weekly_extra_coins(UUID), private.extra_coin_rate(INTEGER),
    private.quest_coins(TEXT, INTEGER, INTEGER), private.limit_pair_stakes(),
    public.get_my_avatars()
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_avatars() TO authenticated;
