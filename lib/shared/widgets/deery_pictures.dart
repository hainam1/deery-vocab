import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../features/pet_shop/presentation/art/ink_canvas.dart';
import '../../features/pet_shop/presentation/art/pet_art.dart';
import '../motion/still_picture.dart';

const _cheerful = PetPose(time: .6, mood: PetMood.happy);

/// Deery on top of the world: the sign-in picture. Fills any wide or tall box.
class DeeryWorldPicture extends StatelessWidget {
  const DeeryWorldPicture({super.key});

  @override
  Widget build(BuildContext context) => const StillPicture(
        subject: 'deery-world',
        child: CustomPaint(painter: _WorldPainter(), size: Size.infinite),
      );
}

class _WorldPainter extends CustomPainter {
  const _WorldPainter();

  static const _sky = Color(0xFFBFE8FB);
  static const _ray = Color(0xFFDDF4FE);
  static const _sea = Color(0xFF5CC3EE);
  static const _land = Color(0xFF8ED66B);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tall = h > w;
    // One drawing unit; keeps the ink line equally bold in both shapes.
    final u = tall ? w / 340 : math.min(w / 340, h / 200);
    final radius = tall ? w * .78 : w * .95;
    final top = Offset(w / 2, tall ? h * .74 : h * .82);
    final center = top + Offset(0, radius);

    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = _sky);
    final reach = w + h;
    for (var i = 0; i < 9; i++) {
      final from = math.pi + i * math.pi / 9;
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(
              top.dx + math.cos(from) * reach, top.dy + math.sin(from) * reach)
          ..lineTo(top.dx + math.cos(from + math.pi / 18) * reach,
              top.dy + math.sin(from + math.pi / 18) * reach)
          ..close(),
        Paint()..color = _ray,
      );
    }

    void place(Offset at, double scale, void Function(InkCanvas ink) draw,
        {double turn = 0}) {
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..scale(scale * u);
      draw(InkCanvas(canvas, stroke: 2.6 / scale));
      canvas.restore();
    }

    if (tall) {
      place(Offset(w * .84, h * .10), 1.25, _sun);
      place(Offset(w * .19, h * .19), 1.35, _airBalloon);
      place(Offset(w * .56, h * .06), .9, _cloud);
      place(Offset(w * .89, h * .485), .75, _cloud);
      place(Offset(w * .77, h * .24), 1.2, _paperPlane);
      place(Offset(w * .53, h * .16), 1.05, _greeting('Xin chào!', -1));
      place(Offset(w * .19, h * .385), 1, _greeting('Hello!', 1));
      place(Offset(w * .82, h * .365), 1, _greeting('Hola!', -1));
    } else {
      place(Offset(w * .92, h * .16), .8, _sun);
      place(Offset(w * .10, h * .27), .85, _airBalloon);
      place(Offset(w * .24, h * .45), .5, _cloud);
      place(Offset(w * .87, h * .46), .8, _paperPlane);
      place(Offset(w * .27, h * .15), .8, _greeting('Hello!', 1));
      place(Offset(w * .73, h * .15), .8, _greeting('Hola!', -1));
    }

    void stand(double degrees, double scale, void Function(InkCanvas) draw) {
      final angle = degrees * math.pi / 180;
      place(
        center + Offset(math.sin(angle), -math.cos(angle)) * (radius - 2 * u),
        scale,
        draw,
        turn: angle,
      );
    }

    // Landmarks first, so the globe covers their feet.
    if (tall) {
      stand(-27.5, .95, _torii);
      stand(-18, 1.2, _eiffel);
      stand(18, 1.2, _clockTower);
      stand(29, .95, _pyramid);
    } else {
      stand(-24.5, .72, _torii);
      stand(-15.5, .8, _eiffel);
      stand(15.5, .8, _clockTower);
      stand(24.5, .72, _pyramid);
    }

    final ink = InkCanvas(canvas, stroke: 2.8 * u);
    final globe = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    ink.path(globe, _sea);
    canvas
      ..save()
      ..clipPath(globe);
    Offset on(double degrees, double depth) {
      final angle = degrees * math.pi / 180;
      return center +
          Offset(math.sin(angle), -math.cos(angle)) * (radius - depth * u);
    }

    for (final (degrees, depth, rx, ry) in const [
      (-24.0, 6.0, 62.0, 26.0),
      (3.0, 2.0, 74.0, 24.0),
      (27.0, 8.0, 56.0, 30.0),
      (9.0, 82.0, 66.0, 20.0),
      (-22.0, 92.0, 24.0, 10.0),
    ]) {
      final at = on(degrees, depth);
      ink.rotated(at, degrees * math.pi / 180,
          () => ink.oval(at, rx * u, ry * u, _land, width: 2.2 * u));
    }
    canvas.restore();
    ink.line(globe);

    final deer = tall ? w * .60 / 200 : h * .74 / 220;
    canvas
      ..save()
      ..translate(top.dx, top.dy + 12 * u)
      ..scale(deer)
      ..translate(-petArtSize.width / 2, -206);
    paintPet(
      canvas,
      petId: 'pet_deery',
      pose: _cheerful,
      loadout: const {'back': 'acc_backpack', 'neck': 'acc_scarf'},
    );
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_WorldPainter oldDelegate) => false;
}

// Every piece below is drawn around (0, 0). Landmarks stand on it.

void _sun(InkCanvas ink) {
  for (var i = 0; i < 8; i++) {
    final way = Offset.fromDirection(i * math.pi / 4 + .2);
    ink.line(
      Path()
        ..moveTo(way.dx * 25, way.dy * 25)
        ..lineTo(way.dx * 31, way.dy * 31),
      width: 4,
    );
  }
  ink.oval(Offset.zero, 19, 19, AppColors.yellow);
}

void _cloud(InkCanvas ink) => ink.path(
      Path()
        ..moveTo(-30, 12)
        ..cubicTo(-46, 12, -44, -9, -28, -7)
        ..cubicTo(-26, -25, -2, -27, 3, -13)
        ..cubicTo(14, -23, 31, -13, 27, -3)
        ..cubicTo(43, -5, 43, 12, 29, 12)
        ..close(),
      Colors.white,
    );

void _airBalloon(InkCanvas ink) {
  final envelope = Path()
    ..moveTo(-9, 27)
    ..cubicTo(-16, 12, -30, 6, -30, -10)
    ..cubicTo(-30, -48, 30, -48, 30, -10)
    ..cubicTo(30, 6, 16, 12, 9, 27)
    ..close();
  ink
    ..line(Path()
      ..moveTo(-8, 27)
      ..lineTo(-6, 41)
      ..moveTo(8, 27)
      ..lineTo(6, 41))
    ..path(envelope, AppColors.coral)
    ..path(
      Path()
        ..moveTo(-4, 27)
        ..cubicTo(-18, 0, -18, -26, 0, -38)
        ..cubicTo(18, -26, 18, 0, 4, 27)
        ..close(),
      AppColors.yellow,
      width: 2,
    )
    ..box(const Rect.fromLTWH(-9, 40, 18, 13), 3, const Color(0xFFB9814B));
}

void _paperPlane(InkCanvas ink) {
  final trail = Path();
  for (var i = 0; i < 5; i++) {
    final t = i / 5;
    trail
      ..moveTo(-24 - t * 46, 14 + math.sin(t * math.pi) * 15)
      ..lineTo(-29 - t * 46, 16 + math.sin((t + .1) * math.pi) * 15);
  }
  ink
    ..line(trail, width: 2.4)
    ..path(
      Path()
        ..moveTo(26, -17)
        ..lineTo(-22, -3)
        ..lineTo(-7, 4)
        ..close(),
      Colors.white,
    )
    ..path(
      Path()
        ..moveTo(26, -17)
        ..lineTo(-7, 4)
        ..lineTo(-5, 18)
        ..lineTo(2, 8)
        ..lineTo(13, 14)
        ..close(),
      const Color(0xFFDDE9F2),
    );
}

/// A speech bubble; [tail] points towards Deery, 1 to the right.
void Function(InkCanvas) _greeting(String word, double tail) => (ink) {
      final text = TextPainter(
        text: TextSpan(
          text: word,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: AppColors.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final half = text.width / 2 + 12;
      final bubble = Path.combine(
        PathOperation.union,
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromLTRB(-half, -16, half, 16), const Radius.circular(13))),
        Path()
          ..moveTo(tail * (half - 26), 10)
          ..lineTo(tail * (half - 6), 27)
          ..lineTo(tail * (half - 10), 8)
          ..close(),
      );
      ink
        ..path(bubble.shift(const Offset(2.5, 3)), AppColors.ink)
        ..path(bubble, Colors.white);
      text
        ..paint(ink.canvas, Offset(-text.width / 2, -text.height / 2))
        ..dispose();
    };

void _eiffel(InkCanvas ink) {
  const steel = Color(0xFFD79A5B);
  ink
    ..line(Path()
      ..moveTo(0, -84)
      ..lineTo(0, -96))
    ..path(
      Path()
        ..moveTo(-22, 6)
        ..cubicTo(-11, -20, -6, -48, -3.5, -84)
        ..lineTo(3.5, -84)
        ..cubicTo(6, -48, 11, -20, 22, 6)
        ..lineTo(11, 6)
        ..cubicTo(9, -14, -9, -14, -11, 6)
        ..close(),
      steel,
    )
    ..box(const Rect.fromLTRB(-13, -31, 13, -25), 2, steel, width: 2.4)
    ..box(const Rect.fromLTRB(-8.5, -56, 8.5, -51), 2, steel, width: 2.4);
}

void _torii(InkCanvas ink) {
  const red = Color(0xFFF0594A);
  ink
    ..box(const Rect.fromLTRB(-20, -42, -13, 6), 1, red)
    ..box(const Rect.fromLTRB(13, -42, 20, 6), 1, red)
    ..box(const Rect.fromLTRB(-25, -36, 25, -29), 1, red)
    ..path(
      Path()
        ..moveTo(-34, -57)
        ..quadraticBezierTo(0, -48, 34, -57)
        ..lineTo(30, -45)
        ..quadraticBezierTo(0, -40, -30, -45)
        ..close(),
      red,
    );
}

void _clockTower(InkCanvas ink) {
  const stone = Color(0xFFF6D9A0);
  ink
    ..box(const Rect.fromLTRB(-11, -52, 11, 6), 1, stone)
    ..line(
        Path()
          ..moveTo(-4, -40)
          ..lineTo(-4, -10)
          ..moveTo(4, -40)
          ..lineTo(4, -10),
        width: 1.8)
    ..path(
      Path()
        ..moveTo(-13, -72)
        ..lineTo(0, -97)
        ..lineTo(13, -72)
        ..close(),
      AppColors.mint,
    )
    ..box(const Rect.fromLTRB(-14, -73, 14, -48), 2, stone)
    ..oval(const Offset(0, -60.5), 8, 8, Colors.white, width: 2)
    ..line(
        Path()
          ..moveTo(0, -65.5)
          ..lineTo(0, -60.5)
          ..lineTo(3.8, -58.5),
        width: 1.8);
}

void _pyramid(InkCanvas ink) => ink
  ..path(
    Path()
      ..moveTo(-34, 6)
      ..lineTo(0, -48)
      ..lineTo(34, 6)
      ..close(),
    const Color(0xFFFFDB8A),
  )
  ..path(
    Path()
      ..moveTo(0, -48)
      ..lineTo(34, 6)
      ..lineTo(9, 6)
      ..close(),
    const Color(0xFFE9B457),
  );
