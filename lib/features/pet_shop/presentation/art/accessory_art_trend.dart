part of 'accessory_art.dart';

const _trendAccessories = <String?, _Piece>{
  'acc_bucket_hat': _bucketHat,
  'acc_beret': _beret,
  'acc_cat_ears': _catEars,
  'acc_bunny_ears': _bunnyEars,
  'acc_frog_hat': _frogHat,
  'acc_duck_hat': _duckHat,
  'acc_cowboy': _cowboyHat,
  'acc_propeller': _propellerCap,
  'acc_santa': _santaHat,
  'acc_cake_hat': _cakeHat,
  'acc_ribbon': _ribbon,
  'acc_quai_thao': _quaiThao,
  'acc_pixel_glasses': _pixelGlasses,
  'acc_star_glasses': _starGlasses,
  'acc_cinema_glasses': _cinemaGlasses,
  'acc_cucumber': _cucumberMask,
  'acc_stickers': _faceStickers,
  'acc_pearls': _pearls,
  'acc_bandana': _bandana,
  'acc_camera': _camera,
  'acc_cloud_pillow': _cloudPillow,
  'acc_peach_lei': _peachLei,
  'acc_guitar': _guitar,
  'acc_jetpack': _jetpack,
  'acc_dragon_wings': _dragonWings,
  'acc_teddy_pack': _teddyPack,
  'acc_rainbow': _rainbowBack,
  'acc_lightstick': _lightstick,
  'acc_phone': _selfiePhone,
  'acc_banh_mi': _banhMi,
  'acc_lollipop': _lollipop,
  'acc_bouquet': _bouquet,
  'acc_mic': _microphone,
  'acc_gamepad': _gamepad,
  'acc_matcha': _matcha,
  'acc_skewer': _skewer,
};

Path _dome(double left, double right, double top, double base) => Path()
  ..moveTo(left, base)
  ..cubicTo(left, top + 6, left + (right - left) * .25, top, 100, top)
  ..cubicTo(right - (right - left) * .25, top, right, top + 6, right, base)
  ..close();

void _clipped(InkCanvas ink, Path shape, VoidCallback draw) {
  ink.canvas
    ..save()
    ..clipPath(shape);
  draw();
  ink.canvas.restore();
}

// ── Head ────────────────────────────────────────────────────────────────────
void _bucketHat(InkCanvas ink, PetPose pose) {
  const denim = Color(0xFF7FB2F0);
  ink.canvas
    ..save()
    ..translate(0, -8);
  ink
    ..path(
      Path()
        ..moveTo(62, 40)
        ..lineTo(34, 62)
        ..quadraticBezierTo(100, 82, 166, 62)
        ..lineTo(138, 40)
        ..close(),
      denim,
    )
    ..path(
      Path()
        ..moveTo(60, 44)
        ..lineTo(68, 8)
        ..quadraticBezierTo(100, -2, 132, 8)
        ..lineTo(140, 44)
        ..quadraticBezierTo(100, 58, 60, 44)
        ..close(),
      const Color(0xFF9CC6F8),
    );
  for (final (x, y, color) in const [
    (84.0, 26.0, Colors.white),
    (118.0, 22.0, AppColors.yellow),
    (66.0, 60.0, AppColors.yellow),
    (132.0, 61.0, Colors.white),
  ]) {
    _daisy(ink, Offset(x, y), color == Colors.white ? 5 : 4, color);
  }
  ink.canvas.restore();
}

void _daisy(InkCanvas ink, Offset at, double size, Color color) {
  for (var i = 0; i < 5; i++) {
    final angle = i * math.pi * 2 / 5;
    ink.oval(at + Offset(math.cos(angle), math.sin(angle)) * size, size * .72,
        size * .72, color,
        outline: false);
  }
  ink.oval(at, size * .6, size * .6, AppColors.coral, outline: false);
}

void _beret(InkCanvas ink, PetPose pose) => ink.rotated(
      const Offset(100, 44),
      -.14,
      () => ink
        ..line(
          Path()
            ..moveTo(104, 14)
            ..lineTo(108, 2),
          width: 6,
        )
        ..path(
          Path()
            ..moveTo(50, 50)
            ..cubicTo(22, 34, 60, 6, 104, 10)
            ..cubicTo(150, 10, 176, 36, 150, 50)
            ..quadraticBezierTo(100, 62, 50, 50)
            ..close(),
          const Color(0xFFB5384B),
        )
        ..line(
          Path()
            ..moveTo(66, 32)
            ..quadraticBezierTo(82, 20, 100, 20),
          width: 4,
          color: const Color(0x66FFFFFF),
        ),
    );

void _headband(InkCanvas ink, Color color) => ink.limb(
      Path()
        ..moveTo(48, 70)
        ..cubicTo(56, 34, 144, 34, 152, 70),
      5,
      color,
    );

void _catEars(InkCanvas ink, PetPose pose) {
  const black = Color(0xFF4A4658);
  _headband(ink, black);
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 34), 46), side * pose.wave(3).abs() * .06, () {
      ink
        ..path(
          Path()
            ..moveTo(_x(side, 14), 44)
            ..lineTo(_x(side, 40), 4)
            ..lineTo(_x(side, 56), 56)
            ..close(),
          black,
        )
        ..path(
          Path()
            ..moveTo(_x(side, 24), 42)
            ..lineTo(_x(side, 38), 20)
            ..lineTo(_x(side, 47), 48)
            ..close(),
          AppColors.pink,
          outline: false,
        );
    });
  }
}

void _bunnyEars(InkCanvas ink, PetPose pose) {
  _headband(ink, const Color(0xFFFFB3CB));
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 24), 46), side * .2 + pose.wave(2, side) * .05,
        () {
      ink
        ..oval(Offset(_x(side, 24), 14), 12, 34, Colors.white)
        ..oval(Offset(_x(side, 24), 17), 5.5, 23, const Color(0xFFFFB3CB),
            outline: false);
    });
  }
  _bow(ink, const Offset(128, 44), 1, AppColors.coral);
}

void _bow(InkCanvas pen, Offset at, double scale, Color color) {
  // Keeps the outline as thick as everywhere else.
  final ink = InkCanvas(pen.canvas, stroke: pen.stroke / scale);
  ink.canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(scale);
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(side * 2, 0)
        ..quadraticBezierTo(side * 10, -13, side * 22, -11)
        ..quadraticBezierTo(side * 26, 0, side * 22, 11)
        ..quadraticBezierTo(side * 10, 13, side * 2, 0)
        ..close(),
      color,
    );
  }
  ink
    ..oval(Offset.zero, 6, 7, color)
    ..canvas.restore();
}

void _frogHat(InkCanvas ink, PetPose pose) {
  const green = Color(0xFF8BD35F);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 28), 14), 16, 16, green);
  }
  ink.path(_dome(46, 154, 8, 58), green);
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, 28), 13), 10, 10, Colors.white, width: 2.4)
      ..oval(Offset(_x(side, 28) + pose.wave(1.4) * 3, 13), 4.6, 4.6,
          AppColors.ink,
          outline: false)
      ..oval(Offset(_x(side, 38), 40), 6, 3.6, const Color(0xFFFF9FA8),
          outline: false);
  }
  ink
    ..line(
      Path()
        ..moveTo(82, 36)
        ..quadraticBezierTo(100, 46, 118, 36),
      width: 3,
    )
    ..box(const Rect.fromLTWH(44, 50, 112, 13), 6.5, const Color(0xFF6CB84A));
}

void _duckHat(InkCanvas ink, PetPose pose) {
  _headband(ink, AppColors.blue);
  ink.rotated(const Offset(100, 40), pose.wave(3) * .08, () {
    ink
      ..path(
        Path()
          ..moveTo(72, 34)
          ..quadraticBezierTo(64, 24, 60, 14)
          ..quadraticBezierTo(80, 18, 88, 18)
          ..cubicTo(82, -22, 126, -22, 122, 8)
          ..cubicTo(132, 22, 126, 44, 100, 44)
          ..quadraticBezierTo(80, 44, 72, 34)
          ..close(),
        AppColors.yellow,
      )
      ..path(
        Path()
          ..moveTo(118, -2)
          ..quadraticBezierTo(134, -6, 137, 4)
          ..quadraticBezierTo(128, 10, 119, 8)
          ..close(),
        const Color(0xFFFF9A2E),
        width: 2.6,
      )
      ..oval(const Offset(108, -3), 3, 3.6, AppColors.ink, outline: false)
      ..line(
        Path()
          ..moveTo(82, 26)
          ..quadraticBezierTo(90, 38, 104, 28),
        width: 2.8,
      );
  });
}

void _cowboyHat(InkCanvas ink, PetPose pose) {
  const leather = Color(0xFFC07B45);
  ink.canvas
    ..save()
    ..translate(0, -9);
  ink
    ..path(
      Path()
        ..moveTo(62, 48)
        ..cubicTo(62, 14, 74, -4, 86, 0)
        ..quadraticBezierTo(100, 10, 114, 0)
        ..cubicTo(126, -4, 138, 14, 138, 48)
        ..close(),
      leather,
    )
    ..path(
      Path()
        ..moveTo(60, 36)
        ..quadraticBezierTo(100, 48, 140, 36)
        ..lineTo(140, 48)
        ..quadraticBezierTo(100, 60, 60, 48)
        ..close(),
      const Color(0xFF6B3F2A),
      width: 2.8,
    )
    ..path(
      Path()
        ..moveTo(22, 34)
        ..quadraticBezierTo(40, 56, 100, 54)
        ..quadraticBezierTo(160, 56, 178, 34)
        ..quadraticBezierTo(172, 70, 100, 72)
        ..quadraticBezierTo(28, 70, 22, 34)
        ..close(),
      leather,
    )
    ..path(starPath(const Offset(100, 47), 7), _gold, width: 2);
  ink.canvas.restore();
}

void _propellerCap(InkCanvas ink, PetPose pose) {
  final dome = _dome(50, 150, 10, 56);
  ink.path(dome, AppColors.blue);
  _clipped(ink, dome, () {
    ink
      ..path(_dome(76, 124, 8, 60), AppColors.yellow, width: 2.6)
      ..path(_dome(92, 108, 6, 60), AppColors.coral, width: 2.6);
  });
  ink
    ..path(dome, Colors.transparent)
    ..path(
      Path()
        ..moveTo(46, 54)
        ..quadraticBezierTo(100, 40, 154, 54)
        ..quadraticBezierTo(150, 72, 100, 66)
        ..quadraticBezierTo(50, 72, 46, 54)
        ..close(),
      AppColors.coral,
    )
    ..line(
      Path()
        ..moveTo(100, 10)
        ..lineTo(100, -4),
      width: 4,
    );
  final spin = math.cos(pose.time * 9);
  for (final side in _sides) {
    ink.oval(Offset(100 + side * 17 * spin, -6), 17 * spin.abs() + 1.5, 5,
        side > 0 ? AppColors.mint : AppColors.yellow,
        width: 2.6);
  }
  ink.oval(const Offset(100, -6), 4, 4, AppColors.coral, width: 2.4);
}

void _santaHat(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(2) * 3;
  ink
    ..path(
      Path()
        ..moveTo(54, 50)
        ..cubicTo(62, 6, 116, -20, 158 + sway, 24)
        ..quadraticBezierTo(140, 22, 146, 50)
        ..close(),
      _red,
    )
    ..oval(Offset(160 + sway, 30), 11, 11, Colors.white)
    ..box(const Rect.fromLTWH(44, 42, 112, 21), 10.5, Colors.white);
}

void _cakeHat(InkCanvas ink, PetPose pose) {
  final flicker = pose.wave(9) * 1.4;
  ink
    ..box(const Rect.fromLTWH(56, 24, 88, 36), 9, const Color(0xFFFFE3A8))
    ..path(
      Path()
        ..moveTo(56, 34)
        ..quadraticBezierTo(56, 14, 74, 14)
        ..lineTo(126, 14)
        ..quadraticBezierTo(144, 14, 144, 34)
        ..quadraticBezierTo(136, 46, 128, 34)
        ..quadraticBezierTo(119, 48, 109, 35)
        ..quadraticBezierTo(100, 48, 91, 35)
        ..quadraticBezierTo(82, 48, 73, 34)
        ..quadraticBezierTo(64, 46, 56, 34)
        ..close(),
      const Color(0xFFFFA9C1),
    )
    ..box(const Rect.fromLTWH(96, -8, 8, 24), 3, AppColors.blue, width: 2.6)
    ..path(
      Path()
        ..moveTo(100 + flicker, -26)
        ..quadraticBezierTo(108, -15, 100, -9)
        ..quadraticBezierTo(92, -15, 100 + flicker, -26)
        ..close(),
      AppColors.yellow,
      width: 2.4,
    );
  for (final x in const [70.0, 130.0]) {
    ink.oval(Offset(x, 14), 7, 7, _red, width: 2.4);
  }
}

void _ribbon(InkCanvas ink, PetPose pose) =>
    ink.rotated(const Offset(100, 36), pose.wave(2) * .05, () {
      for (final side in _sides) {
        ink.path(
          Path()
            ..moveTo(_x(side, 4), 40)
            ..quadraticBezierTo(_x(side, 18), 50, _x(side, 26), 66)
            ..lineTo(_x(side, 12), 64)
            ..quadraticBezierTo(_x(side, 6), 52, 100, 46)
            ..close(),
          const Color(0xFFFF8FB1),
        );
      }
      _bow(ink, const Offset(100, 36), 1.9, const Color(0xFFFFA9C6));
    });

void _quaiThao(InkCanvas ink, PetPose pose) {
  ink
    ..oval(const Offset(100, 34), 72, 21, const Color(0xFFF1D08A))
    ..oval(const Offset(100, 32), 52, 13, const Color(0xFFFBE6B4), width: 2.2)
    ..oval(const Offset(100, 31), 24, 6, const Color(0xFFF1D08A), width: 2);
  for (final side in _sides) {
    final sway = pose.wave(1.9, side) * 3;
    ink
      ..line(
        Path()
          ..moveTo(_x(side, 62), 46)
          ..quadraticBezierTo(_x(side, 66), 70, _x(side, 62) + sway, 92),
        width: 3.4,
        color: const Color(0xFF9A4FC0),
      )
      ..path(
        Path()
          ..moveTo(_x(side, 58) + sway, 90)
          ..lineTo(_x(side, 66) + sway, 90)
          ..lineTo(_x(side, 69) + sway, 112)
          ..lineTo(_x(side, 55) + sway, 112)
          ..close(),
        const Color(0xFFB86BDD),
        width: 2.6,
      );
  }
}

// ── Face ────────────────────────────────────────────────────────────────────
void _pixelGlasses(InkCanvas ink, PetPose pose) {
  const cell = 7.4;
  void block(double x, double y, double w, double h, Color color) =>
      ink.canvas.drawRect(
          Rect.fromLTWH(x, y, w * cell, h * cell), Paint()..color = color);
  block(42, 77, 15.7, 1, AppColors.ink);
  for (final x in const [58.0, 105.0]) {
    block(x, 77, 5, 2.4, AppColors.ink);
    block(x + cell, 92, 3, 1, AppColors.ink);
    // The white steps slide across like a loading screen.
    final step = (pose.time * 2).floor() % 3;
    block(x + cell * (step + .5), 84, 1, 1, Colors.white);
    block(x + cell * (step + 1.5), 91, 1, 1, Colors.white);
  }
}

void _starGlasses(InkCanvas ink, PetPose pose) {
  ink.line(
    Path()
      ..moveTo(92, 86)
      ..lineTo(108, 86)
      ..moveTo(58, 84)
      ..lineTo(46, 78)
      ..moveTo(142, 84)
      ..lineTo(154, 78),
    width: 4.4,
  );
  for (final x in const [77.0, 123.0]) {
    ink
      ..path(starPath(Offset(x, 88), 25), const Color(0xFFFFD23F))
      ..path(starPath(Offset(x, 88), 15), const Color(0xFFFF9BD0), width: 2.2);
  }
  paintSparkle(ink, const Offset(86, 78), pose.wave(3).clamp(0, 1).toDouble());
}

void _cinemaGlasses(InkCanvas ink, PetPose pose) {
  ink.path(
    Path()
      ..moveTo(46, 74)
      ..lineTo(154, 74)
      ..lineTo(150, 102)
      ..lineTo(110, 102)
      ..lineTo(104, 90)
      ..lineTo(96, 90)
      ..lineTo(90, 102)
      ..lineTo(50, 102)
      ..close(),
    Colors.white,
  );
  for (final (x, color) in const [
    (57.0, Color(0xFFFF5A5F)),
    (107.0, Color(0xFF35B8F2)),
  ]) {
    ink
      ..box(Rect.fromLTWH(x, 79, 36, 18), 4, color, width: 2.6)
      ..line(
        Path()
          ..moveTo(x + 8, 93)
          ..lineTo(x + 15, 83),
        width: 3.4,
        color: const Color(0x99FFFFFF),
      );
  }
}

void _cucumberMask(InkCanvas ink, PetPose pose) {
  for (final (x, turn) in const [(77.0, .2), (123.0, -.3)]) {
    ink.rotated(Offset(x, 86), turn, () {
      ink
        ..oval(Offset(x, 86), 15, 15, const Color(0xFF5DB36A))
        ..oval(Offset(x, 86), 11.4, 11.4, const Color(0xFFDDF4B4),
            outline: false);
      for (var i = 0; i < 6; i++) {
        final angle = i * math.pi / 3;
        ink.rotated(Offset(x, 86), angle, () {
          ink.oval(Offset(x, 80), 1.5, 2.8, const Color(0xFF9CCB6B),
              outline: false);
        });
      }
    });
  }
}

void _faceStickers(InkCanvas ink, PetPose pose) {
  ink
    ..path(heartPath(const Offset(58, 104), 8), const Color(0xFFFF5D73),
        width: 2.2)
    ..path(starPath(const Offset(142, 103), 10), _gold, width: 2.2)
    ..path(starPath(const Offset(150, 86), 5.5), AppColors.mint, width: 1.8)
    ..path(heartPath(const Offset(50, 88), 4.6), AppColors.lavender,
        width: 1.8);
  paintSparkle(
      ink, const Offset(145, 99), pose.wave(2.6).clamp(0, 1).toDouble());
}

// ── Neck ────────────────────────────────────────────────────────────────────
void _pearls(InkCanvas ink, PetPose pose) {
  for (var i = 0; i < 9; i++) {
    final t = i / 8;
    ink.oval(Offset(60 + t * 80, 128 + math.sin(t * math.pi) * 22), 6.2, 6.2,
        const Color(0xFFFFFBF2),
        width: 2.4);
  }
  ink
    ..path(
        heartPath(Offset(100, 164 + pose.wave(2)), 10), const Color(0xFFFF8FB1),
        width: 2.6);
}

void _bandana(InkCanvas ink, PetPose pose) {
  final cloth = Path()
    ..moveTo(56, 124)
    ..quadraticBezierTo(100, 140, 144, 124)
    ..quadraticBezierTo(142, 144, 100, 178 + pose.wave(2))
    ..quadraticBezierTo(58, 144, 56, 124)
    ..close();
  ink.path(cloth, const Color(0xFFF4F1EA));
  _clipped(ink, cloth, () {
    // The checked scarf of the Mekong delta.
    for (var i = -6; i < 14; i++) {
      ink
        ..line(
          Path()
            ..moveTo(40.0 + i * 10, 116)
            ..lineTo(80.0 + i * 10, 186),
          width: 3,
          color: const Color(0xAA2A2D3A),
        )
        ..line(
          Path()
            ..moveTo(80.0 + i * 10, 116)
            ..lineTo(40.0 + i * 10, 186),
          width: 3,
          color: const Color(0xAA2A2D3A),
        );
    }
  });
  ink.path(cloth, Colors.transparent);
}

void _camera(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(62, 124)
        ..quadraticBezierTo(76, 146, 82, 156)
        ..moveTo(138, 124)
        ..quadraticBezierTo(124, 146, 118, 156),
      3.4,
      const Color(0xFF8A5530),
    )
    ..box(const Rect.fromLTWH(88, 143, 24, 12), 4, const Color(0xFF4C5266))
    ..box(const Rect.fromLTWH(72, 149, 56, 36), 8, const Color(0xFFFFC7D6))
    ..box(const Rect.fromLTWH(72, 149, 56, 11), 5, Colors.white, width: 2.6)
    ..oval(const Offset(100, 168), 13, 13, const Color(0xFF4C5266))
    ..oval(const Offset(100, 168), 7, 7, const Color(0xFF8FC7FF),
        outline: false)
    ..oval(const Offset(119, 166), 3, 3, _red, outline: false);
  paintSparkle(ink, const Offset(103, 165),
      (pose.wave(2.2) * 1.6).clamp(0, 1).toDouble());
}

void _cloudPillow(InkCanvas ink, PetPose pose) {
  final path = Path();
  for (final (x, y, r) in const [
    (54.0, 134.0, 14.0),
    (72.0, 144.0, 14.0),
    (128.0, 144.0, 14.0),
    (146.0, 134.0, 14.0),
    (90.0, 149.0, 13.0),
    (110.0, 149.0, 13.0),
  ]) {
    path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
  }
  ink
    ..line(path, width: ink.stroke * 2)
    ..path(path, const Color(0xFFEAF5FF), outline: false)
    ..line(
      Path()
        ..moveTo(92, 147)
        ..quadraticBezierTo(95, 151, 98, 147)
        ..moveTo(104, 147)
        ..quadraticBezierTo(107, 151, 110, 147),
      width: 2.4,
    );
}

void _peachLei(InkCanvas ink, PetPose pose) {
  ink.line(
    Path()
      ..moveTo(56, 128)
      ..quadraticBezierTo(100, 164, 144, 128),
    width: 5,
    color: const Color(0xFF8A5A44),
  );
  for (var i = 0; i < 7; i++) {
    final t = i / 6;
    final at = Offset(58 + t * 84, 129 + math.sin(t * math.pi) * 17);
    ink.rotated(at, pose.wave(1.5, i.toDouble()) * .2, () {
      for (var petal = 0; petal < 5; petal++) {
        final angle = petal * math.pi * 2 / 5 - math.pi / 2;
        ink.oval(at + Offset(math.cos(angle), math.sin(angle)) * 5.4, 4.6, 4.6,
            i.isEven ? const Color(0xFFFF7FA3) : const Color(0xFFFFD84D),
            width: 2);
      }
      ink.oval(at, 2.8, 2.8, Colors.white, outline: false);
    });
  }
}

// ── Back ────────────────────────────────────────────────────────────────────
void _guitar(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(120, 130), .55, () {
    ink
      ..box(const Rect.fromLTWH(114, 24, 12, 92), 4, const Color(0xFF6B3F2A))
      ..box(const Rect.fromLTWH(110, 8, 20, 24), 6, const Color(0xFF8A5530))
      ..path(
        Path()
          ..moveTo(120, 96)
          ..cubicTo(146, 92, 150, 116, 142, 128)
          ..cubicTo(166, 142, 158, 184, 120, 184)
          ..cubicTo(82, 184, 74, 142, 98, 128)
          ..cubicTo(90, 116, 94, 92, 120, 96)
          ..close(),
        const Color(0xFFF2A44C),
      )
      ..oval(const Offset(120, 136), 11, 11, const Color(0xFF6B3F2A),
          width: 2.6);
    for (final x in const [116.5, 120.0, 123.5]) {
      ink.line(
        Path()
          ..moveTo(x, 20)
          ..lineTo(x, 164),
        width: 1.2,
        color: const Color(0xCCFFFFFF),
      );
    }
    ink.box(const Rect.fromLTWH(108, 162, 24, 6), 2, const Color(0xFF6B3F2A),
        width: 2);
  });
}

void _jetpack(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    final flame = 16 + pose.wave(18, side).abs() * 9;
    ink
      ..path(
        Path()
          ..moveTo(_x(side, 40), 178)
          ..quadraticBezierTo(
              _x(side, 52), 184 + flame * 1.6, _x(side, 64), 178)
          ..close(),
        const Color(0xFFFF8A3C),
      )
      ..path(
        Path()
          ..moveTo(_x(side, 46), 178)
          ..quadraticBezierTo(_x(side, 52), 180 + flame, _x(side, 58), 178)
          ..close(),
        AppColors.yellow,
        outline: false,
      )
      ..path(
        Path()
          ..moveTo(_x(side, 38), 126)
          ..quadraticBezierTo(_x(side, 52), 84, _x(side, 66), 126)
          ..close(),
        _red,
      )
      ..box(
          Rect.fromCenter(
              center: Offset(_x(side, 52), 150), width: 28, height: 54),
          8,
          const Color(0xFFD5DEE8))
      ..box(
          Rect.fromCenter(
              center: Offset(_x(side, 52), 177), width: 20, height: 8),
          2,
          const Color(0xFF4C5266),
          width: 2.6);
  }
}

void _dragonWings(InkCanvas ink, PetPose pose) {
  final flap = pose.wave(2.4) * .10;
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 34), 150), side * -flap, () {
      ink
        ..path(
          Path()
            ..moveTo(_x(side, 30), 156)
            ..quadraticBezierTo(_x(side, 50), 90, _x(side, 92), 82)
            ..quadraticBezierTo(_x(side, 84), 104, _x(side, 94), 126)
            ..quadraticBezierTo(_x(side, 78), 122, _x(side, 78), 146)
            ..quadraticBezierTo(_x(side, 62), 140, _x(side, 60), 164)
            ..quadraticBezierTo(_x(side, 46), 158, _x(side, 38), 172)
            ..close(),
          const Color(0xFF7B5FD6),
        )
        ..line(
          Path()
            ..moveTo(_x(side, 38), 152)
            ..lineTo(_x(side, 88), 88)
            ..moveTo(_x(side, 40), 152)
            ..lineTo(_x(side, 88), 122)
            ..moveTo(_x(side, 42), 154)
            ..lineTo(_x(side, 74), 142),
          width: 2.8,
          color: const Color(0xFF4E3AA0),
        );
    });
  }
}

void _teddyPack(InkCanvas ink, PetPose pose) {
  const honey = Color(0xFFE3A868);
  // The bear peeks over the shoulder.
  ink.rotated(const Offset(150, 150), .16 + pose.wave(1.8) * .04, () {
    for (final x in const [134.0, 170.0]) {
      ink
        ..oval(Offset(x, 104), 10, 10, honey)
        ..oval(Offset(x, 105), 5, 5, AppColors.pink, outline: false);
    }
    ink
      ..box(const Rect.fromLTWH(124, 134, 56, 58), 20, honey)
      ..oval(const Offset(152, 122), 29, 25, honey)
      ..oval(const Offset(153, 130), 11, 8, const Color(0xFFFFEBD2),
          outline: false)
      ..oval(const Offset(142, 119), 3.4, 4, AppColors.ink, outline: false)
      ..oval(const Offset(164, 119), 3.4, 4, AppColors.ink, outline: false)
      ..oval(const Offset(153, 127), 4, 3, AppColors.ink, outline: false);
  });
}

void _rainbowBack(InkCanvas ink, PetPose pose) {
  const bands = [
    Color(0xFFFF6B6B),
    Color(0xFFFFA94D),
    Color(0xFFFFE066),
    Color(0xFF69DB7C),
    Color(0xFF74C0FC),
  ];
  ink.line(
    Path()
      ..addArc(Rect.fromCircle(center: const Offset(100, 150), radius: 74),
          math.pi, math.pi),
    width: 46,
  );
  for (final (i, color) in bands.indexed) {
    ink.line(
      Path()
        ..addArc(
            Rect.fromCircle(
                center: const Offset(100, 150), radius: 90 - i * 8.0),
            math.pi,
            math.pi),
      width: 8.4,
      color: color,
    );
  }
  for (final side in _sides) {
    final path = Path();
    for (final (dx, dy, r) in const [
      (60.0, 156.0, 12.0),
      (76.0, 148.0, 15.0),
      (90.0, 158.0, 11.0),
    ]) {
      path.addOval(
          Rect.fromCircle(center: Offset(_x(side, dx), dy), radius: r));
    }
    ink
      ..line(path, width: ink.stroke * 2)
      ..path(path, Colors.white, outline: false);
  }
}

// ── Hand ────────────────────────────────────────────────────────────────────
void _lightstick(InkCanvas ink, PetPose pose) {
  final glow = .5 + pose.wave(3).abs() * .5;
  ink
    ..oval(const Offset(144, 122), 27, 27,
        const Color(0xFFFF9BD0).withValues(alpha: glow * .45),
        outline: false)
    ..box(const Rect.fromLTWH(138, 142, 12, 46), 5, Colors.white)
    ..box(const Rect.fromLTWH(134, 138, 20, 10), 4, const Color(0xFFB86BDD))
    ..oval(const Offset(144, 122), 18, 18,
        Color.lerp(const Color(0xFFFFC2E2), const Color(0xFFFF7FC0), glow)!)
    ..path(heartPath(const Offset(144, 122), 9), Colors.white, width: 2);
}

void _selfiePhone(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(134, 182)
        ..lineTo(150, 146),
      5,
      const Color(0xFF4C5266),
    )
    ..rotated(const Offset(156, 120), .14, () {
      ink
        ..box(const Rect.fromLTWH(138, 88, 36, 62), 8, const Color(0xFFFFB3CB))
        ..box(const Rect.fromLTWH(143, 95, 26, 47), 4, const Color(0xFF9FDCFF),
            width: 2.4)
        ..path(heartPath(Offset(156, 118 + pose.wave(3)), 7), _red, width: 2);
    });
  paintSparkle(ink, const Offset(172, 92),
      (pose.wave(2.6) * 1.5).clamp(0, 1).toDouble());
}

void _banhMi(InkCanvas ink, PetPose pose) =>
    ink.rotated(const Offset(142, 160), -.5, () {
      ink
        ..box(
            const Rect.fromLTWH(108, 156, 70, 20), 10, const Color(0xFFD98A3D))
        ..path(
          Path()
            ..moveTo(112, 160)
            ..quadraticBezierTo(120, 146, 128, 156)
            ..quadraticBezierTo(136, 144, 144, 156)
            ..quadraticBezierTo(152, 144, 160, 156)
            ..quadraticBezierTo(168, 146, 174, 160)
            ..close(),
          const Color(0xFF7CC95B),
          width: 2.8,
        )
        ..box(const Rect.fromLTWH(118, 153, 50, 7), 3, const Color(0xFFFF8A73),
            width: 2.2)
        ..box(const Rect.fromLTWH(108, 134, 70, 21), 10.5,
            const Color(0xFFEFAE5B));
      for (final x in const [122.0, 138.0, 154.0]) {
        ink.line(
          Path()
            ..moveTo(x, 149)
            ..lineTo(x + 9, 139),
          width: 3,
          color: const Color(0xFFB9702C),
        );
      }
    });

void _lollipop(InkCanvas ink, PetPose pose) {
  const center = Offset(146, 126);
  ink
    ..limb(
      Path()
        ..moveTo(143, 188)
        ..lineTo(146, 144),
      4,
      Colors.white,
    )
    ..oval(center, 24, 24, const Color(0xFFFF9BC0));
  final swirl = Path()..moveTo(center.dx, center.dy);
  for (var i = 1; i <= 44; i++) {
    final angle = i * .3 + pose.time * .8;
    final reach = i * .45;
    swirl.lineTo(center.dx + math.cos(angle) * reach,
        center.dy + math.sin(angle) * reach);
  }
  ink.line(swirl, width: 4.4, color: Colors.white);
  _bow(ink, const Offset(145, 156), .5, AppColors.mint);
}

void _bouquet(InkCanvas ink, PetPose pose) {
  for (final (x, y, color) in const [
    (128.0, 122.0, Color(0xFFFF8FB1)),
    (164.0, 120.0, Color(0xFFFFD84D)),
    (146.0, 108.0, Color(0xFFFF6B6B)),
    (138.0, 134.0, Color(0xFFC7A2F5)),
    (156.0, 134.0, Color(0xFFFF8FB1)),
  ]) {
    ink.rotated(Offset(x, y), pose.wave(1.6, x) * .12, () {
      for (var i = 0; i < 5; i++) {
        final angle = i * math.pi * 2 / 5;
        ink.oval(Offset(x + math.cos(angle) * 7, y + math.sin(angle) * 7), 6, 6,
            color,
            width: 2.2);
      }
      ink.oval(Offset(x, y), 4, 4, Colors.white, width: 1.8);
    });
  }
  ink.path(
    Path()
      ..moveTo(122, 142)
      ..quadraticBezierTo(147, 156, 172, 142)
      ..lineTo(152, 192)
      ..lineTo(142, 192)
      ..close(),
    const Color(0xFFFFF1D6),
  );
  _bow(ink, const Offset(147, 172), .62, AppColors.coral);
}

void _microphone(InkCanvas ink, PetPose pose) =>
    ink.rotated(const Offset(142, 160), .3, () {
      ink
        ..path(
          Path()
            ..moveTo(133, 140)
            ..lineTo(151, 140)
            ..lineTo(147, 190)
            ..lineTo(137, 190)
            ..close(),
          const Color(0xFF4C5266),
        )
        ..oval(const Offset(142, 126), 17, 18, const Color(0xFFD5DEE8))
        ..line(
          Path()
            ..moveTo(128, 120)
            ..lineTo(156, 120)
            ..moveTo(127, 130)
            ..lineTo(157, 130)
            ..moveTo(136, 111)
            ..lineTo(136, 142)
            ..moveTo(148, 111)
            ..lineTo(148, 142),
          width: 1.8,
          color: const Color(0xFF8C97A8),
        )
        ..box(const Rect.fromLTWH(131, 139, 22, 8), 3, _gold, width: 2.6);
    });

void _gamepad(InkCanvas ink, PetPose pose) {
  final press = pose.wave(5) > 0 ? 1.0 : 0.0;
  ink
    ..path(
      Path()
        ..moveTo(120, 146)
        ..lineTo(166, 146)
        ..cubicTo(186, 146, 188, 192, 174, 192)
        ..quadraticBezierTo(166, 192, 158, 178)
        ..lineTo(128, 178)
        ..quadraticBezierTo(120, 192, 112, 192)
        ..cubicTo(98, 192, 100, 146, 120, 146)
        ..close(),
      const Color(0xFFB9A5F5),
    )
    ..line(
      Path()
        ..moveTo(116, 162)
        ..lineTo(130, 162)
        ..moveTo(123, 155)
        ..lineTo(123, 169),
      width: 5.4,
    );
  for (final (i, (x, y)) in const [(158.0, 166.0), (168.0, 158.0)].indexed) {
    ink.oval(Offset(x, y), 5 - (i == 0 ? press : 0), 5 - (i == 0 ? press : 0),
        i == 0 ? AppColors.yellow : AppColors.coral,
        width: 2.2);
  }
}

void _matcha(InkCanvas ink, PetPose pose) {
  final cup = Path()
    ..moveTo(122, 134)
    ..lineTo(164, 134)
    ..lineTo(158, 192)
    ..quadraticBezierTo(143, 197, 128, 192)
    ..close();
  ink
    ..limb(
      Path()
        ..moveTo(148, 134)
        ..lineTo(156, 108),
      4,
      AppColors.coral,
    )
    ..path(cup, const Color(0xFFF7FBEF));
  _clipped(ink, cup, () {
    ink.path(
      Path()
        ..moveTo(116, 158)
        ..quadraticBezierTo(134, 148 + pose.wave(2) * 2, 146, 158)
        ..quadraticBezierTo(158, 168, 172, 154)
        ..lineTo(172, 128)
        ..lineTo(116, 128)
        ..close(),
      const Color(0xFF9CCB6B),
      outline: false,
    );
    for (final (x, y) in const [(132.0, 146.0), (147.0, 144.0)]) {
      ink.box(Rect.fromLTWH(x, y, 11, 11), 3, const Color(0x99FFFFFF),
          width: 1.8);
    }
  });
  ink
    ..path(cup, Colors.transparent)
    ..box(const Rect.fromLTWH(117, 126, 52, 10), 5, Colors.white)
    ..path(heartPath(const Offset(143, 176), 6), const Color(0xFF7CB34E),
        outline: false);
}

void _skewer(InkCanvas ink, PetPose pose) =>
    ink.rotated(const Offset(144, 160), .28, () {
      ink.limb(
        Path()
          ..moveTo(144, 196)
          ..lineTo(144, 92),
        3,
        const Color(0xFFE3BE86),
      );
      for (final (y, color) in const [
        (108.0, Color(0xFFFFB6C9)),
        (130.0, Color(0xFFFFFBF2)),
        (152.0, Color(0xFFB5DB86)),
      ]) {
        ink
          ..oval(Offset(144, y), 15, 12.5, color)
          ..oval(Offset(139, y - 4), 4, 2.2, const Color(0xAAFFFFFF),
              outline: false);
      }
    });
