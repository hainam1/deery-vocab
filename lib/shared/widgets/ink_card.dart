import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'gold_coin_icon.dart';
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
