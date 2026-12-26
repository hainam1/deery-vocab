import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../chat/presentation/operational_chat_provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/app_user_avatar.dart';
import '../../../shared/widgets/ink_select.dart';
import '../../friends/presentation/widgets/friend_picker_sheet.dart';
import '../../language_profile/domain/entities/language_profile.dart';
import '../domain/group_models.dart';
import '../domain/photo_homework.dart';
import 'group_dialogs.dart';
import 'group_learning_provider.dart';
import 'group_management_provider.dart';
import 'group_members_section.dart';
import 'group_teaching_provider.dart';
import 'groups_provider.dart';
import 'homework_deadline.dart';
import 'photo_homework_sheet.dart';
import 'task_progress_sheet.dart';
import 'word_review_dialog.dart';
import '../../../core/i18n/tr.dart';

Future<void> showGroupManagementSheet(
  BuildContext context, {
  required GroupOwner owner,
  required LearningGroupSummary group,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.softWhite,
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: _GroupManagementSheet(owner: owner, group: group),
      ),
    );

/// The same sheet for a class of which only the id is known, such as the one a
/// chat belongs to.
Future<void> showGroupManagementSheetById(
  BuildContext context, {
  required GroupOwner owner,
  required String groupId,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.softWhite,
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: _GroupLoader(owner: owner, groupId: groupId),
      ),
    );

class _GroupLoader extends ConsumerStatefulWidget {
  const _GroupLoader({required this.owner, required this.groupId});

  final GroupOwner owner;
  final String groupId;

  @override
  ConsumerState<_GroupLoader> createState() => _GroupLoaderState();
}

class _GroupLoaderState extends ConsumerState<_GroupLoader> {
  LearningGroupSummary? _group;
  bool _reloaded = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(groupsWorkspaceProvider(widget.owner));
    // Once found it stays: a class that has just been deleted closes itself.
    final group = _group ??=
        state.groups.where((group) => group.id == widget.groupId).firstOrNull;
    if (group != null) {
      return _GroupManagementSheet(owner: widget.owner, group: group);
    }
    final read = state.capabilities != null && !state.isRefreshing;
    // A list that was already open may be older than the class.
    if (read && !_reloaded) {
      _reloaded = true;
      Future.microtask(() {
        if (mounted) {
          ref.read(groupsWorkspaceProvider(widget.owner).notifier).refresh();
        }
      });
      return const Center(child: CircularProgressIndicator());
    }
    final message = state.isRefreshing
        ? null
        : state.message ?? (read ? tr('Không tìm thấy lớp này.') : null);
    return Center(
      child: message == null
          ? const CircularProgressIndicator()
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Text(message, textAlign: TextAlign.center),
            ),
    );
  }
}

class _GroupManagementSheet extends ConsumerWidget {
  const _GroupManagementSheet({required this.owner, required this.group});

  final GroupOwner owner;
  final LearningGroupSummary group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The name and state change while this is open.
    final group = ref.watch(groupsWorkspaceProvider(owner).select(
          (state) => state.groups
              .where((item) => item.id == this.group.id)
              .firstOrNull,
        )) ??
        this.group;
    final isOwner = group.role == LearningGroupRole.ownerTeacher;
    final key = (
      owner: owner,
      groupId: group.id,
      includeManagement: isOwner,
    );
    final state = ref.watch(groupManagementProvider(key));
    final notifier = ref.read(groupManagementProvider(key).notifier);
    final learningKey = (owner: owner, groupId: group.id, isOwner: isOwner);
    final learning = ref.watch(groupLearningProvider(learningKey));
    final learningNotifier =
        ref.read(groupLearningProvider(learningKey).notifier);
    final canManage = isOwner && group.status == LearningGroupStatus.active;
    final activityKey = (owner: owner, groupId: group.id);
    final activity =
        isOwner ? ref.watch(groupActivityProvider(activityKey)) : null;
    // The notice at the top is out of sight for a button further down.
    void sayWhatFailed(String? _, String? message) {
      if (message != null) _say(context, message);
    }

    ref.listen<String?>(
        groupManagementProvider(key).select((state) => state.message),
        sayWhatFailed);
    ref.listen<String?>(
        groupLearningProvider(learningKey).select((state) => state.message),
        sayWhatFailed);
    // Whoever waits for an answer comes first, not at the end of the list.
    final waiting = [
      if (canManage)
        for (final member in state.members)
          if (member.status == LearningGroupMembershipStatus.pending) member,
    ];
    Widget memberCard(LearningGroupMember member, [String? activity]) =>
        _MemberCard(
          member: member,
          activity: activity,
          canManage: canManage,
          busy: state.isMutating,
          onApprove: () => notifier.respondJoin(member.userId, approve: true),
          onReject: () => notifier.respondJoin(member.userId, approve: false),
          onMute: () =>
              notifier.setMuted(member.userId, muted: !member.isMuted),
          onRemove: () => _confirmRemove(context, notifier, member),
        );
    // Someone who just came in or left belongs in the overview at once.
    ref.listen(
      groupManagementProvider(key).select((state) => state.activeStudents),
      (_, __) {
        if (!isOwner) return;
        if (learning.ready) learningNotifier.refresh();
        ref.invalidate(groupActivityProvider(activityKey));
      },
    );
    Future<void> openChat() async {
      final id = await notifier.getConversationId();
      if (id == null || !context.mounted) return;
      final chatOwner = ref.read(operationalChatOwnerProvider);
      if (chatOwner == null ||
          chatOwner.userId != owner.userId ||
          chatOwner.projectRef != owner.projectRef) {
        return;
      }
      ref
          .read(operationalChatCoordinatorProvider)
          .asData
          ?.value
          ?.requestRefresh();
      ref
          .read(operationalChatMailboxControllerProvider.notifier)
          .open(owner: chatOwner, conversationId: id, peerId: group.id);
      Navigator.of(context).pop();
    }

    Future<void> deleteClass() async {
      final deleted = await _deleteGroup(context, notifier, group);
      if (!deleted || !context.mounted) return;
      // Its chat goes with it.
      ref
          .read(operationalChatCoordinatorProvider)
          .asData
          ?.value
          ?.requestRefresh();
      _say(context, tr('Đã xóa lớp {0}.', [group.title]));
      Navigator.of(context).pop();
    }

    final deleteButton = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 48,
        child: TextButton.icon(
          key: const Key('group-delete'),
          style: TextButton.styleFrom(foregroundColor: AppColors.redText),
          onPressed: state.isMutating ? null : deleteClass,
          icon: const Icon(Icons.delete_forever_outlined),
          label: Text(tr('Xóa lớp')),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.softWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.softWhite,
        title: Text(
          group.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          if (canManage)
            SizedBox.square(
              dimension: 48,
              child: IconButton(
                key: const Key('group-edit'),
                tooltip: tr('Sửa tên, mô tả'),
                onPressed: state.isMutating
                    ? null
                    : () => _editGroup(context, notifier, group),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('group-dashboard-chat'),
              tooltip: tr('Mở chat của lớp'),
              onPressed: state.isMutating ? null : openChat,
              icon: const Icon(Icons.forum_outlined),
            ),
          ),
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('group-dashboard-close'),
              tooltip: tr('Đóng bảng quản lý'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(groupActivityProvider(activityKey));
          return Future.wait([
            notifier.refresh(),
            learningNotifier.refresh(),
          ]);
        },
        child: !state.ready
            ? ListView(
                children: const [
                  SizedBox(height: 220),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : ListView(
                key: const Key('group-dashboard-list'),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (group.status == LearningGroupStatus.archived)
                    _DashboardNotice(
                      text: tr(
                          'Lớp đã lưu trữ. Chat và thao tác quản lý ở chế độ chỉ đọc.'),
                    ),
                  if (state.message != null)
                    _DashboardNotice(text: state.message!, isError: true),
                  if (learning.message != null)
                    _DashboardNotice(text: learning.message!, isError: true),
                  if (state.offlineFallback)
                    _DashboardNotice(
                      text: state.refreshedAt == null
                          ? tr('Đang xem dữ liệu đã lưu trên máy.')
                          : tr('Đang xem dữ liệu đã lưu lúc {0}.',
                              [_dateTime(state.refreshedAt!.toLocal())]),
                    ),
                  if (group.description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                        group.description,
                        key: const Key('group-description'),
                      ),
                    ),
                  _StatsCard(state: state),
                  const SizedBox(height: 12),
                  if (waiting.isNotEmpty) ...[
                    _SectionHeader(
                      title: tr('Đang chờ bạn duyệt'),
                      trailing: waiting.length < 2
                          ? null
                          : SizedBox(
                              height: 48,
                              child: FilledButton(
                                key: const Key('group-approve-all'),
                                onPressed: state.isMutating
                                    ? null
                                    : () => _approveAll(
                                          context,
                                          notifier,
                                          waiting,
                                          _maxStudents - state.activeStudents,
                                        ),
                                child: Text(
                                    tr('Duyệt cả {0} bạn', [waiting.length])),
                              ),
                            ),
                    ),
                    ...waiting.map(memberCard),
                    const SizedBox(height: 12),
                  ],
                  if (canManage) ...[
                    _QuickActions(
                      busy: state.isMutating || learning.isMutating,
                      onAdd: () => _addStudents(context, notifier, state),
                      onTask: () => _giveTask(context, learningNotifier),
                      onAnnounce: () => _createAnnouncement(context, notifier),
                    ),
                    const SizedBox(height: 12),
                    _InviteCard(
                      status: state.inviteStatus,
                      busy: state.isMutating,
                      onShow: () => _showInvite(context, notifier),
                      onRotate: (hasCode) =>
                          _rotateInvite(context, notifier, hasCode: hasCode),
                      onRevoke: () => _revokeInvite(context, notifier),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!isOwner) ...[
                    _LearningSharingCard(
                      enabled: learning.sharingEnabled,
                      busy: learning.isMutating,
                      canEnable: group.status == LearningGroupStatus.active,
                      onChanged: learningNotifier.setVocabularySharing,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _SectionHeader(
                    title: tr('Bài tập'),
                    trailing: canManage
                        ? SizedBox(
                            height: 48,
                            child: FilledButton.icon(
                              key: const Key('group-learning-task-create'),
                              onPressed: learning.isMutating
                                  ? null
                                  : () => _giveTask(
                                        context,
                                        learningNotifier,
                                      ),
                              icon: const Icon(Icons.add_task_rounded),
                              label: Text(tr('Giao bài')),
                            ),
                          )
                        : learning.isRefreshing
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              )
                            : null,
                  ),
                  if (!learning.ready ||
                      learning.isRefreshing && learning.tasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (learning.tasks.isEmpty)
                    _EmptySection(
                        text: canManage
                            ? tr('Chưa có bài nào. Bấm Giao bài để bắt đầu.')
                            : tr('Chưa có bài tập nào.'))
                  else
                    for (final task in learning.tasks)
                      _SystemTaskCard(
                        task: task,
                        isOwner: isOwner,
                        canManage: canManage,
                        busy: learning.isMutating,
                        onClose: () =>
                            _closeTask(context, learningNotifier, task),
                        onDeadline: () =>
                            _changeDeadline(context, learningNotifier, task),
                        onProgress: () => showTaskProgressSheet(
                          context,
                          owner: owner,
                          task: task,
                          canRemind: canManage && !task.isOver,
                        ),
                        onReview: () async {
                          await context.push('/flashcards?review=${task.id}');
                          await learningNotifier.refresh();
                        },
                        onPhotos: () async {
                          await showPhotoHomeworkSheet(
                            context,
                            owner: owner,
                            taskId: task.id,
                            onOpenChat: openChat,
                          );
                          if (context.mounted) await learningNotifier.refresh();
                        },
                      ),
                  if (isOwner) ...[
                    const SizedBox(height: 16),
                    _SectionHeader(title: tr('Từ cả lớp hay sai')),
                    if (learning.ready)
                      _HardWords(
                        learning: learning,
                        onReview: canManage
                            ? (language, words) => _giveReview(
                                  context,
                                  learningNotifier,
                                  language,
                                  words,
                                )
                            : null,
                      ),
                    const SizedBox(height: 16),
                    _SectionHeader(title: tr('Tổng quan học tập')),
                    if (!learning.ready ||
                        learning.isRefreshing && learning.students.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (learning.students.isEmpty)
                      _EmptySection(
                          text: tr('Chưa có học viên đang hoạt động.'))
                    else
                      for (final student in learning.students)
                        _StudentLearningCard(
                          student: student,
                          busy: learning.isMutating,
                          onViewWords: () => _showStudentVocabulary(
                            context,
                            learningNotifier,
                            student,
                          ),
                        ),
                  ],
                  const SizedBox(height: 16),
                  _SectionHeader(
                    title: tr('Thành viên'),
                    trailing: state.isRefreshing
                        ? const SizedBox.square(
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : canManage
                            ? SizedBox(
                                height: 48,
                                child: OutlinedButton.icon(
                                  key: const Key('group-members-add'),
                                  onPressed: state.isMutating
                                      ? null
                                      : () => _addStudents(
                                          context, notifier, state),
                                  icon: const Icon(
                                      Icons.person_add_alt_1_rounded),
                                  label: Text(tr('Thêm')),
                                ),
                              )
                            : null,
                  ),
                  if (state.members.isEmpty)
                    _EmptySection(
                        text: tr('Chưa tải được danh sách thành viên.'))
                  else
                    GroupMembersSection(
                      members: [
                        for (final member in state.members)
                          if (!waiting.contains(member)) member,
                      ],
                      activity: activity?.valueOrNull,
                      cardOf: memberCard,
                    ),
                  const SizedBox(height: 16),
                  _SectionHeader(
                    title: tr('Thông báo'),
                    trailing: canManage
                        ? SizedBox(
                            height: 48,
                            child: FilledButton.icon(
                              key: const Key('group-announcement-create'),
                              onPressed: state.isMutating
                                  ? null
                                  : () =>
                                      _createAnnouncement(context, notifier),
                              icon: const Icon(Icons.add_rounded),
                              label: Text(tr('Soạn')),
                            ),
                          )
                        : null,
                  ),
                  if (state.announcements.isEmpty)
                    _EmptySection(text: tr('Chưa có thông báo nào.'))
                  else
                    for (final announcement in state.announcements)
                      _AnnouncementCard(
                        announcement: announcement,
                        canManage: canManage,
                        busy: state.isMutating,
                        onPin: () => notifier.setAnnouncementPinned(
                          announcement.id,
                          pinned: !announcement.isPinned,
                        ),
                        onDelete: () => _deleteAnnouncement(
                          context,
                          notifier,
                          announcement,
                        ),
                      ),
                  if (canManage) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        key: const Key('group-archive'),
                        onPressed: state.isMutating
                            ? null
                            : () => _confirmArchive(context, notifier),
                        icon: const Icon(Icons.archive_outlined),
                        label: Text(tr('Lưu trữ lớp')),
                      ),
                    ),
                    deleteButton,
                  ] else if (isOwner) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        key: const Key('group-restore'),
                        onPressed: state.isMutating
                            ? null
                            : () => _restoreGroup(context, notifier),
                        icon: const Icon(Icons.unarchive_outlined),
                        label: Text(tr('Mở lại lớp')),
                      ),
                    ),
                    deleteButton,
                  ] else ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        key: const Key('group-leave'),
                        onPressed: state.isMutating
                            ? null
                            : () => _leaveGroup(context, notifier, group),
                        icon: const Icon(Icons.logout_rounded),
                        label: Text(tr('Rời lớp')),
                      ),
                    ),
                  ],
                  if (isOwner) ...[
                    const SizedBox(height: 20),
                    _SectionHeader(title: tr('Nhật ký quản trị')),
                    if (state.moderationEvents.isEmpty)
                      _EmptySection(text: tr('Chưa có hoạt động quản trị.'))
                    else
                      for (final event in state.moderationEvents)
                        _ModerationEventCard(event: event),
                  ],
                ],
              ),
      ),
    );
  }
}

/// The server lets no more students into one class.
const _maxStudents = 50;

/// What a teacher does most often, before any scrolling.
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.busy,
    required this.onAdd,
    required this.onTask,
    required this.onAnnounce,
  });

  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onTask;
  final VoidCallback onAnnounce;

  @override
  Widget build(BuildContext context) {
    Widget button(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap,
    ) =>
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: FilledButton.tonalIcon(
            key: Key('group-quick-$key'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.yellow,
              foregroundColor: AppColors.ink,
            ),
            onPressed: busy ? null : onTap,
            icon: Icon(icon),
            label: Text(label),
          ),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        button(
            'add', Icons.person_add_alt_1_rounded, tr('Thêm học viên'), onAdd),
        button('task', Icons.add_task_rounded, tr('Giao bài tập'), onTask),
        button('announce', Icons.campaign_outlined, tr('Báo cho cả lớp'),
            onAnnounce),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.state});

  final GroupManagementState state;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Tổng quan lớp học'),
        child: Card(
          color: const Color(0xFFFFF3C4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.ink, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatChip(tr('Đang học'), state.activeStudents),
                _StatChip(tr('Chờ duyệt'), state.pendingStudents),
                _StatChip(tr('Đang tắt chat'), state.mutedStudents),
              ],
            ),
          ),
        ),
      );
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.label, this.value);

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label: $value'),
        side: const BorderSide(color: AppColors.ink),
        backgroundColor: AppColors.softWhite,
      );
}

/// Whether a code works now, and everything a teacher does with it.
class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.status,
    required this.busy,
    required this.onShow,
    required this.onRotate,
    required this.onRevoke,
  });

  final LearningGroupInviteStatus? status;
  final bool busy;
  final VoidCallback onShow;
  final ValueChanged<bool> onRotate;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final invite = status;
    final active = invite?.hasActiveInvite ?? false;
    Widget button(Widget child) => SizedBox(height: 48, child: child);
    return Card(
      key: const Key('group-invite-status'),
      margin: EdgeInsets.zero,
      color: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.ink),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  Icon(active ? Icons.key_rounded : Icons.key_off_outlined),
              title: Text(
                active ? tr('Mã mời đang hoạt động') : tr('Chưa có mã mời'),
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              subtitle: Text(active
                  ? tr('Hết hạn {0} · đã dùng {1} lần', [
                      _dateTime(invite!.expiresAt!.toLocal()),
                      invite.useCount,
                    ])
                  : tr('Tạo mã rồi gửi cho học viên để các bạn xin vào lớp.')),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (active)
                  button(FilledButton.icon(
                    key: const Key('group-invite-show'),
                    onPressed: busy ? null : onShow,
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text(tr('Xem mã')),
                  )),
                if (active)
                  button(OutlinedButton(
                    key: const Key('group-invite-rotate'),
                    onPressed: busy ? null : () => onRotate(true),
                    child: Text(tr('Tạo mã mới')),
                  ))
                else
                  button(FilledButton.icon(
                    key: const Key('group-invite-rotate'),
                    onPressed: busy ? null : () => onRotate(false),
                    icon: const Icon(Icons.vpn_key_outlined),
                    label: Text(tr('Tạo mã mời')),
                  )),
                if (active)
                  button(TextButton(
                    key: const Key('group-invite-revoke'),
                    onPressed: busy ? null : onRevoke,
                    child: Text(tr('Thu hồi')),
                  )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LearningSharingCard extends StatelessWidget {
  const _LearningSharingCard({
    required this.enabled,
    required this.busy,
    required this.canEnable,
    required this.onChanged,
  });

  final bool enabled;
  final bool busy;
  final bool canEnable;
  final Future<bool> Function(bool enabled) onChanged;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFFE8F7FF),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.ink, width: 2),
        ),
        child: SwitchListTile(
          key: const Key('group-vocabulary-sharing'),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          minTileHeight: 56,
          title: Text(
            tr('Chia sẻ tiến độ từ vựng'),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          subtitle: Text(
            tr('Giáo viên thấy từ đã học và tổng tiến độ của bạn. Từ hay sai chỉ tính chung cả lớp, không kèm tên. Giáo viên không thấy ảnh, vị trí ảnh hoặc dữ liệu Vision.'),
          ),
          value: enabled,
          onChanged: busy || !canEnable && !enabled
              ? null
              : (value) => onChanged(value),
        ),
      );
}

class _SystemTaskCard extends StatelessWidget {
  const _SystemTaskCard({
    required this.task,
    required this.isOwner,
    required this.canManage,
    required this.busy,
    required this.onClose,
    required this.onDeadline,
    required this.onProgress,
    required this.onReview,
    required this.onPhotos,
  });

  final LearningGroupSystemTask task;
  final bool isOwner;
  final bool canManage;
  final bool busy;
  final Future<void> Function() onClose;
  final Future<void> Function() onDeadline;
  final Future<void> Function() onProgress;
  final Future<void> Function() onReview;
  final Future<void> Function() onPhotos;

  @override
  Widget build(BuildContext context) {
    final over = task.isOver;
    final subtitle = isOwner
        ? tr('{0}/{1} học viên hoàn thành',
            [task.completedStudentCount, task.assignedStudentCount])
        : task.isReview
            ? switch (task.progressStatus) {
                'completed' => tr('Bạn đã ôn xong.'),
                'overdue' => tr('Bài ôn đã hết hạn.'),
                _ => tr('Lật hết bộ thẻ là xong.'),
              }
            : task.isPhoto
                ? switch (task.progressStatus) {
                    'completed' => tr('Đủ · {0} từ',
                        ['${task.learnedWordCount}/${task.targetWordCount}']),
                    _ => tr('Thiếu {0} từ · {1}', [
                        task.targetWordCount - task.learnedWordCount,
                        '${task.learnedWordCount}/${task.targetWordCount}',
                      ]),
                  }
                : task.progressStatus == 'sharing_off'
                    ? tr('Bật chia sẻ tiến độ để hệ thống tự cập nhật.')
                    : tr('{0}/{1} từ · {2}%', [
                        task.learnedWordCount,
                        task.targetWordCount,
                        task.masteryPercent
                      ]);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.ink, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    task.isPhoto
                        ? tr('Chụp ảnh: {0}',
                            [photoTopicLabel(task.photoTopic!)])
                        : task.title,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                if (canManage && task.status == 'active') ...[
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      key: Key('homework-deadline-change-${task.id}'),
                      onPressed: busy ? null : onDeadline,
                      child: Text(tr('Đổi hạn')),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      key: Key('group-learning-task-close-${task.id}'),
                      onPressed: busy ? null : onClose,
                      child: Text(tr('Đóng')),
                    ),
                  ),
                ],
              ],
            ),
            Text(tr('Mục tiêu {0} từ · hạn {1}',
                [task.targetWordCount, _dateTime(task.dueAt.toLocal())])),
            if (over) ...[
              const SizedBox(height: 4),
              Text(
                task.status == 'closed' ? tr('Đã đóng') : tr('Đã hết hạn'),
                key: Key('homework-over-${task.id}'),
                style: const TextStyle(
                  color: AppColors.redText,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            if (task.isReview && isOwner) ...[
              const SizedBox(height: 4),
              Text(task.reviewWords.join(', ')),
            ],
            const SizedBox(height: 8),
            Text(subtitle),
            if (task.isReview && !isOwner) ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  key: Key('group-review-start-${task.id}'),
                  onPressed: busy ? null : onReview,
                  icon: const Icon(Icons.style_rounded),
                  label: Text(task.progressStatus == 'not_started'
                      ? tr('Ôn ngay')
                      : tr('Ôn lại')),
                ),
              ),
            ] else if (!isOwner) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: task.masteryPercent / 100,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
              ),
            ],
            if (isOwner && !task.isPhoto) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.icon(
                  key: Key('task-progress-open-${task.id}'),
                  onPressed: onProgress,
                  icon: const Icon(Icons.checklist_rounded),
                  label: Text(tr('Xem ai xong, ai chưa')),
                ),
              ),
            ],
            if (task.isPhoto) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.icon(
                  key: Key('photo-homework-open-${task.id}'),
                  onPressed: onPhotos,
                  icon: Icon(isOwner
                      ? Icons.checklist_rounded
                      : Icons.photo_library_outlined),
                  label: Text(isOwner
                      ? tr('Xem ai đủ, ai thiếu')
                      : tr('Xem từ và gửi ảnh')),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Numbers for the whole group, never names. The server sends nothing until
/// enough students share their progress.
class _HardWords extends StatelessWidget {
  const _HardWords({required this.learning, required this.onReview});

  final GroupLearningState learning;

  /// Null in an archived group.
  final void Function(String language, List<String> words)? onReview;

  @override
  Widget build(BuildContext context) {
    final sharing =
        learning.students.where((student) => student.sharingEnabled).length;
    if (sharing < 3) {
      return _EmptySection(
        text: tr(
          'Cần ít nhất 3 học viên bật chia sẻ tiến độ. Hiện có {0}.',
          [sharing],
        ),
      );
    }
    if (learning.hardWords.isEmpty) {
      return _EmptySection(
        text: tr('30 ngày qua chưa có từ nào mà nhiều học viên cùng sai.'),
      );
    }
    final byLanguage = <String, List<LearningGroupHardWord>>{};
    for (final word in learning.hardWords) {
      byLanguage.putIfAbsent(word.language, () => []).add(word);
    }
    return Column(
      children: [
        for (final MapEntry(key: language, value: words) in byLanguage.entries)
          _card(language, words, showLanguage: byLanguage.length > 1),
      ],
    );
  }

  Widget _card(
    String language,
    List<LearningGroupHardWord> words, {
    required bool showLanguage,
  }) {
    final cards = [
      for (final word in words)
        if (word.inDictionary) word.word,
    ];
    final now = DateTime.now();
    final given = learning.tasks.any((task) =>
        task.isReview &&
        task.status == 'active' &&
        task.dueAt.isAfter(now) &&
        task.reviewWords.toSet().containsAll(cards));
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.ink, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              showLanguage
                  ? tr('{0} · 30 ngày qua', [languageLabel(language)])
                  : tr('Trong 30 ngày qua, không kèm tên học viên'),
            ),
            for (final word in words)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(
                      word.word,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    Text(
                      word.inDictionary
                          ? tr('{0}/{1} bạn từng sai',
                              [word.wrongStudentCount, word.studentCount])
                          : tr('{0}/{1} bạn từng sai · chưa có thẻ ôn',
                              [word.wrongStudentCount, word.studentCount]),
                    ),
                  ],
                ),
              ),
            if (onReview != null && cards.isNotEmpty) ...[
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: FilledButton.icon(
                  key: Key('group-review-give-$language'),
                  onPressed: given || learning.isMutating
                      ? null
                      : () => onReview!(language, cards),
                  icon: Icon(given ? Icons.check_rounded : Icons.style_rounded),
                  label: Text(given
                      ? tr('Đã giao ôn')
                      : tr('Giao cả lớp ôn {0} từ', [cards.length])),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StudentLearningCard extends StatelessWidget {
  const _StudentLearningCard({
    required this.student,
    required this.busy,
    required this.onViewWords,
  });

  final LearningGroupStudentOverview student;
  final bool busy;
  final Future<void> Function() onViewWords;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.ink, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                student.displayName,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                student.sharingEnabled
                    ? tr('{0} từ đã học · {1}/{2} nhiệm vụ · {3}%', [
                        student.totalLearnedWordCount,
                        student.completedTaskCount,
                        student.activeTaskCount,
                        student.averageMasteryPercent
                      ])
                    : tr('Học viên chưa bật chia sẻ tiến độ.'),
              ),
              if (student.sharingEnabled) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: student.averageMasteryPercent / 100,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    key: Key('group-student-vocabulary-${student.userId}'),
                    onPressed: busy ? null : onViewWords,
                    icon: const Icon(Icons.spellcheck_rounded),
                    label: Text(tr('Xem từ đã học')),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.activity,
    required this.canManage,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    required this.onMute,
    required this.onRemove,
  });

  final LearningGroupMember member;

  /// When the member was in the app, for the teacher only.
  final String? activity;
  final bool canManage;
  final bool busy;
  final Future<bool> Function() onApprove;
  final Future<bool> Function() onReject;
  final Future<bool> Function() onMute;
  final Future<bool> Function() onRemove;

  @override
  Widget build(BuildContext context) {
    final pending = member.status == LearningGroupMembershipStatus.pending;
    final student = member.role == LearningGroupRole.student;
    return Card(
      key: ValueKey('group-member-${member.userId}'),
      color: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.ink),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: AppUserAvatar(avatarUrl: member.avatarUrl, size: 40),
              title: Text(
                member.displayName,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text([
                member.username.isEmpty
                    ? (student ? tr('Học viên') : tr('Giáo viên'))
                    : '@${member.username}',
                if (activity case final activity?) activity,
              ].join('\n')),
              trailing: member.isMuted
                  ? Tooltip(
                      message: tr('Đã tắt quyền gửi chat'),
                      child: const Icon(Icons.volume_off_outlined),
                    )
                  : null,
            ),
            if (canManage && student && pending)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: ValueKey('group-member-reject-${member.userId}'),
                      onPressed: busy ? null : onReject,
                      child: Text(tr('Từ chối')),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: ValueKey('group-member-approve-${member.userId}'),
                      onPressed: busy ? null : onApprove,
                      child: Text(tr('Duyệt')),
                    ),
                  ),
                ],
              )
            else if (canManage && student)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: ValueKey('group-member-mute-${member.userId}'),
                      onPressed: busy ? null : onMute,
                      icon: Icon(member.isMuted
                          ? Icons.volume_up_outlined
                          : Icons.volume_off_outlined),
                      label: Text(
                          member.isMuted ? tr('Bật chat') : tr('Tắt chat')),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: ValueKey('group-member-remove-${member.userId}'),
                      onPressed: busy ? null : onRemove,
                      icon: const Icon(Icons.person_remove_outlined),
                      label: Text(tr('Loại')),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.announcement,
    required this.canManage,
    required this.busy,
    required this.onPin,
    required this.onDelete,
  });

  final LearningGroupAnnouncement announcement;
  final bool canManage;
  final bool busy;
  final Future<bool> Function() onPin;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) => Card(
        key: ValueKey('group-announcement-${announcement.id}'),
        color: announcement.isPinned ? AppColors.paleGold : AppColors.softWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: AppColors.ink, width: announcement.isPinned ? 2 : 1),
        ),
        child: ListTile(
          minVerticalPadding: 12,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: announcement.isPinned ? AppColors.yellow : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.ink, width: 1.5),
            ),
            child: Icon(
              announcement.isPinned
                  ? Icons.push_pin_rounded
                  : Icons.campaign_outlined,
              size: 19,
              color: AppColors.ink,
            ),
          ),
          title: Text(
            announcement.body,
            style: const TextStyle(
                color: AppColors.ink, fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${announcement.isPinned ? '${tr('Đã ghim')} · ' : ''}'
            '${announcement.authorDisplayName} · '
            '${_dateTime(announcement.createdAt.toLocal())}',
          ),
          trailing: canManage
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key:
                          ValueKey('group-announcement-pin-${announcement.id}'),
                      tooltip:
                          announcement.isPinned ? tr('Bỏ ghim') : tr('Ghim'),
                      onPressed: busy ? null : onPin,
                      icon: Icon(announcement.isPinned
                          ? Icons.push_pin_outlined
                          : Icons.push_pin),
                    ),
                    IconButton(
                      key: ValueKey(
                          'group-announcement-delete-${announcement.id}'),
                      tooltip: tr('Xóa thông báo'),
                      onPressed: busy ? null : onDelete,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                )
              : null,
        ),
      );
}

class _ModerationEventCard extends StatelessWidget {
  const _ModerationEventCard({required this.event});

  final LearningGroupModerationEvent event;

  @override
  Widget build(BuildContext context) => Card(
        key: ValueKey('group-audit-${event.id}'),
        color: AppColors.softWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.ink),
        ),
        child: ListTile(
          minVerticalPadding: 12,
          leading: const Icon(Icons.history_rounded),
          title: Text(_auditAction(event)),
          subtitle: Text(
            '${event.actorDisplayName} · '
            '${_dateTime(event.occurredAt.toLocal())}',
          ),
        ),
      );
}

class _DashboardNotice extends StatelessWidget {
  const _DashboardNotice({required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isError ? const Color(0xFFFFE1E1) : const Color(0xFFE8F3FF),
            border: Border.all(color: AppColors.ink),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(text),
        ),
      );
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(text, textAlign: TextAlign.center),
      );
}

enum _TaskKind { photo, words, review }

Future<void> _giveTask(
  BuildContext context,
  GroupLearningNotifier notifier,
) async {
  final kind = await showInkPicker<_TaskKind>(
    context,
    title: tr('Giao bài gì?'),
    selected: null,
    options: [
      InkOption(
        key: const Key('group-task-kind-photo'),
        value: _TaskKind.photo,
        icon: Icons.photo_camera_outlined,
        label: tr('Chụp ảnh theo chủ đề'),
        detail: tr(
            'Học viên gửi ảnh vào chat lớp, app đếm từ và báo ai còn thiếu.'),
      ),
      InkOption(
        key: const Key('group-task-kind-words'),
        value: _TaskKind.words,
        icon: Icons.menu_book_outlined,
        label: tr('Học từ mới'),
        detail: tr('Đếm từ mới học viên học trong bài hằng ngày.'),
      ),
      InkOption(
        key: const Key('group-task-kind-review'),
        value: _TaskKind.review,
        icon: Icons.style_outlined,
        label: tr('Ôn từ bạn chọn'),
        detail: tr('Bạn nhập tối đa 10 từ, học viên lật thẻ để ôn.'),
      ),
    ],
  );
  if (kind == null || !context.mounted) return;
  await switch (kind) {
    _TaskKind.photo => _createPhotoTask(context, notifier),
    _TaskKind.words => _createSystemTask(context, notifier),
    _TaskKind.review => _createWordReview(context, notifier),
  };
}

Future<void> _createWordReview(
  BuildContext context,
  GroupLearningNotifier notifier,
) async {
  final review =
      await askWordReview(context, withCard: notifier.findWordsWithCard);
  if (review == null) return;
  final given = await notifier.createReview(
    title: review.title,
    language: review.language,
    words: review.words,
    dueAt: review.dueAt,
  );
  if (given && context.mounted) {
    _say(context, tr('Đã giao bài ôn và báo cho cả lớp.'));
  }
}

Future<void> _addStudents(
  BuildContext context,
  GroupManagementNotifier notifier,
  GroupManagementState state,
) async {
  final chosen = await showFriendPicker(
    context,
    title: tr('Thêm học viên'),
    note: tr(
        'Bạn bè được chọn vào lớp ngay và nhận thông báo. Người chưa là bạn bè thì gửi mã mời.'),
    already: {
      for (final member in state.members)
        if (member.status == LearningGroupMembershipStatus.active)
          member.userId,
    },
    room: _maxStudents - state.activeStudents,
  );
  if (chosen == null) return;
  final added = await notifier.addMembers(chosen);
  if (added != null && context.mounted) {
    _say(context, tr('Đã thêm {0} học viên vào lớp.', [added]));
  }
}

Future<void> _approveAll(
  BuildContext context,
  GroupManagementNotifier notifier,
  List<LearningGroupMember> waiting,
  int room,
) async {
  // Without room the server says so.
  final added = await notifier.addMembers([
    for (final member in waiting.take(room < 1 ? 1 : room)) member.userId,
  ]);
  if (added != null && context.mounted) {
    _say(context, tr('Đã duyệt {0} bạn vào lớp.', [added]));
  }
}

Future<bool> _deleteGroup(
  BuildContext context,
  GroupManagementNotifier notifier,
  LearningGroupSummary group,
) async {
  final sure = await confirmGroupDeletion(
    context,
    title: tr('Xóa lớp {0}?', [group.title]),
    text: tr(
        'Bài tập, kết quả, thông báo và toàn bộ tin nhắn của lớp sẽ mất với tất cả mọi người. Nếu chỉ muốn tạm nghỉ, hãy chọn Lưu trữ lớp.'),
    action: tr('Xóa lớp'),
  );
  return sure && await notifier.deleteGroup();
}

Future<void> _createPhotoTask(
  BuildContext context,
  GroupLearningNotifier notifier,
) async {
  var topic = photoTopics.first;
  var targetWords = 10;
  var dueAt = homeworkDeadlineIn(7);
  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Chụp ảnh theo chủ đề')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatefulBuilder(
              builder: (_, setState) => InkSelectField<String>(
                fieldKey: const Key('photo-homework-topic'),
                label: tr('Chủ đề'),
                value: topic,
                options: [
                  for (final value in photoTopics)
                    InkOption(value: value, label: photoTopicLabel(value)),
                ],
                onChanged: (value) => setState(() => topic = value),
              ),
            ),
            const SizedBox(height: 12),
            StatefulBuilder(
              builder: (_, setState) => InkSelectField<int>(
                fieldKey: const Key('photo-homework-target'),
                label: tr('Số từ mỗi bạn cần có'),
                value: targetWords,
                options: [
                  for (final value in const [5, 10, 15, 20, 30])
                    InkOption(value: value, label: tr('{0} từ', [value])),
                ],
                onChanged: (value) => setState(() => targetWords = value),
              ),
            ),
            const SizedBox(height: 12),
            HomeworkDeadlineField(
              initial: dueAt,
              onChanged: (value) => dueAt = value,
            ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Hủy')),
          ),
        ),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('photo-homework-submit'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('Giao cho cả lớp')),
          ),
        ),
      ],
    ),
  );
  if (submitted != true) return;
  final given = await notifier.createPhotoTask(
    topic: topic,
    targetWordCount: targetWords,
    dueAt: dueAt,
  );
  if (given && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Đã giao bài và báo cho cả lớp.'))),
    );
  }
}

Future<void> _changeDeadline(
  BuildContext context,
  GroupLearningNotifier notifier,
  LearningGroupSystemTask task,
) async {
  final isOver = !task.dueAt.isAfter(DateTime.now());
  var dueAt = isOver ? homeworkDeadlineIn(1) : task.dueAt.toLocal();
  final submitted = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Đổi hạn nộp')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeworkDeadlineField(
              initial: dueAt,
              onChanged: (value) => dueAt = value,
            ),
            const SizedBox(height: 12),
            Text(tr('Cả lớp sẽ nhận thông báo hạn mới.')),
          ],
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Hủy')),
          ),
        ),
        SizedBox(
          height: 48,
          child: FilledButton(
            key: const Key('homework-deadline-save'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(tr('Lưu hạn mới')),
          ),
        ),
      ],
    ),
  );
  if (submitted != true || dueAt.isAtSameMomentAs(task.dueAt)) return;
  if (await notifier.setTaskDeadline(task.id, dueAt) && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Đã đổi hạn và báo cho cả lớp.'))),
    );
  }
}

Future<void> _createSystemTask(
  BuildContext context,
  GroupLearningNotifier notifier,
) async {
  final titleController = TextEditingController(text: tr('Học từ mới'));
  var targetWords = 10;
  var dueAt = homeworkDeadlineIn(7);
  String? error;
  try {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(tr('Học từ mới')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('group-learning-task-title'),
                  controller: titleController,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: tr('Tên bài'),
                    errorText: error,
                  ),
                  onChanged: (_) {
                    if (error != null) setState(() => error = null);
                  },
                ),
                const SizedBox(height: 8),
                InkSelectField<int>(
                  fieldKey: const Key('group-learning-task-target'),
                  label: tr('Mục tiêu'),
                  value: targetWords,
                  options: [
                    for (final value in const [5, 10, 20, 30])
                      InkOption(value: value, label: tr('{0} từ mới', [value])),
                  ],
                  onChanged: (value) => setState(() => targetWords = value),
                ),
                const SizedBox(height: 12),
                HomeworkDeadlineField(
                  initial: dueAt,
                  onChanged: (value) => dueAt = value,
                ),
              ],
            ),
          ),
          actions: [
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(tr('Hủy')),
              ),
            ),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('group-learning-task-submit'),
                onPressed: () {
                  if (titleController.text.trim().isEmpty) {
                    setState(() => error = tr('Nhập tên bài.'));
                    return;
                  }
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(tr('Giao cho cả lớp')),
              ),
            ),
          ],
        ),
      ),
    );
    if (submitted == true) {
      final given = await notifier.createSystemTask(
        title: titleController.text,
        targetWordCount: targetWords,
        dueAt: dueAt,
      );
      if (given && context.mounted) {
        _say(context, tr('Đã giao bài và báo cho cả lớp.'));
      }
    }
  } finally {
    titleController.dispose();
  }
}

Future<void> _giveReview(
  BuildContext context,
  GroupLearningNotifier notifier,
  String language,
  List<String> words,
) async {
  final days = await showInkPicker<int>(
    context,
    title: tr('Ôn trong bao lâu?'),
    selected: null,
    options: [
      for (final days in const [3, 7, 14])
        InkOption(
          key: Key('group-review-days-$days'),
          value: days,
          label: tr('{0} ngày', [days]),
        ),
    ],
  );
  if (days == null) return;
  final given = await notifier.createReview(
    title: tr('Ôn từ cả lớp hay sai'),
    language: language,
    words: words,
    dueAt: DateTime.now().toUtc().add(Duration(days: days)),
  );
  if (given && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Đã giao bài ôn và báo cho cả lớp.'))),
    );
  }
}

Future<void> _showStudentVocabulary(
  BuildContext context,
  GroupLearningNotifier notifier,
  LearningGroupStudentOverview student,
) async {
  final future = notifier.loadStudentVocabulary(student.userId);
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Từ đã học · {0}', [student.displayName])),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: FutureBuilder<List<LearningGroupSharedVocabulary>?>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final words = snapshot.data;
            if (words == null) {
              return Center(child: Text(tr('Không tải được danh sách từ.')));
            }
            if (words.isEmpty) {
              return Center(child: Text(tr('Chưa có từ đã học được chia sẻ.')));
            }
            return ListView.separated(
              itemCount: words.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = words[index];
                return ListTile(
                  minTileHeight: 48,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    item.word,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    tr('Học gần nhất {0}',
                        [_dateTime(item.lastLearnedAt.toLocal())]),
                  ),
                );
              },
            );
          },
        ),
      ),
      actions: [
        SizedBox(
          height: 48,
          child: FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('Đóng')),
          ),
        ),
      ],
    ),
  );
}

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<void> _closeTask(
  BuildContext context,
  GroupLearningNotifier notifier,
  LearningGroupSystemTask task,
) async {
  final sure = await confirmGroupAction(
    context,
    title: tr('Đóng bài này?'),
    text: tr('Học viên không làm thêm được nữa. Kết quả vẫn còn.'),
    action: tr('Đóng bài'),
  );
  if (sure) await notifier.closeSystemTask(task.id);
}

Future<void> _editGroup(
  BuildContext context,
  GroupManagementNotifier notifier,
  LearningGroupSummary group,
) async {
  final text = await askGroupText(
    context,
    heading: tr('Sửa lớp'),
    action: tr('Lưu'),
    initial: (title: group.title, description: group.description),
  );
  if (text == null) return;
  final saved = await notifier.updateGroup(
    title: text.title,
    description: text.description,
  );
  if (saved && context.mounted) _say(context, tr('Đã lưu thông tin lớp.'));
}

Future<void> _leaveGroup(
  BuildContext context,
  GroupManagementNotifier notifier,
  LearningGroupSummary group,
) async {
  final sure = await confirmGroupAction(
    context,
    title: tr('Rời lớp {0}?', [group.title]),
    text: tr(
        'Bạn sẽ không còn xem được bài tập và chat của lớp. Muốn vào lại cần mã mời.'),
    action: tr('Rời lớp'),
  );
  if (sure && await notifier.leaveGroup() && context.mounted) {
    Navigator.of(context).pop();
  }
}

Future<void> _restoreGroup(
  BuildContext context,
  GroupManagementNotifier notifier,
) async {
  if (await notifier.restoreGroup() && context.mounted) {
    _say(context, tr('Lớp đã hoạt động trở lại. Hãy tạo mã mời mới nếu cần.'));
  }
}

Future<void> _deleteAnnouncement(
  BuildContext context,
  GroupManagementNotifier notifier,
  LearningGroupAnnouncement announcement,
) async {
  final sure = await confirmGroupAction(
    context,
    title: tr('Xóa thông báo này?'),
    text: tr('Học viên sẽ không còn thấy thông báo này nữa.'),
    action: tr('Xóa'),
  );
  if (sure) await notifier.deleteAnnouncement(announcement.id);
}

Future<void> _rotateInvite(
  BuildContext context,
  GroupManagementNotifier notifier, {
  required bool hasCode,
}) async {
  if (hasCode) {
    final sure = await confirmGroupAction(
      context,
      title: tr('Tạo mã mới?'),
      text: tr('Mã đang dùng sẽ ngừng hoạt động ngay.'),
      action: tr('Tạo mã mới'),
    );
    if (!sure) return;
  }
  final invite = await notifier.rotateInvite();
  if (invite != null && context.mounted) await _inviteDialog(context, invite);
}

Future<void> _showInvite(
  BuildContext context,
  GroupManagementNotifier notifier,
) async {
  final invite = await notifier.loadInvite();
  if (invite != null && context.mounted) await _inviteDialog(context, invite);
}

Future<void> _inviteDialog(
  BuildContext context,
  LearningGroupInviteSecret invite,
) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Mã mời vào lớp')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText(
              invite.text,
              key: const Key('group-invite-token'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 30,
                letterSpacing: 2,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            Text(tr(
                'Học viên vào Lớp học, bấm Nhập mã mời rồi gõ mã này. Bạn duyệt là các bạn vào lớp.')),
            const SizedBox(height: 8),
            Text(tr('Hết hạn: {0}', [_dateTime(invite.expiresAt.toLocal())])),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('Đóng')),
          ),
          FilledButton.icon(
            key: const Key('group-invite-copy'),
            onPressed: () async {
              String message;
              try {
                await Clipboard.setData(ClipboardData(text: invite.text));
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                message = tr('Đã sao chép mã mời.');
              } catch (_) {
                message =
                    tr('Chưa sao chép được. Hãy chọn mã rồi tự sao chép.');
              }
              if (context.mounted) _say(context, message);
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(tr('Sao chép')),
          ),
        ],
      ),
    );

Future<void> _revokeInvite(
  BuildContext context,
  GroupManagementNotifier notifier,
) async {
  final sure = await confirmGroupAction(
    context,
    title: tr('Thu hồi mã mời?'),
    text: tr('Không ai xin vào lớp bằng mã này được nữa.'),
    action: tr('Thu hồi'),
  );
  if (sure && await notifier.revokeInvite() && context.mounted) {
    _say(context, tr('Đã thu hồi mã mời đang hoạt động.'));
  }
}

Future<void> _createAnnouncement(
  BuildContext context,
  GroupManagementNotifier notifier,
) async {
  final controller = TextEditingController();
  final submit = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(tr('Soạn thông báo')),
      content: TextField(
        key: const Key('group-announcement-input'),
        controller: controller,
        maxLength: 2000,
        maxLines: 5,
        autofocus: true,
        decoration: InputDecoration(labelText: tr('Nội dung')),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(tr('Hủy')),
        ),
        FilledButton(
          key: const Key('group-announcement-submit'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(tr('Đăng')),
        ),
      ],
    ),
  );
  if (submit == true) await notifier.createAnnouncement(controller.text);
  controller.dispose();
}

Future<bool> _confirmRemove(
  BuildContext context,
  GroupManagementNotifier notifier,
  LearningGroupMember member,
) async {
  final confirmed = await confirmGroupAction(
    context,
    title: tr('Loại học viên?'),
    text: tr('{0} sẽ mất quyền vào lớp và group chat.', [member.displayName]),
    action: tr('Loại'),
  );
  if (!confirmed) return false;
  return notifier.removeMember(member.userId);
}

Future<void> _confirmArchive(
  BuildContext context,
  GroupManagementNotifier notifier,
) async {
  final confirmed = await confirmGroupAction(
    context,
    title: tr('Lưu trữ lớp?'),
    text: tr(
        'Mã mời ngừng hoạt động và chat chỉ còn đọc được. Bạn mở lại lớp lúc nào cũng được.'),
    action: tr('Lưu trữ'),
  );
  if (confirmed && await notifier.archiveGroup() && context.mounted) {
    Navigator.of(context).pop();
  }
}

String _dateTime(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')} '
    '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}/${value.year}';

String _auditAction(LearningGroupModerationEvent event) {
  final target = event.targetDisplayName;
  return switch (event.action) {
    // Newer deeds keep an action name older apps know and tell by the reason.
    'group_updated' when event.reasonCode == 'restored' => tr('Đã mở lại lớp'),
    'announcement_unpinned' when event.reasonCode == 'deleted' =>
      tr('Đã xóa thông báo'),
    'member_left' when event.reasonCode == 'request_cancelled' =>
      tr('{0} đã hủy yêu cầu vào lớp', [target ?? tr('Học viên')]),
    'join_approved' when event.reasonCode == 'added_by_teacher' =>
      tr('Đã thêm {0} vào lớp', [target ?? tr('học viên')]),
    'system_task_created' => tr('Đã giao bài tập'),
    'system_task_closed' => tr('Đã đóng bài tập'),
    'group_created' => tr('Đã tạo lớp'),
    'group_updated' => tr('Đã cập nhật lớp'),
    'group_archived' => tr('Đã lưu trữ lớp'),
    'invite_rotated' => tr('Đã tạo mã mời mới'),
    'invite_revoked' => tr('Đã thu hồi mã mời'),
    'join_requested' => tr('{0} đã xin tham gia', [target ?? tr('Học viên')]),
    'join_approved' => tr('Đã duyệt {0}', [target ?? tr('học viên')]),
    'join_rejected' => tr('Đã từ chối {0}', [target ?? tr('học viên')]),
    'member_left' => tr('{0} đã rời lớp', [target ?? tr('Học viên')]),
    'member_removed' => tr('Đã loại {0}', [target ?? tr('học viên')]),
    'member_muted' => tr('Đã tắt chat của {0}', [target ?? tr('học viên')]),
    'member_unmuted' => tr('Đã bật chat của {0}', [target ?? tr('học viên')]),
    'announcement_created' => tr('Đã đăng thông báo'),
    'announcement_pinned' => tr('Đã ghim thông báo'),
    'announcement_unpinned' => tr('Đã bỏ ghim thông báo'),
    'message_hidden' => tr('Đã ẩn tin nhắn của lớp'),
    'message_restored' => tr('Đã khôi phục tin nhắn của lớp'),
    _ => event.action,
  };
}
