import 'dart:async';

import 'package:capy_vocab/features/chat/domain/operational_chat.dart';
import 'package:capy_vocab/features/chat/presentation/operational_chat_provider.dart';
import 'package:capy_vocab/features/friends/domain/entities/friend_entity.dart';
import 'package:capy_vocab/features/friends/presentation/providers/accepted_friends_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friend_activity_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friend_presence_provider.dart';
import 'package:capy_vocab/features/friends/presentation/providers/friends_provider.dart';
import 'package:capy_vocab/features/groups/domain/group_models.dart';
import 'package:capy_vocab/features/groups/domain/group_teaching.dart';
import 'package:capy_vocab/features/groups/domain/groups_repository.dart';
import 'package:capy_vocab/features/groups/domain/photo_homework.dart';
import 'package:capy_vocab/features/groups/presentation/groups_provider.dart';
import 'package:capy_vocab/features/groups/presentation/groups_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../friends/friend_requests_workspace_test.dart' as f;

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
  List<LearningGroupActivity> activity = const [];
  var activityReads = 0;
  List<LearningGroupTaskProgress> progress = const [];
  GroupException? addFailure;

  @override
  Future<int> addMembers({
    required String groupId,
    required List<String> userIds,
  }) async {
    calls.add('add ${userIds.join(',')}');
    if (addFailure case final failure?) throw failure;
    return userIds.length;
  }

  @override
  Future<void> deleteGroup(String groupId) async => calls.add('delete class');

  @override
  Future<List<LearningGroupActivity>> listActivity(String groupId) async {
    activityReads++;
    return activity;
  }

  @override
  Future<List<LearningGroupTaskProgress>> getTaskProgress(
          String taskId) async =>
      progress;

  @override
  Future<int> remindTask(String taskId) async {
    calls.add('remind');
    return progress.where((student) => !student.isDone).length;
  }

  @override
  Future<Set<String>> findWordsWithCard({
    required String language,
    required List<String> words,
  }) async =>
      words.toSet().difference({'qwxz'});

  @override
  Future<String?> openClassOfChatGroup(
    String conversationId, {
    required bool create,
  }) async {
    if (!create) return null;
    calls.add('class of $conversationId');
    return groupId;
  }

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

String _studentId(int n) =>
    '10000000-0000-4000-8000-${(100 + n).toString().padLeft(12, '0')}';

LearningGroupMember _student(
  int n, {
  String? name,
  bool muted = false,
  LearningGroupMembershipStatus status = LearningGroupMembershipStatus.active,
}) =>
    LearningGroupMember(
      userId: _studentId(n),
      displayName: name ?? 'Học viên $n',
      username: 'student.$n',
      avatarUrl: null,
      role: LearningGroupRole.student,
      status: status,
      isMuted: muted,
      updatedAt: DateTime.utc(2026, 10, 13, 8),
    );

LearningGroupSystemTask _openTask() => LearningGroupSystemTask(
      id: taskId,
      title: 'Học 10 từ mới',
      targetWordCount: 10,
      dueAt: DateTime.now().add(const Duration(days: 3)),
      status: 'active',
      createdAt: DateTime.utc(2026, 10, 20, 8),
      learnedWordCount: 0,
      masteryPercent: 0,
      progressStatus: 'owner_view',
      sharingEnabled: false,
      assignedStudentCount: 3,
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

Future<void> pumpGroups(
  WidgetTester tester,
  ScreenGroupsRepository repository, {
  List<FriendConnection> friends = const [],
}) async {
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
        friendsEnabledProvider.overrideWithValue(true),
        friendsOwnerProvider.overrideWith((_) => f.testOwner),
        friendsRepositoryProvider.overrideWith((ref, owner) async {
          final repository = f.WorkspaceFriendsRepository(accepted: friends);
          ref.onDispose(repository.dispose);
          return repository;
        }),
        friendsNetworkProvider.overrideWithValue(() async => true),
        friendChatAccessProvider
            .overrideWith((ref, owner) => const FriendChatAccess.unavailable()),
        friendsPresenceLoaderProvider.overrideWithValue(() async => const {}),
        friendActivityLoaderProvider.overrideWithValue(() async => const []),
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

    await tester.dragUntilVisible(
      find.text('4/12 học viên hoàn thành'),
      find.byKey(const Key('group-dashboard-list')),
      const Offset(0, -100),
    );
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

  testWidgets('teacher adds friends who are not in the class yet',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      members: [_student(1)],
    );
    await pumpGroups(tester, repository, friends: [
      f.request(FriendListKind.accepted,
          id: _studentId(1), displayName: 'Đã ở trong lớp'),
      f.request(FriendListKind.accepted,
          id: _studentId(2), displayName: 'Bạn mới'),
    ]);
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-quick-add')));
    await tester.pumpAndSettle();

    expect(find.byKey(ValueKey('friend-pick-${_studentId(1)}')), findsNothing);
    final submit = find.byKey(const Key('friend-picker-submit'));
    expect(tester.widget<ButtonStyleButton>(submit).onPressed, isNull);
    await tester.tap(find.byKey(ValueKey('friend-pick-${_studentId(2)}')));
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('add ${_studentId(2)}'));
    expect(find.text('Đã thêm 1 học viên vào lớp.'), findsWidgets);
  });

  testWidgets('a refused student is explained in the class', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
    )..addFailure = const GroupException(GroupFailureKind.denied, 'Không được');
    await pumpGroups(tester, repository,
        friends: [f.request(FriendListKind.accepted, id: _studentId(2))]);
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-quick-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('friend-pick-${_studentId(2)}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('friend-picker-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Không được'), findsWidgets);
    expect(find.textContaining('Đã thêm'), findsNothing);
  });

  testWidgets('teacher approves everybody who waits at once', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      members: [
        for (final n in [1, 2])
          _student(n, status: LearningGroupMembershipStatus.pending),
      ],
    );
    await pumpGroups(tester, repository);
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-approve-all')));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('add ${_studentId(1)},${_studentId(2)}'));
  });

  testWidgets('teacher orders and filters students by activity',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      members: [
        _student(1, name: 'An'),
        _student(2, name: 'Bình', muted: true),
        _student(3, name: 'Chi'),
      ],
    )..activity = [
        LearningGroupActivity(
            userId: _studentId(3), isOnline: true, daysAgo: 0),
        LearningGroupActivity(userId: _studentId(1), daysAgo: 1),
        LearningGroupActivity(userId: _studentId(2), daysAgo: 9),
      ];
    await pumpGroups(tester, repository);
    final away = find.byKey(const Key('group-members-away'));
    await _openGroup(tester, away);
    await tester.dragUntilVisible(
      find.text('Bình'),
      find.byKey(const Key('group-dashboard-list')),
      const Offset(0, -120),
    );
    List<String> order() {
      final names = ['An', 'Bình', 'Chi']
          .where((name) => find.text(name).evaluate().isNotEmpty)
          .toList();
      return names
        ..sort((a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy));
    }

    expect(order(), ['Chi', 'An', 'Bình']);
    expect(find.textContaining('Đang online'), findsOneWidget);
    expect(find.textContaining('Vào app hôm qua'), findsOneWidget);
    expect(find.textContaining('Vào app 9 ngày trước'), findsOneWidget);

    Future<void> tap(String key) async {
      final chip = find.byKey(Key('group-members-$key'));
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    await tap('order-name');
    expect(order(), ['An', 'Bình', 'Chi']);
    await tap('away');
    expect(order(), ['Bình']);
    await tap('away');
    await tap('muted');
    expect(order(), ['Bình']);
  });

  testWidgets('a student is never shown when others were in the app',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary(role: LearningGroupRole.student)],
      members: [_student(1), _student(2)],
    );
    await pumpGroups(tester, repository);
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    expect(repository.activityReads, 0);
    for (final key in ['group-quick-add', 'group-delete']) {
      expect(find.byKey(Key(key), skipOffstage: false), findsNothing);
    }
  });

  testWidgets('teacher sees who is done and reminds the others',
      (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
      tasks: [_openTask()],
    )..progress = [
        LearningGroupTaskProgress(
            userId: _studentId(1),
            displayName: 'An',
            learnedWordCount: 10,
            isDone: true),
        LearningGroupTaskProgress(
            userId: _studentId(2),
            displayName: 'Bình',
            learnedWordCount: 4,
            isDone: false),
        LearningGroupTaskProgress(
            userId: _studentId(3),
            displayName: 'Chi',
            learnedWordCount: null,
            isDone: false),
      ];
    await pumpGroups(tester, repository);
    final open = find.byKey(const Key('task-progress-open-$taskId'));
    await _openGroup(tester, open);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text('1 bạn đã xong · 2 bạn chưa xong'), findsOneWidget);
    expect(find.text('Đã học 4/10 từ'), findsOneWidget);
    expect(find.textContaining('Chưa bật chia sẻ kết quả học'), findsOneWidget);
    await tester.tap(find.byKey(const Key('task-progress-remind')));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('remind'));
    expect(find.text('Đã nhắc 2 bạn chưa xong.'), findsOneWidget);
  });

  testWidgets('teacher gives a review of words they type', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
    );
    await pumpGroups(tester, repository);
    await tester.tap(find.byKey(const ValueKey('group-card-$groupId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-quick-task')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-task-kind-review')));
    await tester.pumpAndSettle();

    Future<void> submit(String words) async {
      await tester.enterText(find.byKey(const Key('word-review-words')), words);
      await tester.tap(find.byKey(const Key('word-review-submit')));
      await tester.pumpAndSettle();
    }

    await submit(' , ');
    expect(find.text('Nhập ít nhất một từ.'), findsOneWidget);
    await submit(List.generate(11, (n) => 'word$n').join(','));
    expect(find.textContaining('Bạn đang nhập 11 từ'), findsOneWidget);
    await submit('apple, qwxz');
    expect(find.textContaining('Chưa có thẻ ôn cho: qwxz'), findsOneWidget);
    expect(repository.reviews, isEmpty);
    await submit('apple, Apple\nchair');
    expect(repository.reviews.single.words, ['apple', 'chair']);
    expect(repository.reviews.single.language, 'en');
  });

  testWidgets('teacher deletes a class only after a tick', (tester) async {
    final repository = ScreenGroupsRepository(
      capabilities: _teacher,
      groups: [groupSummary()],
    );
    await pumpGroups(tester, repository);
    final delete = find.byKey(const Key('group-delete'));
    await _openGroup(tester, delete);
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    final confirm = find.byKey(const Key('group-delete-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(find.byKey(const Key('group-delete-understood')));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('delete class'));
    expect(find.byKey(const Key('group-dashboard-list')), findsNothing);
  });
}
