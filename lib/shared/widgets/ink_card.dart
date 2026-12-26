import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'gold_coin_icon.dart';
import 'sticker_button.dart';
import '../../core/i18n/tr.dart';

/// Flat card with the app's ink outline and hard shadow.
class InkCard extends StatelessWidget {
  const InkCard({
    super.key,
    required this.child,
    this.color = AppColors.softWhite,
    this.padding = const EdgeInsets.all(14),
    this.radius = 18,
    this.borderWidth = 2.2,
    this.elevation = 3,
    this.clip = false,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double borderWidth;
  final double elevation;
  final bool clip;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        padding: padding,
        clipBehavior: clip ? Clip.antiAlias : Clip.none,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(color: AppColors.ink, offset: Offset(0, elevation)),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: AppColors.ink, width: borderWidth),
        ),
        child: child,
      );
}

/// Coin amount that counts up or down when the balance changes.
class CoinAmount extends StatelessWidget {
  const CoinAmount({
    super.key,
    required this.amount,
    this.size = 16,
    this.color = AppColors.ink,
  });

  final int amount;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('{0} xu vàng', [amount]),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GoldCoinIcon(size: size * 1.25),
            SizedBox(width: size * .35),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: amount, end: amount),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, value, __) => Text(
                '$value',
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontFamily: 'Nunito',
                  fontSize: size,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
}

/// Small outlined label for a count or a status.
class InkTag extends StatelessWidget {
  const InkTag({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.paleGold,
  });

  final String label;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.ink, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: AppColors.ink),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontFamily: 'Nunito',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
}

/// Empty, error or unavailable state as a card on the page.
class InkStateCard extends StatelessWidget {
  const InkStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        heightFactor: 1,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: InkCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
            elevation: 4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.yellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 2.2),
                  ),
                  child: Icon(icon, size: 34, color: AppColors.ink),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedInk,
                    height: 1.4,
                  ),
                ),
                if (onAction != null && actionLabel != null) ...[
                  const SizedBox(height: 18),
                  StickerButton(
                    key: actionKey,
                    onPressed: onAction,
                    text: actionLabel!,
                    surfaceColor: AppColors.yellow,
                    edgeColor: AppColors.duoOrange,
                    fontSize: 15,
                    minHeight: 48,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

/// Centered empty, error or unavailable state with an optional action.
class InkMessage extends StatelessWidget {
  const InkMessage({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: AppColors.mutedInk),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    detail!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.mutedInk,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (action != null) ...[const SizedBox(height: 18), action!],
              ],
            ),
          ),
        ),
      );
}
