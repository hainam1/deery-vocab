import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../domain/shop_models.dart';
import 'pet_stage.dart';
import '../../../../core/i18n/tr.dart';

Color rarityColor(ShopRarity rarity) => switch (rarity) {
      ShopRarity.common => const Color(0xFFE8E3D3),
      ShopRarity.rare => const Color(0xFFA9DCFB),
      ShopRarity.epic => const Color(0xFFE3BDF3),
      ShopRarity.legendary => AppColors.yellow,
    };

class ShopItemTile extends StatelessWidget {
  const ShopItemTile({
    super.key,
    required this.item,
    required this.selected,
    required this.equipped,
    required this.onTap,
  });

  final ShopItem item;
  final bool selected;
  final bool equipped;
  final VoidCallback onTap;

  String get _rewardLabel =>
      item.isClassPrize ? tr('Quà lớp vô địch') : tr('Quà hành trình');

  @override
  Widget build(BuildContext context) {
    final status = equipped
        ? tr('Đang dùng')
        : item.isConsumable
            ? tr('Có {0}', [item.quantity])
            : tr('Đã có');
    return Semantics(
      button: true,
      selected: selected,
      label: '${tr(item.name)}, ${tr(item.rarity.label)}, '
          '${item.owned && !item.isConsumable ? status : item.isReward ? _rewardLabel : tr('{0} xu vàng', [
                  item.price
                ])}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.03 : 1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: InkCard(
            clip: true,
            padding: EdgeInsets.zero,
            borderWidth: selected ? 3.4 : 2,
            elevation: selected ? 5 : 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ColoredBox(
                    color: rarityColor(item.rarity),
                    child: Padding(
                      padding: item.isScenery
                          ? EdgeInsets.zero
                          : const EdgeInsets.only(top: 6),
                      child: item.onSale && !item.owned
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                ShopItemArt(item: item),
                                Positioned(
                                  left: 8,
                                  top: item.isScenery ? 8 : 2,
                                  child: _SaleTag(item: item),
                                ),
                              ],
                            )
                          : ShopItemArt(item: item),
                    ),
                  ),
                ),
                const Divider(height: 2, thickness: 2, color: AppColors.ink),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(item.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (item.isReward && !item.owned)
                            Flexible(
                              child: Text(
                                _rewardLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.mutedInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            )
                          else if (item.isConsumable || !item.owned)
                            CoinAmount(amount: item.price, size: 14),
                          if (item.onSale && !item.owned) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${item.listPrice}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.mutedInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                          ],
                          if (item.isConsumable) const Spacer(),
                          if (item.owned)
                            Flexible(
                              child: Text(
                                status,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: equipped
                                      ? const Color(0xFF2F7A00)
                                      : AppColors.mutedInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SaleTag extends StatelessWidget {
  const _SaleTag({required this.item});
  final ShopItem item;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.coral,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 1.6),
        ),
        child: Text(
          '-${((1 - item.price / item.listPrice) * 100).round()}%',
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
}
