import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/group_models.dart';
import '../domain/groups_repository.dart';
import 'groups_provider.dart';
import '../../../core/i18n/tr.dart';

typedef GroupManagementKey = ({
  GroupOwner owner,
  String groupId,
  bool includeManagement,
});

final groupManagementProvider = StateNotifierProvider.autoDispose
    .family<GroupManagementNotifier, GroupManagementState, GroupManagementKey>(
  (ref, key) {
    final repository =
        ref.watch(groupsRepositoryProvider(key.owner)).asData?.value;
    return GroupManagementNotifier(
      groupId: key.groupId,
      includeManagement: key.includeManagement,
      repository: repository,
    );
  },
);

final class GroupManagementState {
  const GroupManagementState({
    this.ready = false,
    this.members = const [],
    this.announcements = const [],
    this.inviteStatus,
    this.moderationEvents = const [],
    this.offlineFallback = false,
    this.refreshedAt,
    this.isRefreshing = false,
    this.isMutating = false,
    this.message,
  });

  final bool ready;
  final List<LearningGroupMember> members;
  final List<LearningGroupAnnouncement> announcements;
  final LearningGroupInviteStatus? inviteStatus;
  final List<LearningGroupModerationEvent> moderationEvents;
  final bool offlineFallback;
  final DateTime? refreshedAt;
  final bool isRefreshing;
  final bool isMutating;
  final String? message;

  int get activeStudents => members
      .where((member) =>
          member.role == LearningGroupRole.student &&
          member.status == LearningGroupMembershipStatus.active)
      .length;
  int get pendingStudents => members
      .where((member) =>
          member.role == LearningGroupRole.student &&
          member.status == LearningGroupMembershipStatus.pending)
      .length;
  int get mutedStudents => members
      .where((member) =>
          member.role == LearningGroupRole.student && member.isMuted)
      .length;

  GroupManagementState copyWith({
    bool? ready,
    List<LearningGroupMember>? members,
    List<LearningGroupAnnouncement>? announcements,
    Object? inviteStatus = _unsetManagement,
    List<LearningGroupModerationEvent>? moderationEvents,
    bool? offlineFallback,
    Object? refreshedAt = _unsetManagement,
    bool? isRefreshing,
    bool? isMutating,
    Object? message = _unsetManagement,
  }) =>
      GroupManagementState(
        ready: ready ?? this.ready,
        members: members ?? this.members,
        announcements: announcements ?? this.announcements,
        inviteStatus: identical(inviteStatus, _unsetManagement)
            ? this.inviteStatus
            : inviteStatus as LearningGroupInviteStatus?,
        moderationEvents: moderationEvents ?? this.moderationEvents,
        offlineFallback: offlineFallback ?? this.offlineFallback,
        refreshedAt: identical(refreshedAt, _unsetManagement)
            ? this.refreshedAt
            : refreshedAt as DateTime?,
        isRefreshing: isRefreshing ?? this.isRefreshing,
        isMutating: isMutating ?? this.isMutating,
        message: identical(message, _unsetManagement)
            ? this.message
            : message as String?,
      );
}

const Object _unsetManagement = Object();

final class GroupManagementNotifier
    extends StateNotifier<GroupManagementState> {
  GroupManagementNotifier({
    required this.groupId,
    required this.includeManagement,
    required GroupsRepository? repository,
  })  : _repository = repository,
        super(const GroupManagementState()) {
    requireGroupUuid(groupId, 'groupId');
    if (repository != null) unawaited(_start(repository));
  }

  final String groupId;
  final bool includeManagement;
  final GroupsRepository? _repository;
  StreamSubscription<GroupRemoteSignal>? _signals;
  bool _disposed = false;
  bool _changedMeanwhile = false;

  Future<void> _start(GroupsRepository repository) async {
    // Someone asks to join or the teacher writes while this is open.
    _signals = repository.remoteSignals.listen((signal) {
      if (signal == GroupRemoteSignal.changed) unawaited(_follow());
    });
    await refresh();
  }

  Future<void> _follow() async {
    if (_disposed) return;
    if (state.isRefreshing) {
      _changedMeanwhile = true;
      return;
    }
    // What went wrong a moment ago stays readable.
    await _load(state.message);
  }

  Future<void> refresh() async {
    if (_repository == null || _disposed || state.isRefreshing) return;
    await _load(null);
  }

  Future<void> _load(String? message) async {
    do {
      _changedMeanwhile = false;
      await _loadOnce(message);
    } while (_changedMeanwhile && !_disposed);
  }

  Future<void> _loadOnce(String? message) async {
    final repository = _repository!;
    state = state.copyWith(isRefreshing: true, message: message);
    try {
      final details = await repository.loadDetails(
        groupId,
        includeManagement: includeManagement,
      );
      if (!_disposed) {
        state = state.copyWith(
          ready: true,
          members: details.members,
          announcements: details.announcements,
          inviteStatus: details.inviteStatus,
          moderationEvents: details.moderationEvents,
          offlineFallback: details.offlineFallback,
          refreshedAt: details.refreshedAt,
          isRefreshing: false,
        );
      }
    } on GroupException catch (error) {
      if (!_disposed) {
        final revoke = error.kind == GroupFailureKind.denied ||
            error.kind == GroupFailureKind.unauthenticated ||
            error.kind == GroupFailureKind.notFound;
        state = state.copyWith(
          ready: true,
          members: revoke ? const [] : null,
          announcements: revoke ? const [] : null,
          inviteStatus: revoke ? null : _unsetManagement,
          moderationEvents: revoke ? const [] : null,
          offlineFallback: revoke ? false : null,
          isRefreshing: false,
          message: error.message,
        );
      }
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          ready: true,
          isRefreshing: false,
          message: tr('Chưa tải được bảng quản lý lớp.'),
        );
      }
    }
  }

  Future<bool> respondJoin(String userId, {required bool approve}) => _mutate(
        () => _repository!.respondJoin(
          groupId: groupId,
          studentUserId: userId,
          approve: approve,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> setMuted(String userId, {required bool muted}) => _mutate(
        () => _repository!.setMemberMute(
          groupId: groupId,
          studentUserId: userId,
          muted: muted,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> removeMember(String userId) => _mutate(
        () => _repository!.removeMember(
          groupId: groupId,
          studentUserId: userId,
          requestId: createGroupRequestId(),
        ),
      );

  /// How many people were not in the class yet; null leaves the reason in
  /// [state].
  Future<int?> addMembers(List<String> userIds) async {
    int? added;
    await _mutate(() async => added =
        await _repository!.addMembers(groupId: groupId, userIds: userIds));
    return added;
  }

  Future<bool> createAnnouncement(String body) => _mutate(
        () => _repository!.createAnnouncement(
          groupId: groupId,
          body: body,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> setAnnouncementPinned(
    String announcementId, {
    required bool pinned,
  }) =>
      _mutate(
        () => _repository!.setAnnouncementPinned(
          groupId: groupId,
          announcementId: announcementId,
          pinned: pinned,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> deleteAnnouncement(String announcementId) => _mutate(
        () => _repository!.deleteAnnouncement(
          groupId: groupId,
          announcementId: announcementId,
          requestId: createGroupRequestId(),
        ),
      );

  /// The code that works now. Null leaves the reason in [state].
  Future<LearningGroupInviteSecret?> loadInvite() =>
      _invite((repository) async {
        final invite = await repository.getInvite(groupId);
        if (invite != null) return invite;
        throw GroupException(
          GroupFailureKind.notFound,
          tr('Không xem lại được mã này vì nó được tạo từ bản app cũ. Hãy tạo mã mới.'),
        );
      });

  Future<LearningGroupInviteSecret?> rotateInvite() =>
      _invite((repository) async {
        final invite = await repository.rotateInvite(
          groupId: groupId,
          expiresAt: DateTime.now().toUtc().add(const Duration(days: 7)),
          requestId: createGroupRequestId(),
        );
        unawaited(refresh());
        return invite;
      });

  Future<LearningGroupInviteSecret?> _invite(
    Future<LearningGroupInviteSecret> Function(GroupsRepository repository)
        action,
  ) async {
    final repository = _repository;
    if (repository == null || _disposed || state.isMutating) return null;
    state = state.copyWith(isMutating: true, message: null);
    try {
      final result = await action(repository);
      if (!_disposed) state = state.copyWith(isMutating: false);
      return result;
    } on GroupException catch (error) {
      if (!_disposed) {
        state = state.copyWith(isMutating: false, message: error.message);
      }
      return null;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isMutating: false,
          message: tr('Chưa lấy được mã mời. Hãy thử lại.'),
        );
      }
      return null;
    }
  }

  Future<bool> revokeInvite() => _mutate(
        () => _repository!.revokeInvite(
          groupId: groupId,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> updateGroup({
    required String title,
    required String description,
  }) =>
      _mutate(
        () => _repository!.updateGroup(
          groupId: groupId,
          title: title,
          description: description,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> restoreGroup() => _mutate(
        () => _repository!.restoreGroup(
          groupId: groupId,
          requestId: createGroupRequestId(),
        ),
      );

  Future<bool> leaveGroup() => _mutate(
        () => _repository!.leaveGroup(
          groupId: groupId,
          requestId: createGroupRequestId(),
        ),
        refreshAfter: false,
      );

  Future<bool> archiveGroup() => _mutate(
        () => _repository!.archiveGroup(
          groupId: groupId,
          requestId: createGroupRequestId(),
        ),
        refreshAfter: false,
      );

  Future<bool> deleteGroup() => _mutate(
        () => _repository!.deleteGroup(groupId),
        refreshAfter: false,
      );

  Future<String?> getConversationId() async {
    final repository = _repository;
    if (repository == null || _disposed || state.isMutating) return null;
    state = state.copyWith(isMutating: true, message: null);
    try {
      final id = await repository.getGroupConversationId(groupId);
      if (!_disposed) state = state.copyWith(isMutating: false);
      return id;
    } on GroupException catch (error) {
      if (!_disposed) {
        state = state.copyWith(isMutating: false, message: error.message);
      }
      return null;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isMutating: false,
          message: tr('Không mở được chat của lớp lúc này.'),
        );
      }
      return null;
    }
  }

  Future<bool> _mutate(
    Future<void> Function() action, {
    bool refreshAfter = true,
  }) async {
    if (_repository == null || _disposed || state.isMutating) return false;
    state = state.copyWith(isMutating: true, message: null);
    try {
      await action();
      if (!_disposed) state = state.copyWith(isMutating: false);
      if (refreshAfter) await refresh();
      return true;
    } on GroupException catch (error) {
      if (!_disposed) {
        state = state.copyWith(isMutating: false, message: error.message);
      }
      return false;
    } catch (_) {
      if (!_disposed) {
        state = state.copyWith(
          isMutating: false,
          message: tr('Không thể cập nhật lớp lúc này.'),
        );
      }
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_signals?.cancel());
    super.dispose();
  }
}
