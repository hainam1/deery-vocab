import 'package:capy_vocab/core/services/social_backend.dart';
import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_overlay.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/groups/domain/group_models.dart';
import 'package:capy_vocab/features/groups/domain/group_teaching.dart';
import 'package:capy_vocab/features/groups/domain/photo_homework.dart';
import 'package:capy_vocab/features/groups/presentation/groups_provider.dart';
import 'package:capy_vocab/features/groups/presentation/homework_deadline.dart';
import 'package:capy_vocab/features/groups/presentation/photo_homework_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'groups_screen_test.dart';

const _nam = '10000000-0000-4000-8000-000000000011';
const _anh = '10000000-0000-4000-8000-000000000012';
const _student = GroupCapabilities(
  accountRole: 'student',
  teacherVerificationStatus: 'not_applicable',
  canManageGroups: false,
);
const _teacher = GroupCapabilities(
  accountRole: 'teacher',
  teacherVerificationStatus: 'verified',
  canManageGroups: true,
);

Map<String, dynamic> _row(String id, String name, int counted, int left) => {
      'user_id': id,
      'display_name': name,
      'word_count': counted,
      'words': [
        for (var i = 0; i < counted + left; i++)
          {
            'key': 'w$i',
            'word': 'word$i',
            'meaning': i.isEven ? 'nghĩa $i' : '',
            'counted': i < counted,
          },
      ],
    };

PhotoHomework _homework({bool owner = true, bool open = true}) =>
    PhotoHomework.fromRemote({
      'task_id': taskId,
      'topic': 'kitchen',
      'target_word_count': 10,
      'due_at': '2026-12-30T10:00:00Z',
      'open': open,
      'is_owner': owner,
      'students': [
        if (owner) _row(_nam, 'Nam', 12, 0),
        _row(_anh, 'Ánh', 6, 1),
      ],
    });

LearningGroupSystemTask _task(
  String progress, {
  int words = 0,
  bool photo = true,
  int day = 20,
  DateTime? dueAt,
}) =>
    LearningGroupSystemTask(
      id: taskId,
      title: photo ? 'Chụp ảnh: Nhà bếp' : 'New words',
      photoTopic: photo ? 'kitchen' : null,
      targetWordCount: 10,
      dueAt: dueAt ?? DateTime.now().add(const Duration(days: 3)),
      status: 'active',
      createdAt: DateTime.utc(2026, 10, day, 8),
      learnedWordCount: words,
      masteryPercent: 0,
      progressStatus: progress,
      sharingEnabled: false,
      assignedStudentCount: 2,
      completedStudentCount: 1,
    );

Future<void> _openGroup(WidgetTester tester, Finder target) async {
  await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
  await tester.pumpAndSettle();
  await tester.dragUntilVisible(
    target,
    find.byKey(const Key('group-dashboard-list')),
    const Offset(0, -160),
  );
  await tester.pumpAndSettle();
}

const _open = ValueKey('photo-homework-open-$taskId');

void main() {
  test('who is short comes first', () {
    final homework = _homework();
    expect(homework.byNeed.map((s) => s.displayName), ['Ánh', 'Nam']);
    expect(homework.students.map(homework.missing), [0, 4]);
  });

  testWidgets('teacher gives a topic, a number of words and a deadline',
      (tester) async {
    final repository = ScreenGroupsRepository(
        capabilities: _teacher, groups: [groupSummary()]);
    await pumpGroups(tester, repository);
    final give = find.byKey(const Key('group-learning-task-create'));
    await _openGroup(tester, give);
    await tester.tap(give);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-task-kind-photo')));
    await tester.pumpAndSettle();
    for (final (key, value) in [
      ('photo-homework-topic', 'Đồ ăn, đồ uống'),
      ('photo-homework-target', '15 từ'),
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(value).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('homework-deadline-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('photo-homework-submit')));
    await tester.pumpAndSettle();
    final given = repository.photoTasks.single;
    expect((given.topic, given.target), ('food', 15));
    expect(given.dueAt, homeworkDeadlineIn(3));
    expect(find.text('Đã giao bài và báo cho cả lớp.'), findsWidgets);
  });

  testWidgets('teacher sees who is short, counts a word and reminds',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      tasks: [_task('owner_view')],
    )..homework = _homework();
    await pumpGroups(tester, repository);
    await _openGroup(tester, find.byKey(_open));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();

    expect(find.text('1 bạn đủ · 1 bạn thiếu'), findsOneWidget);
    expect(find.text('Đủ · 12/10 từ'), findsOneWidget);
    expect(find.text('Thiếu 4 từ · 6/10'), findsOneWidget);

    await tester.tap(find.byKey(const Key('photo-homework-student-$_anh')));
    await tester.pumpAndSettle();
    expect(find.text('Đã tính (6)'), findsOneWidget);
    final word = find.byKey(const Key('photo-homework-word-$_anh-w6'));
    await tester.ensureVisible(word);
    await tester.pumpAndSettle();
    await tester.tap(word);
    await tester.pumpAndSettle();
    expect(repository.marks.single, (student: _anh, word: 'w6', counted: true));

    final remind = find.byKey(const Key('photo-homework-remind'));
    await tester.dragUntilVisible(
      remind,
      find.byKey(const Key('photo-homework-list')),
      const Offset(0, 160),
    );
    await tester.pumpAndSettle();
    await tester.tap(remind);
    await tester.pumpAndSettle();
    expect(find.text('Đã nhắc 2 bạn gửi thêm ảnh.'), findsOneWidget);
  });

  testWidgets('teacher gives homework that is over a new deadline',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      tasks: [_task('owner_view', dueAt: DateTime.utc(2026, 10, 21))],
    );
    await pumpGroups(tester, repository);
    final change = find.byKey(const Key('homework-deadline-change-$taskId'));
    await _openGroup(tester, change);
    expect(find.text('Đã hết hạn'), findsOneWidget);
    await tester.tap(change);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('homework-deadline-7')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('homework-deadline-save')));
    await tester.pumpAndSettle();
    expect(repository.deadlines.single,
        (task: taskId, dueAt: homeworkDeadlineIn(7)));
  });

  testWidgets('any day and time can be the deadline', (tester) async {
    var value = homeworkDeadlineIn(1);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeworkDeadlineField(
          initial: value,
          onChanged: (next) => value = next,
        ),
      ),
    ));
    final first = value;
    Future<void> pick(String hour, String minute) async {
      await tester.tap(find.byKey(const Key('homework-deadline-pick')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, hour);
      await tester.enterText(find.byType(TextField).last, minute);
      await tester.tap(find.text('AM'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await pick('8', '30');
    expect(value, DateTime(first.year, first.month, first.day, 8, 30));
    expect(find.text(homeworkDeadlineText(value)), findsOneWidget);

    // Midnight of today is always over.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeworkDeadlineField(
          key: UniqueKey(),
          initial: homeworkDeadlineIn(0),
          onChanged: (next) => value = next,
        ),
      ),
    ));
    final before = value;
    await pick('12', '00');
    expect(find.text('Hạn nộp phải sau lúc này.'), findsOneWidget);
    expect(value, before);
  });

  testWidgets('student sees the own words and cannot change them',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _student,
      groups: [groupSummary(role: LearningGroupRole.student)],
      tasks: [_task('in_progress', words: 6)],
    )..homework = _homework(owner: false);
    await pumpGroups(tester, repository);
    await _openGroup(tester, find.byKey(_open));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('photo-homework-list')),
        matching: find.text('Thiếu 4 từ · 6/10'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('photo-homework-summary')), findsNothing);
    expect(find.byKey(const Key('photo-homework-remind')), findsNothing);
    await tester.tap(find.byKey(const Key('photo-homework-word-$_anh-w0')),
        warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(repository.marks, isEmpty);
  });

  testWidgets('nobody is reminded once the homework is over', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      tasks: [_task('owner_view')],
    )..homework = _homework(open: false);
    await pumpGroups(tester, repository);
    await _openGroup(tester, find.byKey(_open));
    await tester.tap(find.byKey(_open));
    await tester.pumpAndSettle();
    expect(find.text('Mục tiêu 10 từ · đã kết thúc'), findsOneWidget);
    expect(find.byKey(const Key('photo-homework-remind')), findsNothing);
  });

  group('chat', () {
    const chatId = '50000000-0000-4000-8000-000000000001';
    final owner = ChatOwner(projectRef: SocialBackend.stagingRef, userId: _anh);

    Future<void> pumpChat(
      WidgetTester tester, {
      required bool social,
      bool includeNotice = true,
      List<LearningGroupSystemTask> tasks = const [],
    }) async {
      final chat = ChatConversation.group(
        id: chatId,
        groupId: social ? chatId : groupId,
        title: 'Lớp 6A',
        socialOwnerId: social ? _anh : null,
        memberCount: 3,
        lastMessageAt: DateTime.utc(2026, 10, 20),
        lastMessageText: 'Chào lớp',
      );
      final repository = ScreenGroupsRepository(
        capabilities: _student,
        groups: const [],
        tasks: tasks,
        announcements: [if (includeNotice) announcement()],
      )
        ..homework = _homework(owner: false)
        ..progress = [
          LearningGroupTaskProgress(
              userId: _nam,
              displayName: 'Nam',
              learnedWordCount: 10,
              isDone: true),
          LearningGroupTaskProgress(
              userId: _anh,
              displayName: 'Anh',
              learnedWordCount: null,
              isDone: false),
        ];
      addTearDown(repository.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          operationalChatEnabledProvider.overrideWithValue(true),
          operationalChatOwnerProvider.overrideWithValue(owner),
          operationalChatInboxProvider(owner)
              .overrideWith((_) => Stream.value([chat])),
          operationalChatFriendsProvider(owner).overrideWith((_) async => []),
          operationalChatPeerProfilesProvider(owner)
              .overrideWith((_) => Stream.value([])),
          operationalChatMessagesProvider((owner, chatId))
              .overrideWith((_) => Stream.value([])),
          operationalChatTranslationsProvider((owner, chatId))
              .overrideWith((_) => Stream.value([])),
          operationalChatSourceProvider(owner)
              .overrideWith((_) => Stream.value('vi')),
          operationalChatStoreProvider(owner).overrideWith((_) async => null),
          operationalChatProfileRefreshProvider(owner)
              .overrideWith((_) async {}),
          operationalSocialChatMembersProvider((owner, chatId))
              .overrideWith((_) async => []),
          groupsRepositoryProvider.overrideWith((_, __) async => repository),
        ],
        child: const MaterialApp(
          home: OperationalChatOverlay(child: Scaffold()),
        ),
      ));
      await tester.pump();
      await tester.tap(find.byKey(const Key('operational-chat-bubble')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lớp 6A'));
      await tester.pumpAndSettle();
    }

    testWidgets('a class chat takes photos and shows what is missing',
        (tester) async {
      await pumpChat(tester,
          social: false, tasks: [_task('in_progress', words: 6)]);
      expect(find.byKey(const Key('chat-pick-album-image')), findsOneWidget);
      expect(find.textContaining('6/10 từ · hạn'), findsOneWidget);
      await tester.tap(find.byKey(const Key('photo-homework-banner-$taskId')));
      await tester.pumpAndSettle();
      expect(find.text('Thiếu 4 từ · 6/10'), findsOneWidget);
      // The chat is right behind the sheet.
      expect(find.byKey(const Key('photo-homework-open-chat')), findsNothing);
    });

    Finder inPins(Finder finder) =>
        find.descendant(of: find.byType(PhotoHomeworkBanner), matching: finder);

    testWidgets('chat pins every open task and the teacher announcement',
        (tester) async {
      final task = _task('completed', photo: false, day: 21);
      await pumpChat(tester, social: false, tasks: [
        _task('in_progress'),
        reviewTask('not_started'),
        task,
        _task('completed',
            dueAt: DateTime.now().subtract(const Duration(days: 1))),
      ]);
      expect(inPins(find.text(task.title)), findsOneWidget);
      expect(inPins(find.text(announcement().body)), findsNothing);
      expect(find.textContaining('Đã xong · hạn'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(inPins(find.text(reviewTask('not_started').title)), findsNothing);
      await tester.tap(find.text('4 ghim'));
      await tester.pumpAndSettle();
      expect(find.text('Đã ghim (4)'), findsOneWidget);
      expect(
          inPins(find.text(reviewTask('not_started').title)), findsOneWidget);
      expect(inPins(find.text(announcement().body)), findsOneWidget);
      expect(find.byKey(const Key('photo-homework-banner-$taskId')),
          findsOneWidget);
    });

    testWidgets('the chat itself shows announcements and homework in order',
        (tester) async {
      await pumpChat(tester, social: false, tasks: [
        reviewTask('not_started'),
        _task('completed',
            day: 21, dueAt: DateTime.now().subtract(const Duration(days: 1))),
      ]);
      final list = find.byKey(const Key('chat-mailbox-messages-list'));
      Finder inChat(String text) =>
          find.descendant(of: list, matching: find.text(text));
      // Without a single message, too.
      expect(find.text('Chưa có tin nhắn trong nhóm.'), findsNothing);
      expect(inChat('Thông báo của giáo viên'), findsOneWidget);
      expect(inChat('Bài tập mới'), findsNWidgets(2));
      final notice = tester.getTopLeft(inChat(announcement().body)).dy;
      final review =
          tester.getTopLeft(inChat(reviewTask('not_started').title)).dy;
      final over = tester.getTopLeft(inChat('Chụp ảnh: Nhà bếp')).dy;
      expect(notice, lessThan(review));
      expect(review, lessThan(over));
      expect(inChat('Mục tiêu 10 từ · đã kết thúc'), findsOneWidget);
      // What is over is no longer pinned.
      expect(find.text('2 ghim'), findsOneWidget);
      await tester.tap(inChat('Chụp ảnh: Nhà bếp'));
      await tester.pumpAndSettle();
      expect(find.text('Thiếu 4 từ · 6/10'), findsOneWidget);
    });

    testWidgets('three assignments fit a narrow chat and open from the list',
        (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpChat(tester, social: false, includeNotice: false, tasks: [
        _task('in_progress', day: 19),
        _task('owner_view', photo: false, day: 21),
        reviewTask('not_started'),
      ]);
      expect(find.textContaining('1/2 đã xong'), findsOneWidget);
      expect(tester.getSize(find.byType(PhotoHomeworkBanner)).height,
          lessThanOrEqualTo(60));
      await tester.tap(find.text('3 ghim'));
      await tester.pumpAndSettle();
      expect(find.text('Đã ghim (3)'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byKey(const Key('chat-compose')), findsOneWidget);
      expect(inPins(find.text('Nam')), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      await tester.tap(find.text('Thu gọn'));
      await tester.pumpAndSettle();
      expect(inPins(find.text('Nam')), findsNothing);
      await tester.tap(find.text('3 ghim'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
          find.byKey(const Key('photo-homework-banner-$taskId')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo-homework-banner-$taskId')));
      await tester.pumpAndSettle();
      expect(find.text('Đã ghim (3)'), findsNothing);
      expect(find.byKey(const Key('photo-homework-open-chat')), findsNothing);
      expect(find.text('Thiếu 4 từ · 6/10'), findsOneWidget);
    });

    testWidgets('a group of friends has neither', (tester) async {
      await pumpChat(tester, social: true, tasks: [_task('in_progress')]);
      expect(find.byKey(const Key('chat-pick-album-image')), findsNothing);
      expect(
          find.byKey(const Key('photo-homework-banner-$taskId')), findsNothing);
    });
  });
}
