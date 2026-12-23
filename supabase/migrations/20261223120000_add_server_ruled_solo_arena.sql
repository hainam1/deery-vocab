-- Solo Arena: the server owns questions, clock, grading, stakes and settlement.
-- Coins only move between the two players; the arena never creates any.

-- Legacy rows came from an unreleased scaffold without questions or stakes.
UPDATE public.solo_arena_matches
SET status = 'cancelled', finished_at = COALESCE(finished_at, NOW())
WHERE status IS NULL OR status IN ('waiting', 'in_progress');

ALTER TABLE public.solo_arena_matches
    ALTER COLUMN status SET NOT NULL,
    ALTER COLUMN created_at SET NOT NULL,
    ADD COLUMN mode TEXT NOT NULL DEFAULT 'friend' CHECK (mode IN ('friend', 'practice')),
    ADD COLUMN question_count INTEGER NOT NULL DEFAULT 10 CHECK (question_count BETWEEN 1 AND 20),
    ADD COLUMN operation_id UUID,
    ADD COLUMN accepted_at TIMESTAMPTZ,
    ADD COLUMN expires_at TIMESTAMPTZ,
    ADD COLUMN host_finished_at TIMESTAMPTZ,
    ADD COLUMN guest_finished_at TIMESTAMPTZ,
    ADD COLUMN end_reason TEXT CHECK (
        end_reason IN ('finished', 'forfeit', 'declined', 'withdrawn', 'expired', 'replaced')
    ),
    ADD CONSTRAINT solo_arena_matches_bet_limit CHECK (bet_amount <= 200) NOT VALID,
    ADD CONSTRAINT solo_arena_matches_owner_operation UNIQUE (host_user_id, operation_id);
COMMENT ON COLUMN public.solo_arena_matches.host_score IS
    'Published only when the match completes, so an opponent cannot see a target score.';

CREATE INDEX idx_arena_host_recent ON public.solo_arena_matches(host_user_id, created_at DESC);
CREATE INDEX idx_arena_guest_recent ON public.solo_arena_matches(guest_user_id, created_at DESC);
CREATE INDEX idx_arena_winner ON public.solo_arena_matches(winner_id);

DROP POLICY IF EXISTS "Match players can view match" ON public.solo_arena_matches;
DROP POLICY IF EXISTS "Authenticated users can create match" ON public.solo_arena_matches;
DROP POLICY IF EXISTS "Players can update their match" ON public.solo_arena_matches;
CREATE POLICY "Players read their matches"
ON public.solo_arena_matches FOR SELECT TO authenticated
USING ((SELECT auth.uid()) IN (host_user_id, guest_user_id));
REVOKE ALL ON public.solo_arena_matches FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.solo_arena_matches TO authenticated;

CREATE TABLE private.arena_words (
    topic TEXT NOT NULL,
    word_en TEXT PRIMARY KEY,
    meaning_vi TEXT NOT NULL UNIQUE
);
INSERT INTO private.arena_words (topic, word_en, meaning_vi) VALUES
    ('nhà bếp', 'plate', 'cái đĩa'),
    ('nhà bếp', 'bowl', 'cái bát'),
    ('nhà bếp', 'spoon', 'cái thìa'),
    ('nhà bếp', 'fork', 'cái nĩa'),
    ('nhà bếp', 'knife', 'con dao'),
    ('nhà bếp', 'kettle', 'ấm đun nước'),
    ('nhà bếp', 'oven', 'lò nướng'),
    ('nhà bếp', 'fridge', 'tủ lạnh'),
    ('nhà bếp', 'chopsticks', 'đôi đũa'),
    ('nhà bếp', 'frying pan', 'chảo rán'),
    ('nhà bếp', 'apron', 'tạp dề'),
    ('nhà bếp', 'sink', 'bồn rửa'),
    ('đồ ăn', 'bread', 'bánh mì'),
    ('đồ ăn', 'cheese', 'phô mai'),
    ('đồ ăn', 'butter', 'bơ'),
    ('đồ ăn', 'honey', 'mật ong'),
    ('đồ ăn', 'noodles', 'mì sợi'),
    ('đồ ăn', 'sausage', 'xúc xích'),
    ('đồ ăn', 'garlic', 'tỏi'),
    ('đồ ăn', 'pepper', 'hạt tiêu'),
    ('đồ ăn', 'pumpkin', 'bí ngô'),
    ('đồ ăn', 'mushroom', 'nấm'),
    ('đồ ăn', 'peanut', 'đậu phộng'),
    ('đồ ăn', 'seaweed', 'rong biển'),
    ('trái cây', 'grape', 'quả nho'),
    ('trái cây', 'peach', 'quả đào'),
    ('trái cây', 'pineapple', 'quả dứa'),
    ('trái cây', 'watermelon', 'dưa hấu'),
    ('trái cây', 'coconut', 'quả dừa'),
    ('trái cây', 'strawberry', 'dâu tây'),
    ('trái cây', 'lychee', 'quả vải'),
    ('trái cây', 'papaya', 'đu đủ'),
    ('trái cây', 'mango', 'quả xoài'),
    ('trái cây', 'guava', 'quả ổi'),
    ('trái cây', 'cherry', 'quả anh đào'),
    ('trái cây', 'avocado', 'quả bơ'),
    ('động vật', 'squirrel', 'con sóc'),
    ('động vật', 'turtle', 'con rùa'),
    ('động vật', 'butterfly', 'con bướm'),
    ('động vật', 'dragonfly', 'chuồn chuồn'),
    ('động vật', 'otter', 'rái cá'),
    ('động vật', 'hedgehog', 'con nhím'),
    ('động vật', 'whale', 'cá voi'),
    ('động vật', 'owl', 'con cú'),
    ('động vật', 'peacock', 'con công'),
    ('động vật', 'octopus', 'bạch tuộc'),
    ('động vật', 'deer', 'con nai'),
    ('động vật', 'penguin', 'chim cánh cụt'),
    ('học tập', 'ruler', 'thước kẻ'),
    ('học tập', 'eraser', 'cục tẩy'),
    ('học tập', 'notebook', 'quyển vở'),
    ('học tập', 'dictionary', 'từ điển'),
    ('học tập', 'scissors', 'cái kéo'),
    ('học tập', 'glue', 'keo dán'),
    ('học tập', 'blackboard', 'bảng đen'),
    ('học tập', 'backpack', 'ba lô'),
    ('học tập', 'library', 'thư viện'),
    ('học tập', 'homework', 'bài tập về nhà'),
    ('học tập', 'pencil case', 'hộp bút'),
    ('học tập', 'chalk', 'viên phấn'),
    ('thời tiết', 'thunder', 'sấm'),
    ('thời tiết', 'lightning', 'tia chớp'),
    ('thời tiết', 'fog', 'sương mù'),
    ('thời tiết', 'breeze', 'gió nhẹ'),
    ('thời tiết', 'rainbow', 'cầu vồng'),
    ('thời tiết', 'storm', 'cơn bão'),
    ('thời tiết', 'drizzle', 'mưa phùn'),
    ('thời tiết', 'snow', 'tuyết'),
    ('thời tiết', 'humidity', 'độ ẩm'),
    ('thời tiết', 'sunshine', 'ánh nắng'),
    ('thời tiết', 'flood', 'lũ lụt'),
    ('thời tiết', 'drought', 'hạn hán'),
    ('du lịch', 'passport', 'hộ chiếu'),
    ('du lịch', 'suitcase', 'va li'),
    ('du lịch', 'ticket', 'tấm vé'),
    ('du lịch', 'airport', 'sân bay'),
    ('du lịch', 'map', 'bản đồ'),
    ('du lịch', 'souvenir', 'quà lưu niệm'),
    ('du lịch', 'harbor', 'bến cảng'),
    ('du lịch', 'bridge', 'cây cầu'),
    ('du lịch', 'tent', 'cái lều'),
    ('du lịch', 'compass', 'la bàn'),
    ('du lịch', 'lighthouse', 'ngọn hải đăng'),
    ('du lịch', 'island', 'hòn đảo'),
    ('cảm xúc', 'proud', 'tự hào'),
    ('cảm xúc', 'nervous', 'lo lắng'),
    ('cảm xúc', 'curious', 'tò mò'),
    ('cảm xúc', 'grateful', 'biết ơn'),
    ('cảm xúc', 'jealous', 'ghen tị'),
    ('cảm xúc', 'lonely', 'cô đơn'),
    ('cảm xúc', 'confident', 'tự tin'),
    ('cảm xúc', 'embarrassed', 'xấu hổ'),
    ('cảm xúc', 'exhausted', 'kiệt sức'),
    ('cảm xúc', 'surprised', 'ngạc nhiên'),
    ('cảm xúc', 'calm', 'bình tĩnh'),
    ('cảm xúc', 'disappointed', 'thất vọng'),
    ('nghề nghiệp', 'nurse', 'y tá'),
    ('nghề nghiệp', 'farmer', 'nông dân'),
    ('nghề nghiệp', 'carpenter', 'thợ mộc'),
    ('nghề nghiệp', 'tailor', 'thợ may'),
    ('nghề nghiệp', 'firefighter', 'lính cứu hỏa'),
    ('nghề nghiệp', 'lawyer', 'luật sư'),
    ('nghề nghiệp', 'journalist', 'nhà báo'),
    ('nghề nghiệp', 'architect', 'kiến trúc sư'),
    ('nghề nghiệp', 'fisherman', 'ngư dân'),
    ('nghề nghiệp', 'chef', 'đầu bếp'),
    ('nghề nghiệp', 'pharmacist', 'dược sĩ'),
    ('nghề nghiệp', 'pilot', 'phi công'),
    ('hành động', 'borrow', 'mượn'),
    ('hành động', 'whisper', 'thì thầm'),
    ('hành động', 'climb', 'leo trèo'),
    ('hành động', 'stretch', 'duỗi người'),
    ('hành động', 'sweep', 'quét nhà'),
    ('hành động', 'pour', 'rót'),
    ('hành động', 'fold', 'gấp lại'),
    ('hành động', 'repair', 'sửa chữa'),
    ('hành động', 'sneeze', 'hắt hơi'),
    ('hành động', 'yawn', 'ngáp'),
    ('hành động', 'knock', 'gõ cửa'),
    ('hành động', 'chew', 'nhai');

CREATE TABLE private.arena_questions (
    match_id UUID NOT NULL REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    position INTEGER NOT NULL CHECK (position >= 1),
    direction TEXT NOT NULL CHECK (direction IN ('en_vi', 'vi_en')),
    prompt TEXT NOT NULL,
    options JSONB NOT NULL CHECK (jsonb_array_length(options) = 4),
    correct_index INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
    PRIMARY KEY (match_id, position)
);
CREATE TABLE private.arena_turns (
    match_id UUID NOT NULL REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    position INTEGER NOT NULL,
    deadline_at TIMESTAMPTZ NOT NULL,
    removed INTEGER[] NOT NULL DEFAULT '{}',
    shield_ready BOOLEAN NOT NULL DEFAULT FALSE,
    doubled BOOLEAN NOT NULL DEFAULT FALSE,
    answered_at TIMESTAMPTZ,
    choice INTEGER,
    is_correct BOOLEAN,
    points INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (match_id, user_id, position)
);
CREATE INDEX idx_arena_turns_user ON private.arena_turns(user_id);
CREATE TABLE private.arena_skill_uses (
    match_id UUID NOT NULL REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    skill TEXT NOT NULL,
    position INTEGER NOT NULL,
    PRIMARY KEY (match_id, user_id, skill)
);
CREATE INDEX idx_arena_skill_uses_user ON private.arena_skill_uses(user_id);
CREATE TABLE private.arena_bot_scores (
    match_id UUID PRIMARY KEY REFERENCES public.solo_arena_matches(id) ON DELETE CASCADE,
    score INTEGER NOT NULL
);
ALTER TABLE private.arena_words ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.arena_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.arena_turns ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.arena_skill_uses ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.arena_bot_scores ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.arena_words, private.arena_questions, private.arena_turns,
    private.arena_skill_uses, private.arena_bot_scores
FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION private.create_arena_questions(p_match_id UUID, p_count INTEGER)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_word RECORD;
    v_position INTEGER := 0;
    v_options TEXT[];
    v_answer TEXT;
    v_en_vi BOOLEAN;
BEGIN
    FOR v_word IN
        SELECT * FROM private.arena_words ORDER BY random() LIMIT p_count
    LOOP
        v_position := v_position + 1;
        v_en_vi := v_position % 2 = 1;
        v_answer := CASE WHEN v_en_vi THEN v_word.meaning_vi ELSE v_word.word_en END;
        -- Same-topic distractors keep the choice about meaning, not category.
        SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
            SELECT v_answer AS label
            UNION ALL
            (SELECT CASE WHEN v_en_vi THEN other.meaning_vi ELSE other.word_en END
             FROM private.arena_words AS other
             WHERE other.topic = v_word.topic AND other.word_en <> v_word.word_en
             ORDER BY random() LIMIT 3)
        ) AS choice;
        INSERT INTO private.arena_questions (
            match_id, position, direction, prompt, options, correct_index
        ) VALUES (
            p_match_id, v_position, CASE WHEN v_en_vi THEN 'en_vi' ELSE 'vi_en' END,
            CASE WHEN v_en_vi THEN v_word.word_en ELSE v_word.meaning_vi END,
            to_jsonb(v_options), array_position(v_options, v_answer) - 1
        );
    END LOOP;
END;
$function$;

CREATE OR REPLACE FUNCTION private.arena_user_score(p_match_id UUID, p_user_id UUID)
RETURNS INTEGER
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
    SELECT COALESCE(sum(turn.points), 0)::INTEGER FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = p_user_id;
$function$;

-- Coin stakes stay out of reach of young or brand-new accounts and are capped.
CREATE OR REPLACE FUNCTION private.assert_can_stake(p_user_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.users AS profile
                   WHERE profile.id = p_user_id AND profile.age >= 13) THEN
        RAISE EXCEPTION 'stake_age_restricted' USING ERRCODE = 'P0001';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.coin_ledger AS event
                   WHERE event.user_id = p_user_id AND event.kind = 'lesson_reward') THEN
        RAISE EXCEPTION 'stake_requires_lesson' USING ERRCODE = 'P0001';
    END IF;
    IF (SELECT count(*) FROM public.coin_ledger AS event
        WHERE event.user_id = p_user_id AND event.kind = 'arena_stake'
          AND event.created_at > statement_timestamp() - INTERVAL '24 hours'
          -- Declined, expired and drawn matches gave the stake back.
          AND NOT EXISTS (SELECT 1 FROM public.coin_ledger AS refund
              WHERE refund.user_id = event.user_id
                AND refund.source_key = replace(event.source_key, ':stake', ':refund'))) >= 5 THEN
        RAISE EXCEPTION 'stake_daily_limit' USING ERRCODE = 'P0001';
    END IF;
END;
$function$;

-- Caller must hold the match row lock.
CREATE OR REPLACE FUNCTION private.close_arena_match(
    p_match_id UUID, p_status TEXT, p_reason TEXT, p_winner UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
    v_player UUID;
    v_name TEXT;
    v_host_score INTEGER;
    v_guest_score INTEGER;
BEGIN
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    IF v_match.status IN ('completed', 'cancelled') THEN RETURN; END IF;

    v_host_score := private.arena_user_score(p_match_id, v_match.host_user_id);
    v_guest_score := CASE WHEN v_match.mode = 'practice'
        THEN (SELECT bot.score FROM private.arena_bot_scores AS bot WHERE bot.match_id = p_match_id)
        ELSE private.arena_user_score(p_match_id, v_match.guest_user_id) END;

    IF v_match.bet_amount > 0 THEN
        IF p_winner IS NOT NULL THEN
            PERFORM private.apply_coin_event(p_winner, v_match.bet_amount * 2,
                'arena_payout', 'arena:' || p_match_id || ':payout', 'Thắng Solo Arena');
        ELSE
            -- Refund exactly the players who actually paid, in a stable lock order.
            FOR v_player IN
                SELECT event.user_id FROM public.coin_ledger AS event
                WHERE event.source_key = 'arena:' || p_match_id || ':stake'
                  AND event.user_id IN (v_match.host_user_id, v_match.guest_user_id)
                ORDER BY event.user_id
            LOOP
                PERFORM private.apply_coin_event(v_player, v_match.bet_amount,
                    'arena_refund', 'arena:' || p_match_id || ':refund', 'Hoàn cược Solo Arena');
            END LOOP;
        END IF;
    END IF;

    UPDATE public.solo_arena_matches SET
        status = p_status, end_reason = p_reason, winner_id = p_winner,
        host_score = CASE WHEN p_status = 'completed' THEN v_host_score ELSE 0 END,
        guest_score = CASE WHEN p_status = 'completed' THEN COALESCE(v_guest_score, 0) ELSE 0 END,
        finished_at = statement_timestamp()
    WHERE id = p_match_id;

    IF v_match.mode = 'friend' AND p_status = 'completed' THEN
        FOREACH v_player IN ARRAY ARRAY[v_match.host_user_id, v_match.guest_user_id] LOOP
            SELECT profile.display_name INTO v_name FROM public.users AS profile
            WHERE profile.id = CASE WHEN v_player = v_match.host_user_id
                THEN v_match.guest_user_id ELSE v_match.host_user_id END;
            PERFORM private.notify_user(v_player, 'arena',
                CASE WHEN p_winner IS NULL THEN 'Trận Solo hòa'
                     WHEN p_winner = v_player THEN 'Bạn đã thắng Solo!'
                     ELSE 'Trận Solo đã kết thúc' END,
                'Trận với ' || v_name || ' đã có kết quả.',
                '/solo-arena/' || p_match_id, 'arena-result:' || p_match_id);
        END LOOP;
    ELSIF p_reason = 'declined' THEN
        SELECT profile.display_name INTO v_name FROM public.users AS profile
        WHERE profile.id = v_match.guest_user_id;
        PERFORM private.notify_user(v_match.host_user_id, 'arena', 'Lời thách đấu bị từ chối',
            v_name || ' chưa thể đấu lúc này.', '/solo-arena', 'arena-result:' || p_match_id);
    END IF;
END;
$function$;

-- Caller must hold the match row lock.
CREATE OR REPLACE FUNCTION private.resolve_arena_match(p_match_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
    v_host INTEGER;
    v_guest INTEGER;
BEGIN
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    IF v_match.status = 'waiting' AND v_match.expires_at <= statement_timestamp() THEN
        PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
    ELSIF v_match.status = 'in_progress' THEN
        IF v_match.host_finished_at IS NOT NULL
           AND (v_match.mode = 'practice' OR v_match.guest_finished_at IS NOT NULL) THEN
            v_host := private.arena_user_score(p_match_id, v_match.host_user_id);
            v_guest := CASE WHEN v_match.mode = 'practice'
                THEN (SELECT bot.score FROM private.arena_bot_scores AS bot WHERE bot.match_id = p_match_id)
                ELSE private.arena_user_score(p_match_id, v_match.guest_user_id) END;
            PERFORM private.close_arena_match(p_match_id, 'completed', 'finished',
                CASE WHEN v_host > v_guest THEN v_match.host_user_id
                     WHEN v_guest > v_host THEN v_match.guest_user_id END);
        ELSIF v_match.expires_at <= statement_timestamp() THEN
            IF v_match.host_finished_at IS NOT NULL THEN
                PERFORM private.close_arena_match(p_match_id, 'completed', 'forfeit', v_match.host_user_id);
            ELSIF v_match.guest_finished_at IS NOT NULL THEN
                PERFORM private.close_arena_match(p_match_id, 'completed', 'forfeit', v_match.guest_user_id);
            ELSE
                PERFORM private.close_arena_match(p_match_id, 'cancelled', 'expired', NULL);
            END IF;
        END IF;
    END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION private.lock_arena_match(p_match_id UUID, p_user_id UUID)
RETURNS public.solo_arena_matches
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_match public.solo_arena_matches%ROWTYPE;
BEGIN
    IF p_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    PERFORM 1 FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id AND p_user_id IN (match.host_user_id, match.guest_user_id)
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    PERFORM private.resolve_arena_match(p_match_id);
    SELECT match.* INTO STRICT v_match FROM public.solo_arena_matches AS match
    WHERE match.id = p_match_id;
    RETURN v_match;
END;
$function$;

CREATE OR REPLACE FUNCTION private.arena_match_json(
    p_match public.solo_arena_matches, p_viewer UUID, p_detail BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_is_host BOOLEAN := p_match.host_user_id = p_viewer;
    v_opponent UUID := CASE WHEN p_match.host_user_id = p_viewer
        THEN p_match.guest_user_id ELSE p_match.host_user_id END;
    v_done BOOLEAN := p_match.status = 'completed';
    v_result JSONB;
BEGIN
    v_result := jsonb_build_object(
        'id', p_match.id, 'mode', p_match.mode, 'status', p_match.status,
        'end_reason', p_match.end_reason, 'is_host', v_is_host,
        'bet', p_match.bet_amount, 'question_count', p_match.question_count,
        'created_at', p_match.created_at, 'expires_at', p_match.expires_at,
        'finished_at', p_match.finished_at,
        'answered', (SELECT count(*) FROM private.arena_turns AS turn
            WHERE turn.match_id = p_match.id AND turn.user_id = p_viewer
              AND turn.answered_at IS NOT NULL),
        'my_score', private.arena_user_score(p_match.id, p_viewer),
        'my_finished', CASE WHEN v_is_host THEN p_match.host_finished_at
                            ELSE p_match.guest_finished_at END IS NOT NULL,
        'opponent_finished', CASE WHEN v_is_host THEN p_match.guest_finished_at
                                  ELSE p_match.host_finished_at END IS NOT NULL,
        'opponent_score', CASE WHEN v_done THEN
            CASE WHEN v_is_host THEN p_match.guest_score ELSE p_match.host_score END END,
        'outcome', CASE WHEN NOT v_done THEN NULL
            WHEN p_match.winner_id = p_viewer THEN 'win'
            WHEN p_match.winner_id IS NULL
                 AND p_match.host_score = p_match.guest_score THEN 'draw'
            ELSE 'loss' END,
        'opponent', CASE WHEN p_match.mode = 'practice' THEN
            jsonb_build_object('id', NULL, 'name', 'Capy máy', 'avatar_url', '',
                'loadout', jsonb_build_object('pet', 'pet_capy', 'background', 'bg_meadow',
                                              'face', 'acc_round_glasses'))
        ELSE (SELECT jsonb_build_object('id', profile.id, 'name', profile.display_name,
                'avatar_url', COALESCE(profile.avatar_url, ''),
                'loadout', private.equipped_loadout(profile.id))
              FROM public.users AS profile WHERE profile.id = v_opponent) END
    );
    IF p_detail THEN
        v_result := v_result || jsonb_build_object('review', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'position', question.position, 'prompt', question.prompt,
                'answer', question.options ->> question.correct_index,
                'choice', question.options ->> turn.choice,
                'is_correct', turn.is_correct, 'points', turn.points
            ) ORDER BY question.position)
            FROM private.arena_turns AS turn
            JOIN private.arena_questions AS question
              ON question.match_id = turn.match_id AND question.position = turn.position
            WHERE turn.match_id = p_match.id AND turn.user_id = p_viewer
              AND turn.answered_at IS NOT NULL
        ), '[]'::JSONB));
    END IF;
    RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.create_arena_match(
    p_operation_id UUID, p_guest_id UUID DEFAULT NULL, p_bet INTEGER DEFAULT 0
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_old UUID;
    v_name TEXT;
    v_practice BOOLEAN := p_guest_id IS NULL;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    IF p_operation_id IS NULL OR p_bet IS NULL OR p_bet NOT BETWEEN 0 AND 200
       OR p_bet % 10 <> 0 OR (v_practice AND p_bet <> 0) OR p_guest_id = v_user THEN
        RAISE EXCEPTION 'invalid_match' USING ERRCODE = '22023';
    END IF;

    -- Serialises creation per host. Match rows are only locked while practising
    -- alone, so this never waits on an opponent's settlement.
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('arena-create:' || v_user::TEXT, 0));
    SELECT match.* INTO v_match FROM public.solo_arena_matches AS match
    WHERE match.host_user_id = v_user AND match.operation_id = p_operation_id;
    IF FOUND THEN
        IF v_match.guest_user_id IS DISTINCT FROM p_guest_id OR v_match.bet_amount <> p_bet THEN
            RAISE EXCEPTION 'operation_conflict' USING ERRCODE = '23505';
        END IF;
        RETURN private.arena_match_json(v_match, v_user, FALSE);
    END IF;

    IF v_practice THEN
        FOR v_old IN SELECT match.id FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.mode = 'practice'
              AND match.status = 'in_progress' FOR UPDATE
        LOOP
            PERFORM private.close_arena_match(v_old, 'cancelled', 'replaced', NULL);
        END LOOP;
    ELSE
        IF NOT EXISTS (
            SELECT 1 FROM public.friends AS outgoing
            JOIN public.friends AS incoming ON incoming.user_id = outgoing.friend_id
             AND incoming.friend_id = outgoing.user_id AND incoming.status = 'accepted'
            WHERE outgoing.user_id = v_user AND outgoing.friend_id = p_guest_id
              AND outgoing.status = 'accepted'
        ) THEN
            RAISE EXCEPTION 'friend_required' USING ERRCODE = '42501';
        END IF;
        IF EXISTS (SELECT 1 FROM public.solo_arena_matches AS match
                   WHERE match.status IN ('waiting', 'in_progress')
                     AND match.expires_at > statement_timestamp()
                     AND ((match.host_user_id = v_user AND match.guest_user_id = p_guest_id)
                       OR (match.host_user_id = p_guest_id AND match.guest_user_id = v_user))) THEN
            RAISE EXCEPTION 'match_already_open' USING ERRCODE = 'P0001';
        END IF;
        IF (SELECT count(*) FROM public.solo_arena_matches AS match
            WHERE match.host_user_id = v_user AND match.status = 'waiting'
              AND match.expires_at > statement_timestamp()) >= 10 THEN
            RAISE EXCEPTION 'too_many_challenges' USING ERRCODE = 'P0001';
        END IF;
    END IF;
    IF p_bet > 0 THEN PERFORM private.assert_can_stake(v_user); END IF;

    INSERT INTO public.solo_arena_matches (
        host_user_id, guest_user_id, bet_amount, mode, status, operation_id,
        created_at, accepted_at, expires_at
    ) VALUES (
        v_user, p_guest_id, p_bet, CASE WHEN v_practice THEN 'practice' ELSE 'friend' END,
        CASE WHEN v_practice THEN 'in_progress' ELSE 'waiting' END, p_operation_id,
        statement_timestamp(), CASE WHEN v_practice THEN statement_timestamp() END,
        statement_timestamp() + INTERVAL '24 hours'
    ) RETURNING * INTO v_match;
    PERFORM private.create_arena_questions(v_match.id, v_match.question_count);

    IF v_practice THEN
        INSERT INTO private.arena_bot_scores (match_id, score)
        SELECT v_match.id, sum(CASE WHEN random() < 0.6
            THEN 100 + floor(random() * 41)::INTEGER ELSE 0 END)
        FROM generate_series(1, v_match.question_count);
    ELSE
        IF p_bet > 0 THEN
            PERFORM private.apply_coin_event(v_user, -p_bet, 'arena_stake',
                'arena:' || v_match.id || ':stake', 'Đặt cược Solo Arena');
        END IF;
        SELECT profile.display_name INTO v_name FROM public.users AS profile WHERE profile.id = v_user;
        PERFORM private.notify_user(p_guest_id, 'arena', 'Lời thách đấu mới',
            v_name || ' thách bạn đấu từ vựng'
                || CASE WHEN p_bet > 0 THEN ' với ' || p_bet || ' xu vàng.' ELSE '.' END,
            '/solo-arena', 'arena-invite:' || v_match.id);
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

CREATE OR REPLACE FUNCTION public.respond_arena_match(p_match_id UUID, p_accept BOOLEAN)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_name TEXT;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.guest_user_id IS DISTINCT FROM v_user OR p_accept IS NULL THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    -- A repeated tap or an expired invite simply reports the current state.
    IF v_match.status = 'waiting' THEN
        IF p_accept THEN
            IF v_match.bet_amount > 0 THEN
                PERFORM private.assert_can_stake(v_user);
                PERFORM private.apply_coin_event(v_user, -v_match.bet_amount, 'arena_stake',
                    'arena:' || p_match_id || ':stake', 'Đặt cược Solo Arena');
            END IF;
            UPDATE public.solo_arena_matches SET status = 'in_progress',
                accepted_at = statement_timestamp(), matched_at = statement_timestamp(),
                expires_at = statement_timestamp() + INTERVAL '24 hours'
            WHERE id = p_match_id;
            SELECT profile.display_name INTO v_name FROM public.users AS profile WHERE profile.id = v_user;
            PERFORM private.notify_user(v_match.host_user_id, 'arena', 'Trận đấu bắt đầu!',
                v_name || ' đã nhận lời. Bạn có 24 giờ để hoàn thành.',
                '/solo-arena/' || p_match_id, 'arena-start:' || p_match_id);
        ELSE
            PERFORM private.close_arena_match(p_match_id, 'cancelled', 'declined', NULL);
        END IF;
        SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    END IF;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

CREATE OR REPLACE FUNCTION public.cancel_arena_match(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.host_user_id <> v_user THEN
        RAISE EXCEPTION 'match_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF v_match.status = 'in_progress' THEN
        RAISE EXCEPTION 'match_already_started' USING ERRCODE = 'P0001';
    END IF;
    PERFORM private.close_arena_match(p_match_id, 'cancelled', 'withdrawn', NULL);
    SELECT match.* INTO v_match FROM public.solo_arena_matches AS match WHERE match.id = p_match_id;
    RETURN private.arena_match_json(v_match, v_user, FALSE);
END;
$function$;

CREATE OR REPLACE FUNCTION public.list_arena_matches()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_stale UUID;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    -- Expiry is settled when either player looks, so no scheduled job is needed.
    FOR v_stale IN SELECT match.id FROM public.solo_arena_matches AS match
        WHERE v_user IN (match.host_user_id, match.guest_user_id)
          AND match.status IN ('waiting', 'in_progress')
          AND match.expires_at <= statement_timestamp()
        ORDER BY match.id
    LOOP
        PERFORM private.lock_arena_match(v_stale, v_user);
    END LOOP;
    RETURN COALESCE((
        SELECT jsonb_agg(private.arena_match_json(recent, v_user, FALSE)
                         ORDER BY recent.created_at DESC)
        FROM (SELECT match.* FROM public.solo_arena_matches AS match
              WHERE v_user IN (match.host_user_id, match.guest_user_id)
                AND match.operation_id IS NOT NULL
                AND (match.status <> 'cancelled' OR match.mode = 'friend')
              ORDER BY match.created_at DESC LIMIT 50) AS recent
    ), '[]'::JSONB);
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_arena_match(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    RETURN private.arena_match_json(private.lock_arena_match(p_match_id, v_user), v_user, TRUE);
END;
$function$;

CREATE OR REPLACE FUNCTION private.arena_turn_json(
    p_match public.solo_arena_matches, p_user UUID, p_position INTEGER
)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
    SELECT jsonb_build_object(
        'position', question.position, 'total', p_match.question_count,
        'direction', question.direction, 'prompt', question.prompt,
        'options', question.options, 'removed', to_jsonb(turn.removed),
        'shield_ready', turn.shield_ready, 'doubled', turn.doubled,
        'remaining_ms', GREATEST(0, floor(EXTRACT(EPOCH FROM
            (turn.deadline_at - clock_timestamp())) * 1000))::INTEGER,
        'score', private.arena_user_score(p_match.id, p_user),
        'used_skills', COALESCE((SELECT jsonb_agg(used.skill) FROM private.arena_skill_uses AS used
            WHERE used.match_id = p_match.id AND used.user_id = p_user), '[]'::JSONB),
        'skills', (SELECT jsonb_object_agg(item.effect_code, COALESCE(owned.quantity, 0))
            FROM public.pet_items AS item
            LEFT JOIN public.user_pet_inventory AS owned
              ON owned.item_id = item.id AND owned.user_id = p_user
            WHERE item.category = 'skill' AND item.is_active)
    )
    FROM private.arena_questions AS question
    JOIN private.arena_turns AS turn
      ON turn.match_id = question.match_id AND turn.position = question.position
     AND turn.user_id = p_user
    WHERE question.match_id = p_match.id AND question.position = p_position;
$function$;

-- Serves the current question. Reopening the app resumes the same running clock.
CREATE OR REPLACE FUNCTION public.next_arena_question(p_match_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_position INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    IF v_match.status <> 'in_progress' THEN RETURN NULL; END IF;
    SELECT count(*) + 1 INTO v_position FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.answered_at IS NOT NULL;
    IF v_position > v_match.question_count THEN RETURN NULL; END IF;
    INSERT INTO private.arena_turns (match_id, user_id, position, deadline_at)
    VALUES (p_match_id, v_user, v_position, clock_timestamp() + INTERVAL '15 seconds')
    ON CONFLICT DO NOTHING;
    RETURN private.arena_turn_json(v_match, v_user, v_position);
END;
$function$;

CREATE OR REPLACE FUNCTION public.use_arena_skill(
    p_match_id UUID, p_position INTEGER, p_skill TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_turn private.arena_turns%ROWTYPE;
    v_used private.arena_skill_uses%ROWTYPE;
    v_correct INTEGER;
BEGIN
    v_match := private.lock_arena_match(p_match_id, v_user);
    SELECT turn.* INTO v_turn FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.position = p_position;
    IF NOT FOUND OR v_match.status <> 'in_progress' THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    SELECT used.* INTO v_used FROM private.arena_skill_uses AS used
    WHERE used.match_id = p_match_id AND used.user_id = v_user AND used.skill = p_skill;
    IF FOUND THEN
        -- Retry after a lost response must not spend a second item.
        IF v_used.position = p_position THEN
            RETURN private.arena_turn_json(v_match, v_user, p_position);
        END IF;
        RAISE EXCEPTION 'skill_already_used' USING ERRCODE = 'P0001';
    END IF;
    IF v_turn.answered_at IS NOT NULL OR v_turn.deadline_at < clock_timestamp() THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    IF (SELECT count(*) FROM private.arena_skill_uses AS used
        WHERE used.match_id = p_match_id AND used.user_id = v_user) >= 2 THEN
        RAISE EXCEPTION 'skill_limit' USING ERRCODE = 'P0001';
    END IF;

    UPDATE public.user_pet_inventory AS owned SET quantity = owned.quantity - 1
    FROM public.pet_items AS item
    WHERE owned.user_id = v_user AND owned.item_id = item.id
      AND item.category = 'skill' AND item.effect_code = p_skill AND owned.quantity > 0;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'skill_not_owned' USING ERRCODE = 'P0001';
    END IF;
    INSERT INTO private.arena_skill_uses (match_id, user_id, skill, position)
    VALUES (p_match_id, v_user, p_skill, p_position);

    SELECT question.correct_index INTO v_correct FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;
    UPDATE private.arena_turns SET
        deadline_at = deadline_at + CASE WHEN p_skill = 'time'
            THEN INTERVAL '10 seconds' ELSE INTERVAL '0 seconds' END,
        shield_ready = shield_ready OR p_skill = 'shield',
        doubled = doubled OR p_skill = 'double',
        removed = CASE WHEN p_skill = 'fifty' THEN (
            SELECT array_agg(wrong.value) FROM (
                SELECT value FROM generate_series(0, 3) AS value
                WHERE value <> v_correct ORDER BY random() LIMIT 2
            ) AS wrong
        ) ELSE removed END
    WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
    RETURN private.arena_turn_json(v_match, v_user, p_position);
END;
$function$;

-- p_choice NULL means the player ran out of time.
CREATE OR REPLACE FUNCTION public.answer_arena_question(
    p_match_id UUID, p_position INTEGER, p_choice INTEGER
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_match public.solo_arena_matches%ROWTYPE;
    v_turn private.arena_turns%ROWTYPE;
    v_correct INTEGER;
    v_choice INTEGER := p_choice;
    v_is_correct BOOLEAN;
    v_points INTEGER := 0;
BEGIN
    IF p_choice IS NOT NULL AND p_choice NOT BETWEEN 0 AND 3 THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;
    v_match := private.lock_arena_match(p_match_id, v_user);
    SELECT turn.* INTO v_turn FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.position = p_position;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    SELECT question.correct_index INTO v_correct FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;

    IF v_turn.answered_at IS NULL THEN
        IF v_match.status <> 'in_progress' THEN
            RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
        END IF;
        -- Two seconds of grace cover network travel, never extra bonus points.
        IF v_turn.deadline_at + INTERVAL '2 seconds' < clock_timestamp() THEN
            v_choice := NULL;
        END IF;
        v_is_correct := v_choice IS NOT DISTINCT FROM v_correct;
        IF NOT v_is_correct AND v_choice IS NOT NULL AND v_turn.shield_ready THEN
            UPDATE private.arena_turns SET shield_ready = FALSE,
                removed = array_append(removed, v_choice)
            WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
            RETURN jsonb_build_object('retry', TRUE,
                'turn', private.arena_turn_json(v_match, v_user, p_position));
        END IF;
        IF v_is_correct THEN
            v_points := 100 + LEAST(50, GREATEST(0, floor(50 * EXTRACT(EPOCH FROM
                (v_turn.deadline_at - clock_timestamp())) / 15)::INTEGER));
            IF v_turn.doubled THEN v_points := v_points * 2; END IF;
        END IF;
        UPDATE private.arena_turns SET answered_at = clock_timestamp(),
            choice = v_choice, is_correct = v_is_correct, points = v_points
        WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
        IF p_position = v_match.question_count THEN
            UPDATE public.solo_arena_matches SET
                host_finished_at = CASE WHEN host_user_id = v_user
                    THEN clock_timestamp() ELSE host_finished_at END,
                guest_finished_at = CASE WHEN guest_user_id = v_user
                    THEN clock_timestamp() ELSE guest_finished_at END
            WHERE id = p_match_id;
            PERFORM private.resolve_arena_match(p_match_id);
        END IF;
    ELSE
        -- A repeated submission returns the recorded verdict.
        v_is_correct := v_turn.is_correct;
        v_points := v_turn.points;
        v_choice := v_turn.choice;
    END IF;
    RETURN jsonb_build_object('retry', FALSE, 'is_correct', v_is_correct,
        'choice', v_choice, 'correct_index', v_correct, 'points', v_points,
        'score', private.arena_user_score(p_match_id, v_user),
        'finished', p_position = v_match.question_count);
END;
$function$;

REVOKE ALL ON FUNCTION
    private.create_arena_questions(UUID, INTEGER),
    private.arena_user_score(UUID, UUID),
    private.assert_can_stake(UUID),
    private.close_arena_match(UUID, TEXT, TEXT, UUID),
    private.resolve_arena_match(UUID),
    private.lock_arena_match(UUID, UUID),
    private.arena_match_json(public.solo_arena_matches, UUID, BOOLEAN),
    private.arena_turn_json(public.solo_arena_matches, UUID, INTEGER),
    public.create_arena_match(UUID, UUID, INTEGER),
    public.respond_arena_match(UUID, BOOLEAN),
    public.cancel_arena_match(UUID),
    public.list_arena_matches(),
    public.get_arena_match(UUID),
    public.next_arena_question(UUID),
    public.use_arena_skill(UUID, INTEGER, TEXT),
    public.answer_arena_question(UUID, INTEGER, INTEGER)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.create_arena_match(UUID, UUID, INTEGER),
    public.respond_arena_match(UUID, BOOLEAN),
    public.cancel_arena_match(UUID),
    public.list_arena_matches(),
    public.get_arena_match(UUID),
    public.next_arena_question(UUID),
    public.use_arena_skill(UUID, INTEGER, TEXT),
    public.answer_arena_question(UUID, INTEGER, INTEGER)
TO authenticated;

CREATE OR REPLACE FUNCTION public.list_period_yuzu_leaderboard(
    p_period TEXT, p_day DATE DEFAULT NULL
)
RETURNS TABLE (
    user_id UUID, display_name TEXT, avatar_url TEXT,
    period_yuzu BIGINT, rank_position BIGINT, period_start DATE
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_time_zone TEXT;
    v_day DATE;
    v_start DATE;
    v_end DATE;
    v_from TIMESTAMPTZ;
    v_until TIMESTAMPTZ;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'Authentication required' USING ERRCODE = '42501';
    END IF;
    -- Support the existing settings schema without a timezone column.
    SELECT to_jsonb(settings) ->> 'time_zone' INTO v_time_zone
    FROM public.user_settings AS settings WHERE settings.user_id = v_user;
    v_time_zone := COALESCE(NULLIF(v_time_zone, ''), 'Asia/Ho_Chi_Minh');
    v_day := COALESCE(p_day, (statement_timestamp() AT TIME ZONE v_time_zone)::DATE);
    CASE p_period
        WHEN 'total' THEN v_start := NULL; v_end := NULL;
        WHEN 'day' THEN v_start := v_day; v_end := v_day + 1;
        WHEN 'week' THEN
            v_start := v_day - (EXTRACT(ISODOW FROM v_day)::INTEGER - 1);
            v_end := v_start + 7;
        WHEN 'month' THEN
            v_start := date_trunc('month', v_day::TIMESTAMP)::DATE;
            v_end := (v_start + INTERVAL '1 month')::DATE;
        ELSE
            RAISE EXCEPTION 'Period must be total, day, week or month'
                USING ERRCODE = '22023';
    END CASE;
    v_from := v_start::TIMESTAMP AT TIME ZONE v_time_zone;
    v_until := v_end::TIMESTAMP AT TIME ZONE v_time_zone;
    RETURN QUERY
    WITH candidates AS (
        SELECT v_user AS candidate_id
        UNION
        SELECT outgoing.friend_id
        FROM public.friends AS outgoing
        JOIN public.friends AS incoming
          ON incoming.user_id = outgoing.friend_id
         AND incoming.friend_id = outgoing.user_id
         AND incoming.status = 'accepted'
        WHERE outgoing.user_id = v_user AND outgoing.status = 'accepted'
    ), scores AS (
        SELECT candidate.candidate_id,
            CASE WHEN p_period = 'total' THEN profile.total_coins::BIGINT
                 -- Agreed formula: earned + arena won - arena lost, never below zero.
                 ELSE GREATEST(0, COALESCE(sum(ledger.wallet_yuzu), 0)::BIGINT + (
                     SELECT COALESCE(sum(CASE
                         WHEN played.winner_id = candidate.candidate_id
                             THEN played.bet_amount ELSE -played.bet_amount END), 0)
                     FROM public.solo_arena_matches AS played
                     WHERE candidate.candidate_id IN (played.host_user_id, played.guest_user_id)
                       AND played.status = 'completed'
                       AND played.winner_id IS NOT NULL
                       AND played.bet_amount > 0
                       AND played.finished_at >= v_from
                       AND played.finished_at < v_until
                 )) END AS score
        FROM candidates AS candidate
        JOIN public.users AS profile ON profile.id = candidate.candidate_id
        LEFT JOIN public.yuzu_reward_ledger AS ledger
          ON p_period <> 'total' AND ledger.user_id = candidate.candidate_id
         AND ledger.created_at >= v_from AND ledger.created_at < v_until
        GROUP BY candidate.candidate_id, profile.total_coins
    ), ranked AS (
        SELECT scores.candidate_id, scores.score,
            rank() OVER (ORDER BY scores.score DESC) AS resolved_rank
        FROM scores
    )
    SELECT ranked.candidate_id, profile.display_name, profile.avatar_url,
        ranked.score, ranked.resolved_rank, v_start
    FROM ranked JOIN public.users AS profile ON profile.id = ranked.candidate_id
    ORDER BY ranked.resolved_rank, ranked.candidate_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.list_period_yuzu_leaderboard(TEXT, DATE)
TO authenticated;
