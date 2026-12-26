-- Six arena games on the same server rules: the server still owns the question,
-- the clock, the grading and the stakes. Pairs and spelling are answered with a
-- text instead of one of four options.

ALTER TABLE public.solo_arena_matches
    ADD COLUMN game TEXT NOT NULL DEFAULT 'quiz' CHECK (
        game IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen')
    );

INSERT INTO private.arena_words (topic, word_en, meaning_vi) VALUES
    ('nhà cửa', 'bed', 'cái giường'),
    ('nhà cửa', 'book', 'quyển sách'),
    ('nhà cửa', 'bottle', 'cái chai'),
    ('nhà cửa', 'candle', 'cây nến'),
    ('nhà cửa', 'clock', 'đồng hồ treo tường'),
    ('nhà cửa', 'door', 'cánh cửa'),
    ('nhà cửa', 'envelope', 'phong bì'),
    ('nhà cửa', 'key', 'chìa khóa'),
    ('nhà cửa', 'ladder', 'cái thang'),
    ('nhà cửa', 'lamp', 'cái đèn'),
    ('nhà cửa', 'mirror', 'cái gương'),
    ('nhà cửa', 'pillow', 'cái gối'),
    ('nhà cửa', 'roof', 'mái nhà'),
    ('nhà cửa', 'table', 'cái bàn'),
    ('nhà cửa', 'towel', 'khăn tắm'),
    ('nhà cửa', 'window', 'cửa sổ'),
    ('nhà cửa', 'wheel', 'bánh xe'),
    ('nhà cửa', 'umbrella', 'cái ô'),
    ('nhà cửa', 'hammer', 'cái búa'),
    ('nhà cửa', 'iron', 'bàn ủi'),
    ('quần áo', 'boots', 'đôi ủng'),
    ('quần áo', 'coat', 'áo khoác dài'),
    ('quần áo', 'dress', 'váy liền'),
    ('quần áo', 'glove', 'găng tay'),
    ('quần áo', 'hat', 'cái mũ'),
    ('quần áo', 'helmet', 'mũ bảo hiểm'),
    ('quần áo', 'jacket', 'áo khoác'),
    ('quần áo', 'necklace', 'vòng cổ'),
    ('quần áo', 'ring', 'chiếc nhẫn'),
    ('quần áo', 'shirt', 'áo sơ mi'),
    ('quần áo', 'shoe', 'chiếc giày'),
    ('quần áo', 'uniform', 'đồng phục'),
    ('quần áo', 'wallet', 'cái ví'),
    ('cơ thể', 'ankle', 'mắt cá chân'),
    ('cơ thể', 'arm', 'cánh tay'),
    ('cơ thể', 'ear', 'cái tai'),
    ('cơ thể', 'elbow', 'khuỷu tay'),
    ('cơ thể', 'eye', 'con mắt'),
    ('cơ thể', 'finger', 'ngón tay'),
    ('cơ thể', 'foot', 'bàn chân'),
    ('cơ thể', 'knee', 'đầu gối'),
    ('cơ thể', 'nose', 'cái mũi'),
    ('cơ thể', 'shoulder', 'bờ vai'),
    ('cơ thể', 'tooth', 'cái răng'),
    ('cơ thể', 'tongue', 'cái lưỡi'),
    ('thiên nhiên', 'cloud', 'đám mây'),
    ('thiên nhiên', 'earth', 'trái đất'),
    ('thiên nhiên', 'flower', 'bông hoa'),
    ('thiên nhiên', 'forest', 'khu rừng'),
    ('thiên nhiên', 'garden', 'khu vườn'),
    ('thiên nhiên', 'ice', 'nước đá'),
    ('thiên nhiên', 'lake', 'cái hồ'),
    ('thiên nhiên', 'leaf', 'chiếc lá'),
    ('thiên nhiên', 'moon', 'mặt trăng'),
    ('thiên nhiên', 'nest', 'tổ chim'),
    ('thiên nhiên', 'river', 'dòng sông'),
    ('thiên nhiên', 'rock', 'tảng đá'),
    ('thiên nhiên', 'sand', 'cát'),
    ('thiên nhiên', 'star', 'ngôi sao'),
    ('thiên nhiên', 'tree', 'cái cây'),
    ('thiên nhiên', 'wind', 'cơn gió'),
    ('đồ ăn', 'apple', 'quả táo'),
    ('đồ ăn', 'cake', 'bánh ngọt'),
    ('đồ ăn', 'carrot', 'cà rốt'),
    ('đồ ăn', 'corn', 'bắp ngô'),
    ('đồ ăn', 'egg', 'quả trứng'),
    ('đồ ăn', 'juice', 'nước ép'),
    ('đồ ăn', 'lemon', 'quả chanh'),
    ('đồ ăn', 'milk', 'sữa'),
    ('đồ ăn', 'onion', 'củ hành'),
    ('đồ ăn', 'orange', 'quả cam'),
    ('đồ ăn', 'potato', 'khoai tây'),
    ('đồ ăn', 'rice', 'cơm'),
    ('đồ ăn', 'salt', 'muối'),
    ('đồ ăn', 'sugar', 'đường'),
    ('đồ ăn', 'tomato', 'cà chua'),
    ('đồ ăn', 'vegetable', 'rau củ'),
    ('đồ ăn', 'yogurt', 'sữa chua'),
    ('động vật', 'ant', 'con kiến'),
    ('động vật', 'bear', 'con gấu'),
    ('động vật', 'duck', 'con vịt'),
    ('động vật', 'eagle', 'đại bàng'),
    ('động vật', 'elephant', 'con voi'),
    ('động vật', 'giraffe', 'hươu cao cổ'),
    ('động vật', 'goat', 'con dê'),
    ('động vật', 'horse', 'con ngựa'),
    ('động vật', 'insect', 'côn trùng'),
    ('động vật', 'kangaroo', 'chuột túi'),
    ('động vật', 'lion', 'sư tử'),
    ('động vật', 'monkey', 'con khỉ'),
    ('động vật', 'rabbit', 'con thỏ'),
    ('động vật', 'shark', 'cá mập'),
    ('động vật', 'tiger', 'con hổ'),
    ('động vật', 'wolf', 'con sói'),
    ('động vật', 'zebra', 'ngựa vằn'),
    ('thành phố', 'airplane', 'máy bay'),
    ('thành phố', 'bus', 'xe buýt'),
    ('thành phố', 'hospital', 'bệnh viện'),
    ('thành phố', 'hotel', 'khách sạn'),
    ('thành phố', 'kitchen', 'nhà bếp'),
    ('thành phố', 'market', 'cái chợ'),
    ('thành phố', 'museum', 'bảo tàng'),
    ('thành phố', 'office', 'văn phòng'),
    ('thành phố', 'restaurant', 'nhà hàng'),
    ('thành phố', 'road', 'con đường'),
    ('thành phố', 'school', 'trường học'),
    ('thành phố', 'station', 'nhà ga'),
    ('thành phố', 'train', 'tàu hỏa'),
    ('thành phố', 'truck', 'xe tải'),
    ('thành phố', 'village', 'ngôi làng'),
    ('thành phố', 'yacht', 'du thuyền'),
    ('thành phố', 'yard', 'cái sân'),
    ('con người', 'uncle', 'chú'),
    ('con người', 'aunt', 'cô'),
    ('con người', 'nephew', 'cháu trai'),
    ('con người', 'neighbor', 'hàng xóm'),
    ('con người', 'doctor', 'bác sĩ'),
    ('con người', 'dentist', 'nha sĩ'),
    ('con người', 'engineer', 'kỹ sư'),
    ('con người', 'king', 'nhà vua'),
    ('con người', 'queen', 'nữ hoàng'),
    ('con người', 'teacher', 'giáo viên'),
    ('con người', 'student', 'học sinh'),
    ('con người', 'waiter', 'bồi bàn'),
    ('giải trí', 'drum', 'cái trống'),
    ('giải trí', 'guitar', 'đàn ghi ta'),
    ('giải trí', 'violin', 'đàn vĩ cầm'),
    ('giải trí', 'kite', 'con diều'),
    ('giải trí', 'gift', 'món quà'),
    ('giải trí', 'game', 'trò chơi'),
    ('giải trí', 'movie', 'bộ phim'),
    ('giải trí', 'party', 'bữa tiệc'),
    ('giải trí', 'puzzle', 'trò xếp hình'),
    ('giải trí', 'robot', 'người máy'),
    ('giải trí', 'balloon', 'bóng bay'),
    ('giải trí', 'toy', 'đồ chơi')
ON CONFLICT DO NOTHING;

ALTER TABLE private.arena_questions
    DROP CONSTRAINT arena_questions_options_check,
    DROP CONSTRAINT arena_questions_correct_index_check,
    ALTER COLUMN correct_index DROP NOT NULL,
    ADD COLUMN note TEXT,
    ADD COLUMN answer_text TEXT,
    ADD CONSTRAINT arena_questions_answer_check CHECK (
        CASE WHEN answer_text IS NULL
            THEN jsonb_array_length(options) = 4 AND correct_index IS NOT NULL
                 AND correct_index BETWEEN 0 AND 3
            ELSE correct_index IS NULL END
    );
COMMENT ON COLUMN private.arena_questions.answer_text IS
    'Spelling: the word. Pairs: for each prompt word, the index of its meaning.';
ALTER TABLE private.arena_turns
    ADD COLUMN answer_text TEXT CHECK (length(answer_text) <= 40),
    ADD COLUMN hinted BOOLEAN NOT NULL DEFAULT FALSE;

-- Pairs and spelling need more taps per question.
CREATE OR REPLACE FUNCTION private.arena_seconds(p_game TEXT)
RETURNS INTEGER
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $function$
    SELECT CASE WHEN p_game IN ('pairs', 'scramble') THEN 25 ELSE 15 END;
$function$;

-- What a player reads in the review for a text answer.
CREATE OR REPLACE FUNCTION private.arena_answer_label(p_game TEXT, p_options JSONB, p_answer TEXT)
RETURNS TEXT
LANGUAGE sql IMMUTABLE SET search_path = ''
AS $function$
    SELECT CASE WHEN p_game = 'pairs' THEN (
        SELECT string_agg(p_options ->> digit::INTEGER, ', ' ORDER BY place)
        FROM regexp_split_to_table(p_answer, '') WITH ORDINALITY AS chosen(digit, place)
    ) ELSE p_answer END;
$function$;
CREATE OR REPLACE FUNCTION private.create_arena_quiz(p_match_id UUID, p_count INTEGER)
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

CREATE OR REPLACE FUNCTION private.create_arena_questions(
    p_match_id UUID, p_count INTEGER, p_game TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
    v_word private.arena_words%ROWTYPE;
    v_next private.arena_words%ROWTYPE;
    v_used TEXT[] := '{}';
    v_options TEXT[];
    v_words TEXT[];
    v_meanings TEXT[];
    v_answer TEXT;
    v_at INTEGER;
BEGIN
    IF p_game = 'quiz' THEN
        PERFORM private.create_arena_quiz(p_match_id, p_count);
        RETURN;
    END IF;

    IF p_game = 'chain' THEN
        SELECT word.* INTO STRICT v_word FROM private.arena_words AS word
        WHERE word.word_en ~ '^[a-z]+$' ORDER BY random() LIMIT 1;
        FOR v_position IN 1..p_count LOOP
            v_used := v_used || v_word.word_en;
            -- A used word only returns when its letter has nothing else left.
            SELECT word.* INTO STRICT v_next FROM private.arena_words AS word
            WHERE word.word_en ~ '^[a-z]+$' AND word.word_en <> v_word.word_en
              AND left(word.word_en, 1) = right(v_word.word_en, 1)
            ORDER BY word.word_en = ANY (v_used), random() LIMIT 1;
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_next.word_en AS label
                UNION ALL
                (SELECT word.word_en FROM private.arena_words AS word
                 WHERE word.word_en ~ '^[a-z]+$' AND word.word_en <> v_word.word_en
                   AND left(word.word_en, 1) <> right(v_word.word_en, 1)
                 ORDER BY random() LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, note, options, correct_index
            ) VALUES (p_match_id, v_position, 'en_vi', v_word.word_en, v_word.meaning_vi,
                to_jsonb(v_options), array_position(v_options, v_next.word_en) - 1);
            v_word := v_next;
        END LOOP;
        RETURN;
    END IF;

    FOR v_position IN 1..p_count LOOP
        IF p_game = 'pairs' THEN
            SELECT array_agg(picked.word_en), array_agg(picked.meaning_vi)
            INTO v_words, v_meanings
            FROM (SELECT word.word_en, word.meaning_vi FROM private.arena_words AS word
                  WHERE word.word_en <> ALL (v_used) ORDER BY random() LIMIT 4) AS picked;
            v_used := v_used || v_words;
            SELECT array_agg(shuffled.label ORDER BY random()) INTO v_options
            FROM unnest(v_meanings) AS shuffled(label);
            SELECT string_agg((array_position(v_options, meaning.label) - 1)::TEXT, ''
                              ORDER BY meaning.place) INTO v_answer
            FROM unnest(v_meanings) WITH ORDINALITY AS meaning(label, place);
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, answer_text
            ) VALUES (p_match_id, v_position, 'en_vi', array_to_string(v_words, '|'),
                to_jsonb(v_options), v_answer);
            CONTINUE;
        END IF;

        SELECT word.* INTO STRICT v_word FROM private.arena_words AS word
        WHERE word.word_en ~ '^[a-z]{4,8}$' AND word.word_en <> ALL (v_used)
        ORDER BY random() LIMIT 1;
        v_used := v_used || v_word.word_en;

        IF p_game = 'scramble' THEN
            LOOP
                SELECT array_agg(letter.label ORDER BY random()) INTO v_options
                FROM regexp_split_to_table(v_word.word_en, '') AS letter(label);
                EXIT WHEN array_to_string(v_options, '') <> v_word.word_en;
            END LOOP;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, answer_text
            ) VALUES (p_match_id, v_position, 'vi_en', v_word.meaning_vi,
                to_jsonb(v_options), v_word.word_en);
        ELSIF p_game = 'missing' THEN
            v_at := 2 + floor(random() * (length(v_word.word_en) - 1))::INTEGER;
            v_answer := substr(v_word.word_en, v_at, 1);
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_answer AS label
                UNION ALL
                -- Letters that would spell another word of the bank stay out.
                (SELECT letter.label FROM regexp_split_to_table('abcdefghiklmnoprstuwy', '')
                    AS letter(label)
                 WHERE letter.label <> v_answer AND NOT EXISTS (
                    SELECT 1 FROM private.arena_words AS word
                    WHERE word.word_en = overlay(v_word.word_en PLACING letter.label FROM v_at FOR 1))
                 ORDER BY (letter.label ~ '[aeiouy]') = (v_answer ~ '[aeiouy]') DESC, random()
                 LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, note, options, correct_index
            ) VALUES (p_match_id, v_position, 'vi_en',
                overlay(v_word.word_en PLACING '_' FROM v_at FOR 1), v_word.meaning_vi,
                to_jsonb(v_options), array_position(v_options, v_answer) - 1);
        ELSE
            SELECT array_agg(choice.label ORDER BY random()) INTO v_options FROM (
                SELECT v_word.meaning_vi AS label
                UNION ALL
                (SELECT word.meaning_vi FROM private.arena_words AS word
                 WHERE word.topic = v_word.topic AND word.word_en <> v_word.word_en
                 ORDER BY random() LIMIT 3)
            ) AS choice;
            INSERT INTO private.arena_questions (
                match_id, position, direction, prompt, options, correct_index
            ) VALUES (p_match_id, v_position, 'en_vi', v_word.word_en,
                to_jsonb(v_options), array_position(v_options, v_word.meaning_vi) - 1);
        END IF;
    END LOOP;
END;
$function$;
DROP FUNCTION private.create_arena_questions(UUID, INTEGER);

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
        'id', p_match.id, 'mode', p_match.mode, 'game', p_match.game, 'status', p_match.status,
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
                'position', question.position, 'prompt', replace(question.prompt, '|', ', '),
                'answer', COALESCE(question.options ->> question.correct_index,
                    private.arena_answer_label(p_match.game, question.options, question.answer_text)),
                'choice', COALESCE(question.options ->> turn.choice,
                    private.arena_answer_label(p_match.game, question.options, turn.answer_text)),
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

DROP FUNCTION public.create_arena_match(UUID, UUID, INTEGER);
CREATE OR REPLACE FUNCTION public.create_arena_match(
    p_operation_id UUID, p_guest_id UUID DEFAULT NULL, p_bet INTEGER DEFAULT 0,
    p_game TEXT DEFAULT 'quiz'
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
       OR p_bet % 10 <> 0 OR (v_practice AND p_bet <> 0) OR p_guest_id = v_user
       OR p_game IS NULL
       OR p_game NOT IN ('quiz', 'chain', 'pairs', 'scramble', 'missing', 'listen') THEN
        RAISE EXCEPTION 'invalid_match' USING ERRCODE = '22023';
    END IF;

    -- Serialises creation per host. Match rows are only locked while practising
    -- alone, so this never waits on an opponent's settlement.
    PERFORM pg_catalog.pg_advisory_xact_lock(
        pg_catalog.hashtextextended('arena-create:' || v_user::TEXT, 0));
    SELECT match.* INTO v_match FROM public.solo_arena_matches AS match
    WHERE match.host_user_id = v_user AND match.operation_id = p_operation_id;
    IF FOUND THEN
        IF v_match.guest_user_id IS DISTINCT FROM p_guest_id OR v_match.bet_amount <> p_bet
           OR v_match.game <> p_game THEN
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
        host_user_id, guest_user_id, bet_amount, mode, game, status, operation_id,
        created_at, accepted_at, expires_at
    ) VALUES (
        v_user, p_guest_id, p_bet, CASE WHEN v_practice THEN 'practice' ELSE 'friend' END, p_game,
        CASE WHEN v_practice THEN 'in_progress' ELSE 'waiting' END, p_operation_id,
        statement_timestamp(), CASE WHEN v_practice THEN statement_timestamp() END,
        statement_timestamp() + INTERVAL '24 hours'
    ) RETURNING * INTO v_match;
    PERFORM private.create_arena_questions(v_match.id, v_match.question_count, p_game);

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
        'game', p_match.game,
        'position', question.position, 'total', p_match.question_count,
        'direction', question.direction, 'prompt', question.prompt,
        'note', question.note,
        'options', question.options, 'removed', to_jsonb(turn.removed),
        'hint', CASE WHEN turn.hinted THEN
            left(question.answer_text, (length(question.answer_text) + 1) / 2) END,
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
    VALUES (p_match_id, v_user, v_position, clock_timestamp()
        + private.arena_seconds(v_match.game) * INTERVAL '1 second')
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
        -- Without options, half of the answer is shown instead.
        hinted = hinted OR (p_skill = 'fifty' AND v_correct IS NULL),
        removed = CASE WHEN p_skill = 'fifty' AND v_correct IS NOT NULL THEN (
            SELECT array_agg(wrong.value) FROM (
                SELECT value FROM generate_series(0, 3) AS value
                WHERE value <> v_correct ORDER BY random() LIMIT 2
            ) AS wrong
        ) ELSE removed END
    WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
    RETURN private.arena_turn_json(v_match, v_user, p_position);
END;
$function$;

DROP FUNCTION public.answer_arena_question(UUID, INTEGER, INTEGER);
-- Both answers NULL means the player ran out of time.
CREATE OR REPLACE FUNCTION public.answer_arena_question(
    p_match_id UUID, p_position INTEGER, p_choice INTEGER DEFAULT NULL,
    p_text TEXT DEFAULT NULL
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
    v_answer TEXT;
    v_text TEXT := lower(btrim(p_text));
    v_is_correct BOOLEAN;
    v_points INTEGER := 0;
BEGIN
    IF p_choice IS NOT NULL AND p_choice NOT BETWEEN 0 AND 3 OR length(p_text) > 40 THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;
    v_match := private.lock_arena_match(p_match_id, v_user);
    SELECT turn.* INTO v_turn FROM private.arena_turns AS turn
    WHERE turn.match_id = p_match_id AND turn.user_id = v_user AND turn.position = p_position;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
    END IF;
    SELECT question.correct_index, question.answer_text INTO v_correct, v_answer
    FROM private.arena_questions AS question
    WHERE question.match_id = p_match_id AND question.position = p_position;
    IF (v_answer IS NULL AND p_text IS NOT NULL) OR (v_answer IS NOT NULL AND p_choice IS NOT NULL) THEN
        RAISE EXCEPTION 'invalid_choice' USING ERRCODE = '22023';
    END IF;

    IF v_turn.answered_at IS NULL THEN
        IF v_match.status <> 'in_progress' THEN
            RAISE EXCEPTION 'turn_closed' USING ERRCODE = 'P0001';
        END IF;
        -- Two seconds of grace cover network travel, never extra bonus points.
        IF v_turn.deadline_at + INTERVAL '2 seconds' < clock_timestamp() THEN
            v_choice := NULL;
            v_text := NULL;
        END IF;
        v_is_correct := COALESCE(CASE WHEN v_answer IS NULL
            THEN v_choice = v_correct ELSE v_text = v_answer END, FALSE);
        IF NOT v_is_correct AND (v_choice IS NOT NULL OR v_text IS NOT NULL)
           AND v_turn.shield_ready THEN
            UPDATE private.arena_turns SET shield_ready = FALSE,
                removed = CASE WHEN v_choice IS NULL THEN removed
                    ELSE array_append(removed, v_choice) END
            WHERE match_id = p_match_id AND user_id = v_user AND position = p_position;
            RETURN jsonb_build_object('retry', TRUE,
                'turn', private.arena_turn_json(v_match, v_user, p_position));
        END IF;
        IF v_is_correct THEN
            -- The bonus covers the first 15 seconds in every game.
            v_points := 100 + LEAST(50, GREATEST(0, floor(50 * (EXTRACT(EPOCH FROM
                (v_turn.deadline_at - clock_timestamp()))
                + 15 - private.arena_seconds(v_match.game)) / 15)::INTEGER));
            IF v_turn.doubled THEN v_points := v_points * 2; END IF;
        END IF;
        UPDATE private.arena_turns SET answered_at = clock_timestamp(),
            choice = v_choice, answer_text = v_text, is_correct = v_is_correct, points = v_points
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
        v_text := v_turn.answer_text;
    END IF;
    RETURN jsonb_build_object('retry', FALSE, 'is_correct', v_is_correct,
        'choice', v_choice, 'correct_index', v_correct,
        'answer', v_answer, 'timed_out', v_choice IS NULL AND v_text IS NULL, 'points', v_points,
        'score', private.arena_user_score(p_match_id, v_user),
        'finished', p_position = v_match.question_count);
END;
$function$;

REVOKE ALL ON FUNCTION
    private.arena_seconds(TEXT),
    private.arena_answer_label(TEXT, JSONB, TEXT),
    private.create_arena_quiz(UUID, INTEGER),
    private.create_arena_questions(UUID, INTEGER, TEXT),
    public.create_arena_match(UUID, UUID, INTEGER, TEXT),
    public.answer_arena_question(UUID, INTEGER, INTEGER, TEXT)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.create_arena_match(UUID, UUID, INTEGER, TEXT),
    public.answer_arena_question(UUID, INTEGER, INTEGER, TEXT)
TO authenticated;
