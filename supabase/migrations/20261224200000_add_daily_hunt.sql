-- The daily word hunt: everybody gets the same thing to photograph. Photos of
-- friends open only after posting your own, are visible for two days and only
-- to accepted friends. Nothing is ever posted without the person asking.

CREATE TABLE private.hunt_prompts (
    position INTEGER PRIMARY KEY CHECK (position > 0),
    prompt TEXT NOT NULL UNIQUE,
    prompt_en TEXT NOT NULL
);
INSERT INTO private.hunt_prompts (position, prompt, prompt_en)
SELECT row_number() OVER (ORDER BY entry.n), entry.vi, entry.en
FROM (VALUES
    (1, 'thứ gì đó màu đỏ', 'something red'),
    (2, 'thứ bạn cầm nhiều nhất hôm nay', 'the thing you held most today'),
    (3, 'thứ gì đó hình tròn', 'something round'),
    (4, 'bữa sáng của bạn', 'your breakfast'),
    (5, 'thứ gì đó mềm nhất quanh bạn', 'the softest thing around you'),
    (6, 'một chiếc lá', 'a leaf'),
    (7, 'thứ gì đó phát sáng', 'something that glows'),
    (8, 'đồ vật cũ nhất bạn đang có', 'the oldest thing you own'),
    (9, 'thứ gì đó màu xanh dương', 'something blue'),
    (10, 'bầu trời lúc này', 'the sky right now'),
    (11, 'thứ gì đó có bánh xe', 'something with wheels'),
    (12, 'món ăn vặt yêu thích', 'your favourite snack'),
    (13, 'thứ gì đó làm bằng gỗ', 'something made of wood'),
    (14, 'góc học tập của bạn', 'your study corner'),
    (15, 'thứ gì đó lạnh', 'something cold'),
    (16, 'một bông hoa', 'a flower'),
    (17, 'thứ gì đó phát ra tiếng', 'something that makes a sound'),
    (18, 'đôi giày hôm nay', 'the shoes of the day'),
    (19, 'thứ gì đó màu vàng', 'something yellow'),
    (20, 'thứ bạn uống hôm nay', 'what you drank today'),
    (21, 'thứ gì đó nhỏ hơn ngón tay', 'something smaller than a finger'),
    (22, 'một cái cây', 'a tree'),
    (23, 'thứ gì đó hình vuông', 'something square'),
    (24, 'thứ gì đó giúp bạn vui', 'something that makes you happy'),
    (25, 'một món trong nhà bếp', 'something in the kitchen'),
    (26, 'thứ gì đó màu hồng', 'something pink'),
    (27, 'thứ luôn có trong cặp của bạn', 'something always in your bag'),
    (28, 'một cái bóng', 'a shadow'),
    (29, 'thứ gì đó sọc kẻ', 'something striped'),
    (30, 'một loại trái cây', 'a fruit'),
    (31, 'thứ gì đó cao hơn bạn', 'something taller than you'),
    (32, 'thứ gì đó màu trắng', 'something white'),
    (33, 'một con vật', 'an animal'),
    (34, 'thứ gì đó trong suốt', 'something see-through'),
    (35, 'đồ vật trên bàn của bạn', 'something on your desk'),
    (36, 'thứ gì đó có số', 'something with a number on it'),
    (37, 'thứ gì đó làm bằng giấy', 'something made of paper'),
    (38, 'thứ gì đó màu tím', 'something purple'),
    (39, 'cảnh ngoài cửa sổ', 'the view from a window'),
    (40, 'thứ gì đó có mùi thơm', 'something that smells nice'),
    (41, 'một chiếc cốc', 'a cup'),
    (42, 'thứ gì đó hình tam giác', 'something with three corners'),
    (43, 'thứ bạn dùng để ngủ', 'something you sleep with'),
    (44, 'thứ gì đó màu đen', 'something black'),
    (45, 'một cuốn sách', 'a book'),
    (46, 'thứ gì đó làm bằng kim loại', 'something made of metal'),
    (47, 'thứ gì đó có tay cầm', 'something with a handle'),
    (48, 'món đồ bạn được tặng', 'a gift you received'),
    (49, 'thứ gì đó màu xanh lá', 'something green'),
    (50, 'thứ gì đó chuyển động', 'something that moves'),
    (51, 'một thứ có thật nhiều', 'something there is a lot of'),
    (52, 'thứ gì đó màu cam', 'something orange'),
    (53, 'thứ bạn mặc khi trời lạnh', 'something you wear when it is cold'),
    (54, 'một cánh cửa', 'a door'),
    (55, 'thứ gì đó trông như khuôn mặt', 'something that looks like a face'),
    (56, 'thứ gì đó chấm bi', 'something with dots'),
    (57, 'bữa trưa hoặc bữa tối', 'your lunch or dinner'),
    (58, 'thứ gì đó ngược sáng', 'something against the light'),
    (59, 'một món đồ chơi', 'a toy'),
    (60, 'thứ gì đó dính nước', 'something wet')
) AS entry(n, vi, en);

CREATE TABLE private.hunt_posts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    day DATE NOT NULL,
    object_path TEXT NOT NULL UNIQUE,
    word TEXT NOT NULL CHECK (char_length(word) BETWEEN 1 AND 40),
    meaning TEXT CHECK (char_length(meaning) BETWEEN 1 AND 80),
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    -- Reported by several people: only the owner still sees it.
    hidden BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (user_id, day)
);

CREATE TABLE private.hunt_reactions (
    post_id UUID NOT NULL REFERENCES private.hunt_posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    sticker TEXT NOT NULL CHECK (sticker IN ('love', 'laugh', 'wow', 'cool')),
    PRIMARY KEY (post_id, user_id)
);

CREATE TABLE private.hunt_reports (
    post_id UUID NOT NULL REFERENCES private.hunt_posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    PRIMARY KEY (post_id, user_id)
);

ALTER TABLE private.hunt_prompts ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.hunt_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.hunt_reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.hunt_reports ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.hunt_prompts, private.hunt_posts, private.hunt_reactions, private.hunt_reports
    FROM PUBLIC, anon, authenticated;

-- The one rule for seeing a photo, used by the feed, by reactions and reports,
-- and by Storage.
CREATE FUNCTION private.can_see_hunt_post(p_post private.hunt_posts, p_user UUID)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT p_post.day >= private.shop_day() - 1
        AND NOT p_post.hidden
        AND EXISTS (SELECT 1 FROM private.hunt_posts AS own
                    WHERE own.user_id = p_user AND own.day = p_post.day)
        AND private.are_friends(p_post.user_id, p_user)
        AND NOT EXISTS (SELECT 1 FROM private.hunt_reports AS report
                        WHERE report.post_id = p_post.id AND report.user_id = p_user);
$$;

CREATE FUNCTION private.can_read_hunt_photo(p_object_path TEXT)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (SELECT 1 FROM private.hunt_posts AS post
        WHERE post.object_path = p_object_path
          AND private.can_see_hunt_post(post, (SELECT auth.uid())));
$$;

-- A few files at most per person: unused and old ones are removed by the app.
CREATE FUNCTION private.can_add_hunt_photo(p_object_path TEXT)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT p_object_path ~ ('^' || (SELECT auth.uid()) || '/[0-9a-f-]{36}[.](jpg|png|webp)$')
        AND (SELECT count(*) FROM storage.objects AS file
             WHERE file.bucket_id = 'daily_hunt'
               AND file.name LIKE (SELECT auth.uid()) || '/%') < 10;
$$;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('daily_hunt', 'daily_hunt', FALSE, 1048576,
        ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET public = FALSE,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "Hunters upload their own photo" ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'daily_hunt' AND private.can_add_hunt_photo(name));
CREATE POLICY "Hunters who posted see photos of friends" ON storage.objects FOR SELECT TO authenticated
USING (bucket_id = 'daily_hunt' AND (
    (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT
    OR private.can_read_hunt_photo(name)));
CREATE POLICY "Hunters delete their own photo" ON storage.objects FOR DELETE TO authenticated
USING (bucket_id = 'daily_hunt' AND (storage.foldername(name))[1] = (SELECT auth.uid())::TEXT);

CREATE FUNCTION private.hunt_post_json(p_post private.hunt_posts, p_user UUID)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'id', p_post.id,
        'user_id', p_post.user_id,
        'name', person.name,
        'avatar_url', person.avatar_url,
        'object_path', p_post.object_path,
        'word', p_post.word,
        'meaning', p_post.meaning,
        'created_at', p_post.created_at,
        'reactions', (SELECT COALESCE(jsonb_object_agg(seen.sticker, seen.total), '{}'::JSONB)
            FROM (SELECT reaction.sticker, count(*) AS total FROM private.hunt_reactions AS reaction
                  WHERE reaction.post_id = p_post.id GROUP BY reaction.sticker) AS seen),
        'my_reaction', (SELECT reaction.sticker FROM private.hunt_reactions AS reaction
            WHERE reaction.post_id = p_post.id AND reaction.user_id = p_user)
    )
    FROM (SELECT COALESCE(NULLIF(btrim(profile.display_name), ''), '@' || profile.username) AS name,
                 profile.avatar_url
          FROM public.users AS profile WHERE profile.id = p_post.user_id) AS person;
$$;

CREATE FUNCTION private.hunt_state(p_user UUID, p_day DATE)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'day', p_day,
        'is_today', p_day = private.shop_day(),
        'prompt', prompt.prompt,
        'prompt_en', prompt.prompt_en,
        'mine', (SELECT private.hunt_post_json(own, p_user) FROM private.hunt_posts AS own
                 WHERE own.user_id = p_user AND own.day = p_day),
        -- How many friends have posted is shown to everybody, their photos not.
        'friends_posted', (SELECT count(*) FROM private.hunt_posts AS post
            JOIN public.friends AS friend ON friend.user_id = p_user
                AND friend.friend_id = post.user_id AND friend.status = 'accepted'
            WHERE post.day = p_day AND NOT post.hidden),
        'posts', COALESCE((SELECT jsonb_agg(private.hunt_post_json(post, p_user)
                ORDER BY post.created_at DESC)
            FROM private.hunt_posts AS post
            JOIN public.friends AS friend ON friend.user_id = p_user
                AND friend.friend_id = post.user_id AND friend.status = 'accepted'
            WHERE post.day = p_day AND private.can_see_hunt_post(post, p_user)), '[]'::JSONB),
        'old_files', COALESCE((SELECT jsonb_agg(file.name) FROM storage.objects AS file
            WHERE file.bucket_id = 'daily_hunt' AND file.name LIKE p_user || '/%'
              AND file.created_at < statement_timestamp() - INTERVAL '1 hour'
              AND NOT EXISTS (SELECT 1 FROM private.hunt_posts AS post
                  WHERE post.object_path = file.name AND post.day >= private.shop_day() - 1)),
            '[]'::JSONB)
    )
    FROM private.hunt_prompts AS prompt
    WHERE prompt.position = 1 + (p_day - DATE '2026-01-01')
        % (SELECT count(*)::INTEGER FROM private.hunt_prompts);
$$;

CREATE FUNCTION public.get_daily_hunt(p_yesterday BOOLEAN DEFAULT FALSE)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
BEGIN
    DELETE FROM private.hunt_posts AS old
    WHERE old.user_id = v_user AND old.day < private.shop_day() - 1;
    RETURN private.hunt_state(v_user,
        private.shop_day() - CASE WHEN p_yesterday THEN 1 ELSE 0 END);
END;
$$;

CREATE FUNCTION public.post_daily_hunt(p_object_path TEXT, p_word TEXT, p_meaning TEXT DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_word TEXT := regexp_replace(btrim(COALESCE(p_word, '')), '\s+', ' ', 'g');
    v_meaning TEXT := NULLIF(regexp_replace(btrim(COALESCE(p_meaning, '')), '\s+', ' ', 'g'), '');
BEGIN
    IF char_length(v_word) NOT BETWEEN 1 AND 40 OR v_word !~ '^[^<>[:cntrl:]]+$'
        OR char_length(v_meaning) > 80 OR v_meaning ~ '[<>[:cntrl:]]' THEN
        RAISE EXCEPTION 'invalid_word' USING ERRCODE = '22023';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM storage.objects AS file
        WHERE file.bucket_id = 'daily_hunt' AND file.name = p_object_path
          AND split_part(file.name, '/', 1) = v_user::TEXT) THEN
        RAISE EXCEPTION 'photo_missing' USING ERRCODE = 'P0002';
    END IF;
    BEGIN
        INSERT INTO private.hunt_posts (user_id, day, object_path, word, meaning)
        VALUES (v_user, private.shop_day(), p_object_path, v_word, v_meaning);
    EXCEPTION WHEN unique_violation THEN
        RAISE EXCEPTION 'hunt_posted_today' USING ERRCODE = 'P0001';
    END;
    PERFORM private.apply_coin_event(v_user, 5, 'social_reward',
        'hunt:' || private.shop_day(), 'Săn từ hôm nay');
    RETURN private.hunt_state(v_user, private.shop_day());
END;
$$;

-- Taking a photo back also closes the photos of friends again.
CREATE FUNCTION public.withdraw_daily_hunt(p_post_id UUID)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_day DATE;
BEGIN
    DELETE FROM private.hunt_posts AS post
    WHERE post.id = p_post_id AND post.user_id = v_user RETURNING post.day INTO v_day;
    RETURN private.hunt_state(v_user, GREATEST(COALESCE(v_day, private.shop_day()),
        private.shop_day() - 1));
END;
$$;

CREATE FUNCTION public.react_daily_hunt(p_post_id UUID, p_sticker TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_post private.hunt_posts;
    v_first BOOLEAN;
BEGIN
    SELECT * INTO v_post FROM private.hunt_posts AS post WHERE post.id = p_post_id;
    IF NOT FOUND OR NOT private.can_see_hunt_post(v_post, v_user) THEN
        RAISE EXCEPTION 'post_missing' USING ERRCODE = 'P0002';
    END IF;
    IF p_sticker IS NULL THEN
        DELETE FROM private.hunt_reactions AS mine
        WHERE mine.post_id = p_post_id AND mine.user_id = v_user;
        RETURN private.hunt_post_json(v_post, v_user);
    END IF;
    IF p_sticker NOT IN ('love', 'laugh', 'wow', 'cool') THEN
        RAISE EXCEPTION 'invalid_sticker' USING ERRCODE = '22023';
    END IF;
    v_first := NOT EXISTS (SELECT 1 FROM private.hunt_reactions AS seen WHERE seen.post_id = p_post_id);
    INSERT INTO private.hunt_reactions (post_id, user_id, sticker)
    VALUES (p_post_id, v_user, p_sticker)
    ON CONFLICT (post_id, user_id) DO UPDATE SET sticker = EXCLUDED.sticker;
    -- One line per photo, not one per sticker.
    IF v_first THEN
        PERFORM private.notify_user(v_post.user_id, 'hunt', 'Ảnh của bạn có người thích!',
            (private.duo_member_json(v_user)->>'name') || ' vừa dán sticker lên ảnh săn từ của bạn.',
            '/hunt', 'hunt:' || p_post_id);
    END IF;
    RETURN private.hunt_post_json(v_post, v_user);
END;
$$;

-- Hides the photo for the person who reports; three reports hide it for all.
CREATE FUNCTION public.report_daily_hunt(p_post_id UUID)
RETURNS VOID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := private.require_user();
    v_post private.hunt_posts;
BEGIN
    SELECT * INTO v_post FROM private.hunt_posts AS post WHERE post.id = p_post_id FOR UPDATE;
    IF NOT FOUND OR NOT private.can_see_hunt_post(v_post, v_user) THEN
        RAISE EXCEPTION 'post_missing' USING ERRCODE = 'P0002';
    END IF;
    INSERT INTO private.hunt_reports (post_id, user_id) VALUES (p_post_id, v_user);
    UPDATE private.hunt_posts AS post SET hidden = TRUE WHERE post.id = p_post_id
      AND (SELECT count(*) FROM private.hunt_reports AS report WHERE report.post_id = p_post_id) >= 3;
END;
$$;

REVOKE ALL ON FUNCTION
    private.can_see_hunt_post(private.hunt_posts, UUID),
    private.can_read_hunt_photo(TEXT),
    private.can_add_hunt_photo(TEXT),
    private.hunt_post_json(private.hunt_posts, UUID),
    private.hunt_state(UUID, DATE),
    public.get_daily_hunt(BOOLEAN),
    public.post_daily_hunt(TEXT, TEXT, TEXT),
    public.withdraw_daily_hunt(UUID),
    public.react_daily_hunt(UUID, TEXT),
    public.report_daily_hunt(UUID)
FROM PUBLIC, anon, authenticated;
-- The two rules Storage asks about the signed-in person.
GRANT EXECUTE ON FUNCTION
    private.can_read_hunt_photo(TEXT),
    private.can_add_hunt_photo(TEXT),
    public.get_daily_hunt(BOOLEAN),
    public.post_daily_hunt(TEXT, TEXT, TEXT),
    public.withdraw_daily_hunt(UUID),
    public.react_daily_hunt(UUID, TEXT),
    public.report_daily_hunt(UUID)
TO authenticated;
