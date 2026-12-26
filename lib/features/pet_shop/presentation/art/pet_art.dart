import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'accessory_art.dart';
import 'companion_art.dart';
import 'ink_canvas.dart';

part 'pet_art_friends.dart';
part 'pet_art_trend.dart';
part 'pet_art_zodiac.dart';

enum PetMood { calm, happy, sad }

/// One animation instant. [time] loops forever; [action] runs 0..1 per trick.
class PetPose {
  const PetPose({
    this.time = 0,
    this.action = 0,
    this.mood = PetMood.calm,
    this.focus = 0,
    this.freePaws = true,
  });

  final double time;
  final double action;
  final PetMood mood;

  /// 0..1: how far the pet looks down at something in its paws.
  final double focus;

  /// False when the caller draws the front paws itself, holding something.
  final bool freePaws;

  bool get smilingEyes => mood == PetMood.happy || (action > .04 && action < 1);
  double get breath => math.sin(time * 2.1);
  double wave(double speed, [double phase = 0]) =>
      math.sin(time * speed + phase);

  /// Two quick blinks every few seconds; 1 is fully open.
  double get eyeOpen {
    final cycle = time % 4.2;
    for (final start in const [3.2, 3.5]) {
      final elapsed = cycle - start;
      if (elapsed >= 0 && elapsed < .18) {
        return (1 - math.sin(elapsed / .18 * math.pi)).clamp(.08, 1);
      }
    }
    return 1;
  }
}

const petArtSize = Size(200, 220);
const _eyeLeft = Offset(77, 86);
const _eyeRight = Offset(123, 86);
const _pink = Color(0xFFFF9FA8);

/// Paints a pet and its accessories inside [petArtSize] logical units.
void paintPet(
  Canvas canvas, {
  required String petId,
  required PetPose pose,
  Map<String, String> loadout = const {},
}) {
  final ink = InkCanvas(canvas);
  final species = _species[petId] ?? _species['pet_capy']!;
  final hop = math.sin(pose.action * math.pi);
  // Stretch on the way up, squash at take-off and landing.
  final edge = math.sin(pose.action * math.pi * 2).abs() * (1 - hop);
  final stretch = 1 + hop * .06 - edge * .10;

  canvas.drawOval(
    Rect.fromCenter(
      center: const Offset(100, 208),
      width: 104 * (1 - hop * .35),
      height: 14 * (1 - hop * .35),
    ),
    Paint()..color = const Color(0x33000000),
  );

  canvas
    ..save()
    ..translate(100, 206 - hop * 34)
    ..scale(2 - stretch, stretch)
    ..translate(-100, -206);
  // Wings and capes sit between the tail and the body.
  species.back(ink, pose);
  paintAccessory(ink, loadout['back'], pose);

  canvas
    ..save()
    ..translate(100, 204)
    ..scale(1, 1 + pose.breath * .012)
    ..translate(-100, -204);
  species.body(ink, pose);
  paintBackStraps(ink, loadout['back']);
  canvas.restore();

  // The head floats slightly behind the breath so the motion feels soft.
  final sag = pose.mood == PetMood.sad ? 5.0 : pose.focus * 4;
  canvas
    ..save()
    ..translate(0, pose.wave(2.1, -.5) * -1.4 + sag);
  final tilt = pose.focus * .05 +
      pose.wave(.9) * .025 +
      math.sin(pose.action * math.pi * 4) * .06;
  ink.rotated(const Offset(100, 128), tilt, () {
    species.head(ink, pose);
    _face(ink, pose, species);
    canvas
      ..save()
      ..translate(species.eyeOffset.dx, species.eyeOffset.dy);
    paintAccessory(ink, loadout['face'], pose);
    canvas
      ..restore()
      ..save()
      ..translate(0, species.hatLift);
    paintAccessory(ink, loadout['head'], pose);
    canvas.restore();
  });
  canvas.restore();
  paintAccessory(ink, loadout['neck'], pose);
  species.front(ink, pose);
  if (loadout['hand'] case final held?) {
    // Follows the right front paw, which lifts during a trick.
    ink.rotated(const Offset(132, 146), -.12 - hop * .9, () {
      paintAccessory(ink, held, pose);
    });
  }
  canvas.restore();
  // Friends and sparkles keep their own rhythm instead of jumping along.
  paintCompanion(ink, loadout['companion'], pose);
  paintEffect(ink, loadout['effect'], pose.time);
}

typedef _Layer = void Function(InkCanvas ink, PetPose pose);
void _nothing(InkCanvas ink, PetPose pose) {}

class _Species {
  const _Species({
    required this.head,
    required this.body,
    this.back = _nothing,
    this.front = _nothing,
    this.mouth = const Offset(100, 106),
    this.eyeOffset = Offset.zero,
    this.hatLift = 0,
  });

  final _Layer back;
  final _Layer body;
  final _Layer head;
  final _Layer front;
  final Offset? mouth;
  final Offset eyeOffset;

  /// Raises hats over eyes that sit on top of the head.
  final double hatLift;
}

final _species = <String, _Species>{
  'pet_capy': const _Species(
      head: _capyHead,
      body: _capyBody,
      eyeOffset: Offset(0, -10),
      mouth: Offset(100, 116)),
  'pet_deery': const _Species(
      back: _deerBack,
      head: _deerHead,
      body: _deerBody,
      mouth: Offset(100, 110)),
  'pet_miu': const _Species(back: _catBack, head: _catHead, body: _catBody),
  'pet_shibo': const _Species(back: _dogBack, head: _dogHead, body: _dogBody),
  'pet_pingo': const _Species(
      back: _penguinBack,
      head: _penguinHead,
      body: _penguinBody,
      front: _penguinFront,
      mouth: null),
  'pet_ryu': const _Species(
      back: _dragonBack,
      head: _dragonHead,
      body: _dragonBody,
      mouth: Offset(100, 113)),
  ..._friendSpecies,
  ..._zodiacSpecies,
  ..._trendSpecies,
};

/// Every pet that can be drawn, in a fixed order.
final drawablePetIds = List<String>.unmodifiable(_species.keys);

void _face(InkCanvas ink, PetPose pose, _Species species) {
  for (final base in const [_eyeLeft, _eyeRight]) {
    final eye = base + species.eyeOffset + Offset(0, pose.focus * 4);
    if (pose.smilingEyes) {
      ink.line(
        Path()
          ..moveTo(eye.dx - 8, eye.dy + 3)
          ..quadraticBezierTo(eye.dx, eye.dy - 9, eye.dx + 8, eye.dy + 3),
        width: 4,
      );
    } else {
      final open = pose.eyeOpen * (pose.mood == PetMood.sad ? .75 : 1);
      ink.oval(eye, 7.2, 8.6 * open, AppColors.ink, outline: false);
      if (open > .5) {
        ink
          ..oval(eye + const Offset(2.4, -3), 2.6, 2.6, Colors.white,
              outline: false)
          ..oval(eye + const Offset(-2.2, 3), 1.3, 1.3, Colors.white,
              outline: false);
      }
      if (pose.mood == PetMood.sad) {
        final inward = eye.dx < 100 ? 1.0 : -1.0;
        ink.line(
          Path()
            ..moveTo(eye.dx - 8 * inward, eye.dy - 12)
            ..lineTo(eye.dx + 7 * inward, eye.dy - 17),
          width: 3,
        );
      }
    }
  }
  for (final x in const [60.0, 140.0]) {
    ink.oval(Offset(x, 101), 8.5, 5.2, _pink.withValues(alpha: .85),
        outline: false);
  }
  final mouth = species.mouth;
  if (mouth == null) return;
  if (pose.mood == PetMood.sad) {
    ink.line(
      Path()
        ..moveTo(mouth.dx - 7, mouth.dy + 4)
        ..quadraticBezierTo(mouth.dx, mouth.dy - 4, mouth.dx + 7, mouth.dy + 4),
      width: 3,
    );
  } else if (pose.smilingEyes) {
    ink.path(
      Path()
        ..moveTo(mouth.dx - 9, mouth.dy - 2)
        ..quadraticBezierTo(mouth.dx, mouth.dy + 1, mouth.dx + 9, mouth.dy - 2)
        ..quadraticBezierTo(mouth.dx, mouth.dy + 17, mouth.dx - 9, mouth.dy - 2)
        ..close(),
      const Color(0xFFE85D6A),
      width: 2.8,
    );
  } else {
    ink.line(
      Path()
        ..moveTo(mouth.dx - 8, mouth.dy)
        ..quadraticBezierTo(mouth.dx - 4, mouth.dy + 6, mouth.dx, mouth.dy)
        ..quadraticBezierTo(mouth.dx + 4, mouth.dy + 6, mouth.dx + 8, mouth.dy),
      width: 3,
    );
  }
}

Path _roundTriangle(Offset a, Offset tip, Offset b, [double soft = .18]) {
  final left = Offset.lerp(tip, a, soft)!;
  final right = Offset.lerp(tip, b, soft)!;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(left.dx, left.dy)
    ..quadraticBezierTo(tip.dx, tip.dy, right.dx, right.dy)
    ..lineTo(b.dx, b.dy)
    ..close();
}

void _sittingBody(InkCanvas ink, PetPose pose, Color fur, Color belly,
    {Color? paws}) {
  final body = Path()
    ..moveTo(68, 126)
    ..cubicTo(46, 150, 44, 200, 66, 204)
    ..lineTo(134, 204)
    ..cubicTo(156, 200, 154, 150, 132, 126)
    ..close();
  ink
    ..path(body, fur)
    ..oval(const Offset(100, 172), 25, 28, belly, outline: false);
  for (final side in const [-1.0, 1.0]) {
    ink.oval(Offset(100 + side * 25, 201), 17, 9, paws ?? fur);
    if (!pose.freePaws) continue;
    // Front paws lift during a trick.
    final lift = math.sin(pose.action * math.pi) * .9;
    ink.rotated(Offset(100 + side * 32, 146), side * (-.12 - lift), () {
      ink.box(
        Rect.fromCenter(
            center: Offset(100 + side * 31, 163), width: 17, height: 36),
        8.5,
        paws ?? fur,
      );
    });
  }
}

void _roundHead(InkCanvas ink, Color fur) => ink.path(
      Path()
        ..moveTo(100, 42)
        ..cubicTo(140, 42, 160, 64, 158, 92)
        ..cubicTo(156, 120, 130, 130, 100, 130)
        ..cubicTo(70, 130, 44, 120, 42, 92)
        ..cubicTo(40, 64, 60, 42, 100, 42)
        ..close(),
      fur,
    );

void _nose(InkCanvas ink, Offset at, Color color, [double size = 7]) {
  ink.path(
    Path()
      ..moveTo(at.dx - size, at.dy - size * .6)
      ..quadraticBezierTo(
          at.dx, at.dy - size * 1.1, at.dx + size, at.dy - size * .6)
      ..quadraticBezierTo(
          at.dx + size * .4, at.dy + size * .7, at.dx, at.dy + size * .7)
      ..quadraticBezierTo(
          at.dx - size * .4, at.dy + size * .7, at.dx - size, at.dy - size * .6)
      ..close(),
    color,
    width: 2.6,
  );
}

// ── Capybara ────────────────────────────────────────────────────────────────
const _capyFur = Color(0xFFC98F5C);
const _capyDark = Color(0xFF9C6538);

void _capyBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _capyFur, const Color(0xFFE2B384), paws: _capyDark);

void _capyHead(InkCanvas ink, PetPose pose) =>
    _capyHeadIn(ink, pose, _capyFur, _capyDark, const Color(0xFF6E4322));

void _capyHeadIn(
    InkCanvas ink, PetPose pose, Color fur, Color dark, Color inner) {
  for (final side in const [-1.0, 1.0]) {
    final twitch = pose.wave(5) * (pose.time % 5 < .7 ? .22 : 0);
    ink.rotated(Offset(100 + side * 40, 54), side * (.25 + twitch), () {
      ink
        ..oval(Offset(100 + side * 41, 47), 11, 13, dark)
        ..oval(Offset(100 + side * 41, 49), 5, 6, inner, outline: false);
    });
  }
  ink
    ..box(const Rect.fromLTWH(44, 42, 112, 88), 36, fur)
    // The broad square muzzle is what reads as a capybara.
    ..box(const Rect.fromLTWH(67, 92, 66, 38), 18, dark, width: 3)
    ..oval(const Offset(88, 102), 4, 3, AppColors.ink, outline: false)
    ..oval(const Offset(112, 102), 4, 3, AppColors.ink, outline: false);
}

// ── Deer ────────────────────────────────────────────────────────────────────
const _deerFur = Color(0xFFE5A15F);
const _deerCream = Color(0xFFFFF0D9);

void _deerBack(InkCanvas ink, PetPose pose) => ink.rotated(
      const Offset(142, 188),
      -.6 + pose.wave(5) * .16,
      () => ink
        ..oval(const Offset(158, 184), 17, 10, _deerFur)
        ..oval(const Offset(161, 187), 10, 5, _deerCream, outline: false),
    );

void _deerBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _deerFur, _deerCream, paws: const Color(0xFF8A5530));
  for (final spot in const [
    Offset(62, 158),
    Offset(60, 178),
    Offset(139, 158),
    Offset(141, 178)
  ]) {
    ink.oval(spot, 4, 4, _deerCream, outline: false);
  }
}

void _deerHead(InkCanvas ink, PetPose pose) {
  const antler = Color(0xFF8A5530);
  for (final side in const [-1.0, 1.0]) {
    Offset at(double x, double y) => Offset(100 + side * x, y);
    ink
      ..limb(
        Path()
          ..moveTo(at(24, 50).dx, 50)
          ..quadraticBezierTo(at(26, 28).dx, 28, at(40, 14).dx, 14)
          ..moveTo(at(28, 32).dx, 32)
          ..lineTo(at(18, 18).dx, 18),
        6,
        antler,
      )
      ..rotated(at(48, 66), side * pose.wave(1.7) * .10, () {
        ink
          ..path(
            Path()
              ..moveTo(at(44, 58).dx, 58)
              ..quadraticBezierTo(at(74, 40).dx, 40, at(88, 54).dx, 54)
              ..quadraticBezierTo(at(78, 80).dx, 80, at(48, 80).dx, 80)
              ..close(),
            _deerFur,
          )
          ..oval(at(67, 63), 11, 6.5, _pink, outline: false);
      });
  }
  _roundHead(ink, _deerFur);
  ink.oval(const Offset(100, 111), 31, 18, _deerCream, outline: false);
  for (final spot in const [Offset(88, 58), Offset(100, 52), Offset(112, 58)]) {
    ink.oval(spot, 3.4, 3.4, _deerCream, outline: false);
  }
  _nose(ink, const Offset(100, 101), AppColors.ink);
}

// ── Cat ─────────────────────────────────────────────────────────────────────
const _catFur = Color(0xFFFFB25B);
const _catDark = Color(0xFFE07F2B);

void _catBack(InkCanvas ink, PetPose pose) {
  final sway = pose.wave(1.8) * 12;
  ink.limb(
    Path()
      ..moveTo(140, 194)
      ..cubicTo(188, 196, 184 + sway, 160, 168 + sway, 144)
      ..quadraticBezierTo(160 + sway, 132, 172 + sway, 124),
    13,
    _catDark,
  );
}

void _catBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _catFur, const Color(0xFFFFF1DC));
  for (final y in const [152.0, 166.0]) {
    for (final side in const [-1.0, 1.0]) {
      ink.line(
        Path()
          ..moveTo(100 + side * 49, y)
          ..lineTo(100 + side * 41, y + 2),
        width: 5,
        color: _catDark,
      );
    }
  }
}

void _catHead(InkCanvas ink, PetPose pose) {
  for (final side in const [-1.0, 1.0]) {
    final flick = pose.time % 3.4 < .4 ? pose.wave(16) * .12 : 0.0;
    ink.rotated(Offset(100 + side * 36, 60), side * flick, () {
      ink
        ..path(
          _roundTriangle(Offset(100 + side * 56, 78),
              Offset(100 + side * 50, 18), Offset(100 + side * 14, 48)),
          _catFur,
        )
        ..path(
          _roundTriangle(Offset(100 + side * 49, 62),
              Offset(100 + side * 46, 34), Offset(100 + side * 28, 50)),
          _pink,
          outline: false,
        );
    });
  }
  _roundHead(ink, _catFur);
  for (final x in const [-13.0, 0.0, 13.0]) {
    ink.line(
      Path()
        ..moveTo(100 + x, 47)
        ..lineTo(100 + x * .8, x == 0 ? 64 : 59),
      width: 5.5,
      color: _catDark,
    );
  }
  ink.oval(const Offset(100, 109), 24, 15, const Color(0xFFFFF1DC),
      outline: false);
  _nose(ink, const Offset(100, 99), const Color(0xFFFF7F8E), 5.5);
  for (final side in const [-1.0, 1.0]) {
    for (final y in const [100.0, 109.0]) {
      ink.line(
        Path()
          ..moveTo(100 + side * 47, y)
          ..lineTo(100 + side * (70 + pose.wave(2.4)), y + (y - 104) * .8),
        width: 2.2,
      );
    }
  }
}

// ── Shiba ───────────────────────────────────────────────────────────────────
const _dogFur = Color(0xFFE9893F);
const _dogCream = Color(0xFFFFF3E0);

void _dogBack(InkCanvas ink, PetPose pose) {
  final speed = pose.smilingEyes ? 18.0 : 7.0;
  ink.rotated(const Offset(140, 186), pose.wave(speed) * .16, () {
    ink
      ..path(
        Path()
          ..moveTo(132, 194)
          ..cubicTo(172, 200, 188, 166, 168, 150)
          ..cubicTo(154, 140, 140, 154, 150, 164)
          ..cubicTo(156, 170, 150, 180, 134, 176)
          ..close(),
        _dogFur,
      )
      ..line(
        Path()
          ..moveTo(166, 160)
          ..quadraticBezierTo(172, 172, 160, 183),
        width: 5,
        color: _dogCream,
      );
  });
}

void _dogBody(InkCanvas ink, PetPose pose) =>
    _sittingBody(ink, pose, _dogFur, _dogCream, paws: _dogCream);

void _dogHead(InkCanvas ink, PetPose pose) {
  for (final side in const [-1.0, 1.0]) {
    ink
      ..path(
        _roundTriangle(Offset(100 + side * 56, 74), Offset(100 + side * 54, 22),
            Offset(100 + side * 18, 48), .26),
        _dogFur,
      )
      ..path(
        _roundTriangle(Offset(100 + side * 48, 60), Offset(100 + side * 48, 36),
            Offset(100 + side * 30, 50), .26),
        const Color(0xFF8E4A1E),
        outline: false,
      );
  }
  _roundHead(ink, _dogFur);
  ink.path(
    Path()
      ..moveTo(48, 98)
      ..quadraticBezierTo(74, 86, 90, 92)
      ..quadraticBezierTo(100, 84, 110, 92)
      ..quadraticBezierTo(126, 86, 152, 98)
      ..quadraticBezierTo(148, 127, 100, 127.5)
      ..quadraticBezierTo(52, 127, 48, 98)
      ..close(),
    _dogCream,
    outline: false,
  );
  for (final x in const [80.0, 120.0]) {
    ink.oval(Offset(x, 68), 6, 4, _dogCream, outline: false);
  }
  _nose(ink, const Offset(100, 99), AppColors.ink, 7.5);
}

// ── Penguin ─────────────────────────────────────────────────────────────────
const _penguinNavy = Color(0xFF36517C);
const _penguinWhite = Color(0xFFFFFDF7);
const _penguinOrange = Color(0xFFFFA22E);

void _penguinBack(InkCanvas ink, PetPose pose) {
  for (final side in const [-1.0, 1.0]) {
    ink.oval(
        Offset(100 + side * 21, 203 - math.max(0, side * pose.wave(3)) * 3),
        18,
        8,
        _penguinOrange);
  }
}

void _penguinBody(InkCanvas ink, PetPose pose) => ink
  ..path(
    Path()
      ..moveTo(62, 122)
      ..cubicTo(40, 150, 46, 200, 76, 202)
      ..lineTo(124, 202)
      ..cubicTo(154, 200, 160, 150, 138, 122)
      ..close(),
    _penguinNavy,
  )
  ..oval(const Offset(100, 166), 34, 33, _penguinWhite, outline: false);

void _penguinFront(InkCanvas ink, PetPose pose) {
  final flap = math.sin(pose.action * math.pi * 6).abs() * 1.1;
  for (final side in const [-1.0, 1.0]) {
    ink.rotated(Offset(100 + side * 42, 136),
        side * -(.22 + pose.wave(2.1).abs() * .10 + flap), () {
      ink.oval(Offset(100 + side * 45, 158), 9, 26, _penguinNavy);
    });
  }
}

void _penguinHead(InkCanvas ink, PetPose pose) {
  _roundHead(ink, _penguinNavy);
  ink
    ..path(
      Path()
        ..moveTo(100, 68)
        ..cubicTo(88, 54, 56, 58, 54, 88)
        ..cubicTo(54, 116, 78, 124, 100, 124)
        ..cubicTo(122, 124, 146, 116, 146, 88)
        ..cubicTo(144, 58, 112, 54, 100, 68)
        ..close(),
      _penguinWhite,
      outline: false,
    )
    ..line(
      Path()
        ..moveTo(100, 43)
        ..quadraticBezierTo(103, 34, 111 + pose.wave(2) * 2, 34)
        ..moveTo(100, 43)
        ..quadraticBezierTo(98, 34, 92 + pose.wave(2) * 2, 32),
      width: 4,
    );
  if (pose.smilingEyes) {
    ink.path(
      Path()
        ..moveTo(88, 102)
        ..lineTo(112, 102)
        ..quadraticBezierTo(100, 122, 88, 102)
        ..close(),
      const Color(0xFFE85D6A),
      width: 2.8,
    );
  }
  ink.path(
    _roundTriangle(
        const Offset(87, 98), const Offset(100, 110), const Offset(113, 98), .3)
      ..moveTo(87, 98)
      ..quadraticBezierTo(100, 88, 113, 98)
      ..close(),
    _penguinOrange,
    width: 3,
  );
}

// ── Dragon ──────────────────────────────────────────────────────────────────
const _dragonGreen = Color(0xFF5CC9A0);
const _dragonDark = Color(0xFF2E8F73);
const _dragonCream = Color(0xFFFFEDB8);

void _dragonBack(InkCanvas ink, PetPose pose) {
  final flap = pose.wave(pose.action > 0 ? 22 : 3.2) * .22;
  for (final side in const [-1.0, 1.0]) {
    double x(double v) => 100 + side * v;
    ink.rotated(Offset(x(34), 150), side * -flap, () {
      ink
        ..path(
          Path()
            ..moveTo(x(32), 152)
            ..quadraticBezierTo(x(58), 104, x(92), 112)
            ..quadraticBezierTo(x(84), 126, x(90), 142)
            ..quadraticBezierTo(x(74), 138, x(70), 156)
            ..quadraticBezierTo(x(56), 148, x(44), 168)
            ..close(),
          AppColors.coral,
        )
        ..line(
          Path()
            ..moveTo(x(40), 148)
            ..quadraticBezierTo(x(60), 124, x(80), 122),
          width: 2.4,
        );
    });
  }
  final sway = pose.wave(1.6) * 8;
  ink
    ..limb(
      Path()
        ..moveTo(136, 196)
        ..cubicTo(168, 204, 186 + sway, 190, 178 + sway, 172),
      13,
      _dragonGreen,
    )
    ..path(
      _roundTriangle(Offset(166 + sway, 174), Offset(180 + sway, 146),
          Offset(192 + sway, 172), .12),
      AppColors.yellow,
    );
}

void _dragonBody(InkCanvas ink, PetPose pose) {
  _sittingBody(ink, pose, _dragonGreen, _dragonCream);
  for (final y in const [160.0, 172.0, 184.0]) {
    ink.line(
      Path()
        ..moveTo(84, y)
        ..quadraticBezierTo(100, y + 5, 116, y),
      width: 2.2,
      color: const Color(0xFFD9B95F),
    );
  }
}

void _dragonHead(InkCanvas ink, PetPose pose) {
  for (final side in const [-1.0, 1.0]) {
    double x(double v) => 100 + side * v;
    ink
      ..path(
        Path()
          ..moveTo(x(20), 50)
          ..quadraticBezierTo(x(24), 24, x(44), 16)
          ..quadraticBezierTo(x(42), 36, x(42), 56)
          ..close(),
        AppColors.yellow,
      )
      ..rotated(Offset(x(52), 82), side * pose.wave(2.2) * .10, () {
        ink.path(
          Path()
            ..moveTo(x(50), 66)
            ..lineTo(x(80), 58)
            ..lineTo(x(70), 76)
            ..lineTo(x(80), 90)
            ..lineTo(x(52), 96)
            ..close(),
          AppColors.coral,
        );
      });
  }
  _roundHead(ink, _dragonGreen);
  ink
    ..path(
      _roundTriangle(const Offset(91, 58), const Offset(100, 44),
          const Offset(109, 58), .2),
      _dragonDark,
      outline: false,
    )
    ..oval(const Offset(100, 109), 34, 19, const Color(0xFF8FE3C2),
        outline: false)
    ..oval(const Offset(90, 100), 3.2, 2.4, AppColors.ink, outline: false)
    ..oval(const Offset(110, 100), 3.2, 2.4, AppColors.ink, outline: false);
}
