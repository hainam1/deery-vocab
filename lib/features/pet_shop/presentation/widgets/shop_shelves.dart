import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../quests/domain/quest_models.dart';
import '../../../quests/presentation/widgets/quest_card.dart';
import '../../domain/shop_models.dart';
import 'pet_stage.dart';
import 'shop_item_tile.dart';

/// A shop tab: the front window, one item category, or the collections.
enum ShopSection {
  featured('Nổi bật'),
  pet('Thú cưng', ShopCategory.pet),
  accessory('Phụ kiện', ShopCategory.accessory),
  companion('Bạn nhỏ', ShopCategory.companion),
  background('Bối cảnh', ShopCategory.background),
  map('Bản đồ', ShopCategory.map),
  effect('Hiệu ứng', ShopCategory.effect),
  skill('Kỹ năng', ShopCategory.skill),
  collections('Bộ sưu tập');

  const ShopSection(this.label, [this.category]);
  final String label;
  final ShopCategory? category;
}

const accessorySlots = {
  'head': 'Đội đầu',
  'face': 'Trên mặt',
  'neck': 'Quanh cổ',
  'back': 'Sau lưng',
  'hand': 'Cầm tay',
};

/// The three shelves of the front window, in display order.
List<(String title, List<ShopItem> items)> featuredShelves(ShopState shop) {
  final affordable = shop.items
      .where((item) =>
          !item.owned &&
          !item.isReward &&
          !item.isConsumable &&
          !item.onSale &&
          item.price <= shop.balance)
      .toList()
    ..sort((a, b) => b.price.compareTo(a.price));
  return [
    (
      tr('Ưu đãi hôm nay'),
      shop.items.where((item) => item.onSale).toList(),
    ),
    (tr('Vừa túi xu của bạn'), affordable.take(4).toList()),
    (
      tr('Quà từ hành trình'),
      shop.items.where((item) => item.isReward).toList(),
    ),
  ].where((shelf) => shelf.$2.isNotEmpty).toList();
}

class ShelfTitle extends StatelessWidget {
  const ShelfTitle({super.key, required this.title, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: const TextStyle(
                color: AppColors.mutedInk,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
        ],
      );
}

/// Heading of one tier: its color, its name and how many are owned.
class TierTitle extends StatelessWidget {
  const TierTitle({super.key, required this.tier, required this.items});
  final ShopRarity tier;
  final List<ShopItem> items;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: InkCard(
          color: rarityColor(tier),
          radius: 14,
          borderWidth: 2.2,
          elevation: 3,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var star = 0; star <= tier.index; star++)
                      const Icon(Icons.star_rounded,
                          size: 18, color: AppColors.ink),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ShelfTitle(
                  title: tr(tier.label),
                  trailing: tr('Đã có {0}/{1}', [
                    items.where((item) => item.owned).length,
                    items.length,
                  ]),
                ),
              ),
            ],
          ),
        ),
      );
}

/// A row of rounded choices; the selected one is raised.
class ShopChips<T> extends StatelessWidget {
  const ShopChips({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.keyOf,
    this.dense = false,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Key Function(T value) keyOf;
  final bool dense;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final chips = [
            for (final MapEntry(:key, :value) in options.entries)
              key == this.value && constraints.maxWidth < 480
                  ? _ScrolledIntoView(
                      key: ValueKey(key),
                      child: _chip(key, value),
                    )
                  : _chip(key, value),
          ];
          // A mouse cannot swipe, so wide windows show every choice at once.
          if (constraints.maxWidth >= 480) {
            return Wrap(spacing: 8, runSpacing: 8, children: chips);
          }
          return ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: PointerDeviceKind.values.toSet(),
              scrollbars: false,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(spacing: 8, children: chips),
            ),
          );
        },
      );

  Widget _chip(T option, String label) => Semantics(
        selected: option == value,
        button: true,
        child: InkWell(
          key: keyOf(option),
          borderRadius: BorderRadius.circular(999),
          onTap: () => onChanged(option),
          child: InkCard(
            radius: 999,
            borderWidth: 2,
            elevation: option == value && !dense ? 3 : 0,
            color: option == value
                ? (dense ? AppColors.yellow : AppColors.mint)
                : AppColors.softWhite,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 14,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      );
}

/// Brings the chosen chip into view, also when a link opened its tab.
class _ScrolledIntoView extends StatefulWidget {
  const _ScrolledIntoView({super.key, required this.child});
  final Widget child;

  @override
  State<_ScrolledIntoView> createState() => _ScrolledIntoViewState();
}

class _ScrolledIntoViewState extends State<_ScrolledIntoView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Only the chip row: the page itself must not move.
      Scrollable.of(context).position.ensureVisible(
            context.findRenderObject()!,
            alignment: .5,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
          );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One themed set: its pieces, what is still missing, and the bonus.
class CollectionCard extends StatelessWidget {
  const CollectionCard({
    super.key,
    required this.quest,
    required this.previewing,
    required this.busy,
    required this.onPreview,
    required this.onPiece,
    required this.onClaim,
  });

  final Quest quest;
  final bool previewing;
  final bool busy;
  final VoidCallback onPreview;
  final ValueChanged<ShopItem> onPiece;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkCard(
          color: quest.ready
              ? AppColors.paleGold
              : quest.claimed
                  ? AppColors.cream
                  : AppColors.softWhite,
          borderWidth: previewing ? 3.4 : 2.2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(quest.title),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (quest.claimed)
                    Text(
                      tr('Trọn bộ'),
                      style: const TextStyle(
                        color: Color(0xFF2F7A00),
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  else ...[
                    Text(
                      '${tr('Thưởng')} ',
                      style: const TextStyle(
                        color: AppColors.mutedInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    CoinAmount(amount: quest.coins, size: 15),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (index, item) in quest.items.indexed) ...[
                    if (index > 0) const SizedBox(width: 7),
                    Expanded(
                      child: _Piece(
                        item: item,
                        onTap: () => onPiece(item),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (!quest.claimed) ...[
                QuestProgressBar(value: quest.progress, goal: quest.goal),
                const SizedBox(height: 10),
              ],
              if (quest.ready)
                StickerButton(
                  key: Key('quest-claim-${quest.id}'),
                  label: tr('Nhận thưởng'),
                  minHeight: 48,
                  fontSize: 15,
                  expand: true,
                  surfaceColor: AppColors.duoGreen,
                  borderColor: AppColors.ink,
                  onPressed: busy ? null : onClaim,
                )
              else
                StickerButton(
                  key: Key('collection-try-${quest.id}'),
                  label: previewing ? tr('Đang thử cả bộ') : tr('Thử cả bộ'),
                  minHeight: 48,
                  fontSize: 15,
                  expand: true,
                  surfaceColor:
                      previewing ? AppColors.yellow : AppColors.softWhite,
                  borderColor: AppColors.ink,
                  onPressed: onPreview,
                ),
            ],
          ),
        ),
      );
}

class _Piece extends StatelessWidget {
  const _Piece({required this.item, required this.onTap});
  final ShopItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${tr(item.name)}, '
            '${item.owned ? tr('Đã có') : tr('{0} xu vàng', [item.price])}',
        excludeSemantics: true,
        child: GestureDetector(
          key: Key('collection-piece-${item.id}'),
          onTap: onTap,
          child: AspectRatio(
            aspectRatio: .92,
            child: Stack(
              fit: StackFit.expand,
              children: [
                InkCard(
                  padding: EdgeInsets.zero,
                  radius: 12,
                  borderWidth: 2,
                  elevation: 0,
                  clip: true,
                  color: rarityColor(item.rarity),
                  child: Opacity(
                    opacity: item.owned ? 1 : .55,
                    child: ShopItemArt(item: item),
                  ),
                ),
                if (item.owned)
                  const Positioned(
                    right: 3,
                    top: 3,
                    child: Icon(Icons.check_circle_rounded,
                        size: 19, color: Color(0xFF2F7A00)),
                  ),
              ],
            ),
          ),
        ),
      );
}
