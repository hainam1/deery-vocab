import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/i18n/tr.dart';
import '../../../core/utils/search_text.dart';
import '../domain/group_models.dart';
import '../domain/group_teaching.dart';

enum _Order { activity, name }

enum _Show { all, away, muted }

/// The members of a class. The teacher orders them by who used the app last
/// and finds the ones who stay away.
class GroupMembersSection extends StatefulWidget {
  const GroupMembersSection({
    super.key,
    required this.members,
    required this.activity,
    required this.cardOf,
  });

  final List<LearningGroupMember> members;

  /// The one who used the app last first. Null for students, and while it is
  /// not known.
  final List<LearningGroupActivity>? activity;
  final Widget Function(LearningGroupMember member, String? activity) cardOf;

  /// From here on a list is long enough to search in.
  static const searchFrom = 8;

  @override
  State<GroupMembersSection> createState() => _GroupMembersSectionState();
}

class _GroupMembersSectionState extends State<GroupMembersSection> {
  final _query = TextEditingController();
  var _order = _Order.activity;
  var _show = _Show.all;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    if (activity == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final member in widget.members) widget.cardOf(member, null),
        ],
      );
    }
    final place = {
      for (final (index, seen) in activity.indexed) seen.userId: index,
    };
    final seenBy = {for (final seen in activity) seen.userId: seen};
    bool isTeacher(LearningGroupMember member) =>
        member.role == LearningGroupRole.ownerTeacher;
    bool isAway(LearningGroupMember member) =>
        seenBy[member.userId]?.isAway ?? false;
    final students = [
      for (final member in widget.members)
        if (!isTeacher(member)) member,
    ];
    final away = students.where(isAway).length;
    final muted = students.where((member) => member.isMuted).length;
    // The last one of a group that was filtered for may have just gone.
    final show = switch (_show) {
      _Show.away when away == 0 => _Show.all,
      _Show.muted when muted == 0 => _Show.all,
      final chosen => chosen,
    };
    final query = foldSearchText(_query.text.trim());
    final shown = [
      for (final member in students)
        if (switch (show) {
              _Show.all => true,
              _Show.away => isAway(member),
              _Show.muted => member.isMuted,
            } &&
            foldSearchText('${member.displayName} ${member.username}')
                .contains(query))
          member,
    ];
    int byName(LearningGroupMember a, LearningGroupMember b) =>
        foldSearchText(a.displayName).compareTo(foldSearchText(b.displayName));
    shown.sort((a, b) {
      if (_order == _Order.name) return byName(a, b);
      final order = (place[a.userId] ?? place.length)
          .compareTo(place[b.userId] ?? place.length);
      return order == 0 ? byName(a, b) : order;
    });
    ChoiceChip chip({
      required String key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) =>
        ChoiceChip(
          key: Key('group-members-$key'),
          materialTapTargetSize: MaterialTapTargetSize.padded,
          showCheckmark: false,
          selected: selected,
          selectedColor: AppColors.paleGold,
          backgroundColor: AppColors.softWhite,
          label: Text(label),
          onSelected: (_) => setState(onTap),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final member in widget.members)
          if (isTeacher(member)) widget.cardOf(member, null),
        if (students.length > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Wrap(
              spacing: 8,
              children: [
                chip(
                  key: 'order-activity',
                  label: tr('Hoạt động gần đây'),
                  selected: _order == _Order.activity,
                  onTap: () => _order = _Order.activity,
                ),
                chip(
                  key: 'order-name',
                  label: tr('Theo tên'),
                  selected: _order == _Order.name,
                  onTap: () => _order = _Order.name,
                ),
                if (away > 0)
                  chip(
                    key: 'away',
                    label: tr('Vắng từ {0} ngày ({1})',
                        [LearningGroupActivity.awayDays, away]),
                    selected: show == _Show.away,
                    onTap: () =>
                        _show = show == _Show.away ? _Show.all : _Show.away,
                  ),
                if (muted > 0)
                  chip(
                    key: 'muted',
                    label: tr('Đang tắt chat ({0})', [muted]),
                    selected: show == _Show.muted,
                    onTap: () =>
                        _show = show == _Show.muted ? _Show.all : _Show.muted,
                  ),
              ],
            ),
          ),
        if (students.length >= GroupMembersSection.searchFrom)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              key: const Key('group-members-search'),
              controller: _query,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: tr('Tìm học viên...'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
        if (shown.isEmpty && students.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              tr('Không có học viên nào khớp.'),
              textAlign: TextAlign.center,
            ),
          ),
        for (final member in shown)
          widget.cardOf(member, _lastSeen(seenBy[member.userId])),
      ],
    );
  }
}

String? _lastSeen(LearningGroupActivity? seen) => seen == null
    ? null
    : seen.isOnline
        ? tr('Đang online')
        : seen.isIdle
            ? tr('Đang mở app, tạm vắng')
            : switch (seen.daysAgo) {
                null => tr('Chưa thấy vào app'),
                0 => tr('Vào app hôm nay'),
                1 => tr('Vào app hôm qua'),
                final days => tr('Vào app {0} ngày trước', [days]),
              };
