-- Whoever makes a learning group is its teacher. Nobody waits for an approval
-- any more; only an account the publisher suspended cannot lead groups.
-- The name stays, because every group function asks this one.
CREATE OR REPLACE FUNCTION private.is_verified_teacher(p_user_id UUID) RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (SELECT 1 FROM public.users AS person WHERE person.id = p_user_id)
        AND NOT EXISTS (SELECT 1 FROM public.teacher_profiles AS profile
            WHERE profile.user_id = p_user_id AND profile.verification_status = 'suspended');
$$;
REVOKE ALL ON FUNCTION private.is_verified_teacher(UUID) FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.teacher_profiles IS
    'Only "suspended" has an effect: that account cannot make or manage learning groups.';

-- Open to everyone now, so one account cannot fill the table.
CREATE FUNCTION private.limit_active_learning_groups() RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
    -- One at a time per person, so parallel requests cannot pass the limit.
    PERFORM pg_advisory_xact_lock(hashtextextended('learning_groups:' || NEW.owner_teacher_id, 0));
    -- A repeated request makes no new group: ON CONFLICT answers it afterwards.
    IF (SELECT count(*) FROM public.learning_groups AS made
            WHERE made.owner_teacher_id = NEW.owner_teacher_id AND made.status = 'active') >= 20
        AND NOT EXISTS (SELECT 1 FROM public.learning_groups AS made
            WHERE made.owner_teacher_id = NEW.owner_teacher_id
              AND made.creation_request_id = NEW.creation_request_id) THEN
        RAISE EXCEPTION 'too_many_groups' USING ERRCODE = '54000';
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION private.limit_active_learning_groups() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER learning_groups_limit BEFORE INSERT ON public.learning_groups
    FOR EACH ROW EXECUTE FUNCTION private.limit_active_learning_groups();
