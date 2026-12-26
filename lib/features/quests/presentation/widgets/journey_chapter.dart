import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/app_user_avatar.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';
import '../../../pet_shop/presentation/art/pet_avatar.dart';
import '../../../pet_shop/presentation/widgets/pet_stage.dart';
import '../../../pet_shop/presentation/widgets/shop_item_tile.dart';
import '../../domain/quest_models.dart';
import 'quest_avatar_badge.dart';
import 'quest_card.dart';

/// Scene behind each chapter, in walking order.
const _scenes = [
  'bg_meadow',
  'bg_autumn',
  'bg_beach',
  'bg_lantern',
  'bg_castle',
  'bg_aurora',
  'bg_concert',
  'bg_galaxy',
  'bg_balloons',
];

String _story(int chapter) => switch (chapter) {
      1 => tr('Bạn đồng hành đã sẵn sàng. Hãy bước những bước đầu tiên.'),
      2 => tr('Mỗi từ bạn nhớ là một chiếc lá mới trong khu rừng.'),
      3 => tr('Tiếng trống vang lên. Hòn đảo đang chờ người thử thách.'),
      4 => tr('Mỗi bức ảnh bạn quét thắp sáng thêm một ngọn đèn.'),
      5 => tr('Đường lên đỉnh dài, nhưng ngày nào cũng gần thêm một chút.'),
      6 => tr('Chỉ người bền bỉ nhất mới gặp được Capy Vàng.'),
      7 => tr('Đèn sân khấu đã bật. Luyện nhiều rồi, giờ là lúc tỏa sáng.'),
      8 => tr('Mỗi từ mới là một giọt nhiên liệu bay tới các vì sao.'),
      9 => tr('Cuối cầu vồng là phần thưởng quý nhất của cả hành trình.'),
      _ => '',
    };

/// One chapter of the journey: a scene, its steps and the gift at the end.
class JourneyChapter extends StatelessWidget {
  const JourneyChapter({
    super.key,
    required this.chapter,
    required this.quests,
    required this.current,
    required this.loadout,
    required this.busy,
    required this.onClaim,
    required this.onOpen,
  });

  final int chapter;
  final List<Quest> quests;
  final bool current;
  final Map<String, String> loadout;
  final bool busy;
  final ValueChanged<Quest> onClaim;
  final ValueChanged<Quest> onOpen;

  @override
  Widget build(BuildContext context) {
    final gift = quests.where((quest) => quest.isChest).firstOrNull;
    final locked = !quests.first.unlocked;
    final scene = _scenes[(chapter - 1).clamp(0, _scenes.length - 1)];
    return Padding(
      key: ValueKey('journey-chapter-$chapter'),
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkCard(
            padding: EdgeInsets.zero,
            radius: 22,
            borderWidth: 2.5,
            clip: true,
            child: SizedBox(
              height: current ? 190 : 108,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (current)
                    PetStage(
                      loadout: {...loadout, 'background': scene},
                      mood: gift?.ready == true ? PetMood.happy : PetMood.calm,
                    )
                  else
                    SceneArt(backgroundId: scene),
                  if (locked) const ColoredBox(color: Color(0x99FAF6EA)),
                  Positioned(
                    left: 12,
                    top: 12,
                    right: 12,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: _Label(
                              text: tr('Chương {0}: {1}',
                                  [chapter, tr(gift?.title ?? '')]),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (locked || gift?.claimed == true)
                          _Badge(
                            icon: locked
                                ? Icons.lock_rounded
                                : Icons.check_rounded,
                            color:
                                locked ? AppColors.softWhite : AppColors.mint,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _story(chapter),
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 10),
          if (!locked)
            for (final quest in quests)
              // A finished chapter keeps only what can still be earned.
              if (!quest.isChest && (gift?.claimed != true || !quest.claimed))
                QuestCard(
                  quest: quest,
                  busy: busy,
                  onClaim: () => onClaim(quest),
                  onOpen: () => onOpen(quest),
                ),
          if (locked)
            for (final quest in quests)
              if (!quest.isChest && quest.avatar != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: QuestAvatarBadge(avatar: quest.avatar!),
                ),
          if (gift?.reward != null)
            _GiftCard(
              gift: gift!,
              locked: locked,
              busy: busy,
              onClaim: () => onClaim(gift),
            ),
        ],
      ),
    );
  }
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({
    required this.gift,
    required this.locked,
    required this.busy,
    required this.onClaim,
  });

  final Quest gift;
  final bool locked;
  final bool busy;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final item = gift.reward!;
    return InkCard(
      padding: EdgeInsets.zero,
      clip: true,
      color: gift.ready ? AppColors.paleGold : AppColors.softWhite,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 92,
              color: rarityColor(gift.avatar?.rarity ?? item.rarity),
              alignment: Alignment.center,
              child: SizedBox.square(
                dimension: 92,
                child: gift.avatar == null
                    ? ShopItemArt(item: item)
                    : Center(
                        child: AppUserAvatar(
                          avatarUrl: petAvatarUrl(gift.avatar!.id),
                          size: 76,
                        ),
                      ),
              ),
            ),
            Container(width: 2, color: AppColors.ink),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Quà cuối chương'),
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      tr(gift.avatar?.name ?? item.name),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (gift.avatar != null)
                      Text(
                        tr('Kèm theo: {0}', [tr(item.name)]),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (!locked && !gift.claimed && !gift.ready) ...[
                      const SizedBox(height: 6),
                      QuestProgressBar(value: gift.progress, goal: gift.goal),
                      const SizedBox(height: 4),
                      Text(
                        trServer(gift.detail),
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (gift.ready) ...[
                      const SizedBox(height: 8),
                      StickerButton(
                        key: Key('quest-claim-${gift.id}'),
                        label: tr('Mở quà'),
                        minHeight: 48,
                        fontSize: 14,
                        expand: true,
                        surfaceColor: AppColors.duoGreen,
                        borderColor: AppColors.ink,
                        onPressed: busy ? null : onClaim,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (gift.claimed)
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: const Color(0xFF2F7A00),
                  size: 30,
                  semanticLabel: tr('Đã nhận'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.softWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Icon(icon, size: 19, color: AppColors.ink),
      );
}
