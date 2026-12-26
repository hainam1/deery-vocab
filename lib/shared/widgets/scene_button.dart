import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import 'sticker_button.dart';

/// A small button on a picture. Icon only, so the scene stays in view.
class SceneButton extends StatelessWidget {
  const SceneButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  static const size = 46.0;

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: label,
        // The button already reads the same words.
        excludeFromSemantics: true,
        child: SizedBox.square(
          dimension: size,
          child: StickerButton(
            semanticLabel: label,
            icon: Icon(icon, size: 24),
            surfaceColor: AppColors.softWhite,
            radius: 14,
            padding: EdgeInsets.zero,
            expand: true,
            onPressed: onPressed,
          ),
        ),
      );
}
