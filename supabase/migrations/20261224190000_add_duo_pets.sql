-- A pet raised by two friends. It grows only on days when both finished a
-- lesson, so growth is counted from public.lesson_streak_days and can never be
-- written by a client. When one of them misses a day the pet sulks.
-- It starts as an egg. After three shared days both hit it, the server draws
-- who is inside, and from then on the pet may lay gold on shared days. Eggs
-- come only from studying: nothing here can be bought, with money or coins.

CREATE TABLE private.duo_pets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    inviter_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    partner_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    -- Unknown until the egg is open.
    pet_id TEXT REFERENCES public.pet_items(id),
    name TEXT NOT NULL CHECK (name ~ '^[[:alnum:]]([[:alnum:] ]{0,14}[[:alnum:]])?$'),
    status TEXT NOT NULL DEFAULT 'invited' CHECK (status IN ('invited', 'active', 'ended')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    started_day DATE,
    ended_at TIMESTAMPTZ,
    inviter_hit_at TIMESTAMPTZ,
    partner_hit_at TIMESTAMPTZ,
    hatched_day DATE,
    CHECK ((pet_id IS NULL) = (hatched_day IS NULL)),
    CHECK (inviter_id <> partner_id),
    CHECK ((status = 'active') <= (started_day IS NOT NULL))
);
CREATE INDEX duo_pets_inviter_idx ON private.duo_pets (inviter_id, status);
CREATE INDEX duo_pets_partner_idx ON private.duo_pets (partner_id, status);

-- The primary key is the rule: one shared pet per person at a time.
CREATE TABLE private.duo_members (
    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    duo_id UUID NOT NULL REFERENCES private.duo_pets(id) ON DELETE CASCADE
);
CREATE INDEX duo_members_duo_idx ON private.duo_members (duo_id);

-- One draw per shared day; each person collects their own share.
CREATE TABLE private.duo_gold (
    duo_id UUID NOT NULL REFERENCES private.duo_pets(id) ON DELETE CASCADE,
    day DATE NOT NULL,
    laid BOOLEAN NOT NULL,
    PRIMARY KEY (duo_id, day)
);

-- At most one reminder per person per day from every shared feature together.
CREATE TABLE private.social_nudges (
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    day DATE NOT NULL,
    PRIMARY KEY (user_id, day)
);

ALTER TABLE private.duo_pets ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.duo_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.duo_gold ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.social_nudges ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.duo_pets, private.duo_members, private.duo_gold, private.social_nudges
    FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.send_social_nudge(
    p_user_id UUID, p_type TEXT, p_title TEXT, p_body TEXT, p_route TEXT, p_source_key TEXT
) RETURNS BOOLEAN LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    INSERT INTO private.social_nudges (user_id, day)
    VALUES (p_user_id, private.shop_day()) ON CONFLICT DO NOTHING;
    IF NOT FOUND THEN RETURN FALSE; END IF;
    DELETE FROM private.social_nudges AS old
    WHERE old.user_id = p_user_id AND old.day < private.shop_day() - 30;
    PERFORM private.notify_user(p_user_id, p_type, p_title, p_body, p_route, p_source_key);
    RETURN TRUE;
END;
$$;

CREATE FUNCTION private.are_friends(p_a UUID, p_b UUID)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT count(*) = 2 FROM public.friends AS friend
    WHERE friend.status = 'accepted' AND (
        (friend.user_id = p_a AND friend.friend_id = p_b)
        OR (friend.user_id = p_b AND friend.friend_id = p_a)
    );
$$;

-- Days on which both finished a lesson since the pet arrived.
CREATE FUNCTION private.duo_days(p_duo private.duo_pets)
RETURNS SETOF DATE LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT mine.mission_date
    FROM public.lesson_streak_days AS mine
    JOIN public.lesson_streak_days AS theirs
        ON theirs.user_id = p_duo.partner_id AND theirs.mission_date = mine.mission_date
    WHERE mine.user_id = p_duo.inviter_id AND mine.mission_date >= p_duo.started_day;
$$;

-- Sulking starts when a whole day passed without both of them.
CREATE FUNCTION private.duo_is_sulking(p_duo private.duo_pets)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT p_duo.started_day < private.shop_day()
        AND NOT EXISTS (SELECT 1 FROM private.duo_days(p_duo) AS day
                        WHERE day >= private.shop_day() - 1);
$$;

CREATE FUNCTION private.duo_member_json(p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'id', profile.id,
        'name', COALESCE(NULLIF(btrim(profile.display_name), ''), '@' || profile.username),
        'avatar_url', profile.avatar_url,
        'studied_today', EXISTS (SELECT 1 FROM public.lesson_streak_days AS day
            WHERE day.user_id = profile.id AND day.mission_date >= private.shop_day()),
        'last_day', (SELECT max(day.mission_date) FROM public.lesson_streak_days AS day
            WHERE day.user_id = profile.id)
    ) FROM public.users AS profile WHERE profile.id = p_user;
$$;

-- Coins once per person and stage for life, whoever the partner is.
CREATE FUNCTION private.duo_rewards()
RETURNS TABLE (days INTEGER, coins INTEGER) LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    VALUES (3, 20), (7, 50), (14, 100), (30, 200);
$$;

-- What can be in an egg, in percent. The app shows these numbers.
CREATE FUNCTION private.duo_odds()
RETURNS TABLE (rarity TEXT, percent INTEGER, rank INTEGER)
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
    VALUES ('common', 60, 1), ('rare', 27, 2), ('epic', 10, 3), ('legendary', 3, 4);
$$;

-- Any pet of the shop, except the starter and the ones earned elsewhere.
CREATE FUNCTION private.draw_duo_pet()
RETURNS TEXT LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_roll DOUBLE PRECISION := random() * 100;
    v_rarity TEXT;
BEGIN
    SELECT drawn.rarity INTO v_rarity FROM (
        SELECT odds.rarity, odds.rank, sum(odds.percent) OVER (ORDER BY odds.rank) AS upto
        FROM private.duo_odds() AS odds) AS drawn
    WHERE v_roll < drawn.upto ORDER BY drawn.rank LIMIT 1;
    RETURN (SELECT item.id FROM public.pet_items AS item
        WHERE item.slot = 'pet' AND item.is_active AND item.rarity = v_rarity
          AND NOT item.is_starter AND NOT item.is_reward
        ORDER BY random() LIMIT 1);
END;
$$;

-- Percent chance of gold on a shared day: rarer and bigger pets lay more often.
CREATE FUNCTION private.duo_gold_chance(p_pet_id TEXT, p_days INTEGER)
RETURNS INTEGER LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT CASE item.rarity WHEN 'legendary' THEN 60 WHEN 'epic' THEN 45
                            WHEN 'rare' THEN 30 ELSE 20 END
         + CASE WHEN p_days >= 30 THEN 30 WHEN p_days >= 14 THEN 20
                WHEN p_days >= 7 THEN 10 ELSE 0 END
    FROM public.pet_items AS item WHERE item.id = p_pet_id;
$$;

CREATE FUNCTION private.duo_gold_coins()
RETURNS INTEGER LANGUAGE sql IMMUTABLE SET search_path = '' AS $$ SELECT 10; $$;

-- Draws every shared day after the hatching that has no draw yet. A stored
-- draw never changes, so asking again cannot improve the luck.
CREATE FUNCTION private.roll_duo_gold(p_duo_id UUID)
RETURNS VOID LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
    INSERT INTO private.duo_gold (duo_id, day, laid)
    SELECT duo.id, shared.day,
           random() * 100 < private.duo_gold_chance(duo.pet_id, shared.grown::INTEGER)
    FROM private.duo_pets AS duo
    CROSS JOIN LATERAL (SELECT day, row_number() OVER (ORDER BY day) AS grown
                        FROM private.duo_days(duo) AS day) AS shared
    WHERE duo.id = p_duo_id AND duo.status = 'active' AND shared.day > duo.hatched_day
    ON CONFLICT DO NOTHING;
$$;

CREATE FUNCTION private.duo_gold_waiting(p_duo_id UUID, p_user UUID)
RETURNS SETOF DATE LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT gold.day FROM private.duo_gold AS gold
    WHERE gold.duo_id = p_duo_id AND gold.laid AND NOT EXISTS (
        SELECT 1 FROM public.coin_ledger AS event WHERE event.user_id = p_user
          AND event.source_key = 'duo-gold:' || p_duo_id || ':' || gold.day);
$$;

CREATE FUNCTION private.pay_duo_gold(p_duo_id UUID, p_user UUID)
RETURNS VOID LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
    SELECT private.apply_coin_event(p_user, private.duo_gold_coins(), 'social_reward',
        'duo-gold:' || p_duo_id || ':' || day, 'Vàng của thú cưng chung')
    FROM private.duo_gold_waiting(p_duo_id, p_user) AS day;
$$;

CREATE FUNCTION private.duo_json(p_duo private.duo_pets, p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'id', p_duo.id,
        'pet_id', p_duo.pet_id,
        'name', p_duo.name,
        'status', p_duo.status,
        'invited_by_me', p_duo.inviter_id = p_user,
        'me', private.duo_member_json(p_user),
        'partner', private.duo_member_json(
            CASE WHEN p_duo.inviter_id = p_user THEN p_duo.partner_id ELSE p_duo.inviter_id END),
        'started_day', p_duo.started_day,
        'days', grown.days,
        'rarity', (SELECT item.rarity FROM public.pet_items AS item WHERE item.id = p_duo.pet_id),
        'species', (SELECT item.item_name FROM public.pet_items AS item WHERE item.id = p_duo.pet_id),
        'odds', (SELECT jsonb_agg(jsonb_build_object('rarity', odds.rarity, 'percent', odds.percent)
                 ORDER BY odds.rank) FROM private.duo_odds() AS odds),
        'hit_by_me', CASE WHEN p_duo.inviter_id = p_user THEN p_duo.inviter_hit_at
                          ELSE p_duo.partner_hit_at END IS NOT NULL,
        'hit_by_partner', CASE WHEN p_duo.inviter_id = p_user THEN p_duo.partner_hit_at
                               ELSE p_duo.inviter_hit_at END IS NOT NULL,
        'gold', CASE WHEN p_duo.pet_id IS NOT NULL THEN jsonb_build_object(
            'coins', private.duo_gold_coins(),
            'chance', private.duo_gold_chance(p_duo.pet_id, grown.days),
            'waiting', (SELECT count(*) FROM private.duo_gold_waiting(p_duo.id, p_user)),
            'laid_today', (SELECT today.laid FROM private.duo_gold AS today
                WHERE today.duo_id = p_duo.id AND today.day = private.shop_day())) END,
        'sulking', p_duo.status = 'active' AND private.duo_is_sulking(p_duo),
        'rewards', (SELECT jsonb_agg(jsonb_build_object(
                'days', reward.days, 'coins', reward.coins,
                'claimed', EXISTS (SELECT 1 FROM public.coin_ledger AS event
                    WHERE event.user_id = p_user AND event.source_key = 'duo:' || reward.days)
            ) ORDER BY reward.days) FROM private.duo_rewards() AS reward)
    )
    FROM (SELECT count(*)::INTEGER AS days FROM private.duo_days(p_duo)) AS grown;
$$;

CREATE FUNCTION private.duo_state(p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'duo', (SELECT private.duo_json(duo, p_user) FROM private.duo_members AS member
                JOIN private.duo_pets AS duo ON duo.id = member.duo_id
                WHERE member.user_id = p_user),
        'invites', COALESCE((SELECT jsonb_agg(private.duo_json(duo, p_user)
                ORDER BY duo.created_at DESC)
            FROM private.duo_pets AS duo WHERE duo.status = 'invited'
              AND p_user IN (duo.inviter_id, duo.partner_id)), '[]'::JSONB)
    );
$$;

CREATE FUNCTION private.require_user()
RETURNS UUID LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL OR NOT EXISTS (
        SELECT 1 FROM public.users AS profile WHERE profile.id = v_user) THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    RETURN v_user;
END;
$$;

-- Gold that was laid is still paid when the two stop.
CREATE FUNCTION private.end_duo(p_duo_id UUID)
RETURNS VOID LANGUAGE sql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
    SELECT private.roll_duo_gold(p_duo_id);
    SELECT private.pay_duo_gold(p_duo_id, member.user_id)
    FROM private.duo_members AS member WHERE member.duo_id = p_duo_id;
    UPDATE private.duo_pets SET status = 'ended', ended_at = statement_timestamp()
    WHERE id = p_duo_id AND status <> 'ended';
    DELETE FROM private.duo_members WHERE duo_id = p_duo_id;
$$;

CREATE FUNCTION public.get_duo_pet()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_duo private.duo_pets;
BEGIN
    SELECT duo.* INTO v_duo FROM private.duo_members AS member
    JOIN private.duo_pets AS duo ON duo.id = member.duo_id WHERE member.user_id = v_user;
    -- No longer friends: the shared pet ends for both.
    IF v_duo.id IS NOT NULL AND NOT private.are_friends(v_duo.inviter_id, v_duo.partner_id) THEN
        PERFORM private.end_duo(v_duo.id);
    ELSIF v_duo.id IS NOT NULL AND private.duo_is_sulking(v_duo) THEN
        PERFORM private.send_social_nudge(member.user_id, 'duo',
            v_duo.name || ' đang dỗi rồi!',
            'Hôm qua hai bạn chưa cùng học. Học một bài để dỗ bé nhé.',
            '/duo', 'duo-sulk:' || v_duo.id)
        FROM private.duo_members AS member WHERE member.duo_id = v_duo.id;
    END IF;
    PERFORM private.roll_duo_gold(v_duo.id);
    DELETE FROM private.duo_pets AS old
    WHERE old.status = 'invited' AND old.created_at < statement_timestamp() - INTERVAL '14 days'
      AND v_user IN (old.inviter_id, old.partner_id);
    RETURN private.duo_state(v_user);
END;
$$;

CREATE FUNCTION public.invite_duo_pet(p_friend_id UUID, p_name TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_name TEXT := regexp_replace(btrim(COALESCE(p_name, '')), '\s+', ' ', 'g');
    v_id UUID;
BEGIN
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('duo:' || v_user, 0));
    IF p_friend_id IS NULL OR NOT private.are_friends(v_user, p_friend_id) THEN
        RAISE EXCEPTION 'friend_required' USING ERRCODE = '42501';
    END IF;
    IF v_name !~ '^[[:alnum:]]([[:alnum:] ]{0,14}[[:alnum:]])?$' THEN
        RAISE EXCEPTION 'invalid_name' USING ERRCODE = '22023';
    END IF;
    IF EXISTS (SELECT 1 FROM private.duo_members AS member WHERE member.user_id = v_user) THEN
        RAISE EXCEPTION 'duo_exists' USING ERRCODE = 'P0001';
    END IF;
    IF EXISTS (SELECT 1 FROM private.duo_members AS member WHERE member.user_id = p_friend_id) THEN
        RAISE EXCEPTION 'duo_friend_busy' USING ERRCODE = 'P0001';
    END IF;
    -- One invitation at a time: a new one takes the place of the old one.
    DELETE FROM private.duo_pets AS old
    WHERE old.inviter_id = v_user AND old.status = 'invited';
    INSERT INTO private.duo_pets (inviter_id, partner_id, name)
    VALUES (v_user, p_friend_id, v_name) RETURNING id INTO v_id;
    PERFORM private.notify_user(p_friend_id, 'duo', 'Lời mời nuôi chung thú cưng',
        (private.duo_member_json(v_user)->>'name') || ' rủ bạn cùng nuôi một quả trứng.',
        '/duo', 'duo-invite:' || v_user);
    RETURN private.duo_state(v_user);
END;
$$;

CREATE FUNCTION public.respond_duo_invite(p_duo_id UUID, p_accept BOOLEAN)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_duo private.duo_pets;
BEGIN
    SELECT * INTO v_duo FROM private.duo_pets AS duo
    WHERE duo.id = p_duo_id AND duo.status = 'invited'
      AND v_user IN (duo.inviter_id, duo.partner_id) FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'duo_not_found' USING ERRCODE = 'P0002';
    END IF;
    -- The inviter can only take the invitation back.
    IF p_accept IS NOT TRUE OR v_duo.inviter_id = v_user THEN
        DELETE FROM private.duo_pets WHERE id = p_duo_id;
        RETURN private.duo_state(v_user);
    END IF;
    IF NOT private.are_friends(v_duo.inviter_id, v_duo.partner_id) THEN
        RAISE EXCEPTION 'friend_required' USING ERRCODE = '42501';
    END IF;
    BEGIN
        INSERT INTO private.duo_members (user_id, duo_id)
        SELECT person, p_duo_id FROM unnest(ARRAY[v_duo.inviter_id, v_duo.partner_id]) AS person
        ORDER BY person;
    EXCEPTION WHEN unique_violation THEN
        RAISE EXCEPTION 'duo_exists' USING ERRCODE = 'P0001';
    END;
    UPDATE private.duo_pets SET status = 'active', started_day = private.shop_day()
    WHERE id = p_duo_id;
    DELETE FROM private.duo_pets AS other WHERE other.status = 'invited'
      AND (other.inviter_id IN (v_duo.inviter_id, v_duo.partner_id)
           OR other.partner_id IN (v_duo.inviter_id, v_duo.partner_id));
    PERFORM private.notify_user(v_duo.inviter_id, 'duo', 'Hai bạn đã có thú cưng chung!',
        (private.duo_member_json(v_user)->>'name') || ' đã nhận lời. Cùng học để trứng nở nhé.',
        '/duo', 'duo-start:' || p_duo_id);
    RETURN private.duo_state(v_user);
END;
$$;

CREATE FUNCTION public.end_duo_pet()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    PERFORM private.end_duo(member.duo_id) FROM private.duo_members AS member
    WHERE member.user_id = v_user;
    RETURN private.duo_state(v_user);
END;
$$;

-- Both hit the egg to open it. After a day of waiting, one is enough.
CREATE FUNCTION public.hit_duo_egg()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_duo private.duo_pets;
    v_partner UUID;
    v_name TEXT;
    v_mine TIMESTAMPTZ;
    v_theirs TIMESTAMPTZ;
BEGIN
    SELECT duo.* INTO v_duo FROM private.duo_members AS member
    JOIN private.duo_pets AS duo ON duo.id = member.duo_id
    WHERE member.user_id = v_user FOR UPDATE OF duo;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'duo_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF v_duo.pet_id IS NOT NULL THEN RETURN private.duo_state(v_user); END IF;
    IF (SELECT count(*) FROM private.duo_days(v_duo)) < 3 THEN
        RAISE EXCEPTION 'egg_not_ready' USING ERRCODE = 'P0001';
    END IF;
    IF v_duo.inviter_id = v_user THEN
        v_partner := v_duo.partner_id;
        v_mine := v_duo.inviter_hit_at;
        v_theirs := v_duo.partner_hit_at;
    ELSE
        v_partner := v_duo.inviter_id;
        v_mine := v_duo.partner_hit_at;
        v_theirs := v_duo.inviter_hit_at;
    END IF;
    v_name := private.duo_member_json(v_user)->>'name';
    IF v_theirs IS NOT NULL OR v_mine <= statement_timestamp() - INTERVAL '1 day' THEN
        UPDATE private.duo_pets SET pet_id = private.draw_duo_pet(),
            hatched_day = private.shop_day() WHERE id = v_duo.id;
        PERFORM private.notify_user(v_partner, 'duo', 'Trứng nở rồi!',
            v_duo.name || ' đang đợi bạn vào xem mặt.', '/duo', 'duo-hatch:' || v_duo.id);
    ELSIF v_mine IS NULL THEN
        UPDATE private.duo_pets SET
            inviter_hit_at = CASE WHEN inviter_id = v_user THEN statement_timestamp() END,
            partner_hit_at = CASE WHEN partner_id = v_user THEN statement_timestamp() END
        WHERE id = v_duo.id;
        PERFORM private.notify_user(v_partner, 'duo', v_name || ' đã đập trứng',
            'Đến lượt bạn đập để trứng nở.', '/duo', 'duo-hit:' || v_duo.id);
    END IF;
    RETURN private.duo_state(v_user);
END;
$$;

CREATE FUNCTION public.collect_duo_gold()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    PERFORM private.pay_duo_gold(member.duo_id, v_user) FROM private.duo_members AS member
    WHERE member.user_id = v_user;
    RETURN private.duo_state(v_user);
END;
$$;

-- A message from the friend, not from the app; still once a day.
CREATE FUNCTION public.nudge_duo_partner()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_duo private.duo_pets;
    v_partner UUID;
    v_key TEXT;
BEGIN
    SELECT duo.* INTO v_duo FROM private.duo_members AS member
    JOIN private.duo_pets AS duo ON duo.id = member.duo_id
    WHERE member.user_id = v_user FOR UPDATE OF duo;
    IF NOT FOUND OR NOT private.are_friends(v_duo.inviter_id, v_duo.partner_id) THEN
        RAISE EXCEPTION 'duo_not_found' USING ERRCODE = 'P0002';
    END IF;
    v_partner := CASE WHEN v_duo.inviter_id = v_user THEN v_duo.partner_id ELSE v_duo.inviter_id END;
    v_key := 'duo-call:' || v_duo.id || ':' || private.shop_day();
    IF EXISTS (SELECT 1 FROM public.notifications AS sent
               WHERE sent.user_id = v_partner AND sent.source_key = v_key) THEN
        RAISE EXCEPTION 'duo_nudged_today' USING ERRCODE = 'P0001';
    END IF;
    PERFORM private.notify_user(v_partner, 'duo', v_duo.name || ' đang đợi bạn',
        (private.duo_member_json(v_user)->>'name') || ' nhắn: vào học một bài cho bé lớn nào!',
        '/duo', v_key);
    RETURN private.duo_state(v_user);
END;
$$;

CREATE FUNCTION public.claim_duo_reward(p_days INTEGER)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_duo private.duo_pets;
    v_coins INTEGER;
BEGIN
    SELECT duo.* INTO v_duo FROM private.duo_members AS member
    JOIN private.duo_pets AS duo ON duo.id = member.duo_id WHERE member.user_id = v_user;
    SELECT reward.coins INTO v_coins FROM private.duo_rewards() AS reward
    WHERE reward.days = p_days;
    IF v_duo.id IS NULL OR v_coins IS NULL
        OR (SELECT count(*) FROM private.duo_days(v_duo)) < p_days THEN
        RAISE EXCEPTION 'reward_not_ready' USING ERRCODE = 'P0001';
    END IF;
    PERFORM private.apply_coin_event(v_user, v_coins, 'social_reward', 'duo:' || p_days,
        'Thú cưng chung đạt ' || p_days || ' ngày');
    RETURN private.duo_state(v_user);
END;
$$;

-- The pet tells the other one when a partner has studied. A problem here must
-- never stop a lesson from being saved.
CREATE FUNCTION private.duo_after_lesson()
RETURNS TRIGGER LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_duo private.duo_pets;
    v_partner UUID;
BEGIN
    SELECT duo.* INTO v_duo FROM private.duo_members AS member
    JOIN private.duo_pets AS duo ON duo.id = member.duo_id
    WHERE member.user_id = NEW.user_id;
    PERFORM private.roll_duo_gold(v_duo.id);
    IF v_duo.id IS NULL OR NEW.mission_date < private.shop_day() THEN RETURN NULL; END IF;
    v_partner := CASE WHEN v_duo.inviter_id = NEW.user_id
                      THEN v_duo.partner_id ELSE v_duo.inviter_id END;
    IF NOT EXISTS (SELECT 1 FROM public.lesson_streak_days AS day
        WHERE day.user_id = v_partner AND day.mission_date >= NEW.mission_date) THEN
        PERFORM private.send_social_nudge(v_partner, 'duo', v_duo.name || ' mới ăn một nửa',
            (private.duo_member_json(NEW.user_id)->>'name')
                || ' đã học hôm nay. Còn bạn nữa là bé lớn thêm một ngày.',
            '/duo', 'duo-half:' || v_duo.id);
    END IF;
    RETURN NULL;
EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'duo_after_lesson: %', SQLERRM;
    RETURN NULL;
END;
$$;
CREATE TRIGGER trg_duo_after_lesson AFTER INSERT ON public.lesson_streak_days
FOR EACH ROW EXECUTE FUNCTION private.duo_after_lesson();

REVOKE ALL ON FUNCTION
    private.send_social_nudge(UUID, TEXT, TEXT, TEXT, TEXT, TEXT),
    private.are_friends(UUID, UUID),
    private.duo_days(private.duo_pets),
    private.duo_is_sulking(private.duo_pets),
    private.duo_member_json(UUID),
    private.duo_rewards(),
    private.duo_odds(),
    private.draw_duo_pet(),
    private.duo_gold_chance(TEXT, INTEGER),
    private.duo_gold_coins(),
    private.roll_duo_gold(UUID),
    private.duo_gold_waiting(UUID, UUID),
    private.pay_duo_gold(UUID, UUID),
    private.duo_json(private.duo_pets, UUID),
    private.duo_state(UUID),
    private.require_user(),
    private.end_duo(UUID),
    private.duo_after_lesson(),
    public.get_duo_pet(),
    public.invite_duo_pet(UUID, TEXT),
    public.respond_duo_invite(UUID, BOOLEAN),
    public.end_duo_pet(),
    public.hit_duo_egg(),
    public.collect_duo_gold(),
    public.nudge_duo_partner(),
    public.claim_duo_reward(INTEGER)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.get_duo_pet(),
    public.invite_duo_pet(UUID, TEXT),
    public.respond_duo_invite(UUID, BOOLEAN),
    public.end_duo_pet(),
    public.hit_duo_egg(),
    public.collect_duo_gold(),
    public.nudge_duo_partner(),
    public.claim_duo_reward(INTEGER)
TO authenticated;
