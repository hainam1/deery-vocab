part of 'pet_art.dart';

/// The twelve Vietnamese zodiac animals. All of them wear a red bib with a
/// lucky coin, so the set reads as one family.
final _zodiacSpecies = <String, _Species>{
  'pet_rat': _Species(
      back: _tail(const Color(0xFFFFB3BE), 7),
      head: _ratHead,
      body: _bibBody(_ratGrey, const Color(0xFFF1EFF4), paws: _pink),
      mouth: const Offset(100, 109)),
  'pet_ox': _Species(
      back: _tail(_oxDark, 8),
      head: _oxHead,
      body: _bibBody(_oxBrown, const Color(0xFFE9C9A4), paws: _oxDark),
      eyeOffset: const Offset(0, -8),
      mouth: const Offset(100, 121)),
  'pet_tiger': _Species(
      back: _tail(_tigerFur, 13, rings: AppColors.ink),
      head: _tigerHead,
      body: _bibBody(_tigerFur, const Color(0xFFFFF4DF), marks: _tigerMarks),
      mouth: const Offset(100, 109)),
  'pet_cat': _Species(
      back: _tail(_greyCat, 12, rings: _greyCatDark),
      head: _greyCatHead,
      body: _bibBody(_greyCat, Colors.white, paws: Colors.white),
      mouth: const Offset(100, 107)),
  'pet_dragon': _Species(
      back: _luckyDragonBack,
      head: _luckyDragonHead,
      body: _bibBody(_luckyGold, const Color(0xFFFFF3C4)),
      mouth: const Offset(100, 116)),
  'pet_snake': const _Species(
      head: _snakeHead, body: _snakeBody, mouth: Offset(100, 108)),
  'pet_horse': _Species(
      back: _horseBack,
      head: _horseHead,
      body: _bibBody(_horseFur, const Color(0xFFF1CFA8),
          paws: const Color(0xFF6B3E26)),
      eyeOffset: const Offset(0, -8),
      mouth: const Offset(100, 120)),
  'pet_goat': _Species(
      head: _goatHead,
      body: _bibBody(_goatWool, Colors.white, paws: const Color(0xFFD8C3A5)),
      mouth: const Offset(100, 108)),
  'pet_monkey': _Species(
      back: _monkeyBack,
      head: _monkeyHead,
      body: _bibBody(_monkeyFur, _monkeyFace),
      mouth: const Offset(100, 112)),
  'pet_rooster': _Species(
      back: _roosterBack,
      head: _roosterHead,
      body: _roosterBody,
      front: _wings(const Color(0xFFFFE9C2)),
      mouth: null),
  'pet_dog': _Species(
      back: _tail(Colors.white, 12, speed: 7),
      head: _spotDogHead,
      body: _bibBody(const Color(0xFFFFFBF2), const Color(0xFFFFEBD2),
          marks: _spotDogMarks),
      mouth: const Offset(100, 111)),
  'pet_pig': _Species(
      back: _pigBack,
      head: _pigHead,
      body: _bibBody(_pigPink, const Color(0xFFFFDCE2),
          paws: const Color(0xFFF58CA0)),
      mouth: const Offset(100, 117)),
};

const _luckyRed = Color(0xFFE8504A);
const _coinGold = Color(0xFFFFC928);

/// A long tail that swings behind the body.
_Layer _tail(Color color, double width, {Color? rings, double speed = 1.8}) =>
    (ink, pose) {
      final sway = pose.wave(speed) * 10;
      final line = Path()
        ..moveTo(138, 194)
        ..cubicTo(186, 198, 186 + sway, 164, 170 + sway, 146)
        ..quadraticBezierTo(162 + sway, 134, 174 + sway, 126);
      ink.limb(line, width, color);
      if (rings == null) return;
      for (final metric in line.computeMetrics()) {
        for (final at in const [.45, .64, .83]) {
          final start = metric.length * at;
          ink.canvas.drawPath(
              metric.extractPath(start, start + 6),
              Paint()
                ..color = rings
                ..style = PaintingStyle.stroke
                ..strokeWidth = width);
        }
      }
    };

_Layer _bibBody(Color fur, Color belly,
        {Color? paws, void Function(InkCanvas ink)? marks}) =>
    (ink, pose) {
      _sittingBody(ink, pose, fur, belly, paws: paws);
      marks?.call(ink);
      _bib(ink);
    };

void _bib(InkCanvas ink) => ink
  ..path(
    Path()
      ..moveTo(77, 126)
      ..quadraticBezierTo(100, 140, 123, 126)
      ..quadraticBezierTo(130, 158, 100, 184)
      ..quadraticBezierTo(70, 158, 77, 126)
      ..close(),
    _luckyRed,
    width: 3,
  )
  ..line(
    Path()
      ..moveTo(82, 146)
      ..quadraticBezierTo(84, 162, 100, 176)
      ..quadraticBezierTo(116, 162, 118, 146),
    width: 2.2,
    color: _coinGold,
  )
  ..oval(const Offset(100, 154), 9.5, 9.5, _coinGold, width: 2.4)
  ..box(const Rect.fromLTWH(96.6, 150.6, 6.8, 6.8), 1, _luckyRed, width: 2);

_Layer _wings(Color color) => (ink, pose) {
      final flap = math.sin(pose.action * math.pi * 6).abs() * 1.1;
      for (final side in _sides) {
        ink.rotated(Offset(_x(side, 42), 136),
            side * -(.2 + pose.wave(2.1).abs() * .1 + flap), () {
          ink.oval(Offset(_x(side, 46), 158), 11, 25, color);
        });
      }
    };

void _whiskers(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    for (final y in const [101.0, 110.0]) {
      ink.line(
        Path()
          ..moveTo(_x(side, 46), y)
          ..lineTo(_x(side, 70 + pose.wave(2.4)), y + (y - 105) * .8),
        width: 2.2,
      );
    }
  }
}

void _roundEars(
    InkCanvas ink, double dx, double dy, double r, Color fur, Color inner) {
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, dx), dy), r, r, fur)
      ..oval(Offset(_x(side, dx), dy + 2), r * .58, r * .58, inner,
          outline: false);
  }
}

// ── Tý ──────────────────────────────────────────────────────────────────────
const _ratGrey = Color(0xFFB9BCCB);

void _ratHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 48, 46, 26, _ratGrey, const Color(0xFFFFC2CB));
  _roundHead(ink, _ratGrey);
  ink.oval(const Offset(100, 111), 26, 16, const Color(0xFFF1EFF4),
      outline: false);
  _whiskers(ink, pose);
  ink.box(const Rect.fromLTWH(95, 112, 10, 9), 2.5, Colors.white, width: 2.2);
  _nose(ink, const Offset(100, 100), const Color(0xFFFF7F8E), 6.5);
}

// ── Sửu ─────────────────────────────────────────────────────────────────────
const _oxBrown = Color(0xFFA9683F);
const _oxDark = Color(0xFF6B3F2A);

void _oxHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink
      ..path(
        Path()
          ..moveTo(_x(side, 26), 52)
          ..quadraticBezierTo(_x(side, 62), 50, _x(side, 60), 14)
          ..quadraticBezierTo(_x(side, 88), 40, _x(side, 44), 68)
          ..close(),
        const Color(0xFFFFF0CF),
      )
      ..rotated(Offset(_x(side, 50), 74), side * pose.wave(1.6) * .08, () {
        ink
          ..oval(Offset(_x(side, 64), 78), 17, 9, _oxBrown)
          ..oval(Offset(_x(side, 65), 79), 9, 4.5, _pink, outline: false);
      });
  }
  _roundHead(ink, _oxBrown);
  for (final x in const [90.0, 100.0, 110.0]) {
    ink.oval(Offset(x, 46 - (x == 100 ? 4 : 0)), 8, 9, _oxDark, width: 2.4);
  }
  ink
    ..oval(const Offset(100, 111), 37, 20, const Color(0xFFF3D5B0))
    ..oval(const Offset(87, 105), 4, 5, _oxDark, outline: false)
    ..oval(const Offset(113, 105), 4, 5, _oxDark, outline: false)
    ..line(
      Path()
        ..addArc(Rect.fromCircle(center: const Offset(100, 107), radius: 8), .3,
            2.5),
      width: 3.6,
      color: _coinGold,
    );
}

// ── Dần ─────────────────────────────────────────────────────────────────────
const _tigerFur = Color(0xFFFFA63D);

void _tigerMarks(InkCanvas ink) {
  for (final y in const [150.0, 164.0, 178.0]) {
    for (final side in _sides) {
      ink.line(
        Path()
          ..moveTo(_x(side, 50), y)
          ..lineTo(_x(side, 43), y + 2),
        width: 4.6,
      );
    }
  }
}

void _tigerHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 43, 48, 18, _tigerFur, const Color(0xFFFFF4DF));
  _roundHead(ink, _tigerFur);
  ink.oval(const Offset(100, 110), 27, 17, const Color(0xFFFFF4DF),
      outline: false);
  ink.line(
    Path()
      ..moveTo(89, 51)
      ..lineTo(111, 51)
      ..moveTo(91, 60)
      ..lineTo(109, 60)
      ..moveTo(100, 50)
      ..lineTo(100, 69),
    width: 4.4,
  );
  for (final side in _sides) {
    ink.line(
      Path()
        ..moveTo(_x(side, 56), 82)
        ..lineTo(_x(side, 45), 84)
        ..moveTo(_x(side, 54), 113)
        ..lineTo(_x(side, 45), 110),
      width: 4.4,
    );
  }
  _nose(ink, const Offset(100, 100), const Color(0xFFE8697A), 7);
}

// ── Mão ─────────────────────────────────────────────────────────────────────
const _greyCat = Color(0xFF9AA7C7);
const _greyCatDark = Color(0xFF66759C);

void _greyCatHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    final flick = pose.time % 3.4 < .4 ? pose.wave(16) * .12 : 0.0;
    ink.rotated(Offset(_x(side, 36), 60), side * flick, () {
      ink
        ..path(
            _roundTriangle(Offset(_x(side, 57), 80), Offset(_x(side, 54), 16),
                Offset(_x(side, 12), 48)),
            _greyCat)
        ..path(
            _roundTriangle(Offset(_x(side, 50), 62), Offset(_x(side, 49), 33),
                Offset(_x(side, 28), 50)),
            _pink,
            outline: false);
    });
  }
  _roundHead(ink, _greyCat);
  // A white blaze runs from the forehead to the chin.
  ink.path(
    Path()
      ..moveTo(100, 50)
      ..quadraticBezierTo(107, 80, 132, 104)
      ..quadraticBezierTo(126, 128, 100, 128)
      ..quadraticBezierTo(74, 128, 68, 104)
      ..quadraticBezierTo(93, 80, 100, 50)
      ..close(),
    Colors.white,
    outline: false,
  );
  _whiskers(ink, pose);
  _nose(ink, const Offset(100, 98), const Color(0xFFFF7F8E), 5.5);
}

// ── Thìn ────────────────────────────────────────────────────────────────────
const _luckyGold = Color(0xFFFFCB45);

void _luckyDragonBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.6) * 8;
  final tail = Path()
    ..moveTo(136, 196)
    ..cubicTo(176, 206, 196 + sway, 178, 170 + sway, 164)
    ..cubicTo(152 + sway, 154, 160 + sway, 132, 178 + sway, 134);
  ink.limb(tail, 14, _luckyGold);
  for (final (dx, dy, r) in const [
    (0.0, 0.0, 11.0),
    (12.0, -8.0, 9.0),
    (13.0, 6.0, 8.0),
  ]) {
    ink.oval(Offset(178 + sway + dx, 132 + dy), r, r, _luckyRed);
  }
}

void _luckyDragonHead(InkCanvas ink, PetPose pose) {
  // The mane flows behind antlers that branch like a deer's.
  ink.path(
      _fluff(const Offset(100, 88), 70, 52, 13, 1.24), const Color(0xFFFF7A4F));
  for (final side in _sides) {
    ink.limb(
      Path()
        ..moveTo(_x(side, 22), 48)
        ..quadraticBezierTo(_x(side, 24), 28, _x(side, 38), 10)
        ..moveTo(_x(side, 26), 30)
        ..lineTo(_x(side, 14), 16),
      6,
      const Color(0xFFFFF3D2),
    );
  }
  _roundHead(ink, _luckyGold);
  ink
    ..path(starPath(const Offset(100, 60), 8), _luckyRed, width: 2.2)
    ..oval(const Offset(100, 110), 34, 18, const Color(0xFFFFF3C4))
    ..oval(const Offset(89, 102), 4, 3, AppColors.ink, outline: false)
    ..oval(const Offset(111, 102), 4, 3, AppColors.ink, outline: false);
  for (final side in _sides) {
    final drift = pose.wave(1.7, side) * 6;
    ink.limb(
      Path()
        ..moveTo(_x(side, 32), 108)
        ..cubicTo(_x(side, 58), 96, _x(side, 62), 128 + drift, _x(side, 82),
            112 + drift),
      2.4,
      const Color(0xFFFF7A4F),
    );
  }
}

// ── Tỵ ──────────────────────────────────────────────────────────────────────
const _snakeGreen = Color(0xFF86CF6B);
const _snakeCream = Color(0xFFFFF2B8);

void _snakeBody(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.6) * 6;
  ink
    ..limb(
      Path()
        ..moveTo(140, 200)
        ..quadraticBezierTo(178, 204, 176 + sway, 178),
      11,
      _snakeGreen,
    )
    ..oval(const Offset(100, 190), 58, 18, _snakeGreen)
    ..oval(const Offset(100, 168), 46, 17, _snakeGreen);
  for (final (x, y) in const [
    (58.0, 190.0),
    (80.0, 197.0),
    (104.0, 199.0),
    (128.0, 196.0),
    (146.0, 188.0),
    (68.0, 170.0),
    (88.0, 177.0),
    (112.0, 177.0),
    (134.0, 169.0),
  ]) {
    ink.oval(Offset(x, y), 5, 3.4, _snakeCream, outline: false);
  }
  ink
    ..box(const Rect.fromLTWH(72, 112, 56, 58), 24, _snakeGreen)
    ..box(const Rect.fromLTWH(84, 124, 32, 45), 14, _snakeCream,
        outline: false);
  _bib(ink);
}

void _snakeHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, _snakeGreen);
  // The tongue flicks out twice in a row.
  if (pose.time % 2.6 < .5) {
    ink.line(
      Path()
        ..moveTo(100, 114)
        ..lineTo(100, 130)
        ..lineTo(94, 137)
        ..moveTo(100, 130)
        ..lineTo(106, 137),
      width: 3.4,
      color: _luckyRed,
    );
  }
  for (final (x, y, r) in const [
    (100.0, 54.0, 7.0),
    (84.0, 60.0, 4.5),
    (116.0, 60.0, 4.5),
  ]) {
    ink.oval(Offset(x, y), r, r * .8, const Color(0xFF4F9E3E), outline: false);
  }
  ink
    ..oval(const Offset(100, 112), 34, 14, const Color(0xFFB5E59A),
        outline: false)
    ..oval(const Offset(94, 98), 2.2, 1.8, AppColors.ink, outline: false)
    ..oval(const Offset(106, 98), 2.2, 1.8, AppColors.ink, outline: false);
}

// ── Ngọ ─────────────────────────────────────────────────────────────────────
const _horseFur = Color(0xFFD98B52);
const _horseMane = Color(0xFF7A3F2A);

void _horseBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(2) * 9;
  ink.path(
    Path()
      ..moveTo(134, 188)
      ..cubicTo(160, 150, 196 + sway, 160, 182 + sway, 204)
      ..quadraticBezierTo(170 + sway, 192, 164 + sway, 206)
      ..quadraticBezierTo(152, 198, 134, 200)
      ..close(),
    _horseMane,
  );
}

void _horseHead(InkCanvas ink, PetPose pose) {
  ink.path(_fluff(const Offset(100, 74), 62, 40, 11, 1.2), _horseMane);
  for (final side in _sides) {
    ink
      ..path(
          _roundTriangle(Offset(_x(side, 46), 60), Offset(_x(side, 44), 12),
              Offset(_x(side, 18), 48), .22),
          _horseFur)
      ..path(
          _roundTriangle(Offset(_x(side, 40), 52), Offset(_x(side, 40), 28),
              Offset(_x(side, 26), 48), .22),
          _pink,
          outline: false);
  }
  _roundHead(ink, _horseFur);
  ink
    ..path(
      Path()
        ..moveTo(94, 40)
        ..cubicTo(74, 46, 78, 66, 88, 72)
        ..quadraticBezierTo(90, 60, 98, 58)
        ..quadraticBezierTo(98, 70, 108, 76)
        ..cubicTo(120, 62, 118, 42, 94, 40)
        ..close(),
      _horseMane,
      width: 2.8,
    )
    ..oval(const Offset(100, 111), 33, 21, const Color(0xFFFBE3C6))
    ..oval(const Offset(87, 105), 3.6, 4.6, _horseMane, outline: false)
    ..oval(const Offset(113, 105), 3.6, 4.6, _horseMane, outline: false);
}

// ── Mùi ─────────────────────────────────────────────────────────────────────
const _goatWool = Color(0xFFFFF7E8);

/// A scalloped oval: wool, manes and fluffy toys.
Path _fluff(Offset center, double rx, double ry, int bumps,
    [double depth = 1.2]) {
  Offset at(double angle, double k) =>
      center + Offset(math.cos(angle) * rx * k, math.sin(angle) * ry * k);
  final step = math.pi * 2 / bumps;
  final path = Path();
  final first = at(-math.pi / 2, 1);
  path.moveTo(first.dx, first.dy);
  for (var i = 0; i < bumps; i++) {
    final from = -math.pi / 2 + i * step;
    final a = at(from + step * .2, depth);
    final b = at(from + step * .8, depth);
    final end = at(from + step, 1);
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
  }
  return path..close();
}

void _goatHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink
      ..limb(
        Path()
          ..moveTo(_x(side, 26), 48)
          ..cubicTo(_x(side, 40), 8, _x(side, 82), 26, _x(side, 70), 52)
          ..quadraticBezierTo(_x(side, 62), 62, _x(side, 56), 50),
        10,
        const Color(0xFFD6A56A),
      )
      ..rotated(Offset(_x(side, 48), 82), side * pose.wave(1.5) * .1, () {
        ink
          ..oval(Offset(_x(side, 66), 88), 18, 9, const Color(0xFFF1DDBE))
          ..oval(Offset(_x(side, 67), 89), 10, 4.5, _pink, outline: false);
      });
  }
  _roundHead(ink, const Color(0xFFF1DDBE));
  ink
    ..path(_fluff(const Offset(100, 52), 34, 13, 9, 1.35), _goatWool, width: 3)
    ..path(
      _roundTriangle(const Offset(88, 126), const Offset(100, 152),
          const Offset(112, 126)),
      _goatWool,
      width: 3,
    );
  _nose(ink, const Offset(100, 99), const Color(0xFFE58C93), 6);
}

// ── Thân ────────────────────────────────────────────────────────────────────
const _monkeyFur = Color(0xFFA8693F);
const _monkeyFace = Color(0xFFFFE0BC);

void _monkeyBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.7) * 7;
  ink.limb(
    Path()
      ..moveTo(136, 194)
      ..cubicTo(196, 206, 200 + sway, 142, 172 + sway, 140)
      ..cubicTo(154 + sway, 140, 156 + sway, 164, 172 + sway, 160),
    9,
    _monkeyFur,
  );
}

void _monkeyHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 58, 84, 18, _monkeyFur, _monkeyFace);
  _roundHead(ink, _monkeyFur);
  ink
    ..path(
      Path()
        ..moveTo(100, 66)
        ..cubicTo(88, 52, 52, 58, 56, 88)
        ..cubicTo(56, 96, 60, 100, 64, 102)
        ..cubicTo(62, 124, 84, 127, 100, 127)
        ..cubicTo(116, 127, 138, 124, 136, 102)
        ..cubicTo(140, 100, 144, 96, 144, 88)
        ..cubicTo(148, 58, 112, 52, 100, 66)
        ..close(),
      _monkeyFace,
      width: 2.8,
    )
    ..line(
      Path()
        ..moveTo(94, 42)
        ..quadraticBezierTo(90, 30, 82, 30)
        ..moveTo(100, 42)
        ..lineTo(100, 26)
        ..moveTo(106, 42)
        ..quadraticBezierTo(110, 30, 118, 30),
      width: 4,
    )
    ..oval(const Offset(95, 102), 2.2, 2, AppColors.ink, outline: false)
    ..oval(const Offset(105, 102), 2.2, 2, AppColors.ink, outline: false);
}

// ── Dậu ─────────────────────────────────────────────────────────────────────
const _roosterCream = Color(0xFFFFF6E3);

void _roosterBack(InkCanvas ink, PetPose pose) {
  for (final (i, color) in const [
    Color(0xFF2E8F73),
    Color(0xFF3F92E0),
    Color(0xFFFF7A4F),
    _coinGold,
  ].indexed) {
    ink.rotated(const Offset(134, 186), pose.wave(2, i * .4) * .06, () {
      final reach = 54.0 - i * 6;
      ink.limb(
        Path()
          ..moveTo(130, 190)
          ..cubicTo(150 + reach * .3, 180, 142 + reach, 160 - i * 2,
              132 + reach, 118 + i * 20),
        9,
        color,
      );
    });
  }
}

void _roosterBody(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 21), 203), 17, 7, const Color(0xFFFFA22E));
  }
  ink.path(
    Path()
      ..moveTo(64, 122)
      ..cubicTo(40, 150, 44, 200, 76, 202)
      ..lineTo(124, 202)
      ..cubicTo(156, 200, 160, 150, 136, 122)
      ..close(),
    _roosterCream,
  );
  _bib(ink);
}

void _roosterHead(InkCanvas ink, PetPose pose) {
  final bob = pose.wave(2.4) * .04;
  ink.rotated(const Offset(100, 46), bob, () {
    ink.path(
      Path()
        ..moveTo(74, 50)
        ..cubicTo(62, 20, 82, 14, 87, 26)
        ..cubicTo(88, 0, 112, 0, 113, 26)
        ..cubicTo(118, 14, 138, 20, 126, 50)
        ..close(),
      _luckyRed,
    );
  });
  _roundHead(ink, _roosterCream);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 6), 122), 7, 10, _luckyRed, width: 2.8);
  }
  if (pose.smilingEyes) {
    ink.path(
      Path()
        ..moveTo(88, 102)
        ..lineTo(112, 102)
        ..quadraticBezierTo(100, 124, 88, 102)
        ..close(),
      const Color(0xFFB83A3A),
      width: 2.8,
    );
  }
  ink.path(
    Path()
      ..moveTo(84, 100)
      ..quadraticBezierTo(100, 84, 116, 100)
      ..quadraticBezierTo(108, 114, 100, 114)
      ..quadraticBezierTo(92, 114, 84, 100)
      ..close(),
    const Color(0xFFFFA22E),
    width: 3,
  );
}

// ── Tuất ────────────────────────────────────────────────────────────────────
const _spotBrown = Color(0xFFB9743F);

void _spotDogMarks(InkCanvas ink) =>
    ink.oval(const Offset(142, 168), 7, 11, _spotBrown, outline: false);

void _spotDogHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, const Color(0xFFFFFBF2));
  ink
    ..oval(const Offset(124, 84), 20, 21, const Color(0xFFE9B27C),
        outline: false)
    ..oval(const Offset(100, 111), 25, 15, const Color(0xFFFFEBD2),
        outline: false);
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 42), 58), side * pose.wave(1.8) * .07, () {
      ink.path(
        Path()
          ..moveTo(_x(side, 26), 48)
          ..cubicTo(_x(side, 48), 34, _x(side, 74), 52, _x(side, 72), 96)
          ..cubicTo(_x(side, 66), 112, _x(side, 50), 104, _x(side, 48), 74)
          ..close(),
        _spotBrown,
      );
    });
  }
  _nose(ink, const Offset(100, 100), AppColors.ink, 8);
}

// ── Hợi ─────────────────────────────────────────────────────────────────────
const _pigPink = Color(0xFFFFB2C0);

void _pigBack(InkCanvas ink, PetPose pose) => ink.rotated(
      const Offset(144, 184),
      pose.wave(5) * .12,
      () => ink.limb(
        Path()
          ..moveTo(142, 186)
          ..cubicTo(164, 190, 168, 166, 156, 168)
          ..cubicTo(146, 172, 160, 186, 174, 172),
        5,
        _pigPink,
      ),
    );

void _pigHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 36), 56), side * pose.wave(1.9) * .07, () {
      ink.path(
        Path()
          ..moveTo(_x(side, 18), 50)
          ..quadraticBezierTo(_x(side, 34), 14, _x(side, 62), 26)
          ..quadraticBezierTo(_x(side, 76), 44, _x(side, 60), 68)
          ..close(),
        const Color(0xFFFF93A6),
      );
    });
  }
  _roundHead(ink, _pigPink);
  ink
    ..oval(const Offset(100, 102), 19, 13, const Color(0xFFFF93A6))
    ..oval(const Offset(93, 102), 3.4, 5, const Color(0xFFB9485E),
        outline: false)
    ..oval(const Offset(107, 102), 3.4, 5, const Color(0xFFB9485E),
        outline: false);
}
