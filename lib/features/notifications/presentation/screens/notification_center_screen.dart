import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../../../../core/i18n/tr.dart';

class NotificationCenterScreen extends ConsumerWidget {
  const NotificationCenterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);
    final items = notifications.valueOrNull;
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
                  IconButton(
                    tooltip: tr('Quay lại'),
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/home'),
                    icon: const Icon(Icons.arrow_back_rounded, size: 28),
                  ),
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
                  : items.isEmpty
                      ? InkMessage(
                          icon: Icons.notifications_none_rounded,
                          title: tr('Chưa có thông báo nào'),
                          detail: tr(
                              'Lời mời kết bạn, thách đấu và phần thưởng sẽ hiện ở đây.'),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                          itemCount: items.length,
                          itemBuilder: (_, index) {
                            final item = items[index];
                            return Dismissible(
                              key: ValueKey('notification-${item.id}'),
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
                                onTap: () {
                                  if (!item.isRead) {
                                    run(() => source.markAsRead(item.id));
                                  }
                                  final route = item.route;
                                  if (route != null) context.push(route);
                                },
                                onDelete: () async {
                                  if (await run(() => source.delete(item.id))) {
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
    required this.onTap,
    required this.onDelete,
  });

  final AppNotification item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (item.type) {
      'friend' => (Icons.group_rounded, AppColors.mint),
      'arena' => (Icons.sports_esports_rounded, AppColors.duoOrange),
      'streak' => (Icons.local_fire_department_rounded, AppColors.coral),
      _ => (Icons.notifications_rounded, AppColors.blue),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: InkCard(
          color: item.isRead ? AppColors.softWhite : AppColors.paleGold,
          elevation: item.isRead ? 1 : 3,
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
                        fontWeight:
                            item.isRead ? FontWeight.w800 : FontWeight.w900,
                      ),
                    ),
                    if (item.body.isNotEmpty)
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

String notificationAge(DateTime value, DateTime now) {
  final age = now.difference(value);
  if (age.inMinutes < 1) return tr('Vừa xong');
  if (age.inHours < 1) return tr('{0} phút trước', [age.inMinutes]);
  if (age.inDays < 1) return tr('{0} giờ trước', [age.inHours]);
  if (age.inDays < 7) return tr('{0} ngày trước', [age.inDays]);
  return '${value.day}/${value.month}/${value.year}';
}
