part of 'pet_art.dart';

const _friendSpecies = <String, _Species>{
  'pet_frog': _Species(
      head: _frogHead,
      body: _frogBody,
      eyeOffset: Offset(0, -28),
      hatLift: -21,
      mouth: Offset(100, 100)),
  'pet_bunny': _Species(
      back: _bunnyBack,
      head: _bunnyHead,
      body: _bunnyBody,
      mouth: Offset(100, 108)),
  'pet_koala':
      _Species(head: _koalaHead, body: _koalaBody, mouth: Offset(100, 118)),
  'pet_nghe': _Species(
      back: _ngheBack,
      head: _ngheHead,
      body: _ngheBody,
      eyeOffset: Offset(0, -6),
      mouth: Offset(100, 118)),
  'pet_fox': _Species(
      back: _foxBack, head: _foxHead, body: _foxBody, mouth: Offset(100, 112)),
  'pet_panda':
      _Species(head: _pandaHead, body: _pandaBody, mouth: Offset(100, 111)),
  'pet_owl':
      _Species(back: _owlBack, head: _owlHead, body: _owlBody, mouth: null),
  'pet_axo': _Species(
      back: _axoBack, head: _axoHead, body: _axoBody, mouth: Offset(100, 100)),
  'pet_unicorn': _Species(
      back: _unicornBack,
      head: _unicornHead,
      body: _unicornBody,
      mouth: Offset(100, 114)),
  'pet_phoenix': _Species(
      back: _phoenixBack, head: _phoenixHead, body: _phoenixBody, mouth: null),
  'pet_goldie': _Species(
      back: _goldieBack,
      head: _goldieHead,
      body: _goldieBody,
      eyeOffset: Offset(0, -10),
      mouth: Offset(100, 116)),
};

/// Mirrors a horizontal distance from the centre line.
double _x(double side, double distance) => 100 + side * distance;

const _sides = [-1.0, 1.0];

// ── Frog ────────────────────────────────────────────────────────────────────
const _frogGreen = Color(0xFF7CCB5B);
const _frogDark = Color(0xFF4F9E3E);

void _frogBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _frogGreen, const Color(0xFFF4F6C8));
  for (final spot in const [Offset(60, 160), Offset(141, 172)]) {
    ink.oval(spot, 5, 4, _frogDark, outline: false);
  }
}

void _frogHead(InkCanvas ink, PetPose pose) {
  // The eyes ride on two bumps above a wide, flat head.
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 23), 58), 19, 19, _frogGreen);
  }
  ink
    ..path(
      Path()
        ..moveTo(100, 62)
        ..cubicTo(146, 60, 166, 78, 164, 98)
        ..cubicTo(160, 122, 130, 130, 100, 130)
        ..cubicTo(70, 130, 40, 122, 36, 98)
        ..cubicTo(34, 78, 54, 60, 100, 62)
        ..close(),
      _frogGreen,
    )
    ..oval(const Offset(100, 116), 44, 11, const Color(0xFFA6E07F),
        outline: false);
  for (final side in _sides) {
    ink
      ..oval(Offset(_x(side, 23), 61), 17, 14, _frogGreen, outline: false)
      ..oval(Offset(_x(side, 23), 58), 13, 13, Colors.white, width: 2.4)
      ..oval(Offset(_x(side, 5), 84), 2, 1.6, _frogDark, outline: false);
  }
}

// ── Bunny ───────────────────────────────────────────────────────────────────
const _bunnyFur = Color(0xFFFFFBF4);
const _bunnyPink = Color(0xFFFFC4CF);

void _bunnyBack(InkCanvas ink, PetPose pose) =>
    ink.oval(Offset(152, 190 + pose.wave(6) * .8), 13, 12, _bunnyFur);

void _bunnyBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _bunnyFur, const Color(0xFFFFE6EA));

void _bunnyHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    final sway = pose.wave(1.7, side) * .06;
    ink.rotated(Offset(_x(side, 24), 54), side * .16 + sway, () {
      ink
        ..oval(Offset(_x(side, 25), 22), 13, 36, _bunnyFur)
        ..oval(Offset(_x(side, 25), 25), 6, 25, _bunnyPink, outline: false);
    });
  }
  _roundHead(ink, _bunnyFur);
  _nose(ink, const Offset(100, 99), const Color(0xFFFF8FA0), 5.5);
  ink.box(const Rect.fromLTWH(95, 112, 10, 9), 2.5, Colors.white, width: 2.2);
}

// ── Koala ───────────────────────────────────────────────────────────────────
const _koalaGrey = Color(0xFFAEB9C8);

void _koalaBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _koalaGrey, const Color(0xFFF4F4F0));

void _koalaHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 44), 70), side * pose.wave(1.5) * .06, () {
      ink
        ..oval(Offset(_x(side, 53), 60), 25, 24, _koalaGrey)
        ..oval(Offset(_x(side, 54), 62), 15, 14, const Color(0xFFFFD3D8),
            outline: false);
      // A little fluff breaks the round ear.
      for (final tuft in const [(66.0, 74.0), (72.0, 66.0)]) {
        ink.line(
          Path()
            ..moveTo(_x(side, tuft.$1 - 8), tuft.$2 - 4)
            ..lineTo(_x(side, tuft.$1), tuft.$2),
          width: 2.4,
        );
      }
    });
  }
  _roundHead(ink, _koalaGrey);
  ink
    ..oval(const Offset(100, 97), 11, 15, const Color(0xFF3B4150))
    ..oval(const Offset(97, 91), 3, 4, const Color(0x88FFFFFF), outline: false);
}

// ── Water buffalo calf ──────────────────────────────────────────────────────
const _ngheFur = Color(0xFF8A7F88);
const _ngheDark = Color(0xFF5E5560);

void _ngheBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(2.4) * 9;
  ink
    ..limb(
      Path()
        ..moveTo(142, 186)
        ..quadraticBezierTo(172, 178, 168 + sway, 154),
      5,
      _ngheFur,
    )
    ..oval(Offset(168 + sway, 150), 7, 10, _ngheDark);
}

void _ngheBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _ngheFur, const Color(0xFFCDBFC4), paws: _ngheDark);

void _ngheHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    // Broad crescent horns are what read as a buffalo.
    ink.path(
      Path()
        ..moveTo(_x(side, 26), 52)
        ..cubicTo(_x(side, 62), 58, _x(side, 78), 40, _x(side, 66), 10)
        ..cubicTo(_x(side, 62), 30, _x(side, 48), 38, _x(side, 22), 38)
        ..close(),
      const Color(0xFFF1E3BE),
    );
    ink.rotated(Offset(_x(side, 50), 74), side * (.12 + pose.wave(2) * .10),
        () {
      ink
        ..oval(Offset(_x(side, 64), 78), 20, 11, _ngheFur)
        ..oval(Offset(_x(side, 65), 79), 12, 5.5, _pink, outline: false);
    });
  }
  _roundHead(ink, _ngheFur);
  ink
    ..path(
      Path()
        ..moveTo(82, 46)
        ..quadraticBezierTo(88, 66, 96, 54)
        ..quadraticBezierTo(100, 72, 106, 54)
        ..quadraticBezierTo(114, 64, 118, 46)
        ..quadraticBezierTo(100, 38, 82, 46)
        ..close(),
      _ngheDark,
      width: 2.6,
    )
    ..box(const Rect.fromLTWH(66, 94, 68, 36), 17, const Color(0xFFCDBFC4),
        width: 3)
    ..oval(const Offset(87, 105), 4.4, 3.4, _ngheDark, outline: false)
    ..oval(const Offset(113, 105), 4.4, 3.4, _ngheDark, outline: false);
}

// ── Fox ─────────────────────────────────────────────────────────────────────
const _foxFur = Color(0xFFF26B3A);
const _foxDark = Color(0xFF5B3A36);

void _foxBack(InkCanvas ink, PetPose pose) {
  ink.rotated(const Offset(140, 194), pose.wave(1.9) * .10, () {
    ink
      ..path(
        Path()
          ..moveTo(130, 200)
          ..cubicTo(176, 210, 204, 176, 186, 136)
          ..cubicTo(180, 124, 172, 120, 168, 116)
          ..cubicTo(168, 140, 148, 150, 142, 172)
          ..close(),
        _foxFur,
      )
      ..path(
        Path()
          ..moveTo(168, 116)
          ..cubicTo(182, 124, 192, 138, 191, 156)
          ..quadraticBezierTo(182, 146, 174, 152)
          ..quadraticBezierTo(170, 144, 161, 146)
          ..quadraticBezierTo(168, 134, 168, 116)
          ..close(),
        _bunnyFur,
        width: 2.8,
      );
  });
}

void _foxBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _foxFur, _bunnyFur, paws: _foxDark);

void _foxHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    final flick = pose.time % 3.8 < .4 ? pose.wave(15) * .10 : 0.0;
    ink.rotated(Offset(_x(side, 38), 60), side * flick, () {
      ink
        ..path(
          _roundTriangle(Offset(_x(side, 58), 80), Offset(_x(side, 56), 8),
              Offset(_x(side, 12), 48), .10),
          _foxFur,
        )
        ..path(
          _roundTriangle(Offset(_x(side, 57), 34), Offset(_x(side, 56), 9),
              Offset(_x(side, 40), 24), .14),
          _foxDark,
          outline: false,
        );
    });
  }
  _roundHead(ink, _foxFur);
  // White cheeks taper towards the nose.
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(_x(side, 57), 90)
        ..cubicTo(_x(side, 40), 88, _x(side, 18), 92, 100, 104)
        ..lineTo(100, 128)
        ..cubicTo(_x(side, 30), 128, _x(side, 54), 118, _x(side, 57), 90)
        ..close(),
      _bunnyFur,
      outline: false,
    );
  }
  _nose(ink, const Offset(100, 101), AppColors.ink, 6.5);
}

// ── Panda ───────────────────────────────────────────────────────────────────
const _pandaDark = Color(0xFF45444F);

void _pandaBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _bunnyFur, const Color(0xFFF1ECE2), paws: _pandaDark);
  ink.path(
    Path()
      ..moveTo(68, 127)
      ..quadraticBezierTo(100, 140, 132, 127)
      ..quadraticBezierTo(142, 138, 146, 150)
      ..quadraticBezierTo(100, 160, 54, 150)
      ..quadraticBezierTo(58, 138, 68, 127)
      ..close(),
    _pandaDark,
    width: 2.8,
  );
}

void _pandaHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 40), 60), side * pose.wave(1.6) * .05,
        () => ink.oval(Offset(_x(side, 43), 49), 17, 17, _pandaDark));
  }
  _roundHead(ink, _bunnyFur);
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 24), 88), side * .45, () {
      ink.oval(Offset(_x(side, 24), 88), 14, 18, _pandaDark, outline: false);
    });
    // Without a pale eye the pupil would vanish into the patch.
    ink.oval(Offset(_x(side, 23), 86), 10, 10.5, Colors.white, outline: false);
  }
  _nose(ink, const Offset(100, 101), AppColors.ink, 6);
}

// ── Owl ─────────────────────────────────────────────────────────────────────
const _owlBrown = Color(0xFFA0714B);
const _owlDark = Color(0xFF6E4A30);
const _owlCream = Color(0xFFF7E3BF);

void _birdBody(InkCanvas ink, Color coat, Color belly) => ink
  ..path(
    Path()
      ..moveTo(62, 122)
      ..cubicTo(38, 148, 44, 200, 76, 202)
      ..lineTo(124, 202)
      ..cubicTo(156, 200, 162, 148, 138, 122)
      ..close(),
    coat,
  )
  ..oval(const Offset(100, 166), 32, 33, belly, outline: false);

/// Folded wings that open during a trick, like the penguin's flippers.
void _foldedWings(InkCanvas ink, PetPose pose, Color coat, Color tip) {
  final flap = math.sin(pose.action * math.pi * 6).abs() * 1.1;
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 42), 134),
        side * -(.12 + pose.wave(2.1).abs() * .06 + flap), () {
      ink
        ..path(
          Path()
            ..moveTo(_x(side, 34), 134)
            ..cubicTo(_x(side, 60), 128, _x(side, 66), 160, _x(side, 50), 190)
            ..quadraticBezierTo(_x(side, 34), 172, _x(side, 34), 134)
            ..close(),
          coat,
        )
        ..line(
          Path()
            ..moveTo(_x(side, 42), 162)
            ..quadraticBezierTo(_x(side, 50), 168, _x(side, 56), 160),
          width: 2.6,
          color: tip,
        );
    });
  }
}

void _birdFeet(InkCanvas ink) {
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 20), 203), 15, 7, const Color(0xFFFFB02E));
  }
}

void _beak(InkCanvas ink, PetPose pose, Color color) {
  if (pose.smilingEyes) {
    ink.path(
      Path()
        ..moveTo(92, 104)
        ..lineTo(108, 104)
        ..quadraticBezierTo(100, 122, 92, 104)
        ..close(),
      const Color(0xFFE85D6A),
      width: 2.6,
    );
  }
  ink.path(
    Path()
      ..moveTo(90, 98)
      ..quadraticBezierTo(100, 88, 110, 98)
      ..quadraticBezierTo(106, 110, 100, 112)
      ..quadraticBezierTo(94, 110, 90, 98)
      ..close(),
    color,
    width: 3,
  );
}

void _owlBack(InkCanvas ink, PetPose pose) => _birdFeet(ink);

void _owlBody(InkCanvas ink, PetPose pose) {
  _birdBody(ink, _owlBrown, _owlCream);
  for (var row = 0; row < 3; row++) {
    for (var column = 0; column < 3 - row % 2; column++) {
      final x = 100 + (column - (2 - row % 2) / 2) * 16;
      final y = 154.0 + row * 13;
      ink.line(
        Path()
          ..moveTo(x - 5, y)
          ..quadraticBezierTo(x, y + 6, x + 5, y),
        width: 2.6,
        color: _owlBrown,
      );
    }
  }
  _foldedWings(ink, pose, _owlDark, _owlBrown);
}

void _owlHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.path(
      _roundTriangle(Offset(_x(side, 54), 74), Offset(_x(side, 54), 24),
          Offset(_x(side, 14), 46), .12),
      _owlDark,
    );
  }
  _roundHead(ink, _owlBrown);
  for (final side in _sides) {
    ink.oval(Offset(_x(side, 24), 86), 25, 25, _owlCream, width: 2.8);
  }
  _beak(ink, pose, const Color(0xFFFFB02E));
}

// ── Axolotl ─────────────────────────────────────────────────────────────────
const _axoPink = Color(0xFFFFBFD0);
const _axoGill = Color(0xFFF0668A);

void _axoBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.8) * 7;
  ink.path(
    Path()
      ..moveTo(130, 200)
      ..cubicTo(164, 204, 182 + sway, 190, 186 + sway, 158)
      ..cubicTo(166 + sway, 156, 150, 166, 136, 176)
      ..close(),
    _axoGill,
  );
}

void _axoBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _axoPink, const Color(0xFFFFE9EF));

void _axoHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    for (var frond = 0; frond < 3; frond++) {
      final root = Offset(_x(side, 48), 70 + frond * 15);
      final angle =
          side * ((frond - 1) * .42 + pose.wave(2.2, frond * .9) * .09);
      ink.rotated(root, angle, () {
        final tip = Offset(_x(side, 84), root.dy - 6);
        ink.limb(
          Path()
            ..moveTo(root.dx, root.dy)
            ..quadraticBezierTo(_x(side, 68), root.dy - 8, tip.dx, tip.dy),
          7,
          _axoGill,
        );
        for (final along in const [60.0, 68.0, 76.0]) {
          ink.line(
            Path()
              ..moveTo(_x(side, along), root.dy - 4)
              ..lineTo(_x(side, along + 4), root.dy + 6),
            width: 3,
            color: _axoGill,
          );
        }
      });
    }
  }
  ink
    ..path(
      Path()
        ..moveTo(100, 46)
        ..cubicTo(146, 46, 164, 68, 160, 94)
        ..cubicTo(156, 120, 130, 130, 100, 130)
        ..cubicTo(70, 130, 44, 120, 40, 94)
        ..cubicTo(36, 68, 54, 46, 100, 46)
        ..close(),
      _axoPink,
    )
    ..oval(const Offset(100, 118), 34, 9, const Color(0xFFFFDCE5),
        outline: false);
  for (final spot in const [Offset(88, 58), Offset(100, 54), Offset(112, 58)]) {
    ink.oval(spot, 2.8, 2.4, _axoGill, outline: false);
  }
}

// ── Unicorn ─────────────────────────────────────────────────────────────────
const _unicornFur = Color(0xFFFFFAFF);
const _mane = [
  Color(0xFFFF9EBB),
  Color(0xFFFFD36B),
  Color(0xFF8BE0C4),
  Color(0xFF8FC7FF),
  Color(0xFFC9A2F2),
];

/// Coloured locks share one ink edge, so no strand hides its neighbour.
void _ribbon(InkCanvas ink, double width, Path Function(int lock) strand) {
  for (var lock = 0; lock < _mane.length; lock++) {
    ink.line(strand(lock), width: width + ink.stroke * 2);
  }
  for (var lock = 0; lock < _mane.length; lock++) {
    ink.line(strand(lock), width: width, color: _mane[lock]);
  }
}

void _unicornBack(InkCanvas ink, PetPose pose) => _ribbon(ink, 6.5, (lock) {
      final sway = pose.wave(1.7, lock * .35) * 5;
      return Path()
        ..moveTo(136, 190 - lock * 3)
        ..cubicTo(168 - lock * 3, 200 - lock * 6, 186 + sway - lock * 6,
            178 - lock * 2, 188 + sway - lock * 6.5, 138 + lock * 3);
    });

void _unicornBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _unicornFur, const Color(0xFFF1E4FB),
        paws: const Color(0xFFC9A2F2));

void _unicornHead(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink
      ..path(
        _roundTriangle(Offset(_x(side, 52), 66), Offset(_x(side, 48), 20),
            Offset(_x(side, 22), 48), .16),
        _unicornFur,
      )
      ..path(
        _roundTriangle(Offset(_x(side, 45), 56), Offset(_x(side, 45), 33),
            Offset(_x(side, 32), 49), .2),
        _pink,
        outline: false,
      );
  }
  _roundHead(ink, _unicornFur);
  // The mane falls over one side so both eyes stay clear.
  _ribbon(ink, 6.5, (lock) {
    final sway = pose.wave(1.6, lock * .5) * 2;
    return Path()
      ..moveTo(100 - lock * 2, 44 + lock * 2)
      ..cubicTo(72 - lock * 1.5, 38 + lock * 6, 46 + lock * 3.5, 48 + lock * 7,
          33 + lock * 5 + sway, 104 - lock * 7);
  });
  final horn = Path()
    ..moveTo(100, -8)
    ..lineTo(111, 44)
    ..quadraticBezierTo(100, 50, 89, 44)
    ..close();
  ink
    ..path(horn, AppColors.yellow)
    ..line(
      Path()
        ..moveTo(94, 24)
        ..lineTo(106, 17)
        ..moveTo(92, 36)
        ..lineTo(108, 28),
      width: 2.4,
    )
    ..oval(const Offset(100, 111), 30, 17, const Color(0xFFFFE3EC),
        outline: false)
    ..oval(const Offset(90, 104), 2.8, 2.2, AppColors.ink, outline: false)
    ..oval(const Offset(110, 104), 2.8, 2.2, AppColors.ink, outline: false);
}

// ── Phoenix ─────────────────────────────────────────────────────────────────
const _phoenixRed = Color(0xFFF0523A);
const _phoenixOrange = Color(0xFFFF9A2E);

void _phoenixBack(InkCanvas ink, PetPose pose) {
  for (var plume = 0; plume < 3; plume++) {
    final sway = pose.wave(1.6, plume * .7) * 6;
    final tip = Offset(188 + sway - plume * 12, 118 + plume * 26);
    ink
      ..limb(
        Path()
          ..moveTo(126, 192)
          ..cubicTo(166, 200 - plume * 4, 178 + sway, 160 + plume * 10, tip.dx,
              tip.dy),
        9,
        [_phoenixRed, _phoenixOrange, AppColors.yellow][plume],
      )
      ..oval(tip, 9, 11, AppColors.yellow)
      ..oval(tip, 4, 5, _phoenixRed, outline: false);
  }
  final flap = pose.wave(pose.action > 0 ? 22 : 2.8) * .16;
  for (final side in _sides) {
    ink.rotated(Offset(_x(side, 34), 150), side * -flap, () {
      ink
        ..path(
          Path()
            ..moveTo(_x(side, 30), 140)
            ..quadraticBezierTo(_x(side, 54), 94, _x(side, 92), 92)
            ..quadraticBezierTo(_x(side, 82), 108, _x(side, 94), 116)
            ..quadraticBezierTo(_x(side, 80), 126, _x(side, 86), 138)
            ..quadraticBezierTo(_x(side, 68), 142, _x(side, 70), 156)
            ..quadraticBezierTo(_x(side, 52), 154, _x(side, 40), 170)
            ..close(),
          _phoenixOrange,
        )
        ..path(
          Path()
            ..moveTo(_x(side, 36), 142)
            ..quadraticBezierTo(_x(side, 54), 112, _x(side, 74), 106)
            ..quadraticBezierTo(_x(side, 68), 126, _x(side, 44), 152)
            ..close(),
          AppColors.yellow,
          outline: false,
        );
    });
  }
  _birdFeet(ink);
}

void _phoenixBody(InkCanvas ink, PetPose pose) =>
    _birdBody(ink, _phoenixRed, const Color(0xFFFFE08A));

void _phoenixHead(InkCanvas ink, PetPose pose) {
  for (var flame = -1; flame <= 1; flame++) {
    final lift = pose.wave(5, flame * 1.3) * 3;
    ink.rotated(Offset(100 + flame * 10, 50), flame * .5, () {
      final x = 100.0 + flame * 10;
      ink
        ..path(
          Path()
            ..moveTo(x - 11, 52)
            ..quadraticBezierTo(x - 14, 28, x + 2, 8 - lift)
            ..quadraticBezierTo(x + 16, 30, x + 11, 52)
            ..close(),
          _phoenixOrange,
        )
        ..path(
          Path()
            ..moveTo(x - 5, 52)
            ..quadraticBezierTo(x - 6, 36, x + 1, 24 - lift)
            ..quadraticBezierTo(x + 8, 38, x + 5, 52)
            ..close(),
          AppColors.yellow,
          outline: false,
        );
    });
  }
  _roundHead(ink, _phoenixRed);
  ink.path(
    Path()
      ..moveTo(100, 66)
      ..cubicTo(86, 60, 58, 66, 56, 90)
      ..cubicTo(56, 114, 78, 124, 100, 124)
      ..cubicTo(122, 124, 144, 114, 144, 90)
      ..cubicTo(142, 66, 114, 60, 100, 66)
      ..close(),
    const Color(0xFFFFE08A),
    outline: false,
  );
  _beak(ink, pose, _phoenixOrange);
}

// ── Golden capybara ─────────────────────────────────────────────────────────
const _goldFur = Color(0xFFFFD24A);
const _goldDark = Color(0xFFE0982A);

void _goldieBack(InkCanvas ink, PetPose pose) {
  // A soft halo of light instead of an outline: special, but calm.
  final glow = 1 + pose.wave(1.6) * .04;
  for (final (radius, color) in const [
    (108.0, Color(0x33FFE27A)),
    (88.0, Color(0x55FFE99A)),
  ]) {
    ink.oval(const Offset(100, 116), radius * glow, radius * glow, color,
        outline: false);
  }
}

void _goldieBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _goldFur, const Color(0xFFFFF0B8), paws: _goldDark);

void _goldieHead(InkCanvas ink, PetPose pose) {
  _capyHeadIn(ink, pose, _goldFur, _goldDark, const Color(0xFFB87414));
  for (final (at, phase) in const [
    (Offset(56, 62), 0.0),
    (Offset(143, 70), 1.6),
    (Offset(118, 52), 3.1),
  ]) {
    paintSparkle(ink, at, pose.wave(2.2, phase).clamp(0, 1).toDouble());
  }
}
