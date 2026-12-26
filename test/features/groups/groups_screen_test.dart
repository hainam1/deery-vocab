import 'dart:async';

import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/groups/domain/group_models.dart';
import 'package:capy_vocab/features/groups/domain/groups_repository.dart';
import 'package:capy_vocab/features/groups/domain/photo_homework.dart';
import 'package:capy_vocab/features/groups/presentation/groups_provider.dart';
import 'package:capy_vocab/features/groups/presentation/groups_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const ownerId = '10000000-0000-4000-8000-000000000001';
const studentId = '10000000-0000-4000-8000-000000000002';
const groupId = '20000000-0000-4000-8000-000000000001';
const announcementId = '30000000-0000-4000-8000-000000000001';
const taskId = '40000000-0000-4000-8000-000000000001';
final testOwner =
    GroupOwner(projectRef: 'nxteaznowkfennxpqjmt', userId: ownerId);

final class ScreenGroupsRepository implements GroupsRepository {
  ScreenGroupsRepository({
    required this.capabilities,
    required this.groups,
    this.members = const [],
    this.announcements = const [],
    this.inviteStatus,
    this.moderationEvents = const [],
    this.tasks = const [],
    this.studentOverviews = const [],
    this.hardWords = const [],
    this.sharedVocabulary = const [],
    this.vocabularySharing = false,
    this.offlineFallback = false,
  });

  final GroupCapabilities capabilities;
  final List<LearningGroupSummary> groups;
  final List<LearningGroupMember> members;
  final List<LearningGroupAnnouncement> announcements;
  final LearningGroupInviteStatus? inviteStatus;
  final List<LearningGroupModerationEvent> moderationEvents;
  final List<LearningGroupSystemTask> tasks;
  final List<LearningGroupStudentOverview> studentOverviews;
  final List<LearningGroupSharedVocabulary> sharedVocabulary;
  bool vocabularySharing;
  final bool offlineFallback;
  final signals = StreamController<GroupRemoteSignal>.broadcast();
  final approvedStudents = <String>[];
  final List<LearningGroupHardWord> hardWords;
  final reviews = <({String language, List<String> words, DateTime dueAt})>[];
  final photoTasks = <({String topic, int target, DateTime dueAt})>[];
  final marks = <({String student, String word, bool counted})>[];
  PhotoHomework? homework;
  final deadlines = <({String task, DateTime dueAt})>[];
  var reminded = 0;

  /// What was asked of the server, in order.
  final calls = <String>[];
  LearningGroupInviteSecret? invite;

  @override
  Stream<GroupRemoteSignal> get remoteSignals => signals.stream;

  @override
  Stream<List<LearningGroupSummary>> watchCached() => Stream.value(groups);

  @override
  Future<List<LearningGroupSummary>> readCached() async => groups;

  @override
  Future<DateTime?> refreshedAt() async => DateTime.utc(2026, 10, 13, 8);

  @override
  Future<GroupCapabilities> getCapabilities() async => capabilities;

  @override
  Future<void> refresh() async {}

  @override
  Future<String> createGroup({
    required String title,
    required String description,
    required String requestId,
  }) async =>
      groupId;

  @override
  Future<String> requestJoin({
    required String inviteToken,
    required String requestId,
  }) async {
    calls.add('join $inviteToken');
    return groupId;
  }

  @override
  Future<List<LearningGroupMember>> listMembers(String groupId) async =>
      members;

  @override
  Future<List<LearningGroupAnnouncement>> listAnnouncements(
    String groupId,
  ) async =>
      announcements;

  @override
  Future<LearningGroupDetails> loadDetails(
    String groupId, {
    required bool includeManagement,
  }) async =>
      LearningGroupDetails(
        members: members,
        announcements: announcements,
        inviteStatus: includeManagement
            ? inviteStatus ??
                LearningGroupInviteStatus(
                  hasActiveInvite: false,
                  expiresAt: null,
                  useCount: 0,
                  lastUsedAt: null,
                  createdAt: null,
                )
            : null,
        moderationEvents: includeManagement ? moderationEvents : const [],
        includesManagement: includeManagement,
        refreshedAt: DateTime.utc(2026, 10, 20, 8),
        offlineFallback: offlineFallback,
      );

  @override
  Future<List<LearningGroupSystemTask>> listSystemTasks(String groupId) async =>
      tasks;

  @override
  Future<bool> getVocabularySharing(String groupId) async => vocabularySharing;

  @override
  Future<void> setVocabularySharing({
    required String groupId,
    required bool enabled,
  }) async {
    vocabularySharing = enabled;
  }

  @override
  Future<String> createSystemTask({
    required String groupId,
    required String title,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  }) async =>
      groupId;

  @override
  Future<void> closeSystemTask({
    required String groupId,
    required String taskId,
    required String requestId,
  }) async {}

  @override
  Future<void> createPhotoTask({
    required String groupId,
    required String title,
    required String topic,
    required int targetWordCount,
    required DateTime dueAt,
    required String requestId,
  }) async {
    photoTasks.add((topic: topic, target: targetWordCount, dueAt: dueAt));
  }

  @override
  Future<PhotoHomework> getPhotoTask(String taskId) async => homework!;

  @override
  Future<void> markPhotoWord({
    required String taskId,
    required String studentUserId,
    required String wordKey,
    required bool counted,
  }) async {
    marks.add((student: studentUserId, word: wordKey, counted: counted));
  }

  @override
  Future<void> setTaskDeadline({
    required String taskId,
    required DateTime dueAt,
  }) async {
    deadlines.add((task: taskId, dueAt: dueAt));
  }

  @override
  Future<int> remindPhotoTask(String taskId) async => reminded++ == 0 ? 2 : 0;

  @override
  Future<List<LearningGroupHardWord>> listHardWords(String groupId) async =>
      hardWords;

  @override
  Future<void> createReview({
    required String groupId,
    required String title,
    required String language,
    required List<String> words,
    required DateTime dueAt,
    required String requestId,
  }) async {
    reviews.add((language: language, words: words, dueAt: dueAt));
  }

  @override
  Future<List<LearningGroupStudentOverview>> listLearningOverview(
    String groupId,
  ) async =>
      studentOverviews;

  @override
  Future<List<LearningGroupSharedVocabulary>> listStudentVocabulary({
    required String groupId,
    required String studentUserId,
    int limit = 200,
  }) async =>
      sharedVocabulary;

  @override
  Future<void> respondJoin({
    required String groupId,
    required String studentUserId,
    required bool approve,
    required String requestId,
  }) async {
    if (approve) approvedStudents.add(studentUserId);
  }

  @override
  Future<void> setMemberMute({
    required String groupId,
    required String studentUserId,
    required bool muted,
    required String requestId,
  }) async {}

  @override
  Future<void> removeMember({
    required String groupId,
    required String studentUserId,
    required String requestId,
  }) async {}

  @override
  Future<void> archiveGroup({
    required String groupId,
    required String requestId,
  }) async {}

  @override
  Future<void> updateGroup({
    required String groupId,
    required String title,
    required String description,
    required String requestId,
  }) async =>
      calls.add('update $title/$description');

  @override
  Future<void> leaveGroup({
    required String groupId,
    required String requestId,
  }) async =>
      calls.add('leave');

  @override
  Future<void> restoreGroup({
    required String groupId,
    required String requestId,
  }) async =>
      calls.add('restore');

  @override
  Future<LearningGroupInviteSecret?> getInvite(String groupId) async => invite;

  @override
  Future<void> deleteAnnouncement({
    required String groupId,
    required String announcementId,
    required String requestId,
  }) async =>
      calls.add('delete $announcementId');

  @override
  Future<LearningGroupInviteSecret> rotateInvite({
    required String groupId,
    required DateTime expiresAt,
    required String requestId,
  }) async {
    calls.add('rotate');
    return LearningGroupInviteSecret(token: 'WXYZ2345', expiresAt: expiresAt);
  }

  @override
  Future<void> revokeInvite({
    required String groupId,
    required String requestId,
  }) async {}

  @override
  Future<void> createAnnouncement({
    required String groupId,
    required String body,
    required String requestId,
  }) async {}

  @override
  Future<void> setAnnouncementPinned({
    required String groupId,
    required String announcementId,
    required bool pinned,
    required String requestId,
  }) async {}

  @override
  Future<String> getGroupConversationId(String groupId) async => groupId;

  @override
  Future<void> dispose() => signals.close();
}

LearningGroupSummary groupSummary({
  LearningGroupRole role = LearningGroupRole.ownerTeacher,
  LearningGroupStatus status = LearningGroupStatus.active,
  LearningGroupMembershipStatus membership =
      LearningGroupMembershipStatus.active,
}) =>
    LearningGroupSummary(
      id: groupId,
      title: 'Lớp tiếng Anh A',
      description: '',
      status: status,
      role: role,
      membershipStatus: membership,
      isMuted: false,
      activeStudentCount: 12,
      pendingStudentCount: 2,
      updatedAt: DateTime.utc(2026, 10, 13, 8),
    );

LearningGroupMember pendingStudent() => LearningGroupMember(
      userId: studentId,
      displayName: 'Học viên chờ duyệt',
      username: 'pending.student',
      avatarUrl: null,
      role: LearningGroupRole.student,
      status: LearningGroupMembershipStatus.pending,
      isMuted: false,
      updatedAt: DateTime.utc(2026, 10, 13, 8),
    );

LearningGroupAnnouncement announcement() => LearningGroupAnnouncement(
      id: announcementId,
      authorUserId: ownerId,
      authorDisplayName: 'Giáo viên Capy',
      body: 'Ôn 20 từ mới trước thứ Sáu.',
      isPinned: true,
      createdAt: DateTime.utc(2026, 10, 13, 8),
      updatedAt: DateTime.utc(2026, 10, 13, 8),
    );

LearningGroupModerationEvent moderationEvent() => LearningGroupModerationEvent(
      id: 1,
      actorUserId: ownerId,
      actorDisplayName: 'Giáo viên Capy',
      targetUserId: studentId,
      targetDisplayName: 'Học viên chờ duyệt',
      targetMessageId: null,
      action: 'join_approved',
      reasonCode: null,
      occurredAt: DateTime.utc(2026, 10, 20, 8),
    );

LearningGroupSystemTask systemTask({bool ownerView = true}) =>
    LearningGroupSystemTask(
      id: taskId,
      title: 'Học 10 từ mới',
      targetWordCount: 10,
      dueAt: DateTime.utc(2026, 10, 27, 8),
      status: 'active',
      createdAt: DateTime.utc(2026, 10, 20, 8),
      learnedWordCount: ownerView ? 0 : 4,
      masteryPercent: ownerView ? 0 : 40,
      progressStatus: ownerView ? 'owner_view' : 'in_progress',
      sharingEnabled: !ownerView,
      assignedStudentCount: ownerView ? 12 : 0,
      completedStudentCount: ownerView ? 4 : 0,
    );

LearningGroupStudentOverview learningOverview({String userId = studentId}) =>
    LearningGroupStudentOverview(
      userId: userId,
      displayName: 'Học viên A',
      sharingEnabled: true,
      totalLearnedWordCount: 24,
      activeTaskCount: 2,
      completedTaskCount: 1,
      averageMasteryPercent: 75,
      lastLearnedAt: DateTime.utc(2026, 10, 20, 8),
    );

LearningGroupSharedVocabulary sharedWord() => LearningGroupSharedVocabulary(
      word: 'apple',
      firstLearnedAt: DateTime.utc(2026, 10, 19, 8),
      lastLearnedAt: DateTime.utc(2026, 10, 20, 8),
    );

LearningGroupHardWord hardWord(
  String word, {
  int wrong = 3,
  String language = 'en',
  bool inDictionary = true,
}) =>
    LearningGroupHardWord(
      word: word,
      language: language,
      wrongStudentCount: wrong,
      studentCount: 5,
      inDictionary: inDictionary,
    );

LearningGroupSystemTask reviewTask(String progress) => LearningGroupSystemTask(
      id: taskId,
      title: 'Ôn từ cả lớp hay sai',
      targetWordCount: 2,
      dueAt: DateTime.now().add(const Duration(days: 3)),
      status: 'active',
      createdAt: DateTime.utc(2026, 10, 20, 8),
      learnedWordCount: 0,
      masteryPercent: 0,
      progressStatus: progress,
      sharingEnabled: false,
      assignedStudentCount: 12,
      completedStudentCount: 4,
      reviewWords: const ['apple', 'chair'],
    );

const _teacher = GroupCapabilities(
  accountRole: 'teacher',
  teacherVerificationStatus: 'verified',
  canManageGroups: true,
);

final _threeSharing = [
  for (final last in ['1', '2', '3'])
    learningOverview(
      userId: '${studentId.substring(0, studentId.length - 1)}$last',
    ),
];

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

Future<void> pumpGroups(
  WidgetTester tester,
  ScreenGroupsRepository repository,
) async {
  final router = GoRouter(
    initialLocation: '/groups',
    routes: [
      GoRoute(path: '/groups', builder: (_, __) => const GroupsScreen()),
      GoRoute(
        path: '/friends',
        builder: (_, __) => const Scaffold(body: Text('Friends')),
      ),
      GoRoute(
        path: '/flashcards',
        builder: (_, state) =>
            Text('CARDS ${state.uri.queryParameters['review']}'),
      ),
      for (final path in ['/home', '/storage', '/pet-shop', '/scan'])
        GoRoute(path: path, builder: (_, __) => const SizedBox.shrink()),
    ],
  );
  addTearDown(router.dispose);
  addTearDown(repository.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        operationalChatOwnerProvider.overrideWithValue(ChatOwner(
          projectRef: testOwner.projectRef,
          userId: testOwner.userId,
        )),
        operationalChatCoordinatorProvider.overrideWith((ref) async => null),
        groupsOwnerProvider.overrideWithValue(testOwner),
        groupsRepositoryProvider.overrideWith(
          (ref, owner) async => repository,
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('group dashboard opens the current mailbox without a chat route',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'teacher',
        teacherVerificationStatus: 'verified',
        canManageGroups: true,
      ),
      groups: [groupSummary()],
    );
    await pumpGroups(tester, repository);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GroupsScreen)),
    );
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-dashboard-chat')));
    await tester.pumpAndSettle();
    final request = container.read(operationalChatMailboxControllerProvider);
    expect(request?.conversationId, groupId);
    expect(request?.owner.userId, ownerId);
    expect(find.byKey(const Key('group-dashboard-close')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('whoever made a group is shown as its teacher', (tester) async {
    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'teacher',
          teacherVerificationStatus: 'verified',
          canManageGroups: true,
        ),
        groups: [groupSummary()],
      ),
    );

    expect(find.byKey(const Key('groups-create')), findsOneWidget);
    expect(find.byKey(const Key('groups-join')), findsOneWidget);
    expect(find.byKey(const ValueKey('group-card-$groupId')), findsOneWidget);
    expect(find.text('Bạn là giáo viên · 12/50 học viên · 2 chờ duyệt'),
        findsOneWidget);
  });

  testWidgets('a suspended account can only join', (tester) async {
    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'teacher',
          teacherVerificationStatus: 'suspended',
          canManageGroups: false,
        ),
        groups: const [],
      ),
    );

    expect(find.text('Lớp của tôi'), findsOneWidget);
    expect(find.byKey(const Key('groups-create')), findsNothing);
    expect(find.byKey(const Key('groups-join')), findsOneWidget);
    expect(find.byKey(const Key('groups-suspended-message')), findsOneWidget);
  });

  testWidgets('owner opens dashboard and approves pending student',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'teacher',
        teacherVerificationStatus: 'verified',
        canManageGroups: true,
      ),
      groups: [groupSummary()],
      members: [pendingStudent()],
      announcements: [announcement()],
      inviteStatus: LearningGroupInviteStatus(
        hasActiveInvite: true,
        expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
        useCount: 2,
        lastUsedAt: DateTime.utc(2026, 10, 20, 7),
        createdAt: DateTime.utc(2026, 10, 19, 8),
      ),
      moderationEvents: [moderationEvent()],
    );
    await pumpGroups(tester, repository);

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('group-dashboard-list')), findsOneWidget);
    expect(find.text('Chờ duyệt: 1'), findsOneWidget);
    expect(find.text('Mã mời đang hoạt động'), findsOneWidget);
    final approve = find.byKey(
      const ValueKey('group-member-approve-$studentId'),
    );
    expect(find.text('Học viên chờ duyệt'), findsOneWidget);
    await tester.ensureVisible(approve);
    await tester.pumpAndSettle();
    await tester.tap(approve);
    await tester.pumpAndSettle();

    expect(repository.approvedStudents, [studentId]);

    await tester.scrollUntilVisible(
      find.text('Ôn 20 từ mới trước thứ Sáu.'),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('group-dashboard-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Ôn 20 từ mới trước thứ Sáu.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner sees aggregate progress and text-only learned words',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'teacher',
        teacherVerificationStatus: 'verified',
        canManageGroups: true,
      ),
      groups: [groupSummary()],
      tasks: [systemTask()],
      studentOverviews: [learningOverview()],
      sharedVocabulary: [sharedWord()],
    );
    await pumpGroups(tester, repository);

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    expect(find.text('Học 10 từ mới'), findsOneWidget);
    expect(find.text('4/12 học viên hoàn thành'), findsOneWidget);
    final vocabularyButton = find.byKey(
      const ValueKey('group-student-vocabulary-$studentId'),
    );
    await tester.dragUntilVisible(
      vocabularyButton,
      find.byKey(const Key('group-dashboard-list')),
      const Offset(0, -200),
    );
    await tester.tap(vocabularyButton);
    await tester.pumpAndSettle();

    expect(find.text('Từ đã học · Học viên A'), findsOneWidget);
    expect(find.text('apple'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(find.textContaining('capy_scans'), findsNothing);
    expect(find.textContaining('bounding'), findsNothing);
  });

  testWidgets('teacher gives the words the class gets wrong as a review',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      studentOverviews: _threeSharing,
      hardWords: [
        hardWord('apple'),
        hardWord('chair', wrong: 2),
        hardWord('qzx', wrong: 2, inDictionary: false),
      ],
    );
    await pumpGroups(tester, repository);
    final give = find.byKey(const Key('group-review-give-en'));
    await _openGroup(tester, give);
    expect(find.text('3/5 bạn từng sai'), findsOneWidget);
    expect(find.text('2/5 bạn từng sai · chưa có thẻ ôn'), findsOneWidget);
    await tester.tap(give);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-review-days-7')));
    await tester.pumpAndSettle();
    final review = repository.reviews.single;
    expect(review.language, 'en');
    expect(review.words, ['apple', 'chair']);
    expect(
      review.dueAt.difference(DateTime.now()).inHours,
      inInclusiveRange(7 * 24 - 1, 7 * 24),
    );
    // Also on the page behind the sheet.
    expect(find.text('Đã giao bài ôn và báo cho cả lớp.'), findsWidgets);
  });

  testWidgets('the same words are not given twice', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      studentOverviews: _threeSharing,
      hardWords: [hardWord('apple'), hardWord('chair')],
      tasks: [reviewTask('owner_view')],
    );
    await pumpGroups(tester, repository);
    final give = find.byKey(const Key('group-review-give-en'));
    await _openGroup(tester, give);
    expect(find.text('Đã giao ôn'), findsOneWidget);
    await tester.tap(give, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(repository.reviews, isEmpty);
  });

  testWidgets('two sharing students are too few to show mistakes',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      studentOverviews: _threeSharing.take(2).toList(),
    );
    await pumpGroups(tester, repository);
    await _openGroup(
      tester,
      find.text('Cần ít nhất 3 học viên bật chia sẻ tiến độ. Hiện có 2.'),
    );
  });

  testWidgets('student opens a review without sharing progress',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'student',
        teacherVerificationStatus: 'not_applicable',
        canManageGroups: false,
      ),
      groups: [groupSummary(role: LearningGroupRole.student)],
      tasks: [reviewTask('not_started')],
    );
    await pumpGroups(tester, repository);
    final start = find.byKey(const Key('group-review-start-$taskId'));
    await _openGroup(tester, start);
    expect(find.text('Từ cả lớp hay sai'), findsNothing);
    expect(find.text('Lật hết bộ thẻ là xong.'), findsOneWidget);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('CARDS $taskId'), findsOneWidget);
  });

  testWidgets('student explicitly enables text-only progress sharing',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: const GroupCapabilities(
        accountRole: 'student',
        teacherVerificationStatus: 'not_applicable',
        canManageGroups: false,
      ),
      groups: [groupSummary(role: LearningGroupRole.student)],
      tasks: [systemTask(ownerView: false)],
    );
    await pumpGroups(tester, repository);

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    final sharing = find.byKey(const Key('group-vocabulary-sharing'));
    await tester.dragUntilVisible(
      sharing,
      find.byKey(const Key('group-dashboard-list')),
      const Offset(0, -160),
    );
    expect(
      find.text(
        'Giáo viên thấy từ đã học và tổng tiến độ của bạn. Từ hay sai chỉ tính chung cả lớp, không kèm tên. Giáo viên không thấy ảnh, vị trí ảnh hoặc dữ liệu Vision.',
      ),
      findsOneWidget,
    );
    await tester.tap(sharing);
    await tester.pumpAndSettle();

    expect(repository.vocabularySharing, isTrue);
    expect(find.text('4/10 từ · 40%'), findsOneWidget);
    expect(find.byKey(const Key('group-learning-task-create')), findsNothing);
  });

  testWidgets('student dashboard hides owner-only management data',
      (tester) async {
    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'personal',
          teacherVerificationStatus: null,
          canManageGroups: false,
        ),
        groups: [groupSummary(role: LearningGroupRole.student)],
        members: [pendingStudent()],
        announcements: [announcement()],
      ),
    );

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('group-invite-status')), findsNothing);
    expect(find.byKey(const Key('group-invite-rotate')), findsNothing);
    expect(find.byKey(const Key('group-archive')), findsNothing);
    expect(find.text('Nhật ký quản trị'), findsNothing);
  });

  testWidgets('copying the invite code closes it and says so', (tester) async {
    var refuse = true;
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method != 'Clipboard.setData') return null;
        if (refuse) throw PlatformException(code: 'denied');
        copied = (call.arguments as Map)['text'] as String;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'teacher',
          teacherVerificationStatus: 'verified',
          canManageGroups: true,
        ),
        groups: [groupSummary()],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    final rotate = find.byKey(const Key('group-invite-rotate'));
    await tester.ensureVisible(rotate);
    await tester.pumpAndSettle();
    await tester.tap(rotate);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('group-invite-copy')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('group-invite-token')), findsOneWidget);
    expect(find.textContaining('Chưa sao chép được'), findsWidgets);

    refuse = false;
    await tester.tap(find.byKey(const Key('group-invite-copy')));
    await tester.pumpAndSettle();
    expect(copied, 'WXYZ-2345');
    expect(find.byKey(const Key('group-invite-token')), findsNothing);
    expect(find.text('Đã sao chép mã mời.'), findsWidgets);
  });

  final activeInvite = LearningGroupInviteStatus(
    hasActiveInvite: true,
    expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
    useCount: 0,
    lastUsedAt: null,
    createdAt: DateTime.utc(2026, 12, 20),
  );

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('the invite code can be seen again', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      inviteStatus: activeInvite,
    );
    await pumpGroups(tester, repository);
    const show = Key('group-invite-show');
    await _openGroup(tester, find.byKey(show));

    // Made by an older app version: only a new one helps.
    await tapKey(tester, show);
    expect(find.byKey(const Key('group-invite-token')), findsNothing);
    expect(find.textContaining('Hãy tạo mã mới'), findsWidgets);

    repository.invite = LearningGroupInviteSecret(
      token: 'ABCDEFGH',
      expiresAt: DateTime.now().add(const Duration(days: 3)),
    );
    await tapKey(tester, show);
    expect(find.text('ABCD-EFGH'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  testWidgets('a new code asks before it stops the former one', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      inviteStatus: activeInvite,
    );
    await pumpGroups(tester, repository);
    const rotate = Key('group-invite-rotate');
    await _openGroup(tester, find.byKey(rotate));
    await tapKey(tester, rotate);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(repository.calls, isEmpty);
    await tapKey(tester, rotate);
    await tapKey(tester, const Key('group-confirm'));
    expect(repository.calls, ['rotate']);
    expect(find.text('WXYZ-2345'), findsOneWidget);
  });

  testWidgets('teacher renames the class and deletes an announcement',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      announcements: [announcement()],
    );
    await pumpGroups(tester, repository);
    final delete =
        find.byKey(ValueKey('group-announcement-delete-${announcement().id}'));
    await _openGroup(tester, delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tapKey(tester, const Key('group-confirm'));
    await tapKey(tester, const Key('group-edit'));
    await tester.enterText(find.byKey(const Key('group-title-input')), ' ');
    await tapKey(tester, const Key('group-create-submit'));
    expect(find.text('Nhập tên lớp.'), findsOneWidget);
    await tester.enterText(
        find.byKey(const Key('group-title-input')), 'Lớp 7B');
    await tester.enterText(
        find.byKey(const Key('group-description-input')), 'Tối thứ Ba');
    await tapKey(tester, const Key('group-create-submit'));
    expect(repository.calls,
        ['delete ${announcement().id}', 'update Lớp 7B/Tối thứ Ba']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teacher opens an archived class again', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary(status: LearningGroupStatus.archived)],
    );
    await pumpGroups(tester, repository);
    const restore = Key('group-restore');
    await _openGroup(tester, find.byKey(restore));
    await tapKey(tester, restore);
    expect(repository.calls, ['restore']);
  });

  testWidgets('student leaves a class', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary(role: LearningGroupRole.student)],
    );
    await pumpGroups(tester, repository);
    const leave = Key('group-leave');
    await _openGroup(tester, find.byKey(leave));
    await tapKey(tester, leave);
    await tapKey(tester, const Key('group-confirm'));
    expect(repository.calls, ['leave']);
    expect(find.byKey(const Key('group-dashboard-list')), findsNothing);
  });

  testWidgets('a request that waits can be taken back', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [
        groupSummary(
          role: LearningGroupRole.student,
          membership: LearningGroupMembershipStatus.pending,
        ),
      ],
    );
    await pumpGroups(tester, repository);
    await tapKey(tester, const ValueKey('group-request-cancel-$groupId'));
    await tapKey(tester, const Key('group-confirm'));
    expect(repository.calls, ['leave']);
  });

  testWidgets('who asks to join shows up while the class is open',
      (tester) async {
    final members = <LearningGroupMember>[];
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      members: members,
    );
    await pumpGroups(tester, repository);
    await tapKey(tester, const ValueKey('group-card-$groupId'));
    expect(find.text('Đang chờ bạn duyệt'), findsNothing);
    members.add(pendingStudent());
    repository.signals.add(GroupRemoteSignal.changed);
    await tester.pumpAndSettle();
    expect(find.text('Đang chờ bạn duyệt'), findsOneWidget);
    expect(find.text('Học viên chờ duyệt'), findsOneWidget);
  });

  testWidgets('archived owner sees read-only audit and offline cache timestamp',
      (tester) async {
    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'teacher',
          teacherVerificationStatus: 'verified',
          canManageGroups: true,
        ),
        groups: [groupSummary(status: LearningGroupStatus.archived)],
        moderationEvents: [moderationEvent()],
        offlineFallback: true,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    expect(find.textContaining('chế độ chỉ đọc'), findsOneWidget);
    expect(find.textContaining('Đang xem dữ liệu đã lưu lúc'), findsOneWidget);
    expect(find.byKey(const Key('group-invite-rotate')), findsNothing);
    expect(find.byKey(const Key('group-archive')), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('group-audit-1')),
      180,
      scrollable: find.descendant(
        of: find.byKey(const Key('group-dashboard-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Đã duyệt Học viên chờ duyệt'), findsOneWidget);
  });

  testWidgets('320px and text scale 1.3 render without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpGroups(
      tester,
      ScreenGroupsRepository(
        capabilities: const GroupCapabilities(
          accountRole: 'teacher',
          teacherVerificationStatus: 'verified',
          canManageGroups: true,
        ),
        groups: [groupSummary()],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(const Key('groups-create'))).height, 48);
    expect(tester.getSize(find.byKey(const Key('groups-join'))).height, 48);

    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('group-dashboard-list')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
