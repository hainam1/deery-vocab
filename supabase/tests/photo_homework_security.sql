-- Homework with photos sent in the class chat. Synthetic users only; rolls back.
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
    SELECT ('aaaaaaaa-7878-4000-8000-' || lpad(p_n::TEXT, 12, '0'))::UUID;
$$;
CREATE FUNCTION pg_temp.act_as(p_n INTEGER) RETURNS VOID LANGUAGE sql AS $$
    SELECT set_config('request.jwt.claims', json_build_object('sub', pg_temp.person(p_n), 'role', 'authenticated')::TEXT, true),
        set_config('request.jwt.claim.sub', pg_temp.person(p_n)::TEXT, true);
$$;
-- A photo in the chat of a group with the words "fridge=tủ lạnh,…".
CREATE FUNCTION pg_temp.photo(p_n INTEGER, p_group UUID, p_words TEXT) RETURNS UUID LANGUAGE plpgsql AS $$
DECLARE v_id UUID := gen_random_uuid();
BEGIN
    INSERT INTO public.chat_operational_messages (id, conversation_id, sender_id, raw_text, source_language_code, client_generated_id,
        client_created_at, attachment_kind, attachment_source_photo_note_id, attachment_object_path, attachment_mime_type,
        attachment_byte_size, attachment_labels)
    SELECT v_id, chat.id, pg_temp.person(p_n), 'Đã chia sẻ 1 ảnh từ Album', 'vi', gen_random_uuid(), now(), 'album_image', gen_random_uuid(),
        pg_temp.person(p_n) || '/' || v_id || '/image.jpg', 'image/jpeg', 10,
        (SELECT jsonb_agg(jsonb_build_object('number', n, 'word', split_part(part, '=', 1), 'phonetic', '', 'meaning', split_part(part, '=', 2),
            'part_of_speech', 'noun', 'x', 0.1, 'y', 0.1, 'width', 0.2, 'height', 0.2)) FROM unnest(string_to_array(p_words, ',')) WITH ORDINALITY AS p(part, n))
    FROM public.chat_conversations AS chat WHERE chat.learning_group_id = p_group;
    RETURN v_id;
END $$;
CREATE FUNCTION pg_temp.has(p_task UUID, p_n INTEGER) RETURNS INTEGER LANGUAGE sql AS $$
    SELECT (value->>'word_count')::INTEGER FROM jsonb_array_elements(public.get_learning_group_photo_task(p_task)->'students')
    WHERE value->>'user_id' = pg_temp.person(p_n)::TEXT $$;

INSERT INTO auth.users (id, instance_id, aud, role, email, email_confirmed_at, raw_user_meta_data)
SELECT pg_temp.person(n), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       'p' || n || '@photohomework.test', now(), jsonb_build_object('display_name', 'Bạn ' || n)
FROM generate_series(1, 7) AS n;
INSERT INTO public.user_language_profiles (user_id, native_language_code, learning_language_code)
SELECT pg_temp.person(n), 'vi', CASE n WHEN 4 THEN 'de' ELSE 'en' END FROM generate_series(1, 7) AS n
ON CONFLICT (user_id) DO UPDATE SET learning_language_code = EXCLUDED.learning_language_code;

-- 1 teaches 2 to 5; 6 is a stranger; 7 only asked to join.
SELECT pg_temp.act_as(1);
SELECT public.create_learning_group('Lớp ảnh', '', gen_random_uuid()) AS g \gset
INSERT INTO public.learning_group_members (group_id, user_id, role, status, joined_at)
SELECT :'g', pg_temp.person(n), 'student', 'active', now() FROM generate_series(2, 5) AS n;
INSERT INTO public.learning_group_members (group_id, user_id, role, status) VALUES (:'g', pg_temp.person(7), 'student', 'pending');

-- Giving it.
SELECT now() + INTERVAL '7 days' AS due, gen_random_uuid() AS req \gset
SELECT public.create_learning_group_photo_task(:'g', ' Nhà bếp ', 'kitchen', 3, :'due', :'req') AS t \gset
SELECT pg_temp.ok(public.create_learning_group_photo_task(:'g', 'Nhà bếp', 'kitchen', 3, :'due', :'req') = :'t', 'a repeated request gives one homework');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''Nhà bếp'', ''kitchen'', 4, %L, %L)', :'g', :'due', :'req'), 'system_task_request_conflict', 'the same request with other values is refused');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''x'', ''moon'', 3, %L, gen_random_uuid())', :'g', :'due'), 'invalid_system_task', 'an unknown topic is refused');
SELECT pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''x'', ''kitchen'', %s, %L, gen_random_uuid())', :'g', n, :'due'), 'invalid_system_task', 'a number of ' || n || ' is refused') FROM unnest('{0,51}'::INT[]) n;
SELECT pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''x'', ''kitchen'', 3, now() + %L::interval, gen_random_uuid())', :'g', i), 'invalid_system_task', 'a deadline of ' || i || ' is refused') FROM unnest('{-1 day,61 days}'::TEXT[]) i;
SELECT pg_temp.ok((SELECT count(*) = 4 AND bool_and(body LIKE 'Nhà bếp, 3 từ, hạn __:__ __/__. %') FROM public.notifications WHERE source_key = 'photo-homework:' || :'t'), 'every student is told, nobody else');
SELECT pg_temp.act_as(n), pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''x'', ''kitchen'', 3, %L, gen_random_uuid())', :'g', :'due'), 'group_not_found_or_denied', 'person ' || n || ' cannot give homework') FROM unnest('{2,6}'::INT[]) n;

-- Counting: 2 sends enough, 3 too little, 4 learns German, 5 nothing.
SELECT pg_temp.photo(2, :'g', 'refrigerator=tủ lạnh,frying pan=cái chảo,dog=con chó') AS first \gset
SELECT pg_temp.photo(2, :'g', 'fridge=tủ lạnh,Spoons=cái thìa,fork=cái nĩa') AS second \gset
SELECT pg_temp.photo(3, :'g', 'coffee mug=cốc cà phê,gizmo=cái vật lạ') AS third \gset
SELECT pg_temp.photo(4, :'g', 'der Kühlschrank=tủ lạnh,die Gabel=nĩa') AS fourth \gset
SELECT pg_temp.photo(1, :'g', 'knife=con dao,plate=đĩa') AS teacher \gset
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(pg_temp.has(:'t', 2) = 4, 'one thing under two names or in two photos is one word, another topic does not count');
SELECT pg_temp.ok(pg_temp.has(:'t', 3) = 1, 'a kind of mug is a mug, an unknown word waits for the teacher');
SELECT pg_temp.ok(pg_temp.has(:'t', 4) = 2, 'German words count too');
SELECT pg_temp.ok(pg_temp.has(:'t', 5) = 0 AND pg_temp.has(:'t', 1) IS NULL AND pg_temp.has(:'t', 7) IS NULL, 'who sent nothing is listed, the teacher and applicants are not');
SELECT pg_temp.ok((SELECT string_agg(w.value->>'word', ',') FROM jsonb_array_elements(public.get_learning_group_photo_task(:'t')->'students') s, jsonb_array_elements(s.value->'words') w
    WHERE NOT (w.value->>'counted')::BOOLEAN) = 'dog,gizmo', 'words that do not count are shown as well');
SELECT pg_temp.ok((SELECT completed_student_count = 1 AND assigned_student_count = 4 AND photo_topic = 'kitchen' AND progress_status = 'owner_view'
    FROM public.list_learning_group_system_tasks(:'g')), 'the class list says one of four is done');
SELECT pg_temp.act_as(2);
SELECT pg_temp.ok((SELECT learned_word_count = 4 AND mastery_percent = 100 AND progress_status = 'completed' FROM public.list_learning_group_system_tasks(:'g')), 'a student reads 4 of 3, without sharing progress');
SELECT pg_temp.ok(jsonb_array_length(public.get_learning_group_photo_task(:'t')->'students') = 1 AND pg_temp.has(:'t', 2) = 4, 'a student sees only the own row');
SELECT pg_temp.act_as(3);
SELECT pg_temp.ok((SELECT learned_word_count = 1 AND progress_status = 'in_progress' FROM public.list_learning_group_system_tasks(:'g')), 'another student is still short');
SELECT pg_temp.act_as(n), pg_temp.fails(format('SELECT public.get_learning_group_photo_task(%L)', :'t'), 'group_not_found_or_denied', 'person ' || n || ' cannot look') FROM unnest('{6,7}'::INT[]) n;

-- The teacher decides.
SELECT pg_temp.act_as(1);
SELECT public.mark_learning_group_photo_word(:'t', pg_temp.person(3), 'wgizmo', true);
SELECT pg_temp.ok(pg_temp.has(:'t', 3) = 2, 'the teacher counts an unknown word');
SELECT public.mark_learning_group_photo_word(:'t', pg_temp.person(3), 'wgizmo', false);
SELECT pg_temp.ok(pg_temp.has(:'t', 3) = 1, 'and takes it out again');
SELECT pg_temp.fails(format('SELECT public.mark_learning_group_photo_word(%L, %L, ''wspoon'', true)', :'t', pg_temp.person(3)), 'invalid_photo_word', 'only a word that was sent');
SELECT pg_temp.fails(format('SELECT public.mark_learning_group_photo_word(%L, NULL, ''wgizmo'', true)', :'t'), 'invalid_photo_word', 'a mark needs a student');
SELECT pg_temp.act_as(3), pg_temp.fails(format('SELECT public.mark_learning_group_photo_word(%L, %L, ''wgizmo'', true)', :'t', pg_temp.person(3)), 'group_not_found_or_denied', 'a student cannot count the own words');
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_photo_task(%L)', :'t'), 'group_not_found_or_denied', 'a student cannot remind');

-- Reminding.
SELECT pg_temp.act_as(1);
SELECT pg_temp.ok(public.remind_learning_group_photo_task(:'t') = 3, 'the three who are short are reminded');
SELECT pg_temp.ok((SELECT string_agg(user_id::TEXT || substring(body FROM '^Bạn có (\d+/\d+)'), ' ' ORDER BY user_id) FROM public.notifications WHERE source_key = 'photo-homework:' || :'t' AND title LIKE 'Còn thiếu ảnh: %')
    = pg_temp.person(3) || '1/3 ' || pg_temp.person(4) || '2/3 ' || pg_temp.person(5) || '0/3', 'each with the own number');
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_photo_task(%L)', :'t'), 'reminded_recently', 'not twice within an hour');

-- What stops counting.
UPDATE public.chat_operational_messages SET moderation_state = 'removed' WHERE id = :'fourth';
SELECT pg_temp.ok(pg_temp.has(:'t', 4) = 0, 'a photo the teacher took out of the chat does not count');
UPDATE private.learning_group_system_tasks SET created_at = now() - INTERVAL '3 days', due_at = now() - INTERVAL '1 day' WHERE id = :'t';
SELECT pg_temp.ok(pg_temp.has(:'t', 2) = 0, 'a photo after the deadline does not count');
SELECT pg_temp.fails(format('SELECT public.remind_learning_group_photo_task(%L)', :'t'), 'photo_task_over', 'nobody is reminded after the deadline');
UPDATE private.learning_group_system_tasks SET created_at = now() + INTERVAL '1 minute', due_at = now() + INTERVAL '1 day' WHERE id = :'t';
SELECT pg_temp.ok(pg_temp.has(:'t', 2) = 0, 'a photo from before the homework does not count');

-- The deadline: moved by the teacher, a reminder before it, the result after it.
UPDATE private.learning_group_system_tasks SET created_at = now() - INTERVAL '2 days', due_at = now() - INTERVAL '1 hour' WHERE id = :'t';
SELECT private.run_photo_homework_deadlines();
SELECT pg_temp.ok((SELECT count(*) = 1 AND bool_and(title = 'Đã hết hạn: Nhà bếp' AND body LIKE '0/4 bạn đủ 3 từ.%' AND user_id = pg_temp.person(1))
    FROM public.notifications WHERE source_key = 'photo-homework:' || :'t' AND title LIKE 'Đã hết hạn%'), 'the teacher gets the result, nobody else');
DELETE FROM public.notifications WHERE source_key = 'photo-homework:' || :'t';
SELECT private.run_photo_homework_deadlines();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE source_key = 'photo-homework:' || :'t'), 'the result comes once');
SELECT pg_temp.fails(format('SELECT public.set_learning_group_task_deadline(%L, now() + %L::interval)', :'t', i), 'invalid_deadline', 'a new deadline of ' || i || ' is refused') FROM unnest('{-1 minute,61 days}'::TEXT[]) i;
SELECT pg_temp.act_as(n), pg_temp.fails(format('SELECT public.set_learning_group_task_deadline(%L, now() + interval ''1 day'')', :'t'), 'group_not_found_or_denied', 'person ' || n || ' cannot move the deadline') FROM unnest('{2,6}'::INT[]) n;
SELECT pg_temp.act_as(1);
SELECT public.set_learning_group_task_deadline(:'t', now() + INTERVAL '20 hours');
SELECT pg_temp.ok(pg_temp.has(:'t', 2) = 4 AND (public.get_learning_group_photo_task(:'t')->>'open')::BOOLEAN, 'homework that was over opens again and late photos count');
SELECT pg_temp.ok((SELECT count(*) = 4 AND bool_and(title LIKE 'Đổi hạn nộp: %') FROM public.notifications WHERE source_key = 'photo-homework:' || :'t'), 'every student hears the new deadline');
UPDATE private.learning_group_system_tasks SET reminded_at = now() - INTERVAL '2 hours' WHERE id = :'t';
SELECT private.run_photo_homework_deadlines();
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM public.notifications WHERE title LIKE 'Sắp hết hạn%' AND source_key = 'photo-homework:' || :'t'), 'no second reminder right after the teacher''s');
UPDATE private.learning_group_system_tasks SET reminded_at = NULL WHERE id = :'t';
SELECT private.run_photo_homework_deadlines();
SELECT pg_temp.ok((SELECT string_agg(user_id::TEXT, ' ' ORDER BY user_id) FROM public.notifications WHERE title LIKE 'Sắp hết hạn: %' AND source_key = 'photo-homework:' || :'t')
    = concat_ws(' ', pg_temp.person(3), pg_temp.person(4), pg_temp.person(5)), 'a day before, only who is short is reminded');
SELECT public.create_learning_group_system_task(:'g', 'Từ mới', 5, :'due', gen_random_uuid()) AS w \gset
SELECT public.set_learning_group_task_deadline(:'w', now() + INTERVAL '9 days');
SELECT pg_temp.ok((SELECT due_at > now() + INTERVAL '8 days' FROM private.learning_group_system_tasks WHERE id = :'w')
    AND (SELECT count(*) = 4 FROM public.notifications WHERE source_key = 'group-deadline:' || :'w'), 'other homework gets a new deadline too');
SELECT public.close_learning_group_system_task(:'g', :'w', gen_random_uuid());
SELECT pg_temp.fails(format('SELECT public.set_learning_group_task_deadline(%L, now() + interval ''1 day'')', :'w'), 'photo_task_over', 'closed homework stays closed');
SELECT pg_temp.ok((SELECT count(*) = 1 FROM cron.job WHERE jobname = 'photo-homework-deadlines'), 'the job is scheduled');

-- Things without a card count too, by either name, and once.
SELECT pg_temp.ok(private.photo_topic_name('kitchen', 'en', 'Ladles', '') = 'muôi'
    AND private.photo_topic_name('kitchen', 'en', 'sink', 'bồn rửa') = 'bồn rửa'
    AND private.photo_topic_name('kitchen', 'de', 'die Schöpfkelle', 'cái muôi') = 'muôi'
    AND private.photo_topic_name('body', 'en', 'ladle', 'cái muôi') IS NULL
    AND private.photo_topic_name('kitchen', 'en', 'dog', 'con chó') IS NULL, 'a thing without a card belongs to its topic only');
SELECT pg_temp.ok(NOT EXISTS (SELECT 1 FROM private.photo_topic_names AS thing WHERE thing.name = '' OR thing.meaning = ''
    OR NOT EXISTS (SELECT 1 FROM private.photo_topic_words AS word WHERE word.topic = thing.topic)), 'every extra name has a meaning and a known topic');

-- A free topic counts every word; a class has five open ones at most.
SELECT public.create_learning_group_photo_task(:'g', 'Tự do', 'free', 5, :'due', gen_random_uuid()) AS f \gset
SELECT pg_temp.ok(pg_temp.has(:'f', 2) = 5 AND pg_temp.has(:'f', 3) = 2, 'a free topic counts every word');
SELECT count(public.create_learning_group_photo_task(:'g', 'Khác', 'animals', 5, :'due', gen_random_uuid())) = 3 FROM generate_series(1, 3);
SELECT pg_temp.fails(format('SELECT public.create_learning_group_photo_task(%L, ''x'', ''kitchen'', 3, %L, gen_random_uuid())', :'g', :'due'), 'too_many_photo_tasks', 'a sixth open homework is refused');
SELECT public.close_learning_group_system_task(:'g', :'f', gen_random_uuid());
SELECT pg_temp.ok(pg_temp.has(:'f', 2) = 5, 'a closed homework keeps its result');
UPDATE public.learning_group_members SET status = 'left', ended_at = now() WHERE group_id = :'g' AND user_id = pg_temp.person(2);
SELECT pg_temp.ok(pg_temp.has(:'f', 2) IS NULL, 'who left is no longer listed');

-- Topics and privileges.
SELECT pg_temp.ok((SELECT count(*) = 15 AND min(n) >= 30 FROM (SELECT count(*) n FROM private.photo_topic_words GROUP BY topic) x), 'fifteen topics with at least thirty words');
SELECT pg_temp.ok((SELECT bool_and(relrowsecurity) FROM pg_class WHERE oid IN ('private.photo_topic_words'::regclass, 'private.photo_homework_marks'::regclass))
    AND NOT EXISTS (SELECT 1 FROM unnest(ARRAY['anon','authenticated']) r, unnest(ARRAY['private.photo_topic_words','private.photo_homework_marks']) t, unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE']) p
        WHERE has_table_privilege(r, t, p)), 'clients cannot read or change the tables');
SELECT pg_temp.ok((SELECT bool_and(has_function_privilege('authenticated', oid, 'EXECUTE') AND NOT has_function_privilege('anon', oid, 'EXECUTE')) AND count(*) = 5
    FROM pg_proc WHERE proname IN ('create_learning_group_photo_task','get_learning_group_photo_task','mark_learning_group_photo_word','remind_learning_group_photo_task','list_learning_group_system_tasks'))
    AND NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname IN ('photo_homework_words','photo_word_concept','word_concept','learning_group_task_words')
        AND (has_function_privilege('authenticated', oid, 'EXECUTE') OR has_function_privilege('anon', oid, 'EXECUTE'))), 'only signed-in people call the five functions');
ROLLBACK;
