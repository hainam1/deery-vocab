import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/entitlements/entitlement_provider.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../core/utils/day_text.dart';
import '../../../../shared/widgets/gold_coin_icon.dart';
import '../../../pet_shop/presentation/providers/shop_provider.dart';
import '../../data/gift_code_repository.dart';
import 'settings_dialog.dart';

/// Opens [GiftCodeDialog] and shows the new coins or plan everywhere.
Future<Gift?> openGiftCode(
  BuildContext context,
  WidgetRef ref, {
  String? code,
}) async {
  // The widget that asked may be gone when the dialog closes.
  final container = ProviderScope.containerOf(context, listen: false);
  final gift = await showDialog<Gift>(
    context: context,
    barrierDismissible: false,
    builder: (_) => GiftCodeDialog(code: code),
  );
  // Also without a gift: the code may have worked while its answer got lost.
  if (gift?.kind != GiftKind.proDays) container.invalidate(shopProvider);
  if (gift?.kind != GiftKind.coins) {
    await container.read(entitlementProvider.notifier).refreshQuietly();
  }
  return gift;
}

/// Takes a gift code and shows what it gave. Returns the gift once received.
class GiftCodeDialog extends ConsumerStatefulWidget {
  const GiftCodeDialog({super.key, this.code});

  /// A code from a message: used at once, without typing it.
  final String? code;

  @override
  ConsumerState<GiftCodeDialog> createState() => _GiftCodeDialogState();
}

class _GiftCodeDialogState extends ConsumerState<GiftCodeDialog> {
  late final _code = TextEditingController(text: widget.code);
  bool _isChecking = false;
  String? _error;
  Gift? _gift;

  @override
  void initState() {
    super.initState();
    if (widget.code != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _redeem());
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _redeem() async {
    final code = _code.text.trim();
    if (_isChecking) return;
    if (code.isEmpty) {
      setState(() => _error = tr('Hãy nhập mã quà của bạn.'));
      return;
    }
    setState(() {
      _isChecking = true;
      _error = null;
    });
    try {
      final gift = await ref.read(redeemGiftCodeProvider)(code);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _gift = gift);
    } on GiftCodeException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gift = _gift;
    return PopScope(
      // Leaving any other way would hide the new coins from the caller.
      canPop: !_isChecking && gift == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && gift != null) Navigator.of(context).pop(gift);
      },
      child: gift != null
          ? SettingsDialog(
              title: tr('Quà của bạn đây!'),
              icon: Icons.celebration_rounded,
              accentColor: AppColors.mint,
              content: _GiftReceived(gift: gift),
              actions: [
                SettingsDialogAction(
                  actionKey: const Key('gift-code-done'),
                  label: tr('Tuyệt vời'),
                  onPressed: () => Navigator.of(context).pop(gift),
                ),
              ],
            )
          : SettingsDialog(
              title: tr('Nhập mã quà'),
              icon: Icons.card_giftcard_rounded,
              accentColor: AppColors.pink,
              content: TextField(
                key: const Key('gift-code-input'),
                controller: _code,
                enabled: !_isChecking,
                autofocus: widget.code == null,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                maxLength: 40,
                onSubmitted: (_) => _redeem(),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 18,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w900,
                  color: AppColors.ink,
                ),
                decoration: settingsInputDecoration(
                  label: tr('Mã quà'),
                  hint: 'DEERY2027',
                ).copyWith(
                  counterText: '',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
              actions: [
                SettingsDialogAction(
                  label: tr('Để sau'),
                  surfaceColor: AppColors.softWhite,
                  onPressed:
                      _isChecking ? null : () => Navigator.of(context).pop(),
                ),
                SettingsDialogAction(
                  actionKey: const Key('gift-code-send'),
                  label: _isChecking ? tr('Đang kiểm tra...') : tr('Nhận quà'),
                  onPressed: _isChecking ? null : _redeem,
                ),
              ],
            ),
    );
  }
}

class _GiftReceived extends StatelessWidget {
  const _GiftReceived({required this.gift});

  final Gift gift;

  @override
  Widget build(BuildContext context) {
    final isCoins = gift.kind == GiftKind.coins;
    final until = gift.proUntil;
    return Column(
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
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: isCoins ? AppColors.paleGold : AppColors.lavender,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2.8),
            ),
            alignment: Alignment.center,
            child: isCoins
                ? const GoldCoinIcon(size: 60)
                : const Icon(
                    Icons.workspace_premium_rounded,
                    size: 60,
                    color: AppColors.ink,
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          isCoins
              ? tr('+{0} xu vàng', [gift.amount])
              : tr('{0} ngày Deery Pro', [gift.amount]),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        if (!isCoins && until != null) ...[
          const SizedBox(height: 4),
          Text(
            tr('Dùng tới hết ngày {0}', [dayText(until)]),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
