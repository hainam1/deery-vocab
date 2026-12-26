import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'ink_canvas.dart';
import 'pet_art.dart';

part 'pet_avatar_special.dart';

/// A profile picture that is a pet is saved as `pet:<item id>` where other
/// people have a web address.
const _prefix = 'pet:';

String petAvatarUrl(String petId) => '$_prefix$petId';

/// Null when [avatarUrl] is not a pet this version can draw.
String? petIdOfAvatar(String? avatarUrl) {
  if (avatarUrl == null || !avatarUrl.startsWith(_prefix)) return null;
  final petId = avatarUrl.substring(_prefix.length);
  return _specials.containsKey(petId) || drawablePetIds.contains(petId)
      ? petId
      : null;
}

/// A portrait: the face of the pet on a pastel ground with little hearts, or
/// one of the [specialAvatarIds] in its own scene.
class PetAvatarPainter extends CustomPainter {
  const PetAvatarPainter(this.petId);

  final String petId;

  static const _grounds = [
    (Color(0xFFFFD9E0), Color(0xFFFF9FB2)),
    (Color(0xFFD3F3E6), Color(0xFF6FD6B0)),
    (Color(0xFFFFE9B8), Color(0xFFFFC04D)),
    (Color(0xFFD9ECFF), Color(0xFF8CC4F7)),
    (Color(0xFFE9DDFB), Color(0xFFBE9BF0)),
    (Color(0xFFFFDFCB), Color(0xFFFFA477)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 100;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (_specials[petId] case final special?) {
      canvas
        ..translate(size.width / 2, size.height / 2)
        ..scale(unit)
        ..translate(-50, -50);
      _paintSpecial(canvas, special);
      canvas.restore();
      return;
    }
    final (ground, accent) =
        _grounds[drawablePetIds.indexOf(petId) % _grounds.length];
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = ground)
      ..translate(size.width / 2, size.height / 2)
      ..scale(unit)
      ..translate(-50, -50)
      // A soft light behind the head.
      ..drawCircle(const Offset(50, 54), 40,
          Paint()..color = Colors.white.withValues(alpha: .55));
    for (final (x, y, r, turn) in const [
      (15.0, 30.0, 6.0, -.35),
      (86.0, 26.0, 5.0, .4),
      (90.0, 62.0, 3.6, .2),
      (9.0, 64.0, 3.4, -.2),
    ]) {
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(turn)
        ..drawPath(_heart(r), Paint()..color = accent)
        ..restore();
    }
    paintPetPortrait(canvas, petId, const Rect.fromLTWH(8, 13, 84, 87));
    canvas.restore();
  }

  static Path _heart(double r) => Path()
    ..moveTo(0, r)
    ..cubicTo(-r * 1.7, -r * .1, -r * .8, -r * 1.3, 0, -r * .4)
    ..cubicTo(r * .8, -r * 1.3, r * 1.7, -r * .1, 0, r)
    ..close();

  @override
  bool shouldRepaint(PetAvatarPainter old) => old.petId != petId;
}

/// Head and shoulders of a pet, big and centred in [box].
void paintPetPortrait(Canvas canvas, String petId, Rect box) {
  // The part of the drawing that holds ears, face and shoulders.
  const portrait = Rect.fromLTWH(30, 6, 140, 145);
  canvas
    ..save()
    ..translate(box.left, box.top)
    ..scale(box.width / portrait.width, box.height / portrait.height)
    ..translate(-portrait.left, -portrait.top);
  paintPet(
    canvas,
    petId: petId,
    pose: const PetPose(time: .6),
    loadout: const {},
  );
  canvas.restore();
}
