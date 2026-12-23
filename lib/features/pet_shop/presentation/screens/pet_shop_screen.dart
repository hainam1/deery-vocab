import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/server_error_message.dart';
import '../../../../shared/navigation/bottom_nav_bar.dart';
import '../../../../shared/widgets/graph_paper_background.dart';
import '../../../../shared/widgets/ink_card.dart';
import '../../../../shared/widgets/sticker_button.dart';
import '../../../../shared/widgets/top_notification.dart';
import '../../domain/shop_models.dart';
import '../art/pet_art.dart';
import '../providers/shop_provider.dart';
import '../widgets/coin_history_sheet.dart';
import '../widgets/pet_stage.dart';
import '../widgets/shop_item_tile.dart';
import '../../../../core/i18n/tr.dart';

class PetShopScreen extends ConsumerStatefulWidget {
  const PetShopScreen({super.key});

  @override
  ConsumerState<PetShopScreen> createState() => _PetShopScreenState();
}

class _PetShopScreenState extends ConsumerState<PetShopScreen> {
  final _scroll = ScrollController();
  final _confetti = ConfettiController(duration: const Duration(seconds: 1));
  ShopCategory _category = ShopCategory.pet;
  String? _selectedId;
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
      _quantity = 1;
      _celebrating = false;
    });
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

  void _openCategory(ShopCategory category) => setState(() {
        _category = category;
        _selectedId = null;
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
        petId: shop.loadout['pet']!,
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
    final loadout = tryingOn
        ? {...shop.loadout, selected.slot!: selected.id}
        : shop.loadout;

    final stage = Stack(
      children: [
        InkCard(
          padding: EdgeInsets.zero,
          radius: 22,
          borderWidth: 2.5,
          clip: true,
          child: SizedBox.expand(
            child: PetStage(
              key: const Key('shop-pet-stage'),
              loadout: loadout,
              mood: _celebrating ? PetMood.happy : PetMood.calm,
            ),
          ),
        ),
        if (tryingOn)
          Positioned(
            left: 12,
            top: 12,
            child: _Pill(
              color: AppColors.yellow,
              child: Text(selected.owned ? tr('Xem trước') : tr('Đang thử')),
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
      ],
    );
    final panel = _ItemPanel(
      item: selected,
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
    final tabs = _CategoryTabs(value: _category, onChanged: _openCategory);
    final items = shop.inCategory(_category).toList(growable: false);
    final grid = SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 190,
        mainAxisSpacing: 14,
        crossAxisSpacing: 12,
        mainAxisExtent:
            136 + 62 * MediaQuery.textScalerOf(context).scale(14) / 14,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) => ShopItemTile(
        key: ValueKey('shop-item-${items[index].id}'),
        item: items[index],
        petId: shop.loadout['pet']!,
        selected: items[index].id == _selectedId,
        equipped: shop.isEquipped(items[index]),
        onTap: () => _select(items[index]),
      ),
    );
    const bottomInset = BottomNavBar.contentHeight + 32;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 800;
        final shelf = CustomScrollView(
          key: const Key('shop-scroll-view'),
          controller: _scroll,
          slivers: [
            if (!wide)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: (constraints.maxHeight * .34).clamp(180, 280),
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
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
              sliver: grid,
            ),
          ],
        );
        final refreshable = RefreshIndicator(
          onRefresh: ref.read(shopProvider.notifier).refresh,
          child: shelf,
        );
        if (!wide) return refreshable;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: constraints.maxWidth * .42,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 2, 8, bottomInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(aspectRatio: 1.05, child: stage),
                    const SizedBox(height: 14),
                    panel,
                  ],
                ),
              ),
            ),
            Expanded(child: refreshable),
          ],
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

class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.value, required this.onChanged});
  final ShopCategory value;
  final ValueChanged<ShopCategory> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (final category in ShopCategory.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Semantics(
                  selected: category == value,
                  button: true,
                  child: InkWell(
                    key: Key('shop-tab-${category.name}'),
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => onChanged(category),
                    child: InkCard(
                      radius: 999,
                      borderWidth: 2,
                      elevation: category == value ? 3 : 0,
                      color: category == value
                          ? AppColors.mint
                          : AppColors.softWhite,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Text(
                        tr(category.label),
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _ItemPanel extends StatelessWidget {
  const _ItemPanel({
    required this.item,
    required this.equipped,
    required this.balance,
    required this.quantity,
    required this.busy,
    required this.onQuantity,
    required this.onBuy,
    required this.onEquip,
  });

  final ShopItem? item;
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
          tr('Chạm vào vật phẩm để thử ngay trên thú cưng. Chạm vào thú cưng để chơi cùng nhé!'),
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
        textColor: missing > 0 ? AppColors.mutedInk : Colors.white,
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
    required this.petId,
  });

  final ShopItem item;
  final int quantity;
  final int balance;
  final String petId;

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
              child: ShopItemArt(item: item, petId: petId),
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
