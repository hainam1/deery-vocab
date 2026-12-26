import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/navigation/bottom_nav_bar.dart';
import '../../../shared/navigation/popup_box.dart';
import '../../../shared/widgets/app_back_button.dart';
import '../../../shared/widgets/graph_paper_background.dart';
import '../../../shared/widgets/ink_card.dart';
import '../../../shared/widgets/sticker_button.dart';
import '../domain/group_models.dart';
import 'group_dialogs.dart';
import 'group_management_sheet.dart';
import 'groups_provider.dart';
import '../../../core/i18n/tr.dart';

class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(groupsOwnerProvider);
    return GraphPaperScaffold(
      body: SafeArea(
        child: owner == null
            ? const _GroupsUnavailable()
            : _GroupsWorkspace(
                key: ValueKey('groups-${owner.scope}'),
                owner: owner,
              ),
      ),
      bottomNavigationBar: const BottomNavBar(),
    );
  }
}

class _GroupsWorkspace extends ConsumerWidget {
  const _GroupsWorkspace({super.key, required this.owner});
  final GroupOwner owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(groupsWorkspaceProvider(owner));
    final notifier = ref.read(groupsWorkspaceProvider(owner).notifier);
    final capability = state.capabilities;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: [
              AppBackButton(key: const Key('groups-back')),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  tr('Lớp của tôi'),
                  key: const Key('groups-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    color: AppColors.ink,
                  ),
                ),
              ),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const Key('groups-refresh'),
                  tooltip: tr('Làm mới lớp học'),
                  onPressed: state.isRefreshing ? null : notifier.refresh,
                  icon: state.isRefreshing
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (state.canManageGroups)
                SizedBox(
                  height: 48,
                  child: StickerButton(
                    surfaceColor: AppColors.yellow,
                    key: const Key('groups-create'),
                    onPressed: state.isMutating
                        ? null
                        : () => _showCreateGroupDialog(context, notifier),
                    icon: const Icon(Icons.add_rounded),
                    label: tr('Tạo lớp'),
                  ),
                ),
              SizedBox(
                height: 48,
                child: StickerButton(
                  surfaceColor: AppColors.softWhite,
                  key: const Key('groups-join'),
                  onPressed: state.isMutating
                      ? null
                      : () => _showJoinGroupDialog(context, notifier),
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: tr('Nhập mã mời'),
                ),
              ),
              SizedBox(
                height: 48,
                child: StickerButton(
                  surfaceColor: AppColors.softWhite,
                  key: const Key('groups-battle'),
                  onPressed: () => openFromPopupBox(context, '/class'),
                  icon: const Icon(Icons.emoji_events_rounded),
                  label: tr('Đại chiến lớp'),
                ),
              ),
            ],
          ),
        ),
        if (capability?.canManageGroups == false)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              tr('Tài khoản này đang bị tạm khóa quyền tạo lớp. Bạn vẫn có thể tham gia lớp bằng mã mời.'),
              key: const Key('groups-suspended-message'),
              style: const TextStyle(color: AppColors.ink, height: 1.35),
            ),
          ),
        if (state.message != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                tr(state.message!),
                key: const Key('groups-message'),
                style: const TextStyle(color: Color(0xFF9B2C2C)),
              ),
            ),
          ),
        Expanded(
          child: _GroupsList(owner: owner, state: state, notifier: notifier),
        ),
      ],
    );
  }
}

class _GroupsList extends StatelessWidget {
  const _GroupsList({
    required this.owner,
    required this.state,
    required this.notifier,
  });

  final GroupOwner owner;
  final GroupsState state;
  final GroupsNotifier notifier;

  @override
  Widget build(BuildContext context) {
    if (!state.ready) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.groups.isEmpty) {
      final [title, message] =
          tr('Chưa có lớp nào.\nTạo lớp hoặc nhập mã mời để bắt đầu.')
              .split('\n');
      return SingleChildScrollView(
        child: InkStateCard(
          key: const Key('groups-empty'),
          icon: Icons.groups_rounded,
          title: title,
          message: message,
        ),
      );
    }
    bool isOld(LearningGroupSummary group) =>
        group.status == LearningGroupStatus.archived;
    final groups = [
      ...state.groups.where((group) => !isOld(group)),
      ...state.groups.where(isOld),
    ];
    return ListView.builder(
      key: const Key('groups-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: state.groups.length + 1,
      itemBuilder: (context, index) {
        if (index == state.groups.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              state.refreshedAt == null
                  ? tr('Dữ liệu lưu trên máy')
                  : tr('Đã cập nhật {0}',
                      [_formatTime(state.refreshedAt!.toLocal())]),
              key: const Key('groups-cache-time'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.mutedInk),
            ),
          );
        }
        final group = groups[index];
        return _GroupCard(
          owner: owner,
          group: group,
          onCancel: state.isMutating
              ? null
              : () => _cancelRequest(context, notifier, group),
        );
      },
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.owner,
    required this.group,
    required this.onCancel,
  });

  final GroupOwner owner;
  final LearningGroupSummary group;

  /// Takes back a request the teacher has not answered.
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final pending =
        group.membershipStatus == LearningGroupMembershipStatus.pending;
    final isOwner = group.role == LearningGroupRole.ownerTeacher;
    final archived = group.status == LearningGroupStatus.archived;
    final status = pending
        ? tr('Chờ giáo viên duyệt')
        : archived
            ? tr('Đã lưu trữ')
            : isOwner
                ? tr('Bạn là giáo viên · {0}/50 học viên · {1} chờ duyệt',
                    [group.activeStudentCount, group.pendingStudentCount])
                : tr('Đang tham gia');
    return Card(
      key: ValueKey('group-card-${group.id}'),
      color: AppColors.softWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.ink, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ListTile(
            minVerticalPadding: 14,
            onTap: pending
                ? null
                : () => showGroupManagementSheet(
                      context,
                      owner: owner,
                      group: group,
                    ),
            leading:
                Icon(isOwner ? Icons.school_outlined : Icons.groups_rounded),
            title: Text(
              group.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            subtitle: Text(status),
            trailing: pending
                ? const Icon(Icons.hourglass_top_rounded)
                : const Icon(Icons.chevron_right_rounded),
          ),
          if (pending)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SizedBox(
                height: 48,
                child: TextButton(
                  key: ValueKey('group-request-cancel-${group.id}'),
                  onPressed: onCancel,
                  child: Text(tr('Hủy yêu cầu')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GroupsUnavailable extends StatelessWidget {
  const _GroupsUnavailable();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            tr('Lớp học chưa sẵn sàng cho tài khoản hoặc môi trường này.'),
            key: const Key('groups-unavailable'),
            textAlign: TextAlign.center,
          ),
        ),
      );
}

Future<void> _showCreateGroupDialog(
  BuildContext context,
  GroupsNotifier notifier,
) async {
  final text = await askGroupText(
    context,
    heading: tr('Tạo lớp học'),
    action: tr('Tạo lớp'),
    note: tr(
        'Người tạo lớp là giáo viên của lớp: duyệt học viên, giao bài và xem tiến độ.'),
  );
  if (text == null) return;
  final success = await notifier.createGroup(
    title: text.title,
    description: text.description,
  );
  if (success && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Đã tạo lớp học.'))),
    );
  }
}

Future<void> _cancelRequest(
  BuildContext context,
  GroupsNotifier notifier,
  LearningGroupSummary group,
) async {
  final sure = await confirmGroupAction(
    context,
    title: tr('Hủy yêu cầu vào lớp?'),
    text: tr('Bạn vẫn xin vào lại được bằng mã mời còn hạn.'),
    action: tr('Hủy yêu cầu'),
  );
  if (sure) await notifier.cancelRequest(group.id);
}

Future<void> _showJoinGroupDialog(
  BuildContext context,
  GroupsNotifier notifier,
) async {
  final token = TextEditingController();
  final submitted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr('Vào lớp')),
      content: TextField(
        key: const Key('group-invite-input'),
        controller: token,
        maxLength: 80,
        autofocus: true,
        autocorrect: false,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: tr('Mã mời'),
          hintText: 'ABCD-EFGH',
          counterText: '',
        ),
      ),
      actions: [
        TextButton(onPressed: () => context.pop(false), child: Text(tr('Hủy'))),
        FilledButton(
          key: const Key('group-join-submit'),
          onPressed: () => context.pop(true),
          child: Text(tr('Gửi yêu cầu')),
        ),
      ],
    ),
  );
  if (submitted == true && context.mounted) {
    final success = await notifier.requestJoin(token.text);
    if (success && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Đã gửi yêu cầu tham gia.'))),
      );
    }
  }
  token.dispose();
}

String _formatTime(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(value.hour)}:${two(value.minute)} '
      '${two(value.day)}/${two(value.month)}';
}
