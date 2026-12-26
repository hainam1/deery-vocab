part of 'accessory_art.dart';

typedef _Piece = void Function(InkCanvas ink, PetPose pose);

const _moreAccessories = <String?, _Piece>{
  'acc_sprout': _sprout,
  'acc_beanie': _beanie,
  'acc_chef': _chefHat,
  'acc_headphones': _headphones,
  'acc_pirate': _pirateHat,
  'acc_wizard': _wizardHat,
  'acc_halo': _halo,
  'acc_heart_glasses': _heartGlasses,
  'acc_goggles': _goggles,
  'acc_hero_mask': _heroMask,
  'acc_monocle': _monocle,
  'acc_bell': _bell,
  'acc_lei': _lei,
  'acc_backpack': _backpack,
  'acc_surfboard': _surfboard,
  'acc_cape': _cape,
  'acc_butterfly_wings': _butterflyWings,
  'acc_angel_wings': _angelWings,
  'acc_ice_cream': _iceCream,
  'acc_balloon': _balloon,
  'acc_book': _book,
  'acc_boba': _boba,
  'acc_star_lantern': _starLantern,
  'acc_wand': _wand,
  'acc_compass': _compass,
  'acc_trophy': _trophy,
};

double _x(double side, double distance) => 100 + side * distance;
const _sides = [-1.0, 1.0];

/// The part of a back item that shows in front of the chest.
void paintBackStraps(InkCanvas ink, String? id) {
  if (id == 'acc_backpack') {
    for (final side in _sides) {
      ink.limb(
        Path()
          ..moveTo(_x(side, 30), 130)
          ..quadraticBezierTo(_x(side, 24), 148, _x(side, 40), 170),
        6,
        const Color(0xFF2F78C4),
      );
    }
  } else if (id == 'acc_cape') {
    ink
      ..limb(
        Path()
          ..moveTo(66, 130)
          ..quadraticBezierTo(100, 148, 134, 130),
        6,
        _red,
      )
      ..oval(const Offset(100, 140), 8, 8, _gold);
  }
}

// ── Head ────────────────────────────────────────────────────────────────────
void _sprout(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(100, 48), pose.wave(2.2) * .10, () {
    ink.limb(
      Path()
        ..moveTo(100, 48)
        ..quadraticBezierTo(98, 34, 100, 24),
      4,
      const Color(0xFF4F9E3E),
    );
    for (final side in _sides) {
      ink
        ..path(
          Path()
            ..moveTo(100, 25)
            ..quadraticBezierTo(_x(side, 10), 0, _x(side, 34), 6)
            ..quadraticBezierTo(_x(side, 28), 28, 100, 25)
            ..close(),
          const Color(0xFF8BD35F),
        )
        ..line(
          Path()
            ..moveTo(_x(side, 7), 21)
            ..lineTo(_x(side, 23), 12),
          width: 2,
          color: const Color(0xFF4F9E3E),
        );
    }
  });
}

void _beanie(InkCanvas ink, PetPose pose) {
  const wool = Color(0xFF4AA8E0);
  final dome = Path()
    ..moveTo(52, 56)
    ..cubicTo(52, 18, 78, 6, 100, 6)
    ..cubicTo(122, 6, 148, 18, 148, 56)
    ..close();
  ink
    ..oval(Offset(100 + pose.wave(3) * 1.5, 0), 12, 11, AppColors.softWhite)
    ..path(dome, wool);
  for (final x in const [76.0, 100.0, 124.0]) {
    ink.line(
      Path()
        ..moveTo(100 + (x - 100) * .55, 12)
        ..quadraticBezierTo(x, 28, x, 46),
      width: 3,
      color: const Color(0xFF2F83BB),
    );
  }
  ink.box(const Rect.fromLTWH(46, 44, 108, 19), 9, AppColors.softWhite);
}

void _chefHat(InkCanvas ink, PetPose pose) {
  final puff = Path();
  for (final (at, radius) in const [
    (Offset(74, 20), 19.0),
    (Offset(100, 10), 22.0),
    (Offset(126, 20), 19.0),
  ]) {
    puff.addOval(Rect.fromCircle(
        center: at + Offset(pose.wave(1.8, at.dx) * .8, 0), radius: radius));
  }
  puff.addRect(const Rect.fromLTWH(70, 16, 60, 34));
  // Outline first, then fill, so the inner overlaps disappear.
  ink
    ..line(puff, width: ink.stroke * 2)
    ..path(puff, Colors.white, outline: false)
    ..path(
      Path()
        ..moveTo(66, 40)
        ..quadraticBezierTo(100, 48, 134, 40)
        ..lineTo(132, 56)
        ..quadraticBezierTo(100, 66, 68, 56)
        ..close(),
      const Color(0xFFF1EFE8),
    );
}

void _headphones(InkCanvas ink, PetPose pose) {
  ink.limb(
    Path()
      ..moveTo(42, 80)
      ..cubicTo(40, 18, 160, 18, 158, 80),
    7,
    const Color(0xFF3E4256),
  );
  final beat = 1 + pose.wave(6).abs() * .05;
  for (final side in _sides) {
    ink
      ..box(
          Rect.fromCenter(
              center: Offset(_x(side, 59), 86),
              width: 22 * beat,
              height: 38 * beat),
          10,
          AppColors.coral)
      ..box(
          Rect.fromCenter(
              center: Offset(_x(side, 63), 86), width: 7, height: 20),
          3.5,
          AppColors.yellow,
          width: 2);
  }
}

void _pirateHat(InkCanvas ink, PetPose pose) {
  ink
    ..path(
      Path()
        ..moveTo(34, 50)
        ..quadraticBezierTo(48, 40, 58, 22)
        ..quadraticBezierTo(100, -14, 142, 22)
        ..quadraticBezierTo(152, 40, 166, 50)
        ..quadraticBezierTo(100, 72, 34, 50)
        ..close(),
      const Color(0xFF33343F),
    )
    ..line(
      Path()
        ..moveTo(44, 48)
        ..quadraticBezierTo(100, 66, 156, 48),
      width: 4,
      color: _gold,
    )
    ..line(
      Path()
        ..moveTo(84, 40)
        ..lineTo(116, 24)
        ..moveTo(84, 24)
        ..lineTo(116, 40),
      width: 5,
      color: Colors.white,
    )
    ..oval(const Offset(100, 27), 11, 10, Colors.white, outline: false)
    ..oval(const Offset(96, 27), 2.6, 3, AppColors.ink, outline: false)
    ..oval(const Offset(104, 27), 2.6, 3, AppColors.ink, outline: false);
}

void _wizardHat(InkCanvas ink, PetPose pose) {
  const purple = Color(0xFF7A5BD0);
  final bend = pose.wave(1.5) * 3;
  ink
    ..path(
      Path()
        ..moveTo(66, 50)
        ..quadraticBezierTo(82, 8, 104, -6)
        ..quadraticBezierTo(124, -16, 138 + bend, 2)
        ..quadraticBezierTo(122, -2, 122, 14)
        ..quadraticBezierTo(126, 32, 134, 50)
        ..close(),
      purple,
    )
    ..path(
      Path()
        ..moveTo(68, 44)
        ..quadraticBezierTo(100, 54, 132, 44)
        ..lineTo(136, 55)
        ..quadraticBezierTo(100, 66, 64, 55)
        ..close(),
      _gold,
      width: 2.6,
    )
    ..path(
      Path()
        ..moveTo(34, 56)
        ..quadraticBezierTo(100, 40, 166, 56)
        ..quadraticBezierTo(100, 80, 34, 56)
        ..close(),
      purple,
    )
    ..path(starPath(const Offset(98, 26), 8), _gold, width: 2)
    ..path(starPath(const Offset(114, 8), 4.5), _gold, outline: false);
  paintSparkle(ink, Offset(140 + bend, 4), pose.wave(3).clamp(0, 1).toDouble());
}

void _halo(InkCanvas ink, PetPose pose) {
  final y = 14 + pose.wave(1.8) * 2.5;
  final ring = Path()
    ..addOval(Rect.fromCenter(center: Offset(100, y), width: 74, height: 20));
  ink
    ..line(ring, width: 18, color: const Color(0x55FFE58A))
    ..limb(ring, 6, _gold);
  paintSparkle(ink, Offset(130, y - 6), pose.wave(2.4).clamp(0, 1).toDouble());
}

// ── Face ────────────────────────────────────────────────────────────────────
Path heartPath(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy + r)
  ..cubicTo(c.dx - r * 1.5, c.dy + r * .1, c.dx - r * 1.1, c.dy - r * 1.1, c.dx,
      c.dy - r * .35)
  ..cubicTo(c.dx + r * 1.1, c.dy - r * 1.1, c.dx + r * 1.5, c.dy + r * .1, c.dx,
      c.dy + r)
  ..close();

void _heartGlasses(InkCanvas ink, PetPose pose) {
  ink.line(
    Path()
      ..moveTo(92, 84)
      ..lineTo(108, 84)
      ..moveTo(60, 82)
      ..lineTo(46, 78)
      ..moveTo(140, 82)
      ..lineTo(154, 78),
    width: 4.5,
  );
  for (final x in const [77.0, 123.0]) {
    ink
      ..path(heartPath(Offset(x, 86), 18), const Color(0xF2FF6F91))
      ..line(
        Path()
          ..moveTo(x - 10, 82)
          ..quadraticBezierTo(x - 9, 77, x - 5, 77),
        width: 3,
        color: Colors.white,
      );
  }
}

void _goggles(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(148, 96)
        ..cubicTo(172, 98, 170, 60, 168, 26),
      6,
      AppColors.yellow,
    )
    ..limb(
      Path()
        ..moveTo(43, 84)
        ..lineTo(54, 86)
        ..moveTo(157, 84)
        ..lineTo(146, 86),
      7,
      const Color(0xFF3E4256),
    )
    ..box(const Rect.fromLTWH(51, 67, 98, 39), 17, const Color(0x6638C8F0),
        width: 9)
    ..line(
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              const Rect.fromLTWH(51, 67, 98, 39), const Radius.circular(17))),
        width: 4,
        color: AppColors.coral)
    ..line(
      Path()
        ..moveTo(62, 84)
        ..quadraticBezierTo(63, 75, 72, 75),
      width: 3.5,
      color: Colors.white,
    );
}

void _heroMask(InkCanvas ink, PetPose pose) {
  final tail = pose.wave(3) * 4;
  ink
    ..path(
      Path()
        ..moveTo(152, 82)
        ..quadraticBezierTo(168, 78 + tail, 184, 86 + tail)
        ..lineTo(176, 92 + tail)
        ..quadraticBezierTo(166, 90 + tail, 152, 92)
        ..close(),
      _red,
    )
    // Even-odd holes keep the drawn eyes visible through the mask.
    ..path(
      Path()
        ..fillType = PathFillType.evenOdd
        ..moveTo(42, 78)
        ..quadraticBezierTo(76, 62, 100, 74)
        ..quadraticBezierTo(124, 62, 158, 78)
        ..quadraticBezierTo(156, 104, 126, 103)
        ..quadraticBezierTo(108, 102, 100, 92)
        ..quadraticBezierTo(92, 102, 74, 103)
        ..quadraticBezierTo(44, 104, 42, 78)
        ..close()
        ..addOval(Rect.fromCenter(
            center: const Offset(77, 86), width: 27, height: 25))
        ..addOval(Rect.fromCenter(
            center: const Offset(123, 86), width: 27, height: 25)),
      _red,
      width: 2.8,
    );
}

void _monocle(InkCanvas ink, PetPose pose) {
  final swing = pose.wave(2) * 2;
  ink
    ..line(
      Path()
        ..moveTo(136, 98)
        ..quadraticBezierTo(152 + swing, 116, 146 + swing, 136),
      width: 2.6,
      color: const Color(0xFFB8860B),
    )
    ..oval(const Offset(123, 87), 18, 18, const Color(0x44FFFFFF), width: 8)
    ..line(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(123, 87), radius: 18)),
        width: 4,
        color: _gold);
}

// ── Neck ────────────────────────────────────────────────────────────────────
void _bell(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(62, 128)
        ..quadraticBezierTo(100, 148, 138, 128),
      9,
      _red,
    )
    ..rotated(const Offset(100, 140), pose.wave(3.2) * .16, () {
      ink
        ..oval(const Offset(100, 154), 14, 14, _gold)
        ..line(
          Path()
            ..moveTo(87, 153)
            ..lineTo(113, 153),
          width: 2.8,
        )
        ..oval(const Offset(100, 160), 3, 3, AppColors.ink, outline: false);
    });
}

void _lei(InkCanvas ink, PetPose pose) {
  const colors = [AppColors.coral, AppColors.yellow, Color(0xFFFF8FB1)];
  for (var index = 0; index < 9; index++) {
    final along = index / 8;
    final at = Offset(58 + along * 84, 126 + math.sin(along * math.pi) * 26);
    ink.rotated(at, pose.wave(1.5, index * .8) * .25, () {
      for (var petal = 0; petal < 5; petal++) {
        final angle = petal * math.pi * 2 / 5;
        ink.oval(at + Offset(math.cos(angle), math.sin(angle)) * 5, 4.4, 4.4,
            colors[index % 3],
            width: 1.8);
      }
      ink.oval(at, 3, 3, Colors.white, outline: false);
    });
  }
}

// ── Back ────────────────────────────────────────────────────────────────────
void _backpack(InkCanvas ink, PetPose pose) => ink
  ..box(const Rect.fromLTWH(38, 112, 124, 84), 24, const Color(0xFF3F92E0))
  ..box(const Rect.fromLTWH(30, 150, 22, 36), 9, const Color(0xFF2F78C4))
  ..box(const Rect.fromLTWH(148, 150, 22, 36), 9, const Color(0xFF2F78C4));

void _surfboard(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(150, 200), .20 + pose.wave(1.4) * .015, () {
    final board = Path()
      ..moveTo(150, 14)
      ..cubicTo(180, 50, 178, 170, 162, 204)
      ..lineTo(138, 204)
      ..cubicTo(122, 170, 120, 50, 150, 14)
      ..close();
    ink.path(board, const Color(0xFF57D0C6));
    ink.canvas
      ..save()
      ..clipPath(board);
    ink
      ..line(
        Path()
          ..moveTo(150, 0)
          ..lineTo(150, 210),
        width: 8,
        color: Colors.white,
      )
      ..line(
        Path()
          ..moveTo(110, 96)
          ..lineTo(190, 74),
        width: 11,
        color: AppColors.coral,
      )
      ..line(
        Path()
          ..moveTo(110, 116)
          ..lineTo(190, 94),
        width: 7,
        color: AppColors.yellow,
      );
    ink.canvas.restore();
    ink.path(board, Colors.transparent);
  });
}

void _cape(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.8) * 5;
  ink
    ..path(
      Path()
        ..moveTo(70, 124)
        ..cubicTo(48, 140, 34 + sway, 176, 22 + sway, 202)
        ..quadraticBezierTo(44 + sway, 194, 60 + sway, 206)
        ..quadraticBezierTo(100, 196, 140 + sway, 206)
        ..quadraticBezierTo(158 + sway, 194, 180 + sway, 202)
        ..cubicTo(166 + sway, 176, 152, 140, 130, 124)
        ..close(),
      _red,
    )
    ..line(
      Path()
        ..moveTo(56, 148)
        ..quadraticBezierTo(46 + sway, 172, 42 + sway, 192)
        ..moveTo(144, 148)
        ..quadraticBezierTo(156 + sway, 172, 160 + sway, 192),
      width: 3,
      color: const Color(0xFFB5322E),
    );
}

void _butterflyWings(InkCanvas ink, PetPose pose) {
  // Narrowing the wing reads as folding, like a real butterfly at rest.
  final open = .88 + pose.wave(pose.action > 0 ? 20 : 2.6) * .12;
  for (final side in _sides) {
    double x(double v) => _x(side, 30 + (v - 30) * open);
    ink
      ..path(
        Path()
          ..moveTo(x(30), 148)
          ..cubicTo(x(48), 92, x(98), 80, x(98), 112)
          ..cubicTo(x(98), 138, x(66), 152, x(30), 152)
          ..close(),
        const Color(0xFFB58BEE),
      )
      ..path(
        Path()
          ..moveTo(x(30), 152)
          ..cubicTo(x(64), 148, x(92), 164, x(82), 186)
          ..cubicTo(x(70), 204, x(42), 186, x(30), 152)
          ..close(),
        const Color(0xFF7FB8F8),
      )
      ..oval(Offset(x(80), 112), 9 * open, 9, AppColors.yellow, width: 2.4)
      ..oval(Offset(x(62), 122), 5 * open, 5, Colors.white, outline: false)
      ..oval(Offset(x(68), 176), 6 * open, 6, AppColors.pink, width: 2.2);
  }
}

void _angelWings(InkCanvas ink, PetPose pose) {
  final flap = pose.wave(pose.action > 0 ? 18 : 2.2) * .10;
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 34), 148), side * -flap, () {
      ink
        ..path(
          Path()
            ..moveTo(_x(side, 30), 136)
            ..cubicTo(_x(side, 48), 92, _x(side, 84), 78, _x(side, 98), 90)
            ..quadraticBezierTo(_x(side, 102), 108, _x(side, 92), 116)
            ..quadraticBezierTo(_x(side, 96), 130, _x(side, 82), 136)
            ..quadraticBezierTo(_x(side, 82), 150, _x(side, 68), 152)
            ..quadraticBezierTo(_x(side, 64), 166, _x(side, 48), 164)
            ..quadraticBezierTo(_x(side, 38), 164, _x(side, 32), 152)
            ..close(),
          Colors.white,
        )
        ..line(
          Path()
            ..moveTo(_x(side, 92), 116)
            ..quadraticBezierTo(_x(side, 76), 116, _x(side, 62), 122)
            ..moveTo(_x(side, 82), 136)
            ..quadraticBezierTo(_x(side, 68), 134, _x(side, 56), 138)
            ..moveTo(_x(side, 68), 152)
            ..quadraticBezierTo(_x(side, 58), 148, _x(side, 50), 150),
          width: 2.4,
          color: const Color(0xFF9FB4CC),
        );
    });
  }
}

// ── Hand: everything is held near (134, 180) ────────────────────────────────
void _grip(InkCanvas ink, Offset top, Color color) => ink.limb(
      Path()
        ..moveTo(135, 186)
        ..lineTo(top.dx, top.dy),
      4,
      color,
    );

void _iceCream(InkCanvas ink, PetPose pose) => ink
  ..path(
    Path()
      ..moveTo(128, 148)
      ..lineTo(156, 148)
      ..lineTo(142, 188)
      ..close(),
    const Color(0xFFE9B46A),
  )
  ..line(
    Path()
      ..moveTo(134, 152)
      ..lineTo(147, 172)
      ..moveTo(150, 152)
      ..lineTo(137, 172),
    width: 2,
    color: const Color(0xFFB9803A),
  )
  ..oval(const Offset(142, 140), 17, 14, const Color(0xFFFFB3CB))
  ..oval(const Offset(142, 124), 13, 12, const Color(0xFFBFEBD6))
  ..oval(const Offset(145, 111), 5, 5, _red, width: 2.4);

void _balloon(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.3) * 5;
  final at = Offset(178 + sway, 40 + pose.wave(1.7) * 3);
  ink
    ..line(
      Path()
        ..moveTo(136, 182)
        ..quadraticBezierTo(178, 130, at.dx, at.dy + 28),
      width: 2.4,
    )
    ..path(
      Path()
        ..moveTo(at.dx - 5, at.dy + 33)
        ..lineTo(at.dx + 5, at.dy + 33)
        ..lineTo(at.dx, at.dy + 25)
        ..close(),
      AppColors.coral,
      width: 2.6,
    )
    ..oval(at, 21, 26, AppColors.coral)
    ..line(
      Path()
        ..moveTo(at.dx - 11, at.dy - 5)
        ..quadraticBezierTo(at.dx - 9, at.dy - 15, at.dx - 2, at.dy - 17),
      width: 4,
      color: const Color(0xCCFFFFFF),
    );
}

void _book(InkCanvas ink, PetPose pose) {
  ink.path(
    Path()
      ..moveTo(112, 162)
      ..lineTo(140, 168)
      ..lineTo(168, 162)
      ..lineTo(168, 194)
      ..lineTo(140, 200)
      ..lineTo(112, 194)
      ..close(),
    const Color(0xFF7A5BD0),
  );
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(140, 164)
        ..quadraticBezierTo(140 + side * 14, 152, 140 + side * 25, 158)
        ..lineTo(140 + side * 25, 188)
        ..quadraticBezierTo(140 + side * 14, 184, 140, 194)
        ..close(),
      const Color(0xFFFFF9E8),
      width: 2.6,
    );
    for (final y in const [168.0, 176.0]) {
      ink.line(
        Path()
          ..moveTo(140 + side * 7, y)
          ..lineTo(140 + side * 19, y - 2),
        width: 2,
        color: const Color(0xFFB9A88A),
      );
    }
  }
  final rise = (pose.time * .5) % 1;
  paintSparkle(ink, Offset(140 + pose.wave(2) * 8, 156 - rise * 26),
      math.sin(rise * math.pi) * .8);
}

void _boba(InkCanvas ink, PetPose pose) {
  final cup = Path()
    ..moveTo(124, 146)
    ..lineTo(160, 146)
    ..lineTo(155, 194)
    ..lineTo(129, 194)
    ..close();
  ink
    ..limb(
      Path()
        ..moveTo(146, 150)
        ..lineTo(152, 118),
      5,
      AppColors.coral,
    )
    ..path(cup, const Color(0xFFE8C39A))
    ..box(const Rect.fromLTWH(120, 140, 44, 10), 5, Colors.white, width: 2.8);
  for (final (x, y) in const [
    (134.0, 187.0),
    (142.0, 189.0),
    (150.0, 187.0),
    (138.0, 179.0),
    (147.0, 179.0),
  ]) {
    ink.oval(
        Offset(x, y - pose.wave(2, x).abs()), 3.4, 3.4, const Color(0xFF4A2F24),
        outline: false);
  }
}

void _starLantern(InkCanvas ink, PetPose pose) {
  _grip(ink, const Offset(172, 116), const Color(0xFFB9803A));
  ink.rotated(const Offset(172, 114), pose.wave(1.7) * .10, () {
    const at = Offset(172, 108);
    final glow = 1 + pose.wave(2.4) * .08;
    ink
      ..oval(at, 34 * glow, 34 * glow, const Color(0x44FFE27A), outline: false)
      ..line(Path()..addOval(Rect.fromCircle(center: at, radius: 27)), width: 6)
      ..line(Path()..addOval(Rect.fromCircle(center: at, radius: 27)),
          width: 2.4, color: _gold)
      ..path(starPath(at, 26), _red, width: 2.8)
      ..path(starPath(at, 13), _gold, width: 2)
      ..line(
        Path()
          ..moveTo(172, 135)
          ..lineTo(172, 146)
          ..moveTo(167, 136)
          ..lineTo(165, 145)
          ..moveTo(177, 136)
          ..lineTo(179, 145),
        width: 2.4,
        color: _gold,
      );
  });
}

void _wand(InkCanvas ink, PetPose pose) {
  _grip(ink, const Offset(166, 130), const Color(0xFF7A5BD0));
  ink.rotated(const Offset(168, 122), pose.wave(1.6) * .25,
      () => ink.path(starPath(const Offset(168, 122), 19), _gold));
  for (var index = 0; index < 3; index++) {
    final life = (pose.time * .6 + index / 3) % 1;
    paintSparkle(
        ink,
        Offset(180 + index * 5 - life * 8, 108 + life * 34 + index * 4),
        math.sin(life * math.pi) * .8);
  }
}

void _compass(InkCanvas ink, PetPose pose) {
  const at = Offset(144, 172);
  ink
    ..oval(const Offset(144, 147), 6, 6, _gold)
    ..oval(at, 23, 23, _gold)
    ..oval(at, 16, 16, const Color(0xFFFFFBEA), width: 2.4);
  ink.rotated(at, .6 + pose.wave(1.4) * .35 + pose.wave(3.7) * .12, () {
    ink
      ..path(
        Path()
          ..moveTo(at.dx - 4, at.dy)
          ..lineTo(at.dx, at.dy - 13)
          ..lineTo(at.dx + 4, at.dy)
          ..close(),
        _red,
        outline: false,
      )
      ..path(
        Path()
          ..moveTo(at.dx - 4, at.dy)
          ..lineTo(at.dx, at.dy + 13)
          ..lineTo(at.dx + 4, at.dy)
          ..close(),
        const Color(0xFF465C8C),
        outline: false,
      );
  });
  ink.oval(at, 2.4, 2.4, AppColors.ink, outline: false);
}

void _trophy(InkCanvas ink, PetPose pose) {
  ink
    ..limb(
      Path()
        ..moveTo(126, 146)
        ..cubicTo(108, 144, 114, 168, 132, 166)
        ..moveTo(160, 146)
        ..cubicTo(178, 144, 172, 168, 154, 166),
      4,
      _gold,
    )
    ..path(
      Path()
        ..moveTo(122, 138)
        ..lineTo(164, 138)
        ..quadraticBezierTo(162, 172, 143, 176)
        ..quadraticBezierTo(124, 172, 122, 138)
        ..close(),
      _gold,
    )
    ..box(const Rect.fromLTWH(138, 174, 10, 12), 2, _gold)
    ..box(const Rect.fromLTWH(126, 184, 34, 12), 4, const Color(0xFF8A5530))
    ..path(starPath(const Offset(143, 154), 9), const Color(0xFFFFF1A8),
        width: 2);
  paintSparkle(
      ink, const Offset(156, 142), pose.wave(2.6).clamp(0, 1).toDouble());
}
