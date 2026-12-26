-- Learning map themes: one more shop shelf, always exactly one equipped.
-- Builds on 20261224100000; no wallet or quest rule changes.

ALTER TABLE public.pet_items
    DROP CONSTRAINT pet_items_slot_check,
    ADD CONSTRAINT pet_items_slot_check CHECK (
        slot IS NULL OR slot IN ('pet', 'head', 'face', 'neck', 'back', 'hand',
                                 'companion', 'effect', 'background', 'map')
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
                WHEN 'map' THEN slot = 'map' AND effect_code IS NULL
                WHEN 'skill' THEN slot IS NULL AND effect_code IS NOT NULL
                ELSE FALSE
            END
        )
    );

INSERT INTO public.pet_items (
    id, item_name, price, rarity, category, slot, description, sort_order,
    is_starter, is_reward, is_active
)
SELECT v.id, v.item_name, v.price, v.rarity, v.category, v.slot, v.description,
       v.sort_order, v.id = 'map_forest', v.price = 0 AND v.id <> 'map_forest', TRUE
FROM (VALUES
    ('map_forest', 'Rừng xanh', 0, 'common', 'map', 'map', 'Lối mòn qua rừng thông, bên hồ vịt bơi.', 401),
    ('map_desert', 'Sa mạc cổ đại', 350, 'common', 'map', 'map', 'Kim tự tháp, lạc đà và ốc đảo giữa cát vàng.', 402),
    ('map_island', 'Quần đảo kho báu', 500, 'rare', 'map', 'map', 'Giong buồm qua từng hòn đảo, cá voi phun nước chào bạn.', 403),
    ('map_snow', 'Thung lũng tuyết', 550, 'rare', 'map', 'map', 'Người tuyết, lều băng và ngôi nhà ấm ánh đèn.', 404),
    ('map_vietnam', 'Quê hương Việt Nam', 650, 'rare', 'map', 'map', 'Ruộng bậc thang, đầm sen, thuyền nan và cánh diều.', 405),
    ('map_candy', 'Vương quốc kẹo', 700, 'rare', 'map', 'map', 'Đường sô cô la chạy giữa rừng kẹo mút.', 406),
    ('map_dino', 'Xứ sở khủng long', 850, 'epic', 'map', 'map', 'Núi lửa khói nghi ngút, khủng long cổ dài gật gù.', 407),
    ('map_ocean', 'Lòng biển sâu', 900, 'epic', 'map', 'map', 'Tàu ngầm, sứa phát sáng và rặng san hô.', 408),
    ('map_lantern', 'Đêm hội hoa đăng', 1100, 'epic', 'map', 'map', 'Đèn trời bay lên trên dòng sông hoa đăng.', 409),
    ('map_space', 'Du hành vũ trụ', 1500, 'legendary', 'map', 'map', 'Tên lửa, đĩa bay và những hành tinh có vành đai.', 410),
    ('map_park', 'Công viên kỳ diệu', 0, 'epic', 'map', 'map', 'Vòng quay khổng lồ dành cho người thắng nhiều trận đấu.', 411),
    ('map_sky', 'Vương quốc trên mây', 0, 'legendary', 'map', 'map', 'Khinh khí cầu và lâu đài mây cho người học bền bỉ.', 412)
) AS v(id, item_name, price, rarity, category, slot, description, sort_order);

CREATE OR REPLACE FUNCTION private.equipped_loadout(p_user_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT jsonb_build_object('pet', 'pet_capy', 'background', 'bg_meadow', 'map', 'map_forest')
        || COALESCE(jsonb_object_agg(owned.slot, owned.item_id), '{}'::JSONB)
    FROM public.user_pet_inventory AS owned
    WHERE owned.user_id = p_user_id AND owned.is_equipped AND owned.slot IS NOT NULL;
$function$;

-- Still four deals a day: maps share the scenery place with backgrounds.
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
                WHEN item.category IN ('background', 'map') THEN 2
                WHEN item.slot IN ('head', 'face', 'neck') THEN 3
                ELSE 4 END
            ORDER BY md5(p_day::TEXT || item.id), item.id) AS position
        FROM public.pet_items AS item
        WHERE item.is_active AND NOT item.is_starter AND NOT item.is_reward
          AND item.category <> 'skill' AND item.price >= 90
    ) AS ranked
    WHERE ranked.position = 1;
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

REVOKE ALL ON FUNCTION private.equipped_loadout(UUID), private.shop_deals(DATE),
    public.equip_shop_item(TEXT, BOOLEAN)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.equip_shop_item(TEXT, BOOLEAN) TO authenticated;

INSERT INTO private.quests
    (id, board, metric, goal, title, detail, coins, reward_item_id, set_items, sort_order)
VALUES
    ('a_park', 'achievement', 'arena_wins', 15, 'Vé vào công viên', 'Thắng 15 trận đấu.', 0, 'map_park', NULL, 55),
    ('a_sky', 'achievement', 'lesson_days', 30, 'Ba mươi ngày du hành', 'Học đúng ngày 30 ngày.', 0, 'map_sky', NULL, 65),
    ('c_pirate', 'collection', 'set_owned', 3, 'Truy tìm kho báu', 'Sở hữu đủ 3 món trong bộ.', 120, NULL,
        ARRAY['map_island', 'acc_pirate', 'buddy_chick'], 90),
    ('c_deep', 'collection', 'set_owned', 4, 'Thám hiểm đại dương', 'Sở hữu đủ 4 món trong bộ.', 270, NULL,
        ARRAY['map_ocean', 'pet_axo', 'acc_goggles', 'fx_bubbles'], 100),
    ('c_astro', 'collection', 'set_owned', 3, 'Phi hành gia nhí', 'Sở hữu đủ 3 món trong bộ.', 250, NULL,
        ARRAY['map_space', 'buddy_robot', 'acc_headphones'], 110);
