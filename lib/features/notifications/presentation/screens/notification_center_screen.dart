import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../shared/navigation/popup_box.dart';
import '../../../../shared/widgets/app_back_button.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../announcements/announcement_card.dart';
import '../../../announcements/announcement_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../settings/data/gift_code_repository.dart';
import '../../../settings/presentation/widgets/gift_code_dialog.dart';
import '../providers/my_gifts_provider.dart';
import '../providers/notification_provider.dart';
import '../../../../core/i18n/tr.dart';

class NotificationCenterScreen extends ConsumerWidget {
  const NotificationCenterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final items = notifications.valueOrNull;
    // Messages to everyone stay on top until they end, also once put away.
    final news = ref.watch(announcementsProvider).valueOrNull ?? const [];
    final gifts = ref.watch(myGiftsProvider);
    final source = ref.read(notificationSourceProvider);

    Future<bool> run(Future<void> Function() action) async {
      try {
        await action();
        return true;
      } catch (error) {
        if (context.mounted) {
          showTopNotification(
            context,
            SnackBar(content: Text(serverErrorMessage(error))),
          );
        }
        return false;
      }
    }

    return GraphPaperScaffold(
      maxContentWidth: 760,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  const AppBackButton(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      tr('Thông báo'),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (items?.any((item) => !item.isRead) ?? false)
                    TextButton(
                      key: const Key('notifications-read-all'),
                      onPressed: () {
                        final owner =
                            ref.read(authProvider).asData?.value?.user.id;
                        if (owner != null) {
                          run(() => source.markAllAsRead(owner));
                        }
                      },
                      child: Text(tr('Đọc tất cả')),
                    ),
                ],
              ),
            ),
            Expanded(
              child: items == null
                  ? notifications.hasError
                      ? InkMessage(
                          icon: Icons.cloud_off_rounded,
                          title: tr('Chưa tải được thông báo'),
                          detail: serverErrorMessage(notifications.error!),
                          action: TextButton(
                            onPressed: () =>
                                ref.invalidate(notificationsProvider),
                            child: Text(tr('Thử lại')),
                          ),
                        )
                      : const Center(child: CircularProgressIndicator())
                  : items.isEmpty && news.isEmpty
                      ? InkMessage(
                          icon: Icons.notifications_none_rounded,
                          title: tr('Chưa có thông báo nào'),
                          detail: tr(
                              'Lời mời kết bạn, thách đấu và phần thưởng sẽ hiện ở đây.'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          itemCount: news.length + items.length,
                          itemBuilder: (_, index) {
                            if (index < news.length) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 11),
                                child: AnnouncementCard(item: news[index]),
                              );
                            }
                            final item = items[index - news.length];
                            final gift = gifts.valueOrNull?[item.id];
                            // Deleting it would throw the gift away.
                            final canDelete = item.type != 'gift' ||
                                gifts.hasValue &&
                                    gift?.state != MyGiftState.open;
                            Future<void> receive() async {
                              await openGiftCode(
                                context,
                                ref,
                                code: gift!.code,
                              );
                              if (context.mounted) {
                                ref.invalidate(myGiftsProvider);
                              }
                            }

                            return Dismissible(
                              key: ValueKey('notification-${item.id}'),
                              direction: canDelete
                                  ? DismissDirection.horizontal
                                  : DismissDirection.none,
                              background: const ColoredBox(
                                color: AppColors.coral,
                                child: Center(
                                  child: Icon(Icons.delete_outline_rounded),
                                ),
                              ),
                              confirmDismiss: (_) =>
                                  run(() => source.delete(item.id)),
                              onDismissed: (_) =>
                                  ref.invalidate(notificationsProvider),
                              child: _NotificationTile(
                                item: item,
                                gift: gift,
                                onReceive: receive,
                                onTap: () {
                                  if (gift?.state == MyGiftState.open) {
                                    receive();
                                    return;
                                  }
                                  if (!item.isRead) {
                                    run(() => source.markAsRead(item.id));
                                  }
                                  final route = item.route;
                                  if (route != null) {
                                    openFromPopupBox(context, route);
                                  }
                                },
                                onDelete: !canDelete
                                    ? null
                                    : () async {
                                        if (await run(
                                            () => source.delete(item.id))) {
                                          ref.invalidate(notificationsProvider);
                                        }
                                      },
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.gift,
    required this.onReceive,
    required this.onTap,
    required this.onDelete,
  });

  final AppNotification item;

  /// Only for a gift that has to be taken here.
  final MyGift? gift;
  final VoidCallback onReceive;
  final VoidCallback onTap;

  /// Null while the notification still holds a gift.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final gift = this.gift;
    final isFresh = !item.isRead || gift?.state == MyGiftState.open;
    final (icon, color) = switch (item.type) {
      'friend' => (Icons.group_rounded, AppColors.mint),
      'arena' => (Icons.sports_esports_rounded, AppColors.duoOrange),
      'hunt' => (Icons.photo_camera_rounded, AppColors.lavender),
      'class' => (Icons.emoji_events_rounded, AppColors.yellow),
      'duo' => (Icons.egg_rounded, AppColors.pink),
      'challenge' => (Icons.bolt_rounded, AppColors.coral),
      'streak' => (Icons.local_fire_department_rounded, AppColors.coral),
      'gift' => (Icons.card_giftcard_rounded, AppColors.pink),
      _ => (Icons.notifications_rounded, AppColors.blue),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: InkCard(
          color: isFresh ? AppColors.paleGold : AppColors.softWhite,
          elevation: isFresh ? 3 : 1,
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 1.8),
                ),
                child: Icon(icon, size: 22, color: AppColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trServer(item.title),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: isFresh ? FontWeight.w900 : FontWeight.w800,
                      ),
                    ),
                    if (gift != null)
                      _GiftLines(
                        key: ValueKey('notification-gift-${item.id}'),
                        gift: gift,
                        onReceive: onReceive,
                      )
                    else if (item.body.isNotEmpty)
                      Text(
                        trServer(item.body),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 3),
                    Text(
                      notificationAge(item.createdAt, DateTime.now()),
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDelete == null)
                const SizedBox(width: 8)
              else
                IconButton(
                  tooltip: tr('Xóa thông báo'),
                  onPressed: onDelete,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is in the gift, and the button that takes it like a typed code.
class _GiftLines extends StatelessWidget {
  const _GiftLines({super.key, required this.gift, required this.onReceive});

  final MyGift gift;
  final VoidCallback onReceive;

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(
      color: AppColors.ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gift.kind == GiftKind.coins
              ? tr('+{0} xu vàng', [gift.amount])
              : tr('{0} ngày Deery Pro', [gift.amount]),
          style: text.copyWith(fontSize: 18, fontWeight: FontWeight.w900),
        ),
        ...switch (gift.state) {
          MyGiftState.open => [
              Text(
                tr('Nhận trước ngày {0}', [dayText(gift.expiresAt)]),
                style: text,
              ),
              const SizedBox(height: 8),
              StickerButton(
                label: tr('Nhận quà'),
                minHeight: 44,
                fontSize: 15,
                surfaceColor: AppColors.yellow,
                onPressed: onReceive,
              ),
              const SizedBox(height: 4),
            ],
          MyGiftState.received => [
              GiftStateLabel(Icons.check_circle_rounded, tr('Đã nhận quà')),
            ],
          MyGiftState.over => [
              GiftStateLabel(Icons.block_rounded, tr('Quà đã hết hạn')),
            ],
        },
      ],
    );
  }
}

String notificationAge(DateTime value, DateTime now) {
  final age = now.difference(value);
  if (age.inMinutes < 1) return tr('Vừa xong');
  if (age.inHours < 1) return tr('{0} phút trước', [age.inMinutes]);
  if (age.inDays < 1) return tr('{0} giờ trước', [age.inHours]);
  if (age.inDays < 7) return tr('{0} ngày trước', [age.inDays]);
  return '${value.day}/${value.month}/${value.year}';
}
