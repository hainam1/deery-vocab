import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/app_user_avatar.dart';
import '../../friends/presentation/widgets/friend_picker_sheet.dart';
import '../../groups/domain/group_models.dart';
import '../../groups/presentation/group_dialogs.dart';
import '../../groups/presentation/group_management_sheet.dart';
import '../../groups/presentation/group_teaching_provider.dart';
import '../application/operational_chat_coordinator.dart';
import '../domain/operational_chat.dart';
import 'operational_chat_provider.dart';
import '../../../core/i18n/tr.dart';

Future<void> showOperationalSocialGroupSheet(
  BuildContext context, {
  required ChatOwner owner,
  required ChatConversation conversation,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => OperationalSocialGroupSheet(
      owner: owner,
      conversation: conversation,
    ),
  );
}

class OperationalSocialGroupSheet extends ConsumerStatefulWidget {
  const OperationalSocialGroupSheet({
    super.key,
    required this.owner,
    required this.conversation,
  });

  final ChatOwner owner;
  final ChatConversation conversation;

  @override
  ConsumerState<OperationalSocialGroupSheet> createState() =>
      _OperationalSocialGroupSheetState();
}

class _OperationalSocialGroupSheetState
    extends ConsumerState<OperationalSocialGroupSheet> {
  bool _working = false;
  String? _error;

  Future<bool> _confirmDestructive({
    required String title,
    required String message,
    required String confirmLabel,
    required IconData confirmIcon,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => _DestructiveConfirmDialog(
            title: title,
            message: message,
            confirmLabel: confirmLabel,
            confirmIcon: confirmIcon,
          ),
        ) ??
        false;
  }

  /// Closes the sheet afterwards, unless [stay].
  Future<void> _run(
    Future<void> Function() action, {
    bool stay = false,
    String? denied,
  }) async {
    if (_working || ref.read(operationalChatOwnerProvider) != widget.owner) {
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await action();
      if (mounted && !stay) Navigator.of(context).pop();
    } on GroupException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      final refused = error is ChatRelayException &&
          error.kind == ChatRelayFailureKind.denied;
      if (mounted) {
        setState(() => _error = (refused ? denied : null) ??
            tr('Chưa cập nhật được nhóm. Kiểm tra mạng và quyền của bạn rồi thử lại.'));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _rename() async {
    final currentTitle = widget.conversation.title ?? '';
    final newTitle = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _RenameGroupDialog(
        currentTitle: currentTitle,
      ),
    );

    if (newTitle == null || newTitle == widget.conversation.title) return;
    await _run(() async {
      final runtime =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (runtime == null) throw StateError('Chat unavailable.');
      await runtime.renameSocialChatGroup(widget.conversation.id, newTitle);
    });
  }

  Future<void> _close() async {
    final confirmed = await _confirmDestructive(
      title: tr('Đóng nhóm trò chuyện?'),
      message: tr(
          'Sau khi đóng nhóm, mọi thành viên vẫn đọc được toàn bộ lịch sử trò chuyện nhưng không thể gửi tin nhắn mới. Hành động này không thể hoàn tác.'),
      confirmLabel: tr('Đóng nhóm'),
      confirmIcon: Icons.lock_outline_rounded,
    );
    if (!confirmed) return;

    await _run(() async {
      final runtime =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (runtime == null) throw StateError('Chat unavailable.');
      await runtime.closeSocialChatGroup(widget.conversation.id);
    });
  }

  Future<void> _leave() async {
    final confirmed = await _confirmDestructive(
      title: tr('Rời khỏi nhóm?'),
      message: tr(
          'Sau khi rời nhóm, bạn sẽ mất quyền truy cập và không xem lại được lịch sử tin nhắn của nhóm này.'),
      confirmLabel: tr('Rời nhóm'),
      confirmIcon: Icons.logout_rounded,
    );
    if (!confirmed) return;

    await _run(() async {
      final runtime =
          ref.read(operationalChatCoordinatorProvider).asData?.value;
      if (runtime == null) throw StateError('Chat unavailable.');
      await runtime.leaveSocialChatGroup(widget.conversation.id);
    });
  }

  OperationalChatCoordinator get _runtime =>
      ref.read(operationalChatCoordinatorProvider).asData?.value ??
      (throw StateError('Chat unavailable.'));

  void _reloadMembers() => ref.invalidate(operationalSocialChatMembersProvider(
      (widget.owner, widget.conversation.id)));

  Future<void> _addMembers(List<SocialChatMember> members) async {
    final chosen = await showFriendPicker(
      context,
      title: tr('Thêm vào nhóm'),
      note: tr(
          'Bạn bè được chọn vào nhóm ngay và đọc được cả tin nhắn cũ của nhóm.'),
      already: {for (final member in members) member.profile.id},
      room: 20 - members.length,
    );
    if (chosen == null) return;
    await _run(() async {
      await _runtime.addSocialChatGroupMembers(widget.conversation.id, chosen);
      _reloadMembers();
    },
        stay: true,
        denied: tr(
            'Chưa thêm được. Người bạn chọn phải là bạn bè, đã chọn ngôn ngữ trong app, và nhóm có tối đa 20 người.'));
  }

  Future<void> _removeMember(ChatPeerProfile profile) async {
    final confirmed = await _confirmDestructive(
      title: tr('Xóa {0} khỏi nhóm?', [profile.label]),
      message: tr(
          'Bạn ấy không đọc được tin nhắn của nhóm nữa. Bạn có thể thêm lại sau.'),
      confirmLabel: tr('Xóa khỏi nhóm'),
      confirmIcon: Icons.person_remove_outlined,
    );
    if (!confirmed) return;
    await _run(() async {
      await _runtime.removeSocialChatGroupMember(
          widget.conversation.id, profile.id);
      _reloadMembers();
    }, stay: true);
  }

  Future<void> _delete() async {
    final confirmed = await confirmGroupDeletion(
      context,
      title: tr('Xóa nhóm chat?'),
      text: tr(
          'Nhóm và toàn bộ tin nhắn sẽ mất với tất cả thành viên. Lớp học đã mở từ nhóm này vẫn còn.'),
      action: tr('Xóa nhóm'),
    );
    if (!confirmed) return;
    await _run(() => _runtime.deleteSocialChatGroup(widget.conversation.id));
  }

  /// Homework lives in a class. The first time one is opened for this group.
  Future<void> _giveHomework() async {
    final owner = GroupOwner(
      projectRef: widget.owner.projectRef,
      userId: widget.owner.userId,
    );
    Future<String?> open({required bool create}) => withGroupsRepository(
          ref,
          owner,
          (repository) => repository
              .openClassOfChatGroup(widget.conversation.id, create: create),
        );
    String? groupId;
    await _run(() async => groupId = await open(create: false), stay: true);
    if (!mounted || _error != null) return;
    if (groupId == null) {
      final sure = await confirmGroupAction(
        context,
        title: tr('Mở lớp cho nhóm này?'),
        text: tr(
            'Bài tập được giao trong lớp học. App tạo một lớp cùng tên, thêm những người trong nhóm đang là bạn bè của bạn và báo cho họ.'),
        action: tr('Mở lớp'),
      );
      if (!sure) return;
      await _run(() async => groupId = await open(create: true), stay: true);
    }
    if (groupId case final id? when mounted) {
      await showGroupManagementSheetById(context, owner: owner, groupId: id);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.conversation.isSocialGroup ||
        ref.watch(operationalChatOwnerProvider) != widget.owner) {
      return Center(child: Text(tr('Nhóm không còn khả dụng.')));
    }

    final isOwner = widget.conversation.isSocialOwner(widget.owner.userId);
    final membersAsync = ref.watch(operationalSocialChatMembersProvider(
        (widget.owner, widget.conversation.id)));
    final membersList =
        membersAsync.asData?.value ?? const <SocialChatMember>[];
    // The conversation is the one from when the sheet was opened.
    final memberCount = membersList.isEmpty
        ? widget.conversation.memberCount
        : membersList.length;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppColors.ink, width: 3),
          left: BorderSide(color: AppColors.ink, width: 3),
          right: BorderSide(color: AppColors.ink, width: 3),
        ),
      ),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              20 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: .25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Header with composite group avatar, title, members count, status badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _GroupCompositeAvatar(
                      members: membersList,
                      groupTitle: widget.conversation.title ?? '',
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.conversation.title!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.ink,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Text(
                                tr('{0}/20 thành viên', [memberCount]),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                              const Text('·',
                                  style: TextStyle(
                                      color: AppColors.mutedInk,
                                      fontWeight: FontWeight.bold)),
                              _StatusBadge(
                                isArchived: widget.conversation.groupArchived,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: tr('Đóng thông tin nhóm'),
                      button: true,
                      child: IconButton(
                        tooltip: tr('Đóng'),
                        onPressed:
                            _working ? null : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded,
                            color: AppColors.ink, size: 24),
                      ),
                    ),
                  ],
                ),
                if (_working) ...[
                  const SizedBox(height: 8),
                  const ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                    child: LinearProgressIndicator(
                      backgroundColor: AppColors.paleGold,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.mint),
                    ),
                  ),
                ],
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(top: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE6DE),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.redText, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: AppColors.redText, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.redText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),

                // Members list header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        tr('Thành viên nhóm'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      tr('{0} người', [memberCount]),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Members list
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: membersAsync.when(
                        loading: () => const _MembersSkeletonList(),
                        error: (_, __) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.wifi_off_rounded,
                                    size: 36, color: AppColors.mutedInk),
                                const SizedBox(height: 8),
                                Text(
                                  tr('Không tải được danh sách thành viên.'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                FilledButton.tonalIcon(
                                  onPressed: () => ref.invalidate(
                                      operationalSocialChatMembersProvider((
                                    widget.owner,
                                    widget.conversation.id
                                  ))),
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 18),
                                  label: Text(tr('Thử lại')),
                                ),
                              ],
                            ),
                          ),
                        ),
                        data: (rows) {
                          if (rows.isEmpty) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  tr('Chưa có thông tin thành viên.'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.mutedInk,
                                  ),
                                ),
                              ),
                            );
                          }

                          // Sort members:
                          // 1. Owner first
                          // 2. Myself ("Bạn") next
                          // 3. Other members alphabetically by label
                          final sortedRows = List<SocialChatMember>.from(rows)
                            ..sort((a, b) {
                              if (a.isOwner != b.isOwner) {
                                return a.isOwner ? -1 : 1;
                              }
                              final aIsMe = a.profile.id == widget.owner.userId;
                              final bIsMe = b.profile.id == widget.owner.userId;
                              if (aIsMe != bIsMe) {
                                return aIsMe ? -1 : 1;
                              }
                              return a.profile.label
                                  .toLowerCase()
                                  .compareTo(b.profile.label.toLowerCase());
                            });

                          return ListView.separated(
                            itemCount: sortedRows.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              thickness: 1,
                              color: Color(0xFFF0EBE1),
                            ),
                            itemBuilder: (context, index) {
                              final member = sortedRows[index];
                              final isMe =
                                  member.profile.id == widget.owner.userId;

                              return ListTile(
                                key: ValueKey(
                                    'social-group-profile-${member.profile.id}'),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 4),
                                leading: _SocialMemberAvatar(
                                    profile: member.profile),
                                title: Text(
                                  member.profile.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: AppColors.ink,
                                  ),
                                ),
                                subtitle: member.profile.username.trim().isEmpty
                                    ? null
                                    : Text(
                                        '@${member.profile.username}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.mutedInk,
                                        ),
                                      ),
                                trailing: Wrap(
                                  spacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (member.isOwner)
                                      _RoleBadge(
                                        label: tr('Chủ nhóm'),
                                        backgroundColor: AppColors.yellow,
                                        textColor: AppColors.ink,
                                      ),
                                    if (isMe)
                                      _RoleBadge(
                                        label: tr('Bạn'),
                                        backgroundColor: AppColors.mint,
                                        textColor: AppColors.ink,
                                      ),
                                    if (isOwner &&
                                        !member.isOwner &&
                                        !widget.conversation.groupArchived)
                                      IconButton(
                                        key: ValueKey(
                                            'social-group-remove-${member.profile.id}'),
                                        tooltip: tr('Xóa khỏi nhóm'),
                                        onPressed: _working
                                            ? null
                                            : () =>
                                                _removeMember(member.profile),
                                        icon: const Icon(
                                            Icons.person_remove_outlined,
                                            color: AppColors.redText),
                                      ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Group actions section
                // Never more than its share: the members stay in sight.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .36,
                  ),
                  child: SingleChildScrollView(
                    child: _buildActionsSection(
                        isOwner, membersAsync.asData?.value),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required String key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color color = AppColors.ink,
  }) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: OutlinedButton.icon(
          key: Key(key),
          onPressed: _working ? null : onTap,
          icon: Icon(icon, size: 20),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
          style: OutlinedButton.styleFrom(foregroundColor: color),
        ),
      );

  /// [members] is null while they are not known.
  Widget _buildActionsSection(bool isOwner, List<SocialChatMember>? members) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.softWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tr('Hành động'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          if (isOwner && !widget.conversation.groupArchived)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _actionButton(
                  key: 'social-group-add',
                  icon: Icons.person_add_alt_1_rounded,
                  label: tr('Thêm thành viên'),
                  onTap: members == null ? null : () => _addMembers(members),
                ),
                _actionButton(
                  key: 'social-group-homework',
                  icon: Icons.add_task_rounded,
                  label: tr('Giao bài tập'),
                  onTap: _giveHomework,
                ),
                _actionButton(
                  key: 'social-group-rename',
                  icon: Icons.edit_outlined,
                  label: tr('Đổi tên nhóm'),
                  onTap: _rename,
                ),
                _actionButton(
                  key: 'social-group-close',
                  icon: Icons.lock_outline_rounded,
                  label: tr('Đóng nhóm'),
                  color: AppColors.redText,
                  onTap: _close,
                ),
                _actionButton(
                  key: 'social-group-delete',
                  icon: Icons.delete_forever_outlined,
                  label: tr('Xóa nhóm'),
                  color: AppColors.redText,
                  onTap: _delete,
                ),
              ],
            ),
          if (isOwner && widget.conversation.groupArchived) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF3EFE6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AppColors.mutedInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      tr('Nhóm này đã đóng. Thành viên chỉ có thể đọc lại lịch sử trò chuyện.'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _actionButton(
              key: 'social-group-delete',
              icon: Icons.delete_forever_outlined,
              label: tr('Xóa nhóm'),
              color: AppColors.redText,
              onTap: _delete,
            ),
          ],
          if (!isOwner) ...[
            SizedBox(
              height: 48,
              child: FilledButton.tonalIcon(
                key: const Key('social-group-leave'),
                onPressed: _working ? null : _leave,
                icon: const Icon(Icons.logout_rounded,
                    size: 20, color: AppColors.redText),
                label: Text(
                  tr('Rời nhóm'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.redText,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFE6DE),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GroupCompositeAvatar extends StatelessWidget {
  const _GroupCompositeAvatar({
    required this.members,
    required this.groupTitle,
  });

  final List<SocialChatMember> members;
  final String groupTitle;

  @override
  Widget build(BuildContext context) {
    if (members.length >= 2) {
      final first = members[0].profile;
      final second = members[1].profile;
      return SizedBox(
        width: 52,
        height: 52,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: _MiniAvatar(
                profile: first,
                size: 32,
                backgroundColor: AppColors.yellow,
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: _MiniAvatar(
                profile: second,
                size: 32,
                backgroundColor: AppColors.mint,
              ),
            ),
          ],
        ),
      );
    }

    final initial = groupTitle.trim().isNotEmpty
        ? groupTitle.trim().characters.first.toUpperCase()
        : 'G';

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.mint,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
      ),
    );
  }
}

class _MiniAvatar extends StatelessWidget {
  const _MiniAvatar({
    required this.profile,
    required this.size,
    required this.backgroundColor,
  });

  final ChatPeerProfile profile;
  final double size;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) => AppUserAvatar(
        avatarUrl: profile.avatarUrl,
        size: size,
        backgroundColor: backgroundColor,
        borderWidth: 1.5,
      );
}

class _SocialMemberAvatar extends StatelessWidget {
  const _SocialMemberAvatar({required this.profile});

  final ChatPeerProfile profile;

  @override
  Widget build(BuildContext context) => AppUserAvatar(
        avatarUrl: profile.avatarUrl,
        size: 40,
        borderWidth: 1.5,
      );
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.ink, width: 1.2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isArchived});

  final bool isArchived;

  @override
  Widget build(BuildContext context) {
    if (isArchived) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE6DE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.redText, width: 1),
        ),
        child: Text(
          tr('Đã đóng'),
          style: const TextStyle(
            color: AppColors.redText,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFE2F8EE),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF1B7A4E), width: 1),
      ),
      child: Text(
        tr('Đang hoạt động'),
        style: const TextStyle(
          color: Color(0xFF1B7A4E),
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MembersSkeletonList extends StatelessWidget {
  const _MembersSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: 4,
      physics: const NeverScrollableScrollPhysics(),
      separatorBuilder: (_, __) => const Divider(
        height: 1,
        thickness: 1,
        color: Color(0xFFF0EBE1),
      ),
      itemBuilder: (_, __) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: Color(0xFFEBE6DC),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 110,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBE6DC),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 70,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EFE6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 48,
              height: 20,
              decoration: BoxDecoration(
                color: const Color(0xFFF3EFE6),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RenameGroupDialog extends StatefulWidget {
  const _RenameGroupDialog({required this.currentTitle});

  final String currentTitle;

  @override
  State<_RenameGroupDialog> createState() => _RenameGroupDialogState();
}

class _RenameGroupDialogState extends State<_RenameGroupDialog> {
  late final TextEditingController _controller;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text;
    final trimmed = text.trim();
    final runeCount = text.runes.length;
    final canSave = !_submitting &&
        trimmed.isNotEmpty &&
        trimmed != widget.currentTitle &&
        runeCount <= 80;

    return AlertDialog(
      backgroundColor: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
      title: Row(
        children: [
          const Icon(Icons.edit_outlined, color: AppColors.ink, size: 22),
          const SizedBox(width: 8),
          Text(
            tr('Đổi tên nhóm'),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('social-group-rename-input'),
              controller: _controller,
              autofocus: true,
              maxLength: 80,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Tên nhóm'),
                hintText: tr('Nhập tên nhóm mới...'),
                counterText: '$runeCount/80',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: AppColors.ink, width: 1.5),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.ink, width: 2),
                ),
              ),
            ),
            if (trimmed == widget.currentTitle && trimmed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  tr('Tên mới phải khác tên nhóm hiện tại.'),
                  style:
                      const TextStyle(fontSize: 12, color: AppColors.mutedInk),
                ),
              ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: Text(tr('Hủy'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        FilledButton(
          key: const Key('social-group-rename-confirm'),
          onPressed: canSave
              ? () {
                  setState(() => _submitting = true);
                  Navigator.of(context).pop(trimmed);
                }
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.mint,
            foregroundColor: AppColors.ink,
          ),
          child: Text(tr('Lưu'),
              style:
                  const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      ],
    );
  }
}

class _DestructiveConfirmDialog extends StatefulWidget {
  const _DestructiveConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmIcon,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final IconData confirmIcon;

  @override
  State<_DestructiveConfirmDialog> createState() =>
      _DestructiveConfirmDialogState();
}

class _DestructiveConfirmDialogState extends State<_DestructiveConfirmDialog> {
  bool _confirmed = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.ink, width: 2.5),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE6DE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.warning_amber_rounded,
                color: AppColors.redText, size: 24),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        widget.message,
        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF555555),
          height: 1.4,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _confirmed ? null : () => Navigator.of(context).pop(false),
          child: Text(tr('Hủy'),
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.ink)),
        ),
        FilledButton.icon(
          onPressed: _confirmed
              ? null
              : () {
                  setState(() => _confirmed = true);
                  Navigator.of(context).pop(true);
                },
          icon: Icon(widget.confirmIcon, size: 18),
          label: Text(
            widget.confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.redText,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
