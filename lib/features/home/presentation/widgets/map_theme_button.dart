import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/i18n/tr.dart';
import '../../../../shared/widgets/sticker_button.dart';

/// Opens the map themes in the shop.
class MapThemeButton extends StatelessWidget {
  const MapThemeButton({super.key});

  static const _fontSize = 15.0;
  static const _sidePadding = 8.0;

  /// The width at which the whole name can be read.
  static double widthFor(BuildContext context) {
    final name = TextPainter(
      text: TextSpan(
        text: tr('Đổi bản đồ'),
        // The button inherits the rest, such as the space between letters.
        style: DefaultTextStyle.of(context).style.merge(const TextStyle(
              fontFamily: 'Nunito',
              fontSize: _fontSize,
              fontWeight: FontWeight.w700,
            )),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = name.width;
    name.dispose();
    // The icon with its gap, the padding, and a little air.
    return width + (_fontSize + 2 + 6) + 2 * _sidePadding + 2;
  }

  @override
  Widget build(BuildContext context) => StickerButton(
        key: const Key('home-map-change-theme'),
        label: tr('Đổi bản đồ'),
        icon: const Icon(Icons.palette_rounded),
        minHeight: 48,
        fontSize: _fontSize,
        padding:
            const EdgeInsets.symmetric(vertical: 5, horizontal: _sidePadding),
        expand: true,
        surfaceColor: AppColors.mint,
        borderColor: AppColors.ink,
        onPressed: () => context.go('/pet-shop?tab=map'),
      );
}
