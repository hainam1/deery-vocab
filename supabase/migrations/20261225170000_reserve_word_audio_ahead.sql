-- The app prepares the words of a person's photos before they are tapped. These
-- words count like tapped ones, but they are refused earlier: 50 of the 150 new
-- words a day and 200,000 of the 1,000,000 characters a month are left for words
-- that somebody wants to hear now. A word with a recording never gets here.
CREATE FUNCTION public.reserve_word_audio_ahead(p_user_id UUID, p_characters INTEGER)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE
    v_today DATE := (statement_timestamp() AT TIME ZONE 'UTC')::DATE;
BEGIN
    IF p_user_id IS NULL THEN
        RAISE EXCEPTION 'invalid_word_audio' USING ERRCODE = '22023';
    END IF;
    -- Counted first and checked after, because the count locks both rows. A
    -- refusal takes the count back.
    PERFORM public.reserve_word_audio(p_user_id, p_characters);
    IF (SELECT line.words FROM private.word_audio_days AS line
        WHERE line.user_id = p_user_id AND line.day = v_today) > 100 THEN
        RAISE EXCEPTION 'word_audio_daily_limit' USING ERRCODE = 'P0001';
    END IF;
    IF (SELECT line.characters FROM private.word_audio_months AS line
        WHERE line.month = date_trunc('month', v_today)::DATE) > 800000 THEN
        RAISE EXCEPTION 'word_audio_monthly_limit' USING ERRCODE = 'P0001';
    END IF;
END;
$function$;
REVOKE ALL ON FUNCTION public.reserve_word_audio_ahead(UUID, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserve_word_audio_ahead(UUID, INTEGER) TO service_role;
