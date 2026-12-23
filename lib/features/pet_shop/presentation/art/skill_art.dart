import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'accessory_art.dart';
import 'ink_canvas.dart';

/// Draws a consumable skill icon in a 100 x 100 box.
void paintSkill(Canvas canvas, String? effect) {
  final ink = InkCanvas(canvas, stroke: 4.5);
  switch (effect) {
    case 'fifty':
      ink
        ..box(const Rect.fromLTWH(14, 20, 72, 24), 8, AppColors.mint)
        ..box(const Rect.fromLTWH(14, 56, 72, 24), 8, const Color(0xFFD9D4C7))
        ..line(
            Path()
              ..moveTo(26, 32)
              ..lineTo(33, 38)
              ..lineTo(45, 26),
            width: 5)
        ..line(
            Path()
              ..moveTo(8, 88)
              ..lineTo(92, 48),
            width: 13)
        ..line(
            Path()
              ..moveTo(8, 88)
              ..lineTo(92, 48),
            width: 5,
            color: AppColors.coral);
    case 'time':
      ink
        ..box(const Rect.fromLTWH(42, 6, 16, 14), 4, AppColors.coral)
        ..oval(const Offset(50, 55), 35, 35, AppColors.blue)
        ..oval(const Offset(50, 55), 25, 25, AppColors.softWhite)
        ..line(
            Path()
              ..moveTo(50, 38)
              ..lineTo(50, 55)
              ..lineTo(62, 62),
            width: 6);
    case 'shield':
      final shield = Path()
        ..moveTo(50, 8)
        ..quadraticBezierTo(68, 20, 86, 20)
        ..cubicTo(88, 60, 74, 82, 50, 94)
        ..cubicTo(26, 82, 12, 60, 14, 20)
        ..quadraticBezierTo(32, 20, 50, 8)
        ..close();
      ink.path(shield, AppColors.lavender);
      canvas
        ..save()
        ..clipPath(shield)
        ..drawRect(const Rect.fromLTWH(50, 0, 50, 100),
            Paint()..color = const Color(0xFFA855CF))
        ..restore();
      ink
        ..path(shield, Colors.transparent)
        ..path(starPath(const Offset(50, 49), 21), AppColors.yellow);
    default:
      ink.path(starPath(const Offset(50, 52), 46), AppColors.yellow);
      final label = TextPainter(
        text: const TextSpan(
          text: '×2',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 31,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(50 - label.width / 2, 55 - label.height / 2));
  }
}
