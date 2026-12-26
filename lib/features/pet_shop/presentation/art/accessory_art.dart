import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'ink_canvas.dart';
import 'pet_art.dart';

part 'accessory_art_more.dart';
part 'accessory_art_trend.dart';
part 'accessory_icon.dart';

const _gold = Color(0xFFFFC928);
const _red = Color(0xFFE8504A);

/// Draws one accessory in the shared pet coordinate system.
void paintAccessory(InkCanvas ink, String? id, PetPose pose) {
  switch (id) {
    case 'acc_straw_hat':
      _strawHat(ink);
    case 'acc_party_hat':
      _partyHat(ink, pose);
    case 'acc_flower':
      _flowerCrown(ink, pose);
    case 'acc_grad_cap':
      _gradCap(ink, pose);
    case 'acc_crown':
      _crown(ink, pose);
    case 'acc_round_glasses':
      _roundGlasses(ink);
    case 'acc_sunglasses':
      _sunglasses(ink, pose);
    case 'acc_scarf':
      _scarf(ink, pose);
    case 'acc_bow_tie':
      _bowTie(ink);
    case 'acc_medal':
      _medal(ink, pose);
    default:
      (_moreAccessories[id] ?? _trendAccessories[id])?.call(ink, pose);
  }
}

void _strawHat(InkCanvas ink) {
  ink.path(
    Path()
      ..moveTo(100, 2)
      ..quadraticBezierTo(136, 26, 160, 54)
      ..quadraticBezierTo(100, 72, 40, 54)
      ..quadraticBezierTo(64, 26, 100, 2)
      ..close(),
    const Color(0xFFF6DDA0),
  );
  for (final step in const [.34, .62]) {
    final y = 4 + 54 * step;
    final half = 60 * step;
    ink.line(
      Path()
        ..moveTo(100 - half, y)
        ..quadraticBezierTo(100, y + 14 * step, 100 + half, y),
      width: 2,
      color: const Color(0xFFC79A4B),
    );
  }
}

void _partyHat(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(100, 50), .16, () {
    final cone = Path()
      ..moveTo(100, -2)
      ..lineTo(126, 50)
      ..quadraticBezierTo(100, 60, 74, 50)
      ..close();
    ink.path(cone, AppColors.blue);
    ink.canvas
      ..save()
      ..clipPath(cone);
    for (final y in const [14.0, 34.0, 54.0]) {
      ink.line(
        Path()
          ..moveTo(70, y + 8)
          ..lineTo(130, y - 8),
        width: 7,
        color: AppColors.yellow,
      );
    }
    ink.canvas.restore();
    ink
      ..path(cone, Colors.transparent)
      ..oval(Offset(100 + pose.wave(3) * 1.2, -4), 9, 9, AppColors.coral);
  });
}

void _flowerCrown(InkCanvas ink, PetPose pose) {
  ink.line(
    Path()
      ..moveTo(52, 60)
      ..quadraticBezierTo(100, 34, 148, 60),
    width: 7,
    color: const Color(0xFF4F9E63),
  );
  const colors = [
    AppColors.pink,
    AppColors.yellow,
    AppColors.coral,
    AppColors.lavender,
    AppColors.blue,
  ];
  for (var index = 0; index < 5; index++) {
    final x = 56.0 + index * 22;
    final y = 58 - math.sin(index / 4 * math.pi) * 13;
    ink.rotated(Offset(x, y), pose.wave(1.4, index.toDouble()) * .2, () {
      for (var petal = 0; petal < 5; petal++) {
        final angle = petal * math.pi * 2 / 5;
        ink.oval(Offset(x + math.cos(angle) * 6.4, y + math.sin(angle) * 6.4),
            5.2, 5.2, colors[index],
            width: 2.2);
      }
      ink.oval(Offset(x, y), 4, 4, AppColors.softWhite, width: 2);
    });
  }
}

void _gradCap(InkCanvas ink, PetPose pose) {
  const navy = Color(0xFF34466B);
  ink
    ..path(
      Path()
        ..moveTo(66, 34)
        ..lineTo(66, 54)
        ..quadraticBezierTo(100, 66, 134, 54)
        ..lineTo(134, 34)
        ..close(),
      navy,
    )
    ..path(
      Path()
        ..moveTo(100, 6)
        ..lineTo(162, 28)
        ..lineTo(100, 48)
        ..lineTo(38, 28)
        ..close(),
      const Color(0xFF465C8C),
    );
  final swing = pose.wave(2.6) * 4;
  ink
    ..line(
      Path()
        ..moveTo(100, 27)
        ..lineTo(148, 33)
        ..quadraticBezierTo(150 + swing * .4, 46, 150 + swing, 56),
      width: 3,
      color: _gold,
    )
    ..box(
      Rect.fromCenter(center: Offset(150 + swing, 62), width: 9, height: 15),
      3,
      _gold,
      width: 2.2,
    );
}

void _crown(InkCanvas ink, PetPose pose) {
  ink.path(
    Path()
      ..moveTo(64, 54)
      ..lineTo(58, 14)
      ..lineTo(80, 32)
      ..lineTo(100, 4)
      ..lineTo(120, 32)
      ..lineTo(142, 14)
      ..lineTo(136, 54)
      ..quadraticBezierTo(100, 64, 64, 54)
      ..close(),
    _gold,
  );
  for (final tip in const [Offset(58, 13), Offset(100, 3), Offset(142, 13)]) {
    ink.oval(tip, 5, 5, AppColors.coral, width: 2.4);
  }
  ink
    ..oval(const Offset(100, 44), 6, 7, _red, width: 2.4)
    ..oval(const Offset(80, 43), 4, 5, AppColors.blue, width: 2.2)
    ..oval(const Offset(120, 43), 4, 5, AppColors.blue, width: 2.2);
  paintSparkle(ink, const Offset(132, 24), pose.wave(3).clamp(0, 1).toDouble());
}

void _roundGlasses(InkCanvas ink) {
  for (final x in const [77.0, 123.0]) {
    ink.oval(Offset(x, 87), 17, 17, const Color(0x55FFFFFF), width: 4);
  }
  ink.line(
    Path()
      ..moveTo(94, 85)
      ..quadraticBezierTo(100, 79, 106, 85)
      ..moveTo(60, 84)
      ..lineTo(47, 79)
      ..moveTo(140, 84)
      ..lineTo(153, 79),
    width: 4,
  );
}

void _sunglasses(InkCanvas ink, PetPose pose) {
  ink.line(
    Path()
      ..moveTo(46, 77)
      ..lineTo(154, 77),
    width: 5,
  );
  for (final x in const [77.0, 123.0]) {
    final lens = Path()
      ..addRRect(RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(x, 87), width: 40, height: 25),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      ));
    ink.path(lens, const Color(0xFF2A2D3A));
    ink.canvas
      ..save()
      ..clipPath(lens);
    // A glint slides across the lenses every few seconds.
    final glint = x - 30 + (pose.time % 4) / 4 * 90;
    ink.line(
      Path()
        ..moveTo(glint, 72)
        ..lineTo(glint - 10, 102),
      width: 6,
      color: const Color(0x66FFFFFF),
    );
    ink.canvas.restore();
  }
}

void _scarf(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(124, 134), pose.wave(1.9) * .07, () {
    ink
      ..box(const Rect.fromLTWH(114, 132, 21, 44), 5, _red)
      ..line(
        Path()
          ..moveTo(116, 164)
          ..lineTo(133, 164),
        width: 5,
        color: AppColors.softWhite,
      );
  });
  ink
    ..path(
      Path()
        ..moveTo(56, 122)
        ..quadraticBezierTo(100, 142, 144, 122)
        ..quadraticBezierTo(152, 132, 144, 140)
        ..quadraticBezierTo(100, 160, 56, 140)
        ..quadraticBezierTo(48, 132, 56, 122)
        ..close(),
      _red,
    )
    ..line(
      Path()
        ..moveTo(76, 131)
        ..lineTo(74, 147)
        ..moveTo(100, 134)
        ..lineTo(100, 150),
      width: 5,
      color: AppColors.softWhite,
    );
}

void _bowTie(InkCanvas ink) {
  for (final side in const [-1.0, 1.0]) {
    double x(double v) => 100 + side * v;
    ink
      ..path(
        Path()
          ..moveTo(x(3), 138)
          ..quadraticBezierTo(x(14), 124, x(28), 124)
          ..quadraticBezierTo(x(33), 138, x(28), 152)
          ..quadraticBezierTo(x(14), 152, x(3), 138)
          ..close(),
        AppColors.lavender,
      )
      ..oval(Offset(x(19), 134), 2.4, 2.4, AppColors.softWhite, outline: false)
      ..oval(Offset(x(21), 144), 2.4, 2.4, AppColors.softWhite, outline: false);
  }
  ink.box(const Rect.fromLTWH(92, 130, 16, 16), 5, const Color(0xFF9A4FC0));
}

void _medal(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(66, 126)
        ..lineTo(100, 156)
        ..lineTo(134, 126),
      8,
      AppColors.blue,
    )
    ..rotated(const Offset(100, 152), pose.wave(1.7) * .08, () {
      ink
        ..oval(const Offset(100, 168), 17, 17, _gold)
        ..path(starPath(const Offset(100, 168), 10), const Color(0xFFFFF1A8),
            width: 2.2);
    });
  paintSparkle(
      ink, const Offset(113, 157), pose.wave(2.4, 1).clamp(0, 1).toDouble());
}

Path starPath(Offset center, double radius) {
  final path = Path();
  for (var index = 0; index < 10; index++) {
    final angle = -math.pi / 2 + index * math.pi / 5;
    final length = index.isEven ? radius : radius * .48;
    final point = center + Offset(math.cos(angle), math.sin(angle)) * length;
    index == 0
        ? path.moveTo(point.dx, point.dy)
        : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

void paintSparkle(InkCanvas ink, Offset at, double strength) {
  if (strength < .05) return;
  final size = 9 * strength;
  ink.path(
    Path()
      ..moveTo(at.dx, at.dy - size)
      ..quadraticBezierTo(at.dx, at.dy, at.dx + size, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + size)
      ..quadraticBezierTo(at.dx, at.dy, at.dx - size, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - size)
      ..close(),
    Colors.white,
    outline: false,
  );
}
