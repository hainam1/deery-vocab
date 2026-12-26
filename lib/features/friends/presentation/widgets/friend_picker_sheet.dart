import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/search_text.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../domain/entities/friend_entity.dart';
import '../providers/accepted_friends_provider.dart';
import '../providers/friend_activity_provider.dart';
import '../providers/friend_presence_provider.dart';
import '../providers/friends_provider.dart';
import 'friend_presence_dot.dart';

/// Lets the person choose friends who are not [already] in a class or a chat
/// group that has [room] places left. Null when they close the list.
Future<List<String>?> showFriendPicker(
  BuildContext context, {
  required String title,
  required String note,
  required Set<String> already,
  required int room,
}) =>
    showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.softWhite,
      builder: (_) => FractionallySizedBox(
        heightFactor: .88,
        child: _FriendPicker(
          title: title,
          note: note,
          already: already,
          room: room,
        ),
      ),
    );

class _FriendPicker extends ConsumerStatefulWidget {
  const _FriendPicker({
    required this.title,
    required this.note,
    required this.already,
    required this.room,
  });

  final String title;
  final String note;
  final Set<String> already;
  final int room;

  @override
  ConsumerState<_FriendPicker> createState() => _FriendPickerState();
}

class _FriendPickerState extends ConsumerState<_FriendPicker> {
  final _query = TextEditingController();
  final _chosen = <String>{};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(friendsOwnerProvider);
    return Scaffold(
      backgroundColor: AppColors.softWhite,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.softWhite,
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              key: const Key('friend-picker-close'),
              tooltip: tr('Đóng'),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
      body: owner == null ? _message(tr('Bạn bè chưa sẵn sàng')) : _body(owner),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: FilledButton.icon(
            key: const Key('friend-picker-submit'),
            onPressed: _chosen.isEmpty
                ? null
                : () => Navigator.of(context).pop(_chosen.toList()),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text(_chosen.isEmpty
                ? tr('Chọn người để thêm')
                : tr('Thêm {0} người', [_chosen.length])),
          ),
        ),
      ),
    );
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );

  Widget _body(FriendOwner owner) {
    final state = ref.watch(acceptedFriendsProvider(owner));
    final presence = ref.watch(friendsPresenceProvider(owner)).valueOrNull;
    final friends = [
      for (final friend in sortFriendsByActivity(
        state.items,
        ref.watch(friendActivityProvider(owner)).valueOrNull ?? const [],
      ))
        if (!widget.already.contains(friend.profile.id)) friend.profile,
    ];
    if (friends.isEmpty) {
      if (!state.cacheLoaded || state.refreshing) {
        return const Center(child: CircularProgressIndicator());
      }
      return _message(state.error ??
          (state.items.isEmpty
              ? tr('Bạn chưa có bạn bè nào. Hãy kết bạn trước rồi quay lại.')
              : tr('Tất cả bạn bè của bạn đã ở trong này rồi.')));
    }
    final query = foldSearchText(_query.text.trim());
    final found = [
      for (final friend in friends)
        if (foldSearchText('${friend.displayName} ${friend.username}')
            .contains(query))
          friend,
    ];
    final full = _chosen.length >= widget.room;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(widget.note),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('friend-picker-search'),
            controller: _query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: tr('Tìm kiếm bạn bè...'),
              prefixIcon: const Icon(Icons.search_rounded),
            ),
          ),
        ),
        if (full)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              tr('Đã hết chỗ: chỉ còn thêm được {0} người.', [widget.room]),
              key: const Key('friend-picker-full'),
              style: const TextStyle(
                color: AppColors.redText,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        Expanded(
          child: found.isEmpty
              ? _message(tr('Không tìm thấy bạn bè phù hợp.'))
              : Material(
                  type: MaterialType.transparency,
                  child: ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (_, index) {
                      final friend = found[index];
                      final chosen = _chosen.contains(friend.id);
                      return CheckboxListTile(
                        key: ValueKey('friend-pick-${friend.id}'),
                        value: chosen,
                        secondary: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            AppUserAvatar(
                                avatarUrl: friend.avatarUrl, size: 40),
                            if (presence != null)
                              Positioned(
                                right: -3,
                                bottom: -3,
                                child: FriendPresenceDot(
                                  presence: presence.of(friend.id),
                                ),
                              ),
                          ],
                        ),
                        title: Text(
                          friend.displayName.trim().isEmpty
                              ? '@${friend.username}'
                              : friend.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: friend.username.isEmpty
                            ? null
                            : Text('@${friend.username}'),
                        onChanged: full && !chosen
                            ? null
                            : (_) => setState(() => chosen
                                ? _chosen.remove(friend.id)
                                : _chosen.add(friend.id)),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
