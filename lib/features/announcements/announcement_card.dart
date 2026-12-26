import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/app_language_provider.dart';
import '../../core/i18n/tr.dart';
import '../../core/utils/day_text.dart';
import '../../shared/navigation/popup_box.dart';
import '../../shared/widgets/ink_card.dart';
import '../../shared/widgets/sticker_button.dart';
import '../settings/data/gift_code_repository.dart';
import '../settings/presentation/widgets/gift_code_dialog.dart';
import 'announcement_provider.dart';

/// The newest message this person has not put away, or nothing at all.
class HomeAnnouncement extends ConsumerWidget {
  const HomeAnnouncement({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = [
      for (final item in ref.watch(announcementsProvider).valueOrNull ??
          const <Announcement>[])
        if (!item.closed) item,
    ];
    if (open.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnnouncementCard(
            key: ValueKey('home-announcement-${open.first.id}'),
            item: open.first,
            onClose: () =>
                ref.read(announcementsProvider.notifier).close(open.first.id),
          ),
          if (open.length > 1)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('home-announcements-more'),
                onPressed: () => context.push('/notifications'),
                child: Text(tr('Xem thêm {0} tin', [open.length - 1])),
              ),
            ),
        ],
      ),
    );
  }
}

class AnnouncementCard extends ConsumerWidget {
  const AnnouncementCard({super.key, required this.item, this.onClose});

  final Announcement item;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = ref.watch(appLanguageProvider);
    final body = item.bodyIn(language);
    final gift = item.gift;
    final route = item.route;
    const text = TextStyle(
      color: AppColors.ink,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.3,
    );
    return InkCard(
      color: gift == null ? AppColors.softWhite : AppColors.paleGold,
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: gift == null ? AppColors.blue : AppColors.pink,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2),
            ),
            child: Icon(
              gift == null
                  ? Icons.campaign_rounded
                  : Icons.card_giftcard_rounded,
              color: AppColors.ink,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  item.titleIn(language),
                  style: text.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (body.isNotEmpty) Text(body, style: text),
                if (gift != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    gift.kind == GiftKind.coins
                        ? tr('Mã {0}: {1} xu vàng', [gift.code, gift.amount])
                        : tr('Mã {0}: {1} ngày Deery Pro',
                            [gift.code, gift.amount]),
                    style: text.copyWith(fontWeight: FontWeight.w900),
                  ),
                ],
                Text(
                  tr('Đến hết ngày {0}', [dayText(item.endsAt)]),
                  style: text.copyWith(fontSize: 12.5),
                ),
                if (gift != null || route != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (gift != null)
                        switch (gift.state) {
                          AnnouncementGiftState.open => StickerButton(
                              key: ValueKey('announcement-gift-${item.id}'),
                              label: tr('Nhận quà'),
                              minHeight: 44,
                              fontSize: 15,
                              surfaceColor: AppColors.yellow,
                              onPressed: () => _receive(context, ref, gift),
                            ),
                          AnnouncementGiftState.received => GiftStateLabel(
                              Icons.check_circle_rounded, tr('Đã nhận quà')),
                          AnnouncementGiftState.over => GiftStateLabel(
                              Icons.block_rounded, tr('Quà đã hết')),
                        },
                      if (route != null)
                        StickerButton(
                          key: ValueKey('announcement-open-${item.id}'),
                          label: announcementRoutes()[route]!,
                          minHeight: 44,
                          fontSize: 15,
                          surfaceColor: AppColors.softWhite,
                          onPressed: () => openFromPopupBox(context, route),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (onClose != null)
            IconButton(
              key: const Key('announcement-close'),
              tooltip: tr('Đóng'),
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded, size: 22),
            )
          else
            const SizedBox(width: 6),
        ],
      ),
    );
  }

  Future<void> _receive(
    BuildContext context,
    WidgetRef ref,
    AnnouncementGift gift,
  ) async {
    // The card may be gone when the dialog closes.
    final notes = ref.read(announcementsProvider.notifier);
    final received = await openGiftCode(context, ref, code: gift.code);
    await notes.refresh();
    if (received != null) await notes.close(item.id);
  }
}

/// What stands in place of the button once a gift cannot be taken.
class GiftStateLabel extends StatelessWidget {
  const GiftStateLabel(this.icon, this.label, {super.key});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: AppColors.ink),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      );
}
