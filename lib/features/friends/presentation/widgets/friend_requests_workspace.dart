import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../domain/entities/friend_entity.dart';
import '../providers/friend_requests_provider.dart';
import '../providers/friends_provider.dart';
import 'accepted_friends_list.dart';
import '../../../../core/i18n/tr.dart';

class FriendRequestsWorkspace extends ConsumerWidget {
  const FriendRequestsWorkspace({
    super.key,
    required this.owner,
    required this.acceptedChild,
    this.initialIndex = 0,
  });

  final FriendOwner owner;
  final Widget acceptedChild;
  final int initialIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(friendsOwnerProvider) != owner) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(friendRequestsProvider(owner));
    return DefaultTabController(
      length: 3,
      initialIndex: initialIndex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.softWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.ink, width: 2),
              boxShadow: const [
                BoxShadow(color: AppColors.ink, offset: Offset(0, 3)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Material(
                color: Colors.transparent,
                child: TabBar(
                  key: const Key('friend-requests-tabs'),
                  labelColor: AppColors.ink,
                  unselectedLabelColor: AppColors.mutedInk,
                  indicator: BoxDecoration(
                    color: AppColors.yellow,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  indicatorPadding: const EdgeInsets.all(4),
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                  tabs: [
                    Tab(
                      key: const Key('friend-incoming-tab'),
                      height: 48,
                      child: Semantics(
                        label: tr('Lời mời, {0} lời mời đang chờ',
                            [state.incomingCount]),
                        excludeSemantics: true,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                tr('Lời mời'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (state.incomingCount > 0) ...[
                              const SizedBox(width: 4),
                              Badge.count(
                                key: const Key('friend-incoming-badge'),
                                count: state.incomingCount,
                                backgroundColor: AppColors.coral,
                                textColor: AppColors.ink,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Tab(
                      key: const Key('friend-outgoing-tab'),
                      height: 48,
                      text: tr('Đã gửi'),
                    ),
                    Tab(
                      key: const Key('friend-accepted-tab'),
                      height: 48,
                      text: tr('Bạn bè'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _RequestPane(
                  owner: owner,
                  kind: FriendListKind.incoming,
                  state: state,
                ),
                _RequestPane(
                  owner: owner,
                  kind: FriendListKind.outgoing,
                  state: state,
                ),
                acceptedChild,
              ],
            ),
          ),
          if (state.message != null)
            Semantics(
              liveRegion: true,
              child: Material(
                color: AppColors.yellow,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.message!,
                            key: const Key('friend-request-message'),
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('friend-request-message-close'),
                          tooltip: tr('Đóng thông báo'),
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          onPressed: ref
                              .read(friendRequestsProvider(owner).notifier)
                              .clearMessage,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Requests inside the Friends screen: incoming ones open and ready to answer,
/// sent ones folded. Takes no space when there is nothing to show.
class FriendRequestsSection extends ConsumerWidget {
  const FriendRequestsSection({super.key, required this.owner});

  final FriendOwner owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(friendRequestsProvider(owner));
    final notifier = ref.read(friendRequestsProvider(owner).notifier);
    const headingStyle = TextStyle(
      fontFamily: 'Nunito',
      fontSize: 18,
      fontWeight: FontWeight.w900,
      color: AppColors.ink,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.message != null)
          FriendNotice(
            key: const Key('friend-request-message'),
            message: state.message!,
            actionLabel: tr('Đóng'),
            onAction: notifier.clearMessage,
          ),
        if (state.incoming.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Flexible(
                  child: Text(tr('Lời mời đang chờ'), style: headingStyle),
                ),
                const SizedBox(width: 8),
                InkTag(
                  key: const Key('friend-incoming-badge'),
                  label: '${state.incomingCount}',
                  color: AppColors.coral,
                ),
              ],
            ),
          ),
          for (final item in state.incoming)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _RequestCard(
                connection: item,
                decision: state.responding[item.profile.id],
                onRespond: (decision) =>
                    notifier.respond(item.profile.id, decision),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (state.outgoing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: InkCard(
              padding: EdgeInsets.zero,
              clip: true,
              child: Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  key: const Key('friend-outgoing-section'),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  iconColor: AppColors.ink,
                  collapsedIconColor: AppColors.ink,
                  title: Text(
                    '${tr('Lời mời bạn đã gửi')} (${state.outgoing.length})',
                    style: headingStyle.copyWith(fontSize: 15),
                  ),
                  children: [
                    for (final (index, item) in state.outgoing.indexed) ...[
                      if (index > 0)
                        const Divider(height: 22, color: Color(0xFFE2DCCB)),
                      _RequestCard(
                        connection: item,
                        decision: null,
                        framed: false,
                        onRespond: (_) {},
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RequestPane extends ConsumerWidget {
  const _RequestPane({
    required this.owner,
    required this.kind,
    required this.state,
  });

  final FriendOwner owner;
  final FriendListKind kind;
  final FriendRequestsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incoming = kind == FriendListKind.incoming;
    final loaded =
        incoming ? state.incomingCacheLoaded : state.outgoingCacheLoaded;
    final items = incoming ? state.incoming : state.outgoing;
    final error = incoming ? state.incomingError : state.outgoingError;
    final refreshing = state.refreshing.contains(kind);
    final notifier = ref.read(friendRequestsProvider(owner).notifier);

    if (!state.ready || !loaded) {
      return Center(
        child: _PaneStatus(
          key: const Key('friend-requests-loading'),
          icon: Icons.hourglass_top_rounded,
          text: tr('Đang đọc lời mời đã lưu…'),
          progress: true,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  incoming ? tr('Lời mời đang chờ') : tr('Lời mời bạn đã gửi'),
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.ink,
                  ),
                ),
              ),
              if (refreshing)
                const Padding(
                  padding: EdgeInsets.all(13),
                  child: SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                )
              else
                IconButton(
                  key: Key('friend-refresh-${kind.name}'),
                  tooltip: tr('Làm mới'),
                  constraints:
                      const BoxConstraints.tightFor(width: 48, height: 48),
                  onPressed: () => notifier.refresh(kind),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
        ),
        if (error != null)
          _ErrorBanner(
            message: error,
            onRetry: () => notifier.refresh(kind),
          ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: _PaneStatus(
                    key: Key('friend-${kind.name}-empty'),
                    icon: incoming
                        ? Icons.mark_email_read_outlined
                        : Icons.outbox_outlined,
                    text: incoming
                        ? tr('Bạn chưa có lời mời đang chờ.')
                        : tr('Bạn chưa gửi lời mời nào.'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => notifier.refresh(kind),
                  child: ListView.separated(
                    key: Key('friend-${kind.name}-list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 112),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _RequestCard(
                      connection: items[index],
                      decision: state.responding[items[index].profile.id],
                      onRespond: (decision) => notifier.respond(
                        items[index].profile.id,
                        decision,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.connection,
    required this.decision,
    required this.onRespond,
    this.framed = true,
  });

  final FriendConnection connection;
  final FriendDecision? decision;
  final ValueChanged<FriendDecision> onRespond;

  /// False inside another card, where a second outline would be noise.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final profile = connection.profile;
    final incoming =
        connection.state == FriendRelationshipState.incomingPending;
    final displayName = profile.displayName.trim().isEmpty
        ? '@${profile.username}'
        : profile.displayName;
    final avatar = profile.avatarUrl?.trim();
    return Semantics(
      key: ValueKey('friend-request-${profile.id}'),
      container: true,
      label: tr('{0}, username {1}, streak {2} ngày, cấp {3}', [
        displayName,
        profile.username,
        profile.streakDays,
        profile.userLevel
      ]),
      child: _frame(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AppUserAvatar(
                  avatarUrl: avatar,
                  size: 52,
                  backgroundColor: AppColors.paleGold,
                  borderColor: AppColors.ink,
                  borderWidth: 2,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                      Text(
                        '@${profile.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        tr('🔥 {0} ngày · Cấp {1}',
                            [profile.streakDays, profile.userLevel]),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (incoming)
              Row(
                children: [
                  Expanded(
                    child: _DecisionButton(
                      key: ValueKey('friend-accept-${profile.id}'),
                      label: tr('Chấp nhận'),
                      color: AppColors.lime,
                      busy: decision == FriendDecision.accept,
                      onPressed: decision == null
                          ? () => onRespond(FriendDecision.accept)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _DecisionButton(
                      key: ValueKey('friend-reject-${profile.id}'),
                      label: tr('Từ chối'),
                      color: AppColors.softWhite,
                      busy: decision == FriendDecision.reject,
                      onPressed: decision == null
                          ? () => onRespond(FriendDecision.reject)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: InkTag(
                  icon: Icons.schedule_send_rounded,
                  label: tr('Đã gửi · đang chờ phản hồi'),
                ),
              ),
            if (incoming) const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _frame(Widget child) => framed ? InkCard(child: child) : child;
}

class _DecisionButton extends StatelessWidget {
  const _DecisionButton({
    super.key,
    required this.label,
    required this.color,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null && !busy ? 0.55 : 1,
        child: SizedBox(
          height: 48,
          child: StickerButton(
            onPressed: onPressed,
            label: label,
            icon: busy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : null,
            surfaceColor: color,
            textColor: AppColors.ink,
            fontSize: 14,
            radius: 14,
            expand: true,
          ),
        ),
      );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('friend-requests-error'),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: AppColors.yellow.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.ink, width: 1.5),
        ),
        child: Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: AppColors.ink),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              key: const Key('friend-requests-retry'),
              onPressed: onRetry,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
              ),
              child: Text(tr('Thử lại')),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaneStatus extends StatelessWidget {
  const _PaneStatus({
    super.key,
    required this.icon,
    required this.text,
    this.progress = false,
  });

  final IconData icon;
  final String text;
  final bool progress;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (progress)
              const SizedBox.square(
                dimension: 30,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else
              Icon(icon, size: 42, color: AppColors.mutedInk),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
