// FR-FRND-01: Bảng xếp hạng bạn bè + danh sách bạn bè

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../guide/guide_button.dart';
import '../../../guide/guide_pages.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../shared/navigation/bottom_nav_bar.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../chat/domain/operational_chat.dart';
import '../../../chat/presentation/operational_chat_provider.dart';
import '../../../home/presentation/providers/period_yuzu_leaderboard_provider.dart';
import '../../../home/presentation/widgets/mini_leaderboard_podium.dart';
import '../../../solo_arena/domain/arena_models.dart';
import '../../domain/entities/friend_entity.dart';
import '../providers/accepted_friends_provider.dart';
import '../providers/friend_activity_provider.dart';
import '../providers/friend_presence_provider.dart';
import '../providers/friend_requests_provider.dart';
import '../providers/friends_provider.dart';
import '../widgets/accepted_friends_list.dart';
import '../widgets/add_friend_sheet.dart';
import '../widgets/friend_contact_dialog.dart';
import '../widgets/friend_presence_dot.dart';
import '../widgets/friend_requests_workspace.dart';
import '../../../../core/i18n/tr.dart';

/// Friends & Leaderboard screen matching the Neo-brutalist EdTech presentation.
class FriendsLeaderboardScreen extends ConsumerWidget {
  const FriendsLeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chatOwner = ref.watch(operationalChatEnabledProvider)
        ? ref.watch(operationalChatOwnerProvider)
        : null;
    final friendOwner = ref.watch(friendsOwnerProvider);

    if (friendOwner == null) {
      return GraphPaperScaffold(
        body: SafeArea(
          child: chatOwner != null
              ? _AcceptedFriendsLegacyView(owner: chatOwner)
              : const _FriendsUnavailableView(),
        ),
        bottomNavigationBar: const BottomNavBar(),
      );
    }

    final acceptedState = ref.watch(acceptedFriendsProvider(friendOwner));
    // The ranking is built from accepted friends, so it follows the list.
    ref.listen(acceptedFriendsProvider(friendOwner), (previous, next) {
      if (previous == null || !previous.cacheLoaded) return;
      final before = {for (final item in previous.items) item.profile.id};
      final after = {for (final item in next.items) item.profile.id};
      if (!setEquals(before, after)) {
        ref.invalidate(periodYuzuLeaderboardProvider);
        ref.invalidate(friendsPresenceProvider(friendOwner));
        ref.invalidate(friendActivityProvider(friendOwner));
      }
    });
    final presence =
        ref.watch(friendsPresenceProvider(friendOwner)).valueOrNull;
    final chatAccess = ref.watch(friendChatAccessProvider(friendOwner));
    final friendsNotifier =
        ref.read(acceptedFriendsProvider(friendOwner).notifier);
    final requestsNotifier =
        ref.read(friendRequestsProvider(friendOwner).notifier);
    final storeFailed = ref.watch(friendsRepositoryProvider(friendOwner)
        .select((repository) => repository.hasError));
    final loadError = (storeFailed
            ? tr('Chưa thể kết nối dịch vụ Bạn bè. Hãy thử lại.')
            : null) ??
        acceptedState.error ??
        ref.watch(friendRequestsProvider(friendOwner)
            .select((state) => state.incomingError ?? state.outgoingError));
    Future<void> refreshAll() async {
      if (storeFailed) {
        ref.invalidate(friendsRepositoryProvider(friendOwner));
        return;
      }
      ref.invalidate(friendsPresenceProvider(friendOwner));
      ref.invalidate(friendActivityProvider(friendOwner));
      await Future.wait([
        friendsNotifier.refresh(),
        requestsNotifier.refreshAll(),
      ]);
    }

    // Only real friends befriended on DB
    final order = ref.watch(friendOrderProvider);
    final activity = order == FriendOrder.recentActivity
        ? ref.watch(friendActivityProvider(friendOwner))
        : null;
    final realFriends = switch (activity?.valueOrNull) {
      null => acceptedState.items,
      final ids => sortFriendsByActivity(acceptedState.items, ids),
    };
    final totalDisplayCount = realFriends.length;

    return GraphPaperScaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refreshAll,
          child: SingleChildScrollView(
            key: const Key('accepted-friends-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),

                // 1. Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('Bạn bè'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
// The side menu has it too.
                      if (!SideNavScope.of(context))
                        StickerButton(
                          key: const Key('friends-open-groups'),
                          label: tr('Lớp học'),
                          onPressed: () => context.push('/groups'),
                          icon: const Icon(Icons.school_rounded, size: 24),
                          surfaceColor: AppColors.softWhite,
                          radius: 14,
                          minHeight: 48,
                          fontSize: 15,
                        ),
                      const SizedBox(width: 8),
                      const GuideButton(GuidePage.friends),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. Ranking
                Padding(
                  key: const Key('friends-leaderboard-podium'),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _FriendsRanking(ownerId: friendOwner.userId),
                ),

                const SizedBox(height: 20),
                if (loadError != null)
                  FriendNotice(
                    key: const Key('friends-load-error'),
                    message: loadError,
                    actionLabel: tr('Thử lại'),
                    onAction: refreshAll,
                  ),
                FriendRequestsSection(owner: friendOwner),

                // 3. Section Header: "Danh sách Bạn Bè (X)" + "+ Thêm bạn"
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        // Shrinks so the count stays visible.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            tr('Danh sách Bạn Bè ({0})', [totalDisplayCount]),
                            key: const Key('friend-list-heading'),
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StickerButton(
                        key: const Key('open-add-friend'),
                        onPressed: () => showAddFriendSheet(
                          context,
                          owner: friendOwner,
                        ),
                        label: tr('Thêm bạn'),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        surfaceColor: AppColors.yellow,
                        edgeColor: AppColors.duoOrange,
                        fontSize: 13,
                        minHeight: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ),
                ),

                if (totalDisplayCount > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final (value, label) in [
                          (FriendOrder.usual, tr('Mới kết bạn')),
                          (FriendOrder.recentActivity, tr('Hoạt động gần đây')),
                        ])
                          ChoiceChip(
                            key: Key('friend-order-${value.name}'),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            showCheckmark: false,
                            selected: order == value,
                            selectedColor: AppColors.paleGold,
                            backgroundColor: AppColors.softWhite,
                            label: Text(label),
                            onSelected: (_) {
                              ref.invalidate(
                                  friendActivityProvider(friendOwner));
                              ref.read(friendOrderProvider.notifier).state =
                                  value;
                            },
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),

                if (activity?.hasError ?? false)
                  FriendNotice(
                    key: const Key('friend-order-failed'),
                    message: tr(
                        'Chưa xếp được theo hoạt động. Kiểm tra mạng rồi thử lại.'),
                    actionLabel: tr('Thử lại'),
                    onAction: () =>
                        ref.invalidate(friendActivityProvider(friendOwner)),
                  ),
                if (acceptedState.message != null)
                  FriendNotice(
                    key: const Key('accepted-friends-message'),
                    message: acceptedState.message!,
                    actionLabel: tr('Đóng'),
                    onAction: friendsNotifier.clearMessage,
                  ),
                if (realFriends.isNotEmpty &&
                    chatAccess.availability ==
                        FriendChatAvailability.ownLanguageProfileRequired)
                  FriendChatAvailabilityBanner(
                    availability: chatAccess.availability,
                  ),

                // 4. Friend items list (only real friends from DB)
                if (realFriends.isEmpty &&
                    (storeFailed || acceptedState.error != null))
                  // The notice above explains it; an empty list is not known.
                  const SizedBox.shrink()
                else if (realFriends.isEmpty &&
                    (!acceptedState.ready ||
                        !acceptedState.cacheLoaded ||
                        acceptedState.refreshing))
                  const Padding(
                    key: Key('friends-list-loading'),
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (realFriends.isEmpty)
                  _buildEmptyFriendsList()
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: realFriends.length,
                    itemBuilder: (context, index) {
                      final conn = realFriends[index];
                      final isOpening =
                          acceptedState.openingPeerId == conn.profile.id;

                      return _buildFriendCard(
                        context: context,
                        ref: ref,
                        owner: friendOwner,
                        connection: conn,
                        presence: presence?.of(conn.profile.id),
                        isOpening: isOpening,
                        onOpenChat: (chatAccess.canOpen &&
                                acceptedState.openingPeerId == null)
                            ? () async {
                                final openDirect = chatAccess.openDirectChat;
                                if (openDirect == null) return;
                                final conversationId =
                                    await friendsNotifier.openChat(
                                  peerId: conn.profile.id,
                                  openDirectChat: openDirect,
                                );
                                if (conversationId != null &&
                                    context.mounted &&
                                    ref.read(friendsOwnerProvider) ==
                                        friendOwner) {
                                  final owner = ref.read(
                                    operationalChatOwnerProvider,
                                  );
                                  if (owner != null) {
                                    ref
                                        .read(
                                          operationalChatMailboxControllerProvider
                                              .notifier,
                                        )
                                        .open(
                                          owner: owner,
                                          conversationId: conversationId,
                                          peerId: conn.profile.id,
                                        );
                                  }
                                }
                              }
                            : null,
                      );
                    },
                  ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const BottomNavBar(),
    );
  }

  /// Builds an empty state container when user has no accepted friends yet.
  Widget _buildEmptyFriendsList() => InkStateCard(
        icon: Icons.group_add_rounded,
        title: tr('Chưa có bạn bè nào'),
        message: tr('Nhấn "+ Thêm bạn" để tìm kiếm và kết bạn nhé!'),
      );

  /// Builds a card for a real accepted friend.
  Widget _buildFriendCard({
    required BuildContext context,
    required WidgetRef ref,
    required FriendOwner owner,
    required FriendConnection connection,
    required FriendPresence? presence,
    required bool isOpening,
    required VoidCallback? onOpenChat,
  }) {
    final profile = connection.profile;
    final displayName = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim()
        : '@${profile.username}';

    return Semantics(
      key: ValueKey('accepted-friend-${profile.id}'),
      container: true,
      label: tr('{0}, username {1}, {2} điểm, streak {3} ngày, cấp {4}', [
        displayName,
        profile.username,
        profile.studyPoints,
        profile.streakDays,
        profile.userLevel
      ]),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: InkCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final identity = _FriendIdentity(
                profile: profile,
                displayName: displayName,
                presence: presence,
                onTap: () => showFriendContactDialog(
                  context,
                  owner: owner,
                  profile: profile,
                ),
              );
              final chat = Opacity(
                opacity: onOpenChat == null && !isOpening ? 0.55 : 1,
                child: SizedBox(
                  height: 48,
                  child: StickerButton(
                    key: ValueKey('accepted-friend-chat-${profile.id}'),
                    onPressed: isOpening ? null : onOpenChat,
                    icon: isOpening
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.forum_rounded, size: 18),
                    label: 'Chat',
                    surfaceColor: AppColors.softWhite,
                    fontSize: 14,
                    radius: 14,
                    expand: true,
                  ),
                ),
              );
              final solo = SizedBox(
                height: 48,
                child: StickerButton(
                  key: ValueKey('accepted-friend-solo-${profile.id}'),
                  onPressed: () => context.push(
                    '/solo-arena',
                    extra: ArenaFriend(
                      id: profile.id,
                      name: displayName,
                      avatarUrl: profile.avatarUrl,
                    ),
                  ),
                  icon: const Icon(Icons.sports_esports_rounded, size: 18),
                  label: 'Solo',
                  surfaceColor: AppColors.yellow,
                  edgeColor: AppColors.duoOrange,
                  fontSize: 14,
                  radius: 14,
                  expand: true,
                ),
              );
              if (constraints.maxWidth >= 480) {
                return Row(
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 12),
                    SizedBox(width: 112, child: chat),
                    const SizedBox(width: 12),
                    SizedBox(width: 112, child: solo),
                    const SizedBox(width: 4),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  identity,
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: chat),
                      const SizedBox(width: 14),
                      Expanded(child: solo),
                      const SizedBox(width: 4),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FriendIdentity extends StatelessWidget {
  const _FriendIdentity({
    required this.profile,
    required this.displayName,
    required this.presence,
    required this.onTap,
  });

  final FriendPublicProfile profile;
  final String displayName;

  /// Null while it is not known; then there is no dot.
  final FriendPresence? presence;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('accepted-friend-profile-${profile.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AppUserAvatar(
                    avatarUrl: profile.avatarUrl,
                    size: 52,
                    backgroundColor: AppColors.paleGold,
                    borderColor: AppColors.ink,
                    borderWidth: 2,
                  ),
                  if (presence case final presence?)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: FriendPresenceDot(
                        key: ValueKey('friend-presence-${profile.id}'),
                        presence: presence,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        InkTag(
                          label: '🔥 ${profile.streakDays}',
                          color: const Color(0xFFFFE6DE),
                        ),
                        InkTag(label: '⭐ ${profile.studyPoints}'),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink),
            ],
          ),
        ),
      );
}

class _FriendsUnavailableView extends StatelessWidget {
  const _FriendsUnavailableView();

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: InkStateCard(
            icon: Icons.groups_rounded,
            title: tr('Bạn bè chưa sẵn sàng'),
            message: tr('Tính năng Bạn bè chưa được bật cho môi trường này.'),
          ),
        ),
      );
}

/// Explicit Friends navigation only; default/Production UI stays unchanged.
class _AcceptedFriendsLegacyView extends ConsumerWidget {
  const _AcceptedFriendsLegacyView({required this.owner});
  final ChatOwner owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(operationalChatOwnerProvider) != owner) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Bạn bè'),
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      tr('Bạn bè đã chấp nhận'),
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        color: AppColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              StickerButton(
                semanticLabel: tr('Làm mới bạn bè'),
                icon: const Icon(Icons.refresh_rounded),
                minHeight: 48,
                onPressed: () =>
                    ref.invalidate(operationalChatFriendsProvider(owner)),
              ),
            ],
          ),
        ),
        Expanded(
          child: ref.watch(operationalChatFriendsProvider(owner)).when(
                skipLoadingOnRefresh: false,
                skipLoadingOnReload: false,
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      tr('Chưa tải được bạn bè. Cần mạng; bấm làm mới để thử lại.'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                data: (ids) => ids.isEmpty
                    ? Center(child: Text(tr('Chưa có bạn bè đã chấp nhận.')))
                    : ListView.builder(
                        key: const Key('accepted-friends-list'),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
                        itemCount: ids.length,
                        itemBuilder: (context, index) {
                          final id = ids[index];
                          return Card(
                            color: AppColors.softWhite,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(
                                color: AppColors.ink,
                                width: 2,
                              ),
                            ),
                            child: ListTile(
                              key: ValueKey('accepted-friend-$id'),
                              leading: const Icon(Icons.person_outline),
                              title: Text(
                                tr('Bạn · {0}', [id.substring(id.length - 8)]),
                              ),
                              subtitle: Text(
                                id,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Tooltip(
                                message: tr('Đã chấp nhận'),
                                child: const Icon(
                                  Icons.check_circle_outline,
                                  color: AppColors.darkGreen,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
        ),
      ],
    );
  }
}

/// The whole ranking, for the same periods as on Home.
class _FriendsRanking extends ConsumerWidget {
  const _FriendsRanking({required this.ownerId});

  final String ownerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(selectedLeaderboardPeriodProvider);
    final ranking = ref.watch(periodYuzuLeaderboardProvider(period));
    final value = ranking.valueOrNull;
    return MiniLeaderboardPodium(
      entries: value?.entries ?? const [],
      showEveryone: true,
      ownerId: ownerId,
      lastUpdatedAt: value?.updatedAt,
      period: period,
      onPeriodChanged: (value) =>
          ref.read(selectedLeaderboardPeriodProvider.notifier).state = value,
      isLoading: ranking.isLoading,
      hasError: ranking.hasError,
    );
  }
}
