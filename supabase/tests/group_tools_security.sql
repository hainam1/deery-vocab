-- Tools of teachers and chat group owners. Synthetic users only; rolls back.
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
    SELECT ('aaaaaaaa-7979-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.act_as(p_n INTEGER) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', pg_temp.person(p_n)::TEXT, true);
$$;
CREATE FUNCTION pg_temp.told(p_n INTEGER, p_title TEXT) RETURNS INTEGER LANGUAGE sql AS $$
    SELECT count(*)::INTEGER FROM public.notifications WHERE user_id = pg_temp.person(p_n) AND title LIKE p_title AND NOT is_read $$;
CREATE FUNCTION pg_temp.state(p_n INTEGER, p_group UUID) RETURNS TEXT LANGUAGE sql AS $$
    SELECT status FROM public.learning_group_members WHERE user_id = pg_temp.person(p_n) AND group_id = p_group $$;
CREATE FUNCTION pg_temp.befriend(p_a INTEGER, p_b INTEGER) RETURNS VOID LANGUAGE sql AS $$
    INSERT INTO public.friends (user_id, friend_id, status, responded_at)
    VALUES (pg_temp.person(p_a), pg_temp.person(p_b), 'accepted', now()), (pg_temp.person(p_b), pg_temp.person(p_a), 'accepted', now())
$$;

INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'p' || n || '@grouptools.test', now(), jsonb_build_object('display_name', 'Bạn ' || n)
FROM generate_series(1, 60) AS n;
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
SELECT pg_temp.person(n), 'vi', 'en' FROM generate_series(1, 59) AS n
ON CONFLICT (user_id) DO UPDATE SET learning_language_code = 'en';
DELETE FROM public.user_language_profiles WHERE user_id = pg_temp.person(60);

-- 1 teaches; 2, 3, 4 and 10 to 60 are friends of 1; 5 and 6 are not.
SELECT pg_temp.befriend(1, n) FROM generate_series(2, 60) AS n WHERE n NOT BETWEEN 5 AND 9;
SELECT pg_temp.act_as(1);
SELECT public.create_learning_group('Lớp 7B', '', gen_random_uuid()) AS g \gset
SELECT public.create_learning_group_invite(:'g', now() + INTERVAL '7 days', gen_random_uuid())->>'code' AS code \gset

SELECT public.create_learning_group_announcement(:'g', 'Bring a book', gen_random_uuid()) AS notice \gset
SELECT pg_temp.ok((SELECT is_pinned FROM public.list_learning_group_announcements(:'g')
    WHERE announcement_id = :'notice'), 'new announcements are pinned');
SELECT public.set_learning_group_announcement_pinned(:'g', :'notice', false, gen_random_uuid());
SELECT pg_temp.ok((SELECT NOT is_pinned FROM public.list_learning_group_announcements(:'g')
    WHERE announcement_id = :'notice'), 'teachers can still unpin');

-- Adding students.
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY[pg_temp.person(2), pg_temp.person(3), pg_temp.person(3)]) = 2, 'a teacher adds friends');
SELECT pg_temp.ok(pg_temp.state(2, :'g') = 'active' AND pg_temp.told(2, 'Bạn đã vào lớp: Lớp 7B') = 1, 'they are in and hear of it');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM public.chat_members AS m JOIN public.chat_conversations AS c ON c.id = m.conversation_id
    WHERE c.learning_group_id = :'g' AND m.user_id = pg_temp.person(2) AND m.left_at IS NULL), 'and in the class chat');
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY[pg_temp.person(2)]) = 0, 'a repeated call adds nobody');
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY[%L]::UUID[])', :'g', pg_temp.person(5)), 'mutually_accepted_friends_required', 'a stranger cannot be added');
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY[%L, %L]::UUID[])', :'g', pg_temp.person(4), pg_temp.person(5)), 'mutually_accepted_friends_required', 'one stranger stops the whole call');
SELECT pg_temp.ok(pg_temp.state(4, :'g') IS NULL, 'and nobody was added');
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY[]::UUID[])', :'g'), 'invalid_member_action', 'an empty list is refused');
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY[NULL]::UUID[])', :'g'), 'invalid_member_action', 'so is an empty name');
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY[pg_temp.person(1)]) = 0
    AND (SELECT role FROM public.learning_group_members WHERE group_id = :'g' AND user_id = pg_temp.person(1)) = 'owner_teacher', 'the teacher does not become a student');
SELECT pg_temp.act_as(5); SELECT public.request_learning_group_join(:'code', gen_random_uuid());
SELECT pg_temp.act_as(6); SELECT public.request_learning_group_join(:'code', gen_random_uuid());
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(pg_temp.told(1, 'Có bạn xin vào lớp%') = 2, 'two people ask');
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY[pg_temp.person(5), pg_temp.person(6)]) = 2, 'all who asked are let in at once');
SELECT pg_temp.ok(pg_temp.told(1, 'Có bạn xin vào lớp%') = 0, 'nothing is left to answer');
SELECT public.remove_learning_group_member(:'g', pg_temp.person(3), gen_random_uuid());
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY[pg_temp.person(3)]) = 1 AND pg_temp.state(3, :'g') = 'active', 'a removed friend can come back');
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY(SELECT pg_temp.person(n) FROM generate_series(10, 56) AS n))', :'g'), 'group_student_limit_reached', 'a class holds fifty students');
SELECT pg_temp.ok(public.add_learning_group_members(:'g', ARRAY(SELECT pg_temp.person(n) FROM generate_series(10, 55) AS n)) = 46, 'fifty fit');
SELECT public.remove_learning_group_member(:'g', pg_temp.person(n), gen_random_uuid()) FROM generate_series(10, 55) AS n;
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT public.add_learning_group_members(%L, ARRAY[%L]::UUID[])', :'g', pg_temp.person(1)), 'group_not_found_or_denied', 'a student cannot add people');

-- Activity.
DELETE FROM private.app_visits WHERE user_id IN (SELECT pg_temp.person(n) FROM generate_series(1, 60) AS n);
DELETE FROM private.app_days WHERE user_id IN (SELECT pg_temp.person(n) FROM generate_series(1, 60) AS n);
INSERT INTO private.app_days (user_id, day, platform, app_version, last_open_at)
VALUES (pg_temp.person(2), private.shop_day() - 9, 'web', '1', statement_timestamp() - INTERVAL '9 days'),
       (pg_temp.person(5), private.shop_day() - 2, 'web', '1', statement_timestamp() - INTERVAL '2 days'),
       (pg_temp.person(5), private.shop_day() - 4, 'web', '1', statement_timestamp() - INTERVAL '4 days');
INSERT INTO private.app_visits (user_id, visit_id, platform, app_version, here_since, seen_at, active_at, message_no)
VALUES (pg_temp.person(3), gen_random_uuid(), 'web', '1', statement_timestamp(), statement_timestamp(), statement_timestamp(), 1);
SELECT pg_temp.fails(format('SELECT * FROM public.list_learning_group_activity(%L)', :'g'), 'group_not_found_or_denied', 'a student cannot see who was here');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok((SELECT array_agg(student_user_id) FROM public.list_learning_group_activity(:'g'))
    = ARRAY[pg_temp.person(3), pg_temp.person(5), pg_temp.person(2), pg_temp.person(6)], 'the class is ordered by who was here last');
SELECT pg_temp.ok((SELECT array_agg(COALESCE(presence, '-') || COALESCE(days_ago::TEXT, '?')) FROM public.list_learning_group_activity(:'g'))
    = ARRAY['online0', '-2', '-9', '-?'], 'with the state and whole days');
SELECT pg_temp.ok((public.list_friends_by_activity())[1:2] = ARRAY[pg_temp.person(3), pg_temp.person(2)], 'friends have the same order');
SELECT pg_temp.ok(NOT pg_temp.person(5) = ANY (public.list_friends_by_activity()) AND cardinality(public.list_friends_by_activity()) = 54, 'and only friends are listed');

-- Homework: progress and reminders.
SELECT public.create_learning_group_system_task(:'g', 'Học 5 từ', 5, now() + INTERVAL '3 days', gen_random_uuid()) AS t \gset
SELECT public.create_learning_group_review(:'g', 'Ôn từ của cô', 'en', ARRAY['apple', 'chair'], now() + INTERVAL '3 days', gen_random_uuid()) AS r \gset
SELECT pg_temp.act_as(2);
SELECT public.set_learning_group_vocabulary_sharing(:'g', TRUE);
INSERT INTO private.learning_group_review_done (task_id, student_user_id) VALUES (:'r', pg_temp.person(2));
SELECT pg_temp.fails(format('SELECT * FROM public.get_learning_group_task_progress(%L)', :'t'), 'group_not_found_or_denied', 'a student cannot see the others');
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_task(%L)', :'t'), 'group_not_found_or_denied', 'nor remind them');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok((SELECT count(*) FROM public.get_learning_group_task_progress(:'t')) = 4
    AND (SELECT learned_word_count = 0 AND NOT is_done FROM public.get_learning_group_task_progress(:'t') WHERE student_user_id = pg_temp.person(2))
    AND (SELECT learned_word_count IS NULL AND NOT is_done FROM public.get_learning_group_task_progress(:'t') WHERE student_user_id = pg_temp.person(3)), 'who does not share has no number');
SELECT pg_temp.ok((SELECT is_done AND learned_word_count = 2 FROM public.get_learning_group_task_progress(:'r') WHERE student_user_id = pg_temp.person(2))
    AND (SELECT learned_word_count = 0 FROM public.get_learning_group_task_progress(:'r') WHERE student_user_id = pg_temp.person(3)), 'a review counts for everybody');
SELECT pg_temp.ok(public.remind_learning_group_task(:'r') = 3 AND pg_temp.told(2, 'Nhắc làm bài%') = 0 AND pg_temp.told(3, 'Nhắc làm bài: Ôn từ của cô') = 1, 'only who has not finished is reminded');
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_task(%L)', :'r'), 'reminded_recently', 'once an hour');
SELECT pg_temp.ok(public.remind_learning_group_task(:'t') = 4, 'another task has its own hour');
SELECT pg_temp.ok((SELECT body LIKE 'Đã học 0/5 từ, hạn %' FROM public.notifications WHERE user_id = pg_temp.person(2) AND source_key = 'task-remind:' || :'t')
    AND (SELECT body LIKE 'Hạn %. Bật chia sẻ%' FROM public.notifications WHERE user_id = pg_temp.person(3) AND source_key = 'task-remind:' || :'t'), 'the reminder says what is missing');
SELECT public.create_learning_group_photo_task(:'g', 'Ảnh tự do', 'free', 3, now() + INTERVAL '3 days', gen_random_uuid()) AS p \gset
SELECT pg_temp.ok(public.remind_learning_group_task(:'p') = 4 AND pg_temp.told(2, 'Còn thiếu ảnh%') = 1, 'photo homework keeps its own words');
UPDATE private.learning_group_system_tasks SET reminded_at = NULL WHERE id = :'t';
SELECT public.close_learning_group_system_task(:'g', :'t', gen_random_uuid());
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_task(%L)', :'t'), 'task_over', 'a closed task is not reminded');

SELECT id AS chat FROM public.chat_conversations WHERE learning_group_id = :'g' \gset
SELECT pg_temp.act_as(2);
SET LOCAL ROLE authenticated;
INSERT INTO public.chat_operational_messages(conversation_id,sender_id,raw_text,source_language_code,client_generated_id,client_created_at)
VALUES (:'chat',pg_temp.person(2),'hello','vi',gen_random_uuid(),now()) RETURNING id AS msg \gset
SELECT pg_temp.fails(format('SELECT public.set_chat_message_pin(%L,%L,true)', :'chat', :'msg'), 'pin_denied', 'students cannot pin');
SELECT pg_temp.act_as(1);
SELECT public.set_chat_message_pin(:'chat', :'msg', true);
SELECT public.set_chat_message_pin(:'chat', :'msg', true);
SELECT pg_temp.act_as(2);
SELECT pg_temp.ok(public.list_chat_pins(:'chat')->>'can_pin' = 'false'
    AND public.list_chat_pins(:'chat')->'pins'->0->>'moderation_state' = 'visible'
    AND jsonb_array_length(public.list_chat_pins(:'chat')->'pins') = 1, 'student sees one teacher pin after a retry');
SELECT pg_temp.fails(format('SELECT public.set_chat_message_pin(%L,%L,false)', :'chat', :'msg'), 'pin_denied', 'students cannot unpin');
SELECT pg_temp.act_as(1);
SELECT public.set_chat_message_pin(:'chat', :'msg', false);
SELECT pg_temp.ok(jsonb_array_length(public.list_chat_pins(:'chat')->'pins') = 0, 'teacher unpins');
RESET ROLE;
-- Deleting the class.
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT public.delete_learning_group(%L)', :'g'), 'group_not_found_or_denied', 'a student cannot delete it');
SELECT pg_temp.act_as(1);
SELECT id AS chat FROM public.chat_conversations WHERE learning_group_id = :'g' \gset
SELECT public.archive_learning_group(:'g', gen_random_uuid());
SELECT pg_temp.ok(public.delete_learning_group(:'g') AND public.delete_learning_group(:'g'), 'the teacher can, archived or not, twice does no harm');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.learning_groups WHERE id = :'g')
    AND NOT EXISTS (SELECT 1 FROM public.chat_conversations WHERE id = :'chat')
    AND NOT EXISTS (SELECT 1 FROM private.learning_group_system_tasks WHERE id = :'r')
    AND NOT EXISTS (SELECT 1 FROM public.learning_group_members WHERE group_id = :'g'), 'chat, homework and members go with it');
SELECT pg_temp.ok(pg_temp.told(2, 'Lớp đã bị xóa: Lớp 7B') = 1 AND pg_temp.told(1, 'Lớp đã bị xóa%') = 0, 'the students hear of it');

-- Both participants can pin in a private chat.
SELECT public.open_direct_chat(pg_temp.person(2)) AS dm \gset
SET LOCAL ROLE authenticated;
INSERT INTO public.chat_operational_messages(conversation_id,sender_id,raw_text,source_language_code,client_generated_id,client_created_at)
VALUES (:'dm',pg_temp.person(1),'hi','vi',gen_random_uuid(),now()) RETURNING id AS dm_msg \gset
SELECT pg_temp.act_as(2);
SELECT public.set_chat_message_pin(:'dm', :'dm_msg', true);
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(public.list_chat_pins(:'dm')->'pins'->0->>'id' = :'dm_msg', 'direct pins are shared');
SELECT public.set_chat_message_pin(:'dm', :'dm_msg', false);
RESET ROLE;

-- Chat groups.
SELECT public.create_social_chat_group('Nhóm bạn', ARRAY[pg_temp.person(2)], gen_random_uuid()) AS c \gset
SELECT pg_temp.ok(public.add_social_chat_group_members(:'c', ARRAY[pg_temp.person(2), pg_temp.person(3), pg_temp.person(4)]) = 2, 'the owner adds friends, who is in is skipped');
SELECT pg_temp.ok(pg_temp.told(3, 'Bạn đã vào nhóm chat: Nhóm bạn') = 1 AND pg_temp.told(2, 'Bạn đã vào nhóm chat%') = 0, 'only the new ones hear of it');
SELECT pg_temp.fails(format('SELECT public.add_social_chat_group_members(%L, ARRAY[%L]::UUID[])', :'c', pg_temp.person(5)), 'mutually_accepted_friends_required', 'no strangers');
SELECT pg_temp.act_as(1);
SET LOCAL ROLE authenticated;
INSERT INTO public.chat_operational_messages(conversation_id,sender_id,raw_text,source_language_code,client_generated_id,client_created_at)
VALUES (:'c',pg_temp.person(1),'hello','vi',gen_random_uuid(),now()) RETURNING id AS msg \gset
SELECT pg_temp.act_as(3);
SELECT pg_temp.fails(format('SELECT public.set_chat_message_pin(%L,%L,true)', gen_random_uuid(), :'msg'), 'pin_denied', 'message must belong to the specified conversation');
SELECT pg_temp.fails(format('SELECT public.set_chat_message_pin(%L,%L,true)', :'c', :'dm_msg'), 'pin_denied', 'cannot move a private message to a group');
SELECT public.set_chat_message_pin(:'c', :'msg', true);
SELECT pg_temp.ok(jsonb_array_length(public.list_chat_pins(:'c')->'pins') = 1, 'friends can pin another member message');
SELECT pg_temp.act_as(1);
RESET ROLE;
SELECT pg_temp.fails(format('SELECT public.add_social_chat_group_members(%L, ARRAY[%L]::UUID[])', :'c', pg_temp.person(60)), 'all_language_profiles_required', 'nobody without a language');
SELECT pg_temp.act_as(2);
SELECT pg_temp.fails(format('SELECT public.add_social_chat_group_members(%L, ARRAY[%L]::UUID[])', :'c', pg_temp.person(1)), 'social_group_owner_required', 'a member cannot add');
SELECT pg_temp.fails(format('SELECT public.remove_social_chat_group_member(%L, %L)', :'c', pg_temp.person(3)), 'social_group_owner_required', 'nor remove');
SELECT pg_temp.fails(format('SELECT public.delete_social_chat_group(%L)', :'c'), 'social_group_owner_required', 'nor delete the group');
SELECT pg_temp.fails(format('SELECT public.open_class_of_chat_group(%L, TRUE)', :'c'), 'social_group_owner_required', 'nor open its class');
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(public.remove_social_chat_group_member(:'c', pg_temp.person(3)) AND public.remove_social_chat_group_member(:'c', pg_temp.person(3)), 'the owner removes, twice does no harm');
SELECT pg_temp.ok(pg_temp.told(3, 'Bạn không còn trong nhóm chat: Nhóm bạn') = 1, 'who is removed hears of it');
SELECT pg_temp.act_as(3);
SET LOCAL ROLE authenticated;
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.chat_conversations WHERE id = :'c'), 'and no longer sees the group');
SELECT pg_temp.fails(format('SELECT public.list_chat_pins(%L)', :'c'), 'pin_denied', 'removed member cannot read pins');
SELECT pg_temp.fails(format('SELECT public.set_chat_message_pin(%L,%L,true)', :'c', :'msg'), 'pin_denied', 'removed member cannot pin');
RESET ROLE;
SELECT pg_temp.act_as(1);
SELECT pg_temp.fails(format('SELECT public.remove_social_chat_group_member(%L, %L)', :'c', pg_temp.person(1)), 'invalid_social_group', 'the owner cannot remove themselves');
SELECT pg_temp.ok(public.add_social_chat_group_members(:'c', ARRAY(SELECT pg_temp.person(n) FROM generate_series(10, 26) AS n)) = 17, 'twenty people fit');
SELECT pg_temp.fails(format('SELECT public.add_social_chat_group_members(%L, ARRAY[%L]::UUID[])', :'c', pg_temp.person(3)), 'social_group_full', 'who comes back counts too');

-- A class from the chat group.
SELECT pg_temp.ok(public.open_class_of_chat_group(:'c', FALSE) IS NULL, 'asking alone opens no class');
SELECT public.open_class_of_chat_group(:'c', TRUE) AS k \gset
SELECT pg_temp.ok((SELECT title = 'Nhóm bạn' AND owner_teacher_id = pg_temp.person(1) FROM public.learning_groups WHERE id = :'k')
    AND (SELECT count(*) FROM public.learning_group_members WHERE group_id = :'k' AND role = 'student' AND status = 'active') = 19, 'the class has the name and the people');
SELECT public.remove_learning_group_member(:'k', pg_temp.person(2), gen_random_uuid());
SELECT pg_temp.ok(public.open_class_of_chat_group(:'c', TRUE) = :'k' AND pg_temp.state(2, :'k') = 'removed', 'later calls find it and add nobody back');

SELECT public.close_social_chat_group(:'c');
SELECT pg_temp.fails(format('SELECT public.add_social_chat_group_members(%L, ARRAY[%L]::UUID[])', :'c', pg_temp.person(3)), 'social_group_closed', 'a closed group takes nobody');
SELECT pg_temp.ok(public.delete_social_chat_group(:'c') AND public.delete_social_chat_group(:'c'), 'a closed group can be deleted, twice does no harm');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.chat_conversations WHERE id = :'c')
    AND pg_temp.told(2, 'Nhóm chat đã bị xóa: Nhóm bạn') = 1 AND pg_temp.told(3, 'Nhóm chat đã bị xóa%') = 0, 'the members hear of it');
SELECT pg_temp.ok(EXISTS (SELECT 1 FROM public.learning_groups WHERE id = :'k'), 'the class stays');

-- Visitors.
SET LOCAL ROLE anon;
SELECT pg_temp.fails(call, 'permission denied%', 'a visitor cannot call ' || call) FROM unnest(ARRAY[
    'SELECT public.list_chat_pins(NULL)', 'SELECT public.set_chat_message_pin(NULL,NULL,TRUE)',
    'SELECT public.list_friends_by_activity()', 'SELECT * FROM public.list_learning_group_activity(NULL)',
    'SELECT public.add_learning_group_members(NULL, NULL)', 'SELECT public.delete_learning_group(NULL)',
    'SELECT * FROM public.get_learning_group_task_progress(NULL)', 'SELECT public.remind_learning_group_task(NULL)',
    'SELECT public.add_social_chat_group_members(NULL, NULL)', 'SELECT public.remove_social_chat_group_member(NULL, NULL)',
    'SELECT public.delete_social_chat_group(NULL)', 'SELECT public.open_class_of_chat_group(NULL, NULL)']) AS call;
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT pg_temp.fails(call, 'permission denied%', 'the inner function is closed: ' || call) FROM unnest(ARRAY[
    'SELECT private.may_pin_chat(NULL)', 'SELECT private.add_students(NULL, NULL, NULL)', 'SELECT * FROM private.people_activity(NULL)',
    'SELECT private.own_chat_group(NULL, NULL, FALSE)']) AS call;
RESET ROLE;
ROLLBACK;
