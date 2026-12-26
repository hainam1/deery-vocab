-- Link challenges: ten questions in sixty seconds, shared as a link. A visitor
-- plays without an account; the server owns the clock, the score and the
-- answers. Signing up afterwards keeps the score and brings one gift pet.
--
-- open_, start_, answer_ and finish_ are the only functions anon may call.

-- 'social_reward': coins from inviting friends and from group features.
ALTER TABLE public.coin_ledger DROP CONSTRAINT coin_ledger_kind_check;
ALTER TABLE public.coin_ledger ADD CONSTRAINT coin_ledger_kind_check CHECK (
    kind IN ('opening', 'lesson_reward', 'streak_milestone', 'shop_purchase',
        'arena_stake', 'arena_refund', 'arena_payout', 'adjustment', 'quest_reward',
        'social_reward')
);

CREATE TABLE private.challenge_links (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    code TEXT NOT NULL UNIQUE CHECK (code ~ '^[a-f0-9]{10}$'),
    host_user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
    created_day DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp(),
    expires_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX challenge_links_host_idx
    ON private.challenge_links (host_user_id, created_at DESC);

CREATE TABLE private.challenge_questions (
    challenge_id UUID NOT NULL REFERENCES private.challenge_links(id) ON DELETE CASCADE,
    position INTEGER NOT NULL CHECK (position BETWEEN 1 AND 10),
    prompt TEXT NOT NULL,
    options JSONB NOT NULL CHECK (jsonb_array_length(options) = 4),
    correct_index INTEGER NOT NULL CHECK (correct_index BETWEEN 0 AND 3),
    PRIMARY KEY (challenge_id, position)
);

-- The id of a visitor's attempt is known only to the browser that plays it.
CREATE TABLE private.challenge_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_id UUID NOT NULL REFERENCES private.challenge_links(id) ON DELETE CASCADE,
    user_id UUID REFERENCES public.users(id) ON DELETE CASCADE,
    -- Visitors never type a name; the app turns this number into an animal.
    guest_number INTEGER NOT NULL,
    started_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished_at TIMESTAMPTZ,
    claimed_at TIMESTAMPTZ
);
CREATE UNIQUE INDEX challenge_attempts_one_per_user
    ON private.challenge_attempts (challenge_id, user_id) WHERE user_id IS NOT NULL;
CREATE INDEX challenge_attempts_challenge_idx
    ON private.challenge_attempts (challenge_id);

CREATE TABLE private.challenge_answers (
    attempt_id UUID NOT NULL REFERENCES private.challenge_attempts(id) ON DELETE CASCADE,
    position INTEGER NOT NULL,
    choice INTEGER NOT NULL CHECK (choice BETWEEN 0 AND 3),
    is_correct BOOLEAN NOT NULL,
    points INTEGER NOT NULL,
    answered_at TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (attempt_id, position)
);

-- One gift per account, ever.
CREATE TABLE private.challenge_gifts (
    user_id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    host_user_id UUID REFERENCES public.users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp()
);
CREATE INDEX challenge_gifts_host_idx ON private.challenge_gifts (host_user_id);

ALTER TABLE private.challenge_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.challenge_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.challenge_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.challenge_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.challenge_gifts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.challenge_links, private.challenge_questions,
    private.challenge_attempts, private.challenge_answers, private.challenge_gifts
    FROM PUBLIC, anon, authenticated;

CREATE FUNCTION private.challenge_seconds() RETURNS INTEGER
LANGUAGE sql IMMUTABLE SET search_path = '' AS $$ SELECT 60 $$;

-- An attempt is over when it was closed or when its minute has passed. Three
-- seconds of grace belong to the network, not to the player.
CREATE FUNCTION private.challenge_attempt_over(p_attempt private.challenge_attempts)
RETURNS BOOLEAN LANGUAGE sql STABLE SET search_path = '' AS $$
    SELECT p_attempt.finished_at IS NOT NULL OR clock_timestamp() >
        p_attempt.started_at + make_interval(secs => private.challenge_seconds() + 3);
$$;

CREATE FUNCTION private.challenge_score(p_attempt_id UUID)
RETURNS INTEGER LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT COALESCE(sum(answer.points), 0)::INTEGER
    FROM private.challenge_answers AS answer WHERE answer.attempt_id = p_attempt_id;
$$;

CREATE FUNCTION private.challenge_attempt_json(p_attempt private.challenge_attempts)
RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT jsonb_build_object(
        'id', p_attempt.id,
        'score', private.challenge_score(p_attempt.id),
        'correct', (SELECT count(*) FROM private.challenge_answers AS answer
            WHERE answer.attempt_id = p_attempt.id AND answer.is_correct),
        'answered', (SELECT count(*) FROM private.challenge_answers AS answer
            WHERE answer.attempt_id = p_attempt.id),
        'finished', private.challenge_attempt_over(p_attempt),
        'guest_number', p_attempt.guest_number,
        'is_guest', p_attempt.user_id IS NULL
    );
$$;

-- What the page behind the link shows. Never contains questions or answers.
CREATE FUNCTION private.challenge_link_json(
    p_link private.challenge_links, p_user UUID, p_attempt_id UUID
) RETURNS JSONB LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    WITH played AS (
        SELECT attempt.id, attempt.user_id, attempt.guest_number,
               private.challenge_score(attempt.id) AS score, attempt.started_at
        FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = p_link.id
          AND private.challenge_attempt_over(attempt)
          AND EXISTS (SELECT 1 FROM private.challenge_answers AS answer
                      WHERE answer.attempt_id = attempt.id)
    )
    SELECT jsonb_build_object(
        'code', p_link.code,
        'seconds', private.challenge_seconds(),
        'questions', 10,
        'expires_at', p_link.expires_at,
        'expired', p_link.expires_at <= statement_timestamp(),
        'is_host', p_user IS NOT DISTINCT FROM p_link.host_user_id,
        -- A visitor without an account does not learn who the account is.
        'host_id', CASE WHEN p_user IS NULL THEN NULL ELSE p_link.host_user_id END,
        'host_name', (SELECT profile.display_name FROM public.users AS profile
                      WHERE profile.id = p_link.host_user_id),
        'host_loadout', private.equipped_loadout(p_link.host_user_id),
        'host_score', (SELECT played.score FROM played
                       WHERE played.user_id = p_link.host_user_id),
        'players', (SELECT count(*) FROM played
                    WHERE played.user_id IS DISTINCT FROM p_link.host_user_id),
        'top', COALESCE((
            SELECT jsonb_agg(jsonb_build_object(
                'name', (SELECT profile.display_name FROM public.users AS profile
                         WHERE profile.id = best.user_id),
                'guest_number', best.guest_number,
                'score', best.score,
                'is_host', best.user_id IS NOT DISTINCT FROM p_link.host_user_id,
                'is_me', best.id IS NOT DISTINCT FROM p_attempt_id
                    OR (p_user IS NOT NULL AND best.user_id IS NOT DISTINCT FROM p_user)
            ) ORDER BY best.score DESC, best.started_at)
            FROM (SELECT * FROM played ORDER BY played.score DESC, played.started_at
                  LIMIT 5) AS best
        ), '[]'::JSONB),
        'rank', (SELECT 1 + count(*) FROM played
                 WHERE played.score > private.challenge_score(mine.id)),
        'attempt', CASE WHEN mine.id IS NULL THEN NULL
                        ELSE private.challenge_attempt_json(mine) END
    )
    FROM (SELECT 1) AS one
    LEFT JOIN private.challenge_attempts AS mine
        ON mine.challenge_id = p_link.id AND (
            (p_user IS NOT NULL AND mine.user_id = p_user)
            OR (mine.id = p_attempt_id AND mine.user_id IS NULL)
        )
    ORDER BY mine.user_id NULLS LAST
    LIMIT 1;
$$;

CREATE FUNCTION public.create_challenge_link()
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_day DATE := private.shop_day();
    v_link private.challenge_links;
    v_word RECORD;
    v_position INTEGER := 0;
    v_options TEXT[];
    v_answer TEXT;
    v_en_vi BOOLEAN;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'profile_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF (SELECT count(*) FROM private.challenge_links AS link
        WHERE link.host_user_id = v_user AND link.created_day = v_day) >= 10 THEN
        RAISE EXCEPTION 'challenge_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    -- Bounded history without depending on a scheduled job.
    DELETE FROM private.challenge_links AS old
    WHERE old.host_user_id = v_user
      AND old.expires_at < statement_timestamp() - INTERVAL '30 days';

    INSERT INTO private.challenge_links (code, host_user_id, created_day, expires_at)
    VALUES (left(replace(gen_random_uuid()::TEXT, '-', ''), 10), v_user, v_day,
            statement_timestamp() + INTERVAL '7 days')
    RETURNING * INTO v_link;

    FOR v_word IN SELECT * FROM private.arena_words ORDER BY random() LIMIT 10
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
        INSERT INTO private.challenge_questions (
            challenge_id, position, prompt, options, correct_index
        ) VALUES (
            v_link.id, v_position,
            CASE WHEN v_en_vi THEN v_word.word_en ELSE v_word.meaning_vi END,
            to_jsonb(v_options), array_position(v_options, v_answer) - 1
        );
    END LOOP;
    RETURN private.challenge_link_json(v_link, v_user, NULL);
END;
$$;

CREATE FUNCTION public.list_challenge_links()
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    RETURN COALESCE((
        SELECT jsonb_agg(private.challenge_link_json(link, v_user, NULL)
                         ORDER BY link.created_at DESC)
        FROM (SELECT * FROM private.challenge_links AS mine
              WHERE mine.host_user_id = v_user
              ORDER BY mine.created_at DESC LIMIT 10) AS link
    ), '[]'::JSONB);
END;
$$;

CREATE FUNCTION public.open_challenge_link(p_code TEXT, p_attempt_id UUID DEFAULT NULL)
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_link private.challenge_links;
BEGIN
    SELECT * INTO v_link FROM private.challenge_links AS link WHERE link.code = p_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'challenge_not_found' USING ERRCODE = 'P0002';
    END IF;
    RETURN private.challenge_link_json(v_link, (SELECT auth.uid()), p_attempt_id);
END;
$$;

CREATE FUNCTION public.start_challenge_attempt(p_code TEXT)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_link private.challenge_links;
    v_attempt private.challenge_attempts;
    v_host_done BOOLEAN;
BEGIN
    -- Serialises the cap and the one-attempt rule for this link.
    SELECT * INTO v_link FROM private.challenge_links AS link
    WHERE link.code = p_code FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'challenge_not_found' USING ERRCODE = 'P0002';
    END IF;
    IF v_link.expires_at <= statement_timestamp() THEN
        RAISE EXCEPTION 'challenge_expired' USING ERRCODE = 'P0001';
    END IF;
    IF v_user IS NOT NULL THEN
        SELECT * INTO v_attempt FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = v_link.id AND attempt.user_id = v_user;
    END IF;
    IF v_attempt.id IS NULL THEN
        SELECT bool_or(private.challenge_attempt_over(attempt)) INTO v_host_done
        FROM private.challenge_attempts AS attempt
        WHERE attempt.challenge_id = v_link.id AND attempt.user_id = v_link.host_user_id;
        IF v_user IS DISTINCT FROM v_link.host_user_id
            AND v_host_done IS DISTINCT FROM TRUE THEN
            RAISE EXCEPTION 'challenge_not_ready' USING ERRCODE = 'P0001';
        END IF;
        IF (SELECT count(*) FROM private.challenge_attempts AS attempt
            WHERE attempt.challenge_id = v_link.id) >= 300 THEN
            RAISE EXCEPTION 'challenge_full' USING ERRCODE = 'P0001';
        END IF;
        INSERT INTO private.challenge_attempts (challenge_id, user_id, guest_number)
        VALUES (v_link.id, v_user, floor(random() * 1000)::INTEGER)
        RETURNING * INTO v_attempt;
    END IF;
    RETURN private.challenge_attempt_json(v_attempt) || jsonb_build_object(
        'seconds_left', GREATEST(0, private.challenge_seconds()
            - extract(epoch FROM clock_timestamp() - v_attempt.started_at)),
        'questions', (
            SELECT jsonb_agg(jsonb_build_object(
                'position', question.position,
                'prompt', question.prompt,
                'options', question.options
            ) ORDER BY question.position)
            FROM private.challenge_questions AS question
            WHERE question.challenge_id = v_link.id
        )
    );
END;
$$;

-- A visitor's attempt answers to its id; an account's only to that account.
CREATE FUNCTION private.lock_challenge_attempt(p_attempt_id UUID)
RETURNS private.challenge_attempts LANGUAGE plpgsql VOLATILE SECURITY DEFINER
SET search_path = '' AS $$
DECLARE
    v_attempt private.challenge_attempts;
BEGIN
    SELECT * INTO v_attempt FROM private.challenge_attempts AS attempt
    WHERE attempt.id = p_attempt_id FOR UPDATE;
    IF NOT FOUND OR (v_attempt.user_id IS NOT NULL
        AND v_attempt.user_id IS DISTINCT FROM (SELECT auth.uid())) THEN
        RAISE EXCEPTION 'challenge_not_found' USING ERRCODE = 'P0002';
    END IF;
    RETURN v_attempt;
END;
$$;

CREATE FUNCTION private.close_challenge_attempt(p_attempt private.challenge_attempts)
RETURNS VOID LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_link private.challenge_links;
    v_players INTEGER;
BEGIN
    UPDATE private.challenge_attempts AS attempt SET finished_at = LEAST(
        clock_timestamp(),
        attempt.started_at + make_interval(secs => private.challenge_seconds()))
    WHERE attempt.id = p_attempt.id AND attempt.finished_at IS NULL;
    IF NOT FOUND THEN RETURN; END IF;

    SELECT * INTO v_link FROM private.challenge_links AS link
    WHERE link.id = p_attempt.challenge_id;
    IF p_attempt.user_id IS NOT DISTINCT FROM v_link.host_user_id THEN RETURN; END IF;
    SELECT count(*) INTO v_players FROM private.challenge_attempts AS attempt
    WHERE attempt.challenge_id = v_link.id AND attempt.finished_at IS NOT NULL
      AND attempt.user_id IS DISTINCT FROM v_link.host_user_id;
    -- One line per link that counts up, instead of one line per visitor.
    PERFORM private.notify_user(v_link.host_user_id, 'challenge',
        'Có người nhận lời thách đấu!',
        'Đã có ' || v_players || ' lượt chơi link của bạn. Xem ai điểm cao hơn nhé!',
        '/c/' || v_link.code, 'challenge:' || v_link.id);
END;
$$;

CREATE FUNCTION public.answer_challenge_question(
    p_attempt_id UUID, p_position INTEGER, p_choice INTEGER
) RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_attempt private.challenge_attempts := private.lock_challenge_attempt(p_attempt_id);
    v_question private.challenge_questions;
    v_answer private.challenge_answers;
    v_answered INTEGER;
    v_since TIMESTAMPTZ;
BEGIN
    IF p_position IS NULL OR p_choice IS NULL OR p_choice NOT BETWEEN 0 AND 3 THEN
        RAISE EXCEPTION 'invalid_answer' USING ERRCODE = '22023';
    END IF;
    SELECT count(*), COALESCE(max(answer.answered_at), v_attempt.started_at)
    INTO v_answered, v_since
    FROM private.challenge_answers AS answer WHERE answer.attempt_id = v_attempt.id;
    SELECT * INTO v_question FROM private.challenge_questions AS question
    WHERE question.challenge_id = v_attempt.challenge_id
      AND question.position = p_position;

    -- A repeated request returns the first verdict; it cannot change it.
    SELECT * INTO v_answer FROM private.challenge_answers AS answer
    WHERE answer.attempt_id = v_attempt.id AND answer.position = p_position;
    IF NOT FOUND THEN
        IF v_question.position IS NULL OR p_position <> v_answered + 1
            OR private.challenge_attempt_over(v_attempt) THEN
            PERFORM private.close_challenge_attempt(v_attempt)
            WHERE private.challenge_attempt_over(v_attempt);
            RETURN private.challenge_attempt_json(v_attempt)
                || jsonb_build_object('accepted', FALSE);
        END IF;
        INSERT INTO private.challenge_answers (
            attempt_id, position, choice, is_correct, points
        ) VALUES (
            v_attempt.id, p_position, p_choice, p_choice = v_question.correct_index,
            CASE WHEN p_choice = v_question.correct_index THEN 100 + GREATEST(0,
                50 - floor(extract(epoch FROM clock_timestamp() - v_since) * 5))::INTEGER
            ELSE 0 END
        ) RETURNING * INTO v_answer;
        IF p_position = 10 THEN
            PERFORM private.close_challenge_attempt(v_attempt);
            SELECT * INTO v_attempt FROM private.challenge_attempts AS attempt
            WHERE attempt.id = p_attempt_id;
        END IF;
    END IF;
    RETURN private.challenge_attempt_json(v_attempt) || jsonb_build_object(
        'accepted', TRUE,
        'is_correct', v_answer.is_correct,
        'correct_index', v_question.correct_index,
        'points', v_answer.points
    );
END;
$$;

CREATE FUNCTION public.finish_challenge_attempt(p_attempt_id UUID)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_attempt private.challenge_attempts := private.lock_challenge_attempt(p_attempt_id);
    v_link private.challenge_links;
BEGIN
    PERFORM private.close_challenge_attempt(v_attempt);
    SELECT * INTO v_link FROM private.challenge_links AS link
    WHERE link.id = v_attempt.challenge_id;
    RETURN private.challenge_link_json(v_link, (SELECT auth.uid()), p_attempt_id);
END;
$$;

-- Moves a visitor's score to the account that was opened afterwards.
CREATE FUNCTION public.claim_challenge_attempt(p_attempt_id UUID)
RETURNS JSONB LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path = '' AS $$
DECLARE
    v_user UUID := (SELECT auth.uid());
    v_attempt private.challenge_attempts;
    v_link private.challenge_links;
    v_joined TIMESTAMPTZ;
    v_gift TEXT;
BEGIN
    IF v_user IS NULL THEN
        RAISE EXCEPTION 'unauthenticated' USING ERRCODE = '42501';
    END IF;
    PERFORM 1 FROM public.users AS profile WHERE profile.id = v_user FOR UPDATE;
    v_attempt := private.lock_challenge_attempt(p_attempt_id);
    SELECT * INTO v_link FROM private.challenge_links AS link
    WHERE link.id = v_attempt.challenge_id;
    IF v_attempt.user_id IS NULL THEN
        IF v_link.host_user_id = v_user OR EXISTS (
            SELECT 1 FROM private.challenge_attempts AS attempt
            WHERE attempt.challenge_id = v_link.id AND attempt.user_id = v_user
        ) THEN
            -- This account already has its own score on this link.
            RAISE EXCEPTION 'challenge_already_played' USING ERRCODE = 'P0001';
        END IF;
        UPDATE private.challenge_attempts AS attempt
        SET user_id = v_user, claimed_at = statement_timestamp()
        WHERE attempt.id = p_attempt_id;

        -- The gift welcomes new people; an old account that played while signed
        -- out only keeps its score.
        SELECT account.created_at INTO v_joined FROM auth.users AS account
        WHERE account.id = v_user;
        IF v_joined >= v_attempt.started_at THEN
            INSERT INTO private.challenge_gifts (user_id, host_user_id)
            VALUES (v_user, v_link.host_user_id) ON CONFLICT DO NOTHING;
            IF FOUND THEN
                INSERT INTO public.user_pet_inventory (user_id, item_id, slot, quantity)
                SELECT v_user, item.id, item.slot, 1 FROM public.pet_items AS item
                WHERE item.id = 'pet_hamster'
                ON CONFLICT (user_id, item_id) DO NOTHING;
                v_gift := 'pet_hamster';
                -- Ten thank-yous in a lifetime keep invitations from being farmed.
                IF (SELECT count(*) FROM private.challenge_gifts AS gift
                    WHERE gift.host_user_id = v_link.host_user_id) <= 10 THEN
                    PERFORM private.apply_coin_event(v_link.host_user_id, 50,
                        'social_reward', 'challenge-invite:' || v_user,
                        'Mời được một bạn mới');
                END IF;
            END IF;
        END IF;
    END IF;
    RETURN private.challenge_link_json(v_link, v_user, p_attempt_id)
        || jsonb_build_object('gift', v_gift);
END;
$$;

REVOKE ALL ON FUNCTION
    private.challenge_seconds(),
    private.challenge_attempt_over(private.challenge_attempts),
    private.challenge_score(UUID),
    private.challenge_attempt_json(private.challenge_attempts),
    private.challenge_link_json(private.challenge_links, UUID, UUID),
    private.lock_challenge_attempt(UUID),
    private.close_challenge_attempt(private.challenge_attempts),
    public.create_challenge_link(),
    public.list_challenge_links(),
    public.open_challenge_link(TEXT, UUID),
    public.start_challenge_attempt(TEXT),
    public.answer_challenge_question(UUID, INTEGER, INTEGER),
    public.finish_challenge_attempt(UUID),
    public.claim_challenge_attempt(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.create_challenge_link(),
    public.list_challenge_links(),
    public.claim_challenge_attempt(UUID)
TO authenticated;
GRANT EXECUTE ON FUNCTION
    public.open_challenge_link(TEXT, UUID),
    public.start_challenge_attempt(TEXT),
    public.answer_challenge_question(UUID, INTEGER, INTEGER),
    public.finish_challenge_attempt(UUID)
TO anon, authenticated;
