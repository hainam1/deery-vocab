import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/art/pet_avatar.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../../pet_shop/presentation/widgets/shop_item_tile.dart';
import '../../domain/quest_models.dart';

enum QuestRewardUse { wear, avatar }

/// Shows what was just earned. Resolves to the way it is used at once, or null.
class QuestRewardDialog extends StatelessWidget {
  const QuestRewardDialog({
    super.key,
    required this.quest,
  });

  final Quest quest;

  @override
  Widget build(BuildContext context) {
    final avatar = quest.avatar;
    // The picture is the bigger prize: a skill or a coin sum comes with it.
    final item = quest.reward;
    final name = avatar?.name ?? item!.name;
    final description = avatar?.description ?? item!.description;
    final rarity = avatar?.rarity ?? item!.rarity;
    final use = avatar != null
        ? QuestRewardUse.avatar
        : item!.slot != null
            ? QuestRewardUse.wear
            : null;
    return AlertDialog(
      scrollable: true,
      title: Text(tr('Quà của bạn đây!'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .6, end: 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 520),
            curve: Curves.elasticOut,
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: InkCard(
              color: rarityColor(rarity),
              padding: EdgeInsets.zero,
              clip: true,
              child: SizedBox(
                height: 170,
                width: double.infinity,
                child: avatar != null
                    ? Center(
                        child: AppUserAvatar(
                          avatarUrl: petAvatarUrl(avatar.id),
                          size: 146,
                          borderWidth: 3,
                        ),
                      )
                    : ShopItemArt(item: item!),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            tr(name),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            trServer(description),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (avatar != null && item != null) ...[
            const SizedBox(height: 10),
            Text(
              tr('Kèm theo: {0}', [tr(item.name)]),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if (quest.coins > 0) ...[
            const SizedBox(height: 12),
            CoinAmount(amount: quest.coins, size: 18),
          ],
        ],
      ),
      actions: [
        StickerButton(
          label: use != null ? tr('Để sau') : tr('Tuyệt vời'),
          surfaceColor: use != null ? AppColors.softWhite : AppColors.yellow,
          minHeight: 48,
          fontSize: 14,
          onPressed: () => Navigator.pop(context),
        ),
        if (use != null)
          StickerButton(
            key: const Key('quest-reward-wear'),
            label: use == QuestRewardUse.avatar
                ? tr('Dùng làm avatar')
                : tr('Dùng ngay'),
            surfaceColor: AppColors.duoGreen,
            minHeight: 48,
            fontSize: 14,
            onPressed: () => Navigator.pop(context, use),
          ),
      ],
    );
  }
}
