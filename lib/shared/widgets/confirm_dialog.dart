import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import 'sticker_button.dart';

/// Asks before something that cannot be undone. False when dismissed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.softWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.ink, width: 2.5),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          message,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          StickerButton(
            key: const Key('confirm-cancel'),
            label: tr('Để sau'),
            minHeight: 46,
            fontSize: 14,
            onPressed: () => Navigator.pop(context, false),
          ),
          StickerButton(
            key: const Key('confirm-ok'),
            label: confirmLabel,
            surfaceColor: destructive ? AppColors.coral : AppColors.duoGreen,
            textColor: AppColors.ink,
            minHeight: 46,
            fontSize: 14,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ) ??
    false;
