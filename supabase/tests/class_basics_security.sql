-- Classes: invite codes, joining, leaving, announcements, archive. Synthetic users only; rolls back.
\set ON_ERROR_STOP on
BEGIN;
CREATE FUNCTION pg_temp.ok(p_ok BOOLEAN, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    IF p_ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION 'FAILED: %', p_name; END IF;
    RETURN 'ok - ' || p_name;
END $$;
CREATE FUNCTION pg_temp.fails(p_sql TEXT, p_message TEXT, p_name TEXT) RETURNS TEXT LANGUAGE plpgsql AS $$
BEGIN
    BEGIN EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE p_message THEN RETURN 'ok - ' || p_name; END IF;
        RAISE EXCEPTION 'FAILED: % (got: %)', p_name, SQLERRM;
    END;
    RAISE EXCEPTION 'FAILED: % (no error)', p_name;
END $$;
CREATE FUNCTION pg_temp.person(p_n INTEGER) RETURNS UUID LANGUAGE sql IMMUTABLE AS $$
    SELECT ('aaaaaaaa-6767-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.act_as(p_n INTEGER) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', pg_temp.person(p_n)::TEXT, true);
$$;
CREATE FUNCTION pg_temp.told(p_n INTEGER, p_title TEXT) RETURNS INTEGER LANGUAGE sql AS $$
    SELECT count(*)::INTEGER FROM public.notifications WHERE user_id = pg_temp.person(p_n) AND title LIKE p_title AND NOT is_read $$;
CREATE FUNCTION pg_temp.state(p_n INTEGER, p_group UUID) RETURNS TEXT LANGUAGE sql AS $$
    SELECT status FROM public.learning_group_members WHERE user_id = pg_temp.person(p_n) AND group_id = p_group $$;

INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'p' || n || '@classbasics.test', now(), jsonb_build_object('display_name', 'Bạn ' || n)
FROM generate_series(1, 5) AS n;
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
SELECT pg_temp.person(n), 'vi', 'en' FROM generate_series(1, 5) AS n
ON CONFLICT (user_id) DO UPDATE SET learning_language_code = 'en';

-- 1 teaches; 2 to 4 are students; 5 is a stranger.
SELECT pg_temp.act_as(1);
SELECT public.create_learning_group('Lớp 6A', '', gen_random_uuid()) AS g \gset
SELECT now() + INTERVAL '7 days' AS due, gen_random_uuid() AS req \gset

-- The invite code.
SELECT pg_temp.ok(public.get_learning_group_invite(:'g') IS NULL, 'a new class has no code');
SELECT public.create_learning_group_invite(:'g', :'due', :'req')->>'code' AS code \gset
SELECT pg_temp.ok(:'code' ~ '^[A-HJKMNP-Z2-9]{8}$', 'a code has eight clear letters');
SELECT pg_temp.ok(public.get_learning_group_invite(:'g')->>'code' = :'code', 'the teacher can read it again');
SELECT pg_temp.ok(public.create_learning_group_invite(:'g', :'due', :'req')->>'code' = :'code', 'a repeated call gives the same code');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_invite(%L, now() + INTERVAL ''91 days'', gen_random_uuid())', :'g'), 'invalid_invite_expiry', 'a code cannot last for ever');
SELECT pg_temp.act_as(5);
SELECT pg_temp.fails(format('SELECT public.get_learning_group_invite(%L)', :'g'), 'group_not_found_or_denied', 'a stranger cannot read the code');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_invite(%L, now() + INTERVAL ''1 day'', gen_random_uuid())', :'g'), 'group_not_found_or_denied', 'nor make one');
SET LOCAL ROLE authenticated;
SELECT pg_temp.fails('SELECT code FROM public.learning_group_invites', 'permission denied%', 'the table of codes is closed');
RESET ROLE;
SET LOCAL ROLE anon;
SELECT pg_temp.fails(format('SELECT public.get_learning_group_invite(%L)', :'g'), 'permission denied%', 'a visitor cannot ask');
RESET ROLE;

-- Joining with it.
SELECT pg_temp.act_as(2);
SELECT pg_temp.ok(public.request_learning_group_join('ABCDEFGH', gen_random_uuid()) IS NULL OR :'code' = 'ABCDEFGH', 'a wrong code opens nothing');
SELECT pg_temp.ok(public.request_learning_group_join(lower(left(:'code', 4)) || ' - ' || right(:'code', 4), gen_random_uuid()) = :'g', 'the code works however it is typed');
SELECT pg_temp.ok(pg_temp.state(2, :'g') = 'pending' AND pg_temp.told(1, 'Có bạn xin vào lớp: Lớp 6A') = 1, 'the teacher hears of the request');
SELECT pg_temp.fails(format('SELECT public.get_learning_group_invite(%L)', :'g'), 'group_not_found_or_denied', 'who waits cannot read the code');
SELECT pg_temp.ok(public.leave_learning_group(:'g', gen_random_uuid()) AND pg_temp.state(2, :'g') = 'left' AND pg_temp.told(1, 'Có bạn xin%') = 0, 'a request can be taken back');
SELECT pg_temp.ok(public.request_learning_group_join(:'code', gen_random_uuid()) = :'g' AND pg_temp.told(1, 'Có bạn xin%') = 1, 'and made again');
SELECT pg_temp.act_as(3); SELECT pg_temp.ok(public.request_learning_group_join(:'code', gen_random_uuid()) = :'g', 'a second student asks');
SELECT pg_temp.act_as(4); SELECT pg_temp.ok(public.request_learning_group_join(:'code', gen_random_uuid()) = :'g', 'a third student asks');
SELECT pg_temp.act_as(1);
SELECT public.respond_learning_group_join(:'g', pg_temp.person(n), 'approve', gen_random_uuid()) FROM generate_series(2, 3) AS n;
SELECT public.respond_learning_group_join(:'g', pg_temp.person(4), 'reject', gen_random_uuid(), 'other');
SELECT pg_temp.ok(pg_temp.told(2, 'Bạn đã vào lớp: Lớp 6A') = 1 AND pg_temp.told(4, 'Yêu cầu vào lớp chưa được duyệt: %') = 1 AND pg_temp.told(1, 'Có bạn xin%') = 0, 'students hear the answer, the teacher has nothing left');

-- Old app versions: 64 letters. A new code stops the former one.
SELECT public.rotate_learning_group_invite(:'g', :'due', gen_random_uuid()) AS long \gset
SELECT pg_temp.ok(public.get_learning_group_invite(:'g') ? 'code' AND public.get_learning_group_invite(:'g')->>'code' IS NULL, 'an older code is known, not readable');
SELECT pg_temp.act_as(4);
SELECT pg_temp.ok(public.request_learning_group_join(:'code', gen_random_uuid()) IS NULL, 'the former code has stopped');
SELECT pg_temp.ok(public.request_learning_group_join(:'long', gen_random_uuid()) = :'g', 'a long code still works');
SELECT pg_temp.act_as(1);
SELECT public.create_learning_group_invite(:'g', :'due', gen_random_uuid())->>'code' AS code \gset
SELECT public.revoke_learning_group_invite(:'g', gen_random_uuid());
SELECT pg_temp.ok(public.get_learning_group_invite(:'g') IS NULL, 'a stopped code is gone');

-- Announcements and new words.
SELECT gen_random_uuid() AS req \gset
SELECT public.create_learning_group_announcement(:'g', 'Mai nghỉ học', :'req') AS news \gset
SELECT public.create_learning_group_announcement(:'g', 'Mai nghỉ học', :'req');
SELECT pg_temp.ok(pg_temp.told(2, 'Thông báo lớp: Lớp 6A') = 1 AND pg_temp.told(4, 'Thông báo lớp%') = 0 AND pg_temp.told(1, 'Thông báo lớp%') = 0, 'students read the announcement, nobody else');
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT public.delete_learning_group_announcement(%L, %L, gen_random_uuid())', :'g', :'news'), 'group_not_found_or_denied', 'a student cannot delete it');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(public.delete_learning_group_announcement(:'g', :'news', gen_random_uuid()) AND public.delete_learning_group_announcement(:'g', :'news', gen_random_uuid())
    AND pg_temp.told(2, 'Thông báo lớp%') = 0, 'a deleted announcement leaves no notice');
SELECT public.create_learning_group_system_task(:'g', 'Học từ mới', 5, :'due', gen_random_uuid());
SELECT pg_temp.ok(pg_temp.told(2, 'Bài tập từ mới: Lớp 6A') = 1 AND pg_temp.told(4, 'Bài tập%') = 0, 'students hear of new words to learn');

-- Archive and back.
SELECT public.archive_learning_group(:'g', gen_random_uuid());
SELECT pg_temp.ok(pg_temp.told(2, 'Lớp đã lưu trữ: Lớp 6A') = 1, 'students hear that the class is closed');
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT public.restore_learning_group(%L, gen_random_uuid())', :'g'), 'group_not_found_or_denied', 'a student cannot open it again');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(public.restore_learning_group(:'g', gen_random_uuid()) AND public.restore_learning_group(:'g', gen_random_uuid()), 'the teacher can, twice does no harm');
SELECT pg_temp.ok(status = 'active' AND archived_at IS NULL, 'the class is open') FROM public.learning_groups WHERE id = :'g';
SELECT pg_temp.ok(pg_temp.told(2, 'Lớp đã lưu trữ%') = 0 AND pg_temp.told(2, 'Lớp hoạt động trở lại: Lớp 6A') = 1, 'the last news is the one that shows');
SELECT public.archive_learning_group(:'g', gen_random_uuid());
INSERT INTO public.learning_groups (owner_teacher_id, title, creation_request_id)
SELECT pg_temp.person(1), 'Lớp ' || n, gen_random_uuid() FROM generate_series(1, 20) AS n;
SELECT pg_temp.fails(format('SELECT public.restore_learning_group(%L, gen_random_uuid())', :'g'), 'too_many_groups', 'the limit of open classes holds');

-- Leaving and being removed.
SELECT pg_temp.act_as(2);
SELECT pg_temp.ok(public.leave_learning_group(:'g', gen_random_uuid()) AND pg_temp.state(2, :'g') = 'left', 'a student can leave a class');
SELECT pg_temp.act_as(1);
SELECT pg_temp.fails(format('SELECT public.leave_learning_group(%L, gen_random_uuid())', :'g'), '%', 'the teacher cannot leave');
DELETE FROM public.learning_groups WHERE title LIKE 'Lớp %' AND id <> :'g' AND owner_teacher_id = pg_temp.person(1);
SELECT public.restore_learning_group(:'g', gen_random_uuid());
SELECT public.remove_learning_group_member(:'g', pg_temp.person(3), gen_random_uuid(), 'other');
SELECT pg_temp.ok(pg_temp.told(3, 'Bạn không còn trong lớp: Lớp 6A') = 1, 'who is removed hears it');
SELECT pg_temp.ok(count(*) = 0, 'no action name older apps do not know') FROM private.learning_group_moderation_events
WHERE group_id = :'g' AND action NOT IN ('group_created', 'group_updated', 'group_archived', 'invite_rotated', 'invite_revoked', 'join_requested', 'join_approved', 'join_rejected',
    'member_removed', 'member_left', 'member_muted', 'member_unmuted', 'announcement_created', 'announcement_pinned', 'announcement_unpinned', 'system_task_created', 'system_task_closed');
ROLLBACK;
