-- Spoken words. Each word is read once by the speech service, stored as a small
-- MP3 under a hash of its text, and shared by everyone. The edge function
-- word-audio is the only writer.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('word-audio', 'word-audio', TRUE, 204800, ARRAY['audio/mpeg']);

-- Characters sent to the speech service. It is free up to four million a month
-- and charges beyond that without asking, so the app stops itself at one million.
CREATE TABLE private.word_audio_months (
    month DATE PRIMARY KEY,
    characters INTEGER NOT NULL CHECK (characters >= 0)
);
CREATE TABLE private.word_audio_days (
    user_id UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    day DATE NOT NULL,
    words INTEGER NOT NULL CHECK (words >= 0),
    PRIMARY KEY (user_id, day)
);
ALTER TABLE private.word_audio_months ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.word_audio_days ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.word_audio_months, private.word_audio_days FROM PUBLIC, anon, authenticated;

-- Called before a new word is read; the count is kept even if reading fails.
-- p_user_id is NULL when the publisher prepares the arena's word bank.
CREATE FUNCTION public.reserve_word_audio(p_user_id UUID, p_characters INTEGER)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_today DATE := (statement_timestamp() AT TIME ZONE 'UTC')::DATE;
    v_total INTEGER;
    v_words INTEGER;
BEGIN
    IF p_characters IS NULL OR p_characters NOT BETWEEN 1 AND 100000 THEN
        RAISE EXCEPTION 'invalid_word_audio' USING ERRCODE = '22023';
    END IF;
    IF p_user_id IS NOT NULL THEN
        DELETE FROM private.word_audio_days AS old
        WHERE old.user_id = p_user_id AND old.day < v_today;
        INSERT INTO private.word_audio_days AS line (user_id, day, words)
        VALUES (p_user_id, v_today, 1)
        ON CONFLICT (user_id, day) DO UPDATE SET words = line.words + 1
        RETURNING line.words INTO v_words;
        IF v_words > 150 THEN
            RAISE EXCEPTION 'word_audio_daily_limit' USING ERRCODE = 'P0001';
        END IF;
    END IF;
    INSERT INTO private.word_audio_months AS line (month, characters)
    VALUES (date_trunc('month', v_today)::DATE, p_characters)
    ON CONFLICT (month) DO UPDATE SET characters = line.characters + p_characters
    RETURNING line.characters INTO v_total;
    IF v_total > 1000000 THEN
        RAISE EXCEPTION 'word_audio_monthly_limit' USING ERRCODE = 'P0001';
    END IF;
END;
$function$;
REVOKE ALL ON FUNCTION public.reserve_word_audio(UUID, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_word_audio(UUID, INTEGER) TO service_role;
