part of 'pet_art.dart';

/// Our own characters in styles young learners like: a fluffy art toy, meme
/// animals and little food spirits.
final _trendSpecies = <String, _Species>{
  'pet_fuzzy': _Species(
      head: _fuzzyHead,
      body: _fuzzyBody,
      hatLift: -4,
      mouth: null,
      back: (ink, pose) => ink.path(
          _fluff(Offset(148, 188 + pose.wave(5)), 13, 12, 7, 1.3),
          _fuzzyLilac)),
  'pet_redpanda': _Species(
      back: _tail(_redPanda, 17, rings: const Color(0xFFFFE2BF)),
      head: _redPandaHead,
      body: _plainBody(_redPanda, const Color(0xFF6B3227),
          paws: const Color(0xFF6B3227)),
      mouth: const Offset(100, 110)),
  'pet_raccoon': _Species(
      back: _tail(_raccoonGrey, 17, rings: _raccoonDark),
      head: _raccoonHead,
      body:
          _plainBody(_raccoonGrey, const Color(0xFFE9ECF1), paws: _raccoonDark),
      mouth: const Offset(100, 110)),
  'pet_otter': _Species(
      back: _tail(_otterBrown, 15),
      head: _otterHead,
      body: _otterBody,
      mouth: const Offset(100, 111)),
  'pet_hippo': _Species(
      head: _hippoHead,
      body: _plainBody(_hippoGrey, const Color(0xFFF3C3CB)),
      eyeOffset: const Offset(0, -14),
      mouth: const Offset(100, 120)),
  'pet_seal': const _Species(
      back: _sealBack,
      head: _sealHead,
      body: _sealBody,
      front: _sealFront,
      mouth: Offset(100, 110)),
  'pet_hamster': _Species(
      head: _hamsterHead, body: _hamsterBody, mouth: const Offset(100, 106)),
  'pet_goose': _Species(
      back: _gooseBack,
      head: _gooseHead,
      body: _gooseBody,
      front: _wings(Colors.white),
      mouth: null),
  'pet_alien': _Species(
      head: _alienHead,
      body: _plainBody(const Color(0xFF8B7BE8), const Color(0xFFCFC6FF),
          paws: _alienGreen),
      mouth: const Offset(100, 114)),
  'pet_mushroom': _Species(
      head: _mushroomHead,
      body: _plainBody(const Color(0xFFFFF3DC), const Color(0xFFFFFFFF)),
      mouth: const Offset(100, 110),
      hatLift: -26),
  'pet_berry': _Species(
      head: _berryHead,
      body: _plainBody(const Color(0xFFFFF7F0), const Color(0xFFFFDCE2)),
      mouth: const Offset(100, 111)),
  'pet_shark': _Species(
      back: _sharkBack,
      head: _sharkHead,
      body: _plainBody(_sharkBlue, Colors.white),
      mouth: null),
};

_Layer _plainBody(Color fur, Color belly, {Color? paws}) =>
    (ink, pose) => _sittingBody(ink, pose, fur, belly, paws: paws);

// ── Fluffy art toy ──────────────────────────────────────────────────────────
const _fuzzyLilac = Color(0xFFC9A7F2);
const _fuzzySkin = Color(0xFFFFE7D2);

void _fuzzyBody(InkCanvas ink, PetPose pose) {
  ink
    ..path(_fluff(const Offset(100, 164), 46, 42, 13, 1.2), _fuzzyLilac)
    ..path(heartPath(const Offset(100, 162), 13), const Color(0xFFFF8FB1),
        width: 2.6);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 24), 202), 16, 8, _fuzzySkin);
    if (!pose.freePaws) continue;
    final lift = math.sin(pose.action * math.pi) * .9;
    ink.rotated(Offset(_x(side, 38), 144), side * (-.2 - lift), () {
      ink
        ..box(
            Rect.fromCenter(
                center: Offset(_x(side, 40), 160), width: 18, height: 34),
            9,
            _fuzzyLilac)
        ..oval(Offset(_x(side, 40), 177), 7, 6, _fuzzySkin, width: 2.6);
    });
  }
}

void _fuzzyHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(_x(side, 20), 46)
        ..quadraticBezierTo(_x(side, 22), 18, _x(side, 40), 8)
        ..quadraticBezierTo(_x(side, 50), 26, _x(side, 48), 54)
        ..close(),
      const Color(0xFFFFD66B),
    );
  }
  ink
    ..path(_fluff(const Offset(100, 86), 62, 47, 15, 1.2), _fuzzyLilac)
    ..path(
      Path()
        ..moveTo(100, 60)
        ..cubicTo(134, 52, 150, 72, 146, 94)
        ..cubicTo(142, 122, 120, 126, 100, 126)
        ..cubicTo(80, 126, 58, 122, 54, 94)
        ..cubicTo(50, 72, 66, 52, 100, 60)
        ..close(),
      _fuzzySkin,
      width: 2.8,
    )
    ..oval(const Offset(100, 97), 4, 3, const Color(0xFFB9743F),
        outline: false);
  // The cheeky grin shows two small fangs.
  final grin = Path()
    ..moveTo(78, 104)
    ..quadraticBezierTo(100, 112, 122, 104)
    ..quadraticBezierTo(116, pose.smilingEyes ? 124 : 120, 100, 121)
    ..quadraticBezierTo(84, pose.smilingEyes ? 124 : 120, 78, 104)
    ..close();
  ink.path(grin, const Color(0xFF8E3B4E), width: 2.8);
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(_x(side, 15), 107)
        ..lineTo(_x(side, 11), 116)
        ..lineTo(_x(side, 6), 109)
        ..close(),
      Colors.white,
      width: 1.6,
    );
  }
}

// ── Red panda ───────────────────────────────────────────────────────────────
const _redPanda = Color(0xFFD9643A);

void _redPandaHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink
      ..path(
          _roundTriangle(Offset(_x(side, 60), 76), Offset(_x(side, 62), 20),
              Offset(_x(side, 16), 48), .32),
          Colors.white)
      ..path(
          _roundTriangle(Offset(_x(side, 52), 64), Offset(_x(side, 54), 32),
              Offset(_x(side, 28), 50), .3),
          const Color(0xFF6B3227),
          outline: false);
  }
  _roundHead(ink, _redPanda);
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, 25), 68), 9, 5.5, Colors.white, outline: false)
      ..path(
        Path()
          ..moveTo(_x(side, 56), 88)
          ..quadraticBezierTo(_x(side, 30), 92, _x(side, 24), 118)
          ..quadraticBezierTo(_x(side, 52), 122, _x(side, 56), 88)
          ..close(),
        Colors.white,
        outline: false,
      );
  }
  ink.oval(const Offset(100, 109), 24, 16, Colors.white, outline: false);
  _nose(ink, const Offset(100, 100), AppColors.ink, 7);
}

// ── Raccoon ─────────────────────────────────────────────────────────────────
const _raccoonGrey = Color(0xFFA9B0BF);
const _raccoonDark = Color(0xFF4C5266);

void _raccoonHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink
      ..path(
          _roundTriangle(Offset(_x(side, 58), 74), Offset(_x(side, 58), 20),
              Offset(_x(side, 18), 48), .28),
          _raccoonGrey)
      ..path(
          _roundTriangle(Offset(_x(side, 50), 62), Offset(_x(side, 51), 34),
              Offset(_x(side, 30), 50), .28),
          _raccoonDark,
          outline: false);
  }
  _roundHead(ink, _raccoonGrey);
  for (final side in _sides) {
    ink
      ..path(
        Path()
          ..moveTo(_x(side, 57), 92)
          ..cubicTo(_x(side, 54), 66, _x(side, 14), 62, _x(side, 7), 88)
          ..cubicTo(_x(side, 18), 104, _x(side, 40), 112, _x(side, 57), 92)
          ..close(),
        _raccoonDark,
        outline: false,
      )
      // A pale ring keeps the eyes readable on the mask.
      ..oval(Offset(_x(side, 23), 86), 12, 13, Colors.white, outline: false);
  }
  ink.oval(const Offset(100, 111), 24, 15, Colors.white, outline: false);
  _nose(ink, const Offset(100, 101), AppColors.ink, 7.5);
}

// ── Otter ───────────────────────────────────────────────────────────────────
const _otterBrown = Color(0xFF9A6B4C);
const _otterCream = Color(0xFFF6E2C6);

void _otterBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _otterBrown, _otterCream);
  // A favourite clam rests on the belly.
  ink
    ..path(
      Path()
        ..moveTo(84, 178)
        ..cubicTo(84, 156, 116, 156, 116, 178)
        ..quadraticBezierTo(100, 188, 84, 178)
        ..close(),
      const Color(0xFFFFB6C4),
      width: 2.8,
    )
    ..line(
      Path()
        ..moveTo(100, 181)
        ..lineTo(100, 164)
        ..moveTo(97, 181)
        ..lineTo(91, 167)
        ..moveTo(103, 181)
        ..lineTo(109, 167),
      width: 2,
    );
}

void _otterHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 51, 62, 12, _otterBrown, const Color(0xFF6E4631));
  _roundHead(ink, _otterBrown);
  ink.path(
    Path()
      ..moveTo(46, 100)
      ..quadraticBezierTo(74, 84, 100, 92)
      ..quadraticBezierTo(126, 84, 154, 100)
      ..quadraticBezierTo(144, 128, 100, 128)
      ..quadraticBezierTo(56, 128, 46, 100)
      ..close(),
    _otterCream,
    outline: false,
  );
  _whiskers(ink, pose);
  _nose(ink, const Offset(100, 101), AppColors.ink, 9);
}

// ── Pygmy hippo ─────────────────────────────────────────────────────────────
const _hippoGrey = Color(0xFF9B93AE);

void _hippoHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 40, 44, 11, _hippoGrey, const Color(0xFFF3A9B6));
  _roundHead(ink, _hippoGrey);
  ink
    ..oval(const Offset(100, 107), 50, 25, const Color(0xFFB9B2C9))
    ..oval(const Offset(80, 95), 5, 4, const Color(0xFF5B546E), outline: false)
    ..oval(const Offset(120, 95), 5, 4, const Color(0xFF5B546E), outline: false)
    // Always freshly out of the bath.
    ..oval(const Offset(74, 56), 8, 3.4, const Color(0x99FFFFFF),
        outline: false);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 36), 112), 8, 5, _pink, outline: false);
  }
}

// ── Seal ────────────────────────────────────────────────────────────────────
const _sealWhite = Color(0xFFF2F6FB);
const _sealShade = Color(0xFFD5E0EC);

void _sealBack(InkCanvas ink, PetPose pose) => ink.rotated(
      const Offset(140, 196),
      pose.wave(2.2) * .08,
      () {
        for (final turn in const [-.5, .35]) {
          ink.rotated(const Offset(142, 194), turn,
              () => ink.oval(const Offset(164, 194), 20, 9, _sealShade));
        }
      },
    );

void _sealBody(InkCanvas ink, PetPose pose) => ink
  ..path(
    Path()
      ..moveTo(66, 122)
      ..cubicTo(28, 156, 34, 206, 66, 206)
      ..lineTo(134, 206)
      ..cubicTo(166, 206, 172, 156, 134, 122)
      ..close(),
    _sealWhite,
  )
  ..oval(const Offset(100, 176), 38, 24, Colors.white, outline: false);

void _sealFront(InkCanvas ink, PetPose pose) {
  final clap = math.sin(pose.action * math.pi * 6).abs() * .7;
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 44), 164), side * (.5 - clap), () {
      ink.oval(Offset(_x(side, 48), 180), 10, 22, _sealShade);
    });
  }
}

void _sealHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, _sealWhite);
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, 11), 109), 14, 11, Colors.white, width: 2.6)
      ..oval(Offset(_x(side, 11), 109), 1.4, 1.4, AppColors.ink, outline: false)
      ..oval(Offset(_x(side, 16), 112), 1.4, 1.4, AppColors.ink,
          outline: false);
  }
  ink.oval(const Offset(100, 60), 14, 5, _sealShade, outline: false);
  _whiskers(ink, pose);
  _nose(ink, const Offset(100, 101), AppColors.ink, 7);
}

// ── Hamster ─────────────────────────────────────────────────────────────────
const _hamsterGold = Color(0xFFF6BE73);

void _hamsterBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _hamsterGold, Colors.white, paws: _pink);
  ink
    ..path(
      _roundTriangle(const Offset(88, 176), const Offset(100, 150),
          const Offset(112, 176)),
      const Color(0xFF4A4550),
      width: 2.6,
    )
    ..oval(const Offset(100, 176), 12, 8, const Color(0xFF4A4550), width: 2.6)
    ..line(
      Path()
        ..moveTo(100, 160)
        ..lineTo(100, 178)
        ..moveTo(95, 168)
        ..lineTo(94, 178)
        ..moveTo(105, 168)
        ..lineTo(106, 178),
      width: 2,
      color: Colors.white,
    );
}

void _hamsterHead(InkCanvas ink, PetPose pose) {
  _roundEars(ink, 40, 48, 14, _hamsterGold, _pink);
  // The cheeks puff up while it chews.
  final puff = 1 + pose.wave(6).abs() * .05;
  _roundHead(ink, _hamsterGold);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 38), 108), 25 * puff, 20 * puff, Colors.white);
  }
  ink
    ..path(
      Path()
        ..moveTo(100, 56)
        ..quadraticBezierTo(112, 84, 126, 100)
        ..quadraticBezierTo(120, 128, 100, 128)
        ..quadraticBezierTo(80, 128, 74, 100)
        ..quadraticBezierTo(88, 84, 100, 56)
        ..close(),
      Colors.white,
      outline: false,
    )
    ..box(const Rect.fromLTWH(95.5, 110, 9, 8), 2, Colors.white, width: 2);
  _nose(ink, const Offset(100, 98), const Color(0xFFFF7F8E), 5);
}

// ── Goose ───────────────────────────────────────────────────────────────────
const _gooseBeak = Color(0xFFFF9A2E);

void _gooseBack(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 22), 203 - math.max(0, side * pose.wave(3)) * 3),
        19, 7, _gooseBeak);
  }
  ink.path(
    _roundTriangle(const Offset(136, 200), Offset(178, 166 + pose.wave(4) * 3),
        const Offset(140, 164), .2),
    Colors.white,
  );
}

void _gooseBody(InkCanvas ink, PetPose pose) => ink
  ..path(
    Path()
      ..moveTo(78, 116)
      ..cubicTo(30, 158, 46, 202, 76, 202)
      ..lineTo(124, 202)
      ..cubicTo(154, 202, 170, 158, 122, 116)
      ..close(),
    Colors.white,
  )
  // A knitted scarf, because this goose means business.
  ..box(const Rect.fromLTWH(70, 124, 60, 14), 7, AppColors.blue)
  ..box(const Rect.fromLTWH(108, 130, 14, 30), 5, AppColors.blue);

void _gooseHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, Colors.white);
  final open = pose.smilingEyes ? 10.0 : pose.wave(3).abs() * 2;
  ink
    ..path(
      Path()
        ..moveTo(74, 104)
        ..quadraticBezierTo(100, 114 + open, 126, 104)
        ..quadraticBezierTo(118, 122 + open, 100, 122 + open)
        ..quadraticBezierTo(82, 122 + open, 74, 104)
        ..close(),
      const Color(0xFFE0751C),
      width: 3,
    )
    ..path(
      Path()
        ..moveTo(70, 104)
        ..cubicTo(76, 88, 124, 88, 130, 104)
        ..quadraticBezierTo(100, 116, 70, 104)
        ..close(),
      _gooseBeak,
      width: 3,
    )
    ..oval(const Offset(93, 98), 2.2, 1.6, AppColors.ink, outline: false)
    ..oval(const Offset(107, 98), 2.2, 1.6, AppColors.ink, outline: false);
  for (final side in _sides) {
    ink.line(
      Path()
        ..moveTo(_x(side, 34), 66)
        ..lineTo(_x(side, 14), 73),
      width: 4,
    );
  }
}

// ── Alien ───────────────────────────────────────────────────────────────────
const _alienGreen = Color(0xFF9BE58A);

void _alienHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    final sway = pose.wave(2.2, side) * 4;
    ink
      ..limb(
        Path()
          ..moveTo(_x(side, 20), 50)
          ..quadraticBezierTo(_x(side, 22), 28, _x(side, 36) + sway, 18),
        4,
        _alienGreen,
      )
      ..oval(Offset(_x(side, 37) + sway, 14), 8, 8, const Color(0xFFFFE05C));
  }
  ink.path(
    Path()
      ..moveTo(100, 40)
      ..cubicTo(150, 38, 172, 66, 162, 90)
      ..cubicTo(152, 114, 124, 131, 100, 131)
      ..cubicTo(76, 131, 48, 114, 38, 90)
      ..cubicTo(28, 66, 50, 38, 100, 40)
      ..close(),
    _alienGreen,
  );
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, 23), 86), 15, 17, Colors.white, width: 2.6)
      ..oval(Offset(_x(side, 34), 56), 5, 3.4, const Color(0xFF6CC45B),
          outline: false);
  }
  ink.oval(const Offset(100, 58), 6, 4, const Color(0xFF6CC45B),
      outline: false);
}

// ── Mushroom sprite ─────────────────────────────────────────────────────────
void _mushroomHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, const Color(0xFFFFF3DC));
  final cap = Path()
    ..moveTo(24, 70)
    ..cubicTo(26, 8, 72, -8, 100, -8)
    ..cubicTo(128, -8, 174, 8, 176, 70)
    ..quadraticBezierTo(100, 86, 24, 70)
    ..close();
  ink.path(cap, const Color(0xFFF2564B));
  ink.canvas
    ..save()
    ..clipPath(cap);
  for (final (x, y, r) in const [
    (100.0, 18.0, 14.0),
    (58.0, 40.0, 11.0),
    (142.0, 40.0, 11.0),
    (100.0, 58.0, 8.0),
    (32.0, 66.0, 8.0),
    (168.0, 66.0, 8.0),
  ]) {
    ink.oval(Offset(x, y), r, r * .86, Colors.white, outline: false);
  }
  ink.canvas.restore();
  ink.path(cap, Colors.transparent);
}

// ── Strawberry bear ─────────────────────────────────────────────────────────
void _berryHead(InkCanvas ink, PetPose pose) {
  const cream = Color(0xFFFFF7F0);
  const berry = Color(0xFFFF5D73);
  _roundEars(ink, 47, 44, 17, berry, const Color(0xFFFFB3BE));
  _roundHead(ink, berry);
  for (final (x, y) in const [
    (60.0, 66.0),
    (78.0, 54.0),
    (122.0, 54.0),
    (140.0, 66.0),
    (52.0, 100.0),
    (148.0, 100.0),
  ]) {
    ink.oval(Offset(x, y), 2, 3, const Color(0xFFFFE6A0), outline: false);
  }
  ink.path(
    Path()
      ..moveTo(100, 66)
      ..cubicTo(130, 60, 146, 76, 142, 98)
      ..cubicTo(138, 122, 118, 126, 100, 126)
      ..cubicTo(82, 126, 62, 122, 58, 98)
      ..cubicTo(54, 76, 70, 60, 100, 66)
      ..close(),
    cream,
    width: 2.8,
  );
  // Leaves and a stalk on top of the hood.
  for (final turn in const [-1.1, -.55, 0.0, .55, 1.1]) {
    ink.rotated(const Offset(100, 44), turn + pose.wave(1.8) * .03, () {
      ink.path(
        Path()
          ..moveTo(94, 46)
          ..quadraticBezierTo(92, 28, 100, 18)
          ..quadraticBezierTo(108, 28, 106, 46)
          ..close(),
        const Color(0xFF6CC45B),
        width: 2.8,
      );
    });
  }
  ink.oval(const Offset(100, 109), 18, 12, Colors.white, outline: false);
  _nose(ink, const Offset(100, 101), const Color(0xFF8A5530), 6);
}

// ── Plush shark ─────────────────────────────────────────────────────────────
const _sharkBlue = Color(0xFF7FA9D8);

void _sharkBack(InkCanvas ink, PetPose pose) => ink.rotated(
      const Offset(140, 190),
      pose.wave(3) * .12,
      () => ink.path(
        Path()
          ..moveTo(132, 196)
          ..quadraticBezierTo(158, 192, 168, 154)
          ..quadraticBezierTo(184, 168, 178, 186)
          ..quadraticBezierTo(194, 190, 192, 206)
          ..quadraticBezierTo(160, 210, 132, 202)
          ..close(),
        _sharkBlue,
      ),
    );

void _sharkHead(InkCanvas ink, PetPose pose) {
  ink.path(
    Path()
      ..moveTo(78, 48)
      ..quadraticBezierTo(90, 8, 122, 2)
      ..quadraticBezierTo(116, 28, 124, 50)
      ..close(),
    const Color(0xFF5F8CC0),
  );
  _roundHead(ink, _sharkBlue);
  ink.path(
    Path()
      ..moveTo(46, 102)
      ..quadraticBezierTo(100, 88, 154, 102)
      ..quadraticBezierTo(144, 129, 100, 129)
      ..quadraticBezierTo(56, 129, 46, 102)
      ..close(),
    Colors.white,
    outline: false,
  );
  final mouth = Path()
    ..moveTo(68, 103)
    ..quadraticBezierTo(100, 112, 132, 103)
    ..quadraticBezierTo(124, 126, 100, 126)
    ..quadraticBezierTo(76, 126, 68, 103)
    ..close();
  ink.path(mouth, const Color(0xFFE85D6A), width: 2.8);
  for (var i = 0; i < 6; i++) {
    final x = 77.0 + i * 8;
    final y = 106.0 + (i == 2 || i == 3 ? 1.6 : 0);
    ink.path(
      Path()
        ..moveTo(x, y)
        ..lineTo(x + 3, y + 7)
        ..lineTo(x + 6, y)
        ..close(),
      Colors.white,
      width: 1.4,
    );
  }
  for (final side in _sides) {
    ink.line(
      Path()
        ..moveTo(_x(side, 53), 74)
        ..lineTo(_x(side, 50), 86)
        ..moveTo(_x(side, 47), 72)
        ..lineTo(_x(side, 44), 84),
      width: 2.6,
      color: const Color(0xFF47719F),
    );
  }
}
