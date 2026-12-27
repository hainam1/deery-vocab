import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../guide/guide_button.dart';
import '../../../guide/guide_pages.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/navigation/bottom_nav_bar.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../../quests/domain/quest_models.dart';
import '../../../quests/presentation/providers/quest_provider.dart';
import '../../../quests/presentation/widgets/quest_claim.dart';
import '../../../scene_sound/scene_sound_button.dart';
import '../../../scene_sound/scene_sounds.dart';
import '../../domain/shop_models.dart';
import '../art/pet_art.dart';
import '../providers/shop_provider.dart';
import '../widgets/coin_history_sheet.dart';
import '../widgets/learning_map_art.dart';
import '../widgets/pet_stage.dart';
import '../widgets/shop_item_tile.dart';
import '../widgets/shop_shelves.dart';
import '../../../../core/i18n/tr.dart';

class PetShopScreen extends ConsumerStatefulWidget {
  const PetShopScreen({super.key, this.initialSection});

  final ShopSection? initialSection;

  @override
  ConsumerState<PetShopScreen> createState() => _PetShopScreenState();
}

class _PetShopScreenState extends ConsumerState<PetShopScreen> {
  final _scroll = ScrollController();
  final _confetti = ConfettiController(duration: const Duration(seconds: 1));
  late ShopSection _section = widget.initialSection ?? ShopSection.featured;

  /// Accessory slot filter; null shows every accessory.
  String? _slot;
  String? _selectedId;

  /// A whole set being tried on. Never sent to the server.
  Quest? _outfit;
  int _quantity = 1;
  bool _busy = false;
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    // Coins may have changed in lessons or the arena since the last visit.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(shopProvider).hasValue) {
        ref.read(shopProvider.notifier).refresh();
      }
      if (mounted && ref.exists(questProvider)) {
        ref.read(questProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _select(ShopItem item) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedId = item.id;
      _outfit = null;
      _quantity = 1;
      _celebrating = false;
    });
    _showStage();
  }

  void _tryOutfit(Quest set) {
    HapticFeedback.selectionClick();
    setState(() {
      _outfit = _outfit?.id == set.id ? null : set;
      _selectedId = null;
      _celebrating = false;
    });
    if (_outfit != null) _showStage();
  }

  /// The preview sits above the shelves, so bring it back into view.
  void _showStage() {
    if (_scroll.hasClients && _scroll.offset > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(0);
      } else {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  void _openSection(ShopSection section) => setState(() {
        _section = section;
        _slot = null;
        _selectedId = null;
        _outfit = null;
        _quantity = 1;
        _celebrating = false;
      });

  Future<void> _run(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        showTopNotification(context, SnackBar(content: Text(success)));
      }
    } catch (error) {
      if (mounted) {
        showTopNotification(
          context,
          SnackBar(content: Text(serverErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buy(ShopState shop, ShopItem item) async {
    final quantity = item.isConsumable ? _quantity : 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _PurchaseDialog(
        item: item,
        quantity: quantity,
        balance: shop.balance,
      ),
    );
    if (confirmed != true || !mounted) return;
    final notifier = ref.read(shopProvider.notifier);
    await _run(() async {
      await notifier.purchase(item, quantity: quantity);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      if (!MediaQuery.disableAnimationsOf(context)) _confetti.play();
      setState(() {
        _celebrating = true;
        _quantity = 1;
      });
      // A new outfit is worn straight away; that is why it was tried on.
      if (!item.isConsumable) await notifier.equip(item, equipped: true);
      // Buying can finish a set or a quest.
      if (ref.exists(questProvider)) {
        unawaited(ref.read(questProvider.notifier).refresh());
      }
    }, tr('Đã nhận {0}!', [tr(item.name)]));
  }

  @override
  Widget build(BuildContext context) {
    final shop = ref.watch(shopProvider);
    final value = shop.valueOrNull;
    return GraphPaperScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('Cửa hàng'),
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  if (value != null) _BalanceButton(balance: value.balance),
                  const SizedBox(width: 10),
                  const GuideButton(GuidePage.shop),
                ],
              ),
            ),
            Expanded(
              child: value != null
                  ? _buildShop(value)
                  : shop.hasError
                      ? InkMessage(
                          icon: Icons.storefront_outlined,
                          title: tr('Chưa mở được cửa hàng'),
                          detail: serverErrorMessage(shop.error!),
                          action: StickerButton(
                            label: tr('Thử lại'),
                            minHeight: 48,
                            fontSize: 15,
                            surfaceColor: AppColors.yellow,
                            borderColor: AppColors.ink,
                            onPressed: () => ref.invalidate(shopProvider),
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const BottomNavBar(),
    );
  }

  Widget _buildShop(ShopState shop) {
    final selected =
        shop.items.where((item) => item.id == _selectedId).firstOrNull;
    final tryingOn = selected?.slot != null && !shop.isEquipped(selected!);
    final outfit = _outfit;
    final loadout = {
      ...shop.loadout,
      if (tryingOn) selected.slot!: selected.id,
      if (outfit != null)
        for (final piece in outfit.items)
          if (piece.slot != null) piece.slot!: piece.id,
    };

    // Maps are previewed as a map; everything else on the pet's own scene.
    final showMap = selected != null
        ? selected.category == ShopCategory.map
        : outfit != null
            ? outfit.items.any((piece) => piece.category == ShopCategory.map)
            : _section == ShopSection.map;
    final pet = PetStage(
      key: const Key('shop-pet-stage'),
      loadout: loadout,
      mood: _celebrating ? PetMood.happy : PetMood.calm,
      showBackground: !showMap,
    );

    final stage = Stack(
      children: [
        InkCard(
          padding: EdgeInsets.zero,
          radius: 22,
          borderWidth: 2.5,
          clip: true,
          child: SizedBox.expand(
            child: showMap
                ? LearningMapStage(
                    key: const Key('shop-map-stage'),
                    loadout: loadout,
                    pet: pet,
                  )
                : pet,
          ),
        ),
        if (tryingOn || outfit != null)
          Positioned(
            left: 12,
            top: 12,
            child: _Pill(
              color: AppColors.yellow,
              child: Text(outfit != null
                  ? tr(outfit.title)
                  : selected!.owned
                      ? tr('Xem trước')
                      : tr('Đang thử')),
            ),
          ),
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 18,
            maxBlastForce: 18,
            minBlastForce: 6,
            gravity: .25,
            colors: const [
              AppColors.yellow,
              AppColors.coral,
              AppColors.mint,
              AppColors.blue,
              AppColors.lavender,
            ],
            strokeWidth: 1.2,
            strokeColor: AppColors.ink,
          ),
        ),
        // The pet sits in the middle, or on the left of a map.
        Positioned(
          right: 12,
          bottom: 14,
          child: SceneSoundButton(
            key: const Key('shop-stage-sound'),
            kind: showMap ? SceneSoundChoice.map : SceneSoundChoice.background,
            sceneryId: loadout[showMap ? 'map' : 'background'],
            anyChoice: true,
          ),
        ),
      ],
    );
    final panel = _ItemPanel(
      item: selected,
      hint: _section == ShopSection.map
          ? tr(
              'Chạm vào một bản đồ để xem trước. Bản đồ bạn chọn sẽ là đường học tập ở Trang chủ.')
          : tr(
              'Chạm vào vật phẩm để thử ngay trên thú cưng. Chạm vào thú cưng để chơi cùng nhé!'),
      equipped: selected != null && shop.isEquipped(selected),
      balance: shop.balance,
      quantity: _quantity,
      busy: _busy,
      onQuantity: (value) => setState(() => _quantity = value),
      onBuy: selected == null ? null : () => _buy(shop, selected),
      onEquip: selected == null
          ? null
          : (equipped) => _run(
                () => ref
                    .read(shopProvider.notifier)
                    .equip(selected, equipped: equipped),
                equipped
                    ? tr('Đã dùng {0}.', [tr(selected.name)])
                    : tr('Đã tháo {0}.', [tr(selected.name)]),
              ),
    );
    final tabs = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShopChips<ShopSection>(
          options: {
            for (final section in ShopSection.values)
              section: tr(section.label),
          },
          value: _section,
          onChanged: _openSection,
          keyOf: (section) => Key('shop-tab-${section.name}'),
        ),
        if (_section == ShopSection.accessory) ...[
          const SizedBox(height: 10),
          ShopChips<String?>(
            dense: true,
            options: {
              null: tr('Tất cả'),
              for (final MapEntry(key: slot, value: label)
                  in accessorySlots.entries)
                slot: tr(label),
            },
            value: _slot,
            onChanged: (slot) => setState(() => _slot = slot),
            keyOf: (slot) => Key('shop-slot-${slot ?? 'all'}'),
          ),
        ],
      ],
    );
    SliverGrid gridOf(List<ShopItem> items) => SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: SideNavScope.of(context) ? 290 : 190,
            mainAxisSpacing: 14,
            crossAxisSpacing: 12,
            mainAxisExtent: (SideNavScope.of(context) ? 200 : 136) +
                62 * MediaQuery.textScalerOf(context).scale(14) / 14,
          ),
          itemCount: items.length,
          itemBuilder: (_, index) => ShopItemTile(
            key: ValueKey('shop-item-${items[index].id}'),
            item: items[index],
            selected: items[index].id == _selectedId,
            equipped: shop.isEquipped(items[index]),
            onTap: () => _select(items[index]),
          ),
        );
    const bottomInset = BottomNavBar.contentHeight + 32;

    return LayoutBuilder(
      builder: (context, constraints) {
        final shelf = CustomScrollView(
          key: const Key('shop-scroll-view'),
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: constraints.maxWidth < 800
                          ? (constraints.maxHeight * .34).clamp(180, 280)
                          : (constraints.maxHeight * .52).clamp(280, 480),
                      child: stage,
                    ),
                    const SizedBox(height: 12),
                    panel,
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
              sliver: SliverToBoxAdapter(child: tabs),
            ),
            for (final sliver in _shelves(shop, gridOf))
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                sliver: sliver,
              ),
            const SliverToBoxAdapter(child: SizedBox(height: bottomInset)),
          ],
        );
        return RefreshIndicator(
          onRefresh: ref.read(shopProvider.notifier).refresh,
          child: shelf,
        );
      },
    );
  }

  List<Widget> _shelves(
      ShopState shop, Widget Function(List<ShopItem> items) gridOf) {
    if (_section == ShopSection.collections) return [_collections(shop)];
    if (_section == ShopSection.featured) {
      final left = shop.dealsEndAt?.difference(DateTime.now());
      return [
        for (final (index, (title, items))
            in featuredShelves(shop).indexed) ...[
          SliverToBoxAdapter(
            key: ValueKey('shop-shelf-title-$index'),
            child: ShelfTitle(
              title: title,
              trailing: items.first.onSale && left != null && !left.isNegative
                  ? tr('Còn {0} giờ {1} phút',
                      [left.inHours, left.inMinutes % 60])
                  : null,
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 10),
            sliver: gridOf(items),
          ),
        ],
      ];
    }
    return [
      for (final (tier, items)
          in shop.tiersOf(_section.category!, slot: _slot)) ...[
        SliverToBoxAdapter(
          key: ValueKey('shop-tier-${tier.name}'),
          child: TierTitle(tier: tier, items: items),
        ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 10),
          sliver: gridOf(items),
        ),
      ],
    ];
  }

  Widget _collections(ShopState shop) {
    final quests = ref.watch(questProvider);
    final sets = quests.valueOrNull
            ?.on(QuestBoardKind.collection)
            .toList(growable: false) ??
        const <Quest>[];
    if (sets.isEmpty) {
      return SliverToBoxAdapter(
        child: quests.isLoading
            ? const Center(child: CircularProgressIndicator())
            : InkMessage(
                icon: Icons.collections_bookmark_outlined,
                title: tr('Chưa mở được bộ sưu tập'),
                detail:
                    quests.hasError ? serverErrorMessage(quests.error!) : null,
                action: StickerButton(
                  label: tr('Thử lại'),
                  minHeight: 48,
                  fontSize: 15,
                  surfaceColor: AppColors.yellow,
                  borderColor: AppColors.ink,
                  onPressed: () => ref.invalidate(questProvider),
                ),
              ),
      );
    }
    Widget card(Quest set) => CollectionCard(
          key: ValueKey('collection-${set.id}'),
          quest: set,
          previewing: _outfit?.id == set.id,
          busy: _busy,
          onPreview: () => _tryOutfit(set),
          onPiece: (piece) {
            // Select the live shop item: it carries today's price.
            final item =
                shop.items.where((item) => item.id == piece.id).firstOrNull;
            if (item != null) _select(item);
          },
          onClaim: () async {
            setState(() => _busy = true);
            await claimQuest(context, ref, set, onPaid: () {
              if (!MediaQuery.disableAnimationsOf(context)) _confetti.play();
            });
            if (mounted) setState(() => _busy = false);
          },
        );
    return SliverLayoutBuilder(
      builder: (_, constraints) {
        final columns = (constraints.crossAxisExtent / 340).floor().clamp(1, 3);
        // Rows, not a grid: a finished set is shorter than the others.
        return SliverList.builder(
          itemCount: (sets.length / columns).ceil(),
          itemBuilder: (_, row) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var column = 0; column < columns; column++) ...[
                if (column > 0) const SizedBox(width: 14),
                Expanded(
                  child: row * columns + column < sets.length
                      ? card(sets[row * columns + column])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _BalanceButton extends StatelessWidget {
  const _BalanceButton({required this.balance});
  final int balance;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tr('Lịch sử xu'),
        child: InkWell(
          key: const Key('shop-balance'),
          borderRadius: BorderRadius.circular(999),
          onTap: () => showCoinHistory(context),
          child: InkCard(
            color: AppColors.yellow,
            radius: 999,
            borderWidth: 2,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CoinAmount(amount: balance, size: 17),
                const SizedBox(width: 4),
                const Icon(Icons.history_rounded, size: 18),
              ],
            ),
          ),
        ),
      );
}

class _ItemPanel extends StatelessWidget {
  const _ItemPanel({
    required this.item,
    required this.hint,
    required this.equipped,
    required this.balance,
    required this.quantity,
    required this.busy,
    required this.onQuantity,
    required this.onBuy,
    required this.onEquip,
  });

  final ShopItem? item;

  /// Shown while nothing is selected.
  final String hint;
  final bool equipped;
  final int balance;
  final int quantity;
  final bool busy;
  final ValueChanged<int> onQuantity;
  final VoidCallback? onBuy;
  final ValueChanged<bool>? onEquip;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    if (item == null) {
      return InkCard(
        elevation: 0,
        color: AppColors.paleGold,
        child: Text(
          hint,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    final maxBuy = (item.maxQuantity - item.quantity).clamp(0, 10);
    final total = item.price * (item.isConsumable ? quantity : 1);
    final missing = total - balance;
    final Widget action;
    if (item.owned && !item.isConsumable) {
      action = equipped
          ? StickerButton(
              key: const Key('shop-unequip'),
              label: item.removable ? tr('Tháo ra') : tr('Đang dùng'),
              icon: Icon(item.removable
                  ? Icons.remove_circle_outline_rounded
                  : Icons.check_rounded),
              minHeight: 50,
              fontSize: 16,
              expand: true,
              borderColor: AppColors.ink,
              onPressed:
                  item.removable && !busy ? () => onEquip?.call(false) : null,
            )
          : StickerButton(
              key: const Key('shop-equip'),
              label: tr('Sử dụng'),
              minHeight: 50,
              fontSize: 16,
              expand: true,
              surfaceColor: AppColors.mint,
              borderColor: AppColors.ink,
              onPressed: busy ? null : () => onEquip?.call(true),
            );
    } else if (item.isReward) {
      action = StickerButton(
        key: const Key('shop-open-quests'),
        label: item.isClassPrize
            ? tr('Nhận từ Đại chiến lớp')
            : tr('Nhận từ hành trình'),
        icon: Icon(item.isClassPrize
            ? Icons.emoji_events_rounded
            : Icons.flag_rounded),
        minHeight: 50,
        fontSize: 16,
        expand: true,
        surfaceColor: AppColors.yellow,
        borderColor: AppColors.ink,
        onPressed: () => context.push(item.isClassPrize ? '/class' : '/quests'),
      );
    } else if (!item.canBuyMore) {
      action = StickerButton(
        label: tr('Đã đủ số lượng tối đa'),
        minHeight: 50,
        fontSize: 15,
        expand: true,
        borderColor: AppColors.ink,
      );
    } else {
      action = StickerButton(
        key: const Key('shop-buy'),
        label: missing > 0
            ? tr('Còn thiếu {0} xu', [missing])
            : tr('Mua · {0} xu', [total]),
        minHeight: 50,
        fontSize: 16,
        expand: true,
        surfaceColor: missing > 0 ? AppColors.cream : AppColors.duoGreen,
        textColor: missing > 0 ? AppColors.mutedInk : AppColors.ink,
        borderColor: AppColors.ink,
        onPressed: busy || missing > 0 ? null : onBuy,
      );
    }

    return InkCard(
      key: const Key('shop-item-panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(item.name),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _Pill(
                color: rarityColor(item.rarity),
                child: Text(tr(item.rarity.label)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            trServer(item.description),
            style: const TextStyle(
              color: AppColors.mutedInk,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (sceneSounds.containsKey(item.id)) ...[
            const SizedBox(height: 6),
            Row(
              key: const Key('shop-item-has-sound'),
              children: [
                const Icon(Icons.volume_up_rounded,
                    size: 18, color: AppColors.ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('Có âm thanh'),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (item.isConsumable) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Đang có {0}', [item.quantity]),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Bớt một'),
                  onPressed:
                      quantity > 1 ? () => onQuantity(quantity - 1) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 28,
                  child: Text(
                    '$quantity',
                    key: const Key('shop-quantity'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Thêm một'),
                  onPressed:
                      quantity < maxBuy ? () => onQuantity(quantity + 1) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          action,
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 1.6),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
          child: child,
        ),
      );
}

class _PurchaseDialog extends StatelessWidget {
  const _PurchaseDialog({
    required this.item,
    required this.quantity,
    required this.balance,
  });

  final ShopItem item;
  final int quantity;
  final int balance;

  @override
  Widget build(BuildContext context) {
    final total = item.price * quantity;
    return AlertDialog(
      scrollable: true,
      title: Text(
        quantity > 1 ? '${tr(item.name)} × $quantity' : tr(item.name),
        textAlign: TextAlign.center,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkCard(
            color: AppColors.paleGold,
            padding: EdgeInsets.zero,
            elevation: 0,
            clip: true,
            child: SizedBox(
              height: 128,
              width: double.infinity,
              child: ShopItemArt(item: item),
            ),
          ),
          const SizedBox(height: 14),
          _line(tr('Giá'), total),
          const SizedBox(height: 8),
          _line(tr('Số dư sau khi mua'), balance - total),
          const SizedBox(height: 12),
          Text(
            tr('Vật phẩm đã mua không thể hoàn lại.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.mutedInk, fontSize: 13),
          ),
        ],
      ),
      actions: [
        StickerButton(
          label: tr('Để sau'),
          onPressed: () => Navigator.pop(context, false),
          surfaceColor: AppColors.softWhite,
          minHeight: 48,
          fontSize: 14,
        ),
        StickerButton(
          key: const Key('shop-confirm-purchase'),
          label: tr('Mua'),
          onPressed: () => Navigator.pop(context, true),
          surfaceColor: AppColors.duoGreen,
          minHeight: 48,
          fontSize: 14,
        ),
      ],
    );
  }

  Widget _line(String label, int amount) => Row(
        children: [
          Expanded(child: Text(label)),
          CoinAmount(amount: amount),
        ],
      );
}
