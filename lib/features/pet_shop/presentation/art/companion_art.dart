import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'accessory_art.dart';
import 'ink_canvas.dart';
import 'pet_art.dart';

part 'companion_art_trend.dart';

/// Little friends are drawn around their own origin, about 60 units tall, so
/// the same drawing works beside a pet and alone in a shop tile.
void paintBuddy(InkCanvas ink, String? id, PetPose pose) => switch (id) {
      'buddy_butterfly' => _butterfly(ink, pose),
      'buddy_bee' => _bee(ink, pose),
      'buddy_chick' => _chick(ink, pose),
      'buddy_ghost' => _ghost(ink, pose),
      'buddy_robot' => _robot(ink, pose),
      'buddy_star' => _star(ink, pose),
      'buddy_spark' => _spark(ink, pose),
      _ => _trendBuddies[id]?.call(ink, pose),
    };

/// Places the friend beside the pet: walkers on the ground, the rest hovering.
void paintCompanion(InkCanvas ink, String? id, PetPose pose) {
  if (id == null) return;
  final Offset at;
  if (_walkers.contains(id)) {
    // A tiny hop every other second.
    final hop = math.max(0.0, math.sin(pose.time * 4)) * 5;
    at = Offset(12, 184 - hop);
  } else if (const {'buddy_butterfly', 'buddy_bee', 'buddy_dragonfly'}
      .contains(id)) {
    at = Offset(14 + pose.wave(.9) * 12, 58 + pose.wave(1.8) * 11);
  } else {
    at = Offset(10 + pose.wave(.7) * 4, 84 + pose.wave(1.5) * 7);
  }
  ink.canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(.86);
  paintBuddy(ink, id, pose);
  ink.canvas.restore();
}

const _sides = [-1.0, 1.0];

void _eyes(InkCanvas ink, PetPose pose, double y, double gap,
    [double size = 3.4]) {
  for (final side in _sides) {
    final at = Offset(side * gap, y);
    if (pose.smilingEyes) {
      ink.line(
        Path()
          ..moveTo(at.dx - 4, at.dy + 1.5)
          ..quadraticBezierTo(at.dx, at.dy - 5, at.dx + 4, at.dy + 1.5),
        width: 2.6,
      );
    } else {
      ink
        ..oval(at, size, size * 1.2 * pose.eyeOpen, AppColors.ink,
            outline: false)
        ..oval(at + Offset(size * .3, -size * .4), size * .35, size * .35,
            Colors.white,
            outline: false);
    }
  }
}

void _smile(InkCanvas ink, double y, [double width = 4]) => ink.line(
      Path()
        ..moveTo(-width, y)
        ..quadraticBezierTo(0, y + width, width, y),
      width: 2.4,
    );

void _butterfly(InkCanvas ink, PetPose pose) {
  final open = .35 + pose.wave(9).abs() * .65;
  for (final side in _sides) {
    double x(double v) => side * v * open;
    ink
      ..path(
        Path()
          ..moveTo(0, -2)
          ..cubicTo(x(8), -30, x(34), -28, x(30), -8)
          ..quadraticBezierTo(x(24), 4, 0, 2)
          ..close(),
        const Color(0xFF6CB9FF),
        width: 2.8,
      )
      ..path(
        Path()
          ..moveTo(0, 2)
          ..cubicTo(x(26), 2, x(28), 22, x(16), 24)
          ..quadraticBezierTo(x(4), 22, 0, 6)
          ..close(),
        const Color(0xFFA5DBFF),
        width: 2.8,
      )
      ..oval(Offset(x(20), -13), 4.4 * open, 4.4, Colors.white, outline: false);
  }
  ink
    ..line(
      Path()
        ..moveTo(0, -12)
        ..quadraticBezierTo(-3, -22, -9, -25)
        ..moveTo(0, -12)
        ..quadraticBezierTo(3, -22, 9, -25),
      width: 2.4,
    )
    ..oval(const Offset(0, 2), 3.6, 14, const Color(0xFF3E4256), width: 2);
}

void _bee(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    ink.rotated(const Offset(0, -10), side * (.5 + pose.wave(26) * .16), () {
      ink.oval(Offset(side * 6, -26), 9, 15, const Color(0xCCDDF4FF),
          width: 2.4);
    });
  }
  final body = Path()
    ..addOval(Rect.fromCenter(center: Offset.zero, width: 46, height: 34));
  ink.path(body, AppColors.yellow);
  ink.canvas
    ..save()
    ..clipPath(body);
  for (final x in const [6.0, 17.0]) {
    ink.line(
      Path()
        ..moveTo(x, -20)
        ..lineTo(x, 20),
      width: 5.5,
    );
  }
  ink.canvas.restore();
  ink
    ..path(body, Colors.transparent)
    ..path(
      Path()
        ..moveTo(22, -4)
        ..lineTo(32, 0)
        ..lineTo(22, 4)
        ..close(),
      AppColors.ink,
      width: 2,
    );
  ink.canvas
    ..save()
    ..translate(-10, 0);
  _eyes(ink, pose, -3, 5.5, 3);
  _smile(ink, 4, 3);
  ink.canvas.restore();
}

void _chick(InkCanvas ink, PetPose pose) {
  const orange = Color(0xFFFF9A2E);
  for (final side in _sides) {
    ink.line(
      Path()
        ..moveTo(side * 7, 20)
        ..lineTo(side * 7, 28)
        ..lineTo(side * 12, 28),
      width: 3,
      color: orange,
    );
  }
  ink
    ..line(
      Path()
        ..moveTo(0, -24)
        ..quadraticBezierTo(-2, -32, -7, -32)
        ..moveTo(0, -24)
        ..quadraticBezierTo(2, -34, 7, -33),
      width: 3,
    )
    ..oval(const Offset(0, 0), 24, 24, const Color(0xFFFFE066));
  final flap = pose.smilingEyes ? pose.wave(20) * .4 : pose.wave(3) * .08;
  for (final side in _sides) {
    ink.rotated(Offset(side * 20, 0), side * -flap, () {
      ink.oval(Offset(side * 23, 6), 6, 10, const Color(0xFFFFCB3D),
          width: 2.6);
    });
  }
  _eyes(ink, pose, -5, 9);
  ink.path(
    Path()
      ..moveTo(-6, 2)
      ..lineTo(6, 2)
      ..lineTo(0, 10)
      ..close(),
    orange,
    width: 2.4,
  );
}

void _ghost(InkCanvas ink, PetPose pose) {
  final hem = Path()
    ..moveTo(-23, -4)
    ..cubicTo(-23, -38, 23, -38, 23, -4)
    ..lineTo(23, 22);
  for (var wave = 0; wave < 3; wave++) {
    final from = 23.0 - wave * 46 / 3;
    final to = from - 46 / 3;
    hem
      ..quadraticBezierTo(
          from - 3.8, 31 + pose.wave(4, wave * 1.5) * 3, (from + to) / 2, 23)
      ..quadraticBezierTo(to + 3.8, 15, to, 22);
  }
  ink.path(hem..close(), const Color(0xF2FFFFFF));
  for (final side in _sides) {
    ink.oval(Offset(side * 14, 2), 4, 2.6, const Color(0xFFFFB3C2),
        outline: false);
  }
  _eyes(ink, pose, -8, 8, 3.8);
  ink.oval(const Offset(0, 4), 3.6, 4.4, const Color(0xFFE85D6A), width: 2);
}

void _robot(InkCanvas ink, PetPose pose) {
  const metal = Color(0xFFB9D3E6);
  final lit = pose.wave(4) > 0;
  ink
    ..line(
      Path()
        ..moveTo(0, -24)
        ..lineTo(0, -33),
      width: 3,
    )
    ..oval(const Offset(0, -36), 4.6, 4.6,
        lit ? AppColors.coral : const Color(0xFFFFD3C8),
        width: 2.4)
    // A small jet keeps it in the air.
    ..path(
      Path()
        ..moveTo(-7, 28)
        ..quadraticBezierTo(0, 44 + pose.wave(18) * 5, 7, 28)
        ..close(),
      const Color(0xFFFFB02E),
      width: 2.2,
    )
    ..box(const Rect.fromLTWH(-15, 6, 30, 24), 8, const Color(0xFF8FB4CE))
    ..box(const Rect.fromLTWH(-24, -24, 48, 34), 12, metal)
    ..box(const Rect.fromLTWH(-18, -18, 36, 22), 8, const Color(0xFF2F3B52),
        width: 2.4);
  for (final side in _sides) {
    ink.rotated(Offset(side * 16, 14), side * -pose.wave(2.4).abs() * .5,
        () => ink.oval(Offset(side * 20, 18), 5, 8, metal, width: 2.6));
    final eye = Offset(side * 8, -8);
    pose.smilingEyes
        ? ink.line(
            Path()
              ..moveTo(eye.dx - 4, eye.dy + 2)
              ..quadraticBezierTo(eye.dx, eye.dy - 5, eye.dx + 4, eye.dy + 2),
            width: 3,
            color: AppColors.mint)
        : ink.oval(eye, 3.6, 4.6 * pose.eyeOpen, AppColors.mint,
            outline: false);
  }
  ink.path(starPath(const Offset(0, 18), 5.5), AppColors.yellow, width: 1.8);
}

void _star(InkCanvas ink, PetPose pose) {
  final glow = 1 + pose.wave(2.2) * .08;
  ink
    ..oval(Offset.zero, 40 * glow, 40 * glow, const Color(0x44FFE27A),
        outline: false)
    ..rotated(Offset.zero, pose.wave(1.3) * .14, () {
      // The round join turns the sharp star into a soft toy.
      final shape = starPath(Offset.zero, 27);
      ink
        ..line(shape, width: 15)
        ..line(shape, width: 8, color: AppColors.yellow)
        ..path(shape, AppColors.yellow, outline: false);
      for (final side in _sides) {
        ink.oval(Offset(side * 13, 3), 3.6, 2.4, const Color(0xFFFF9FA8),
            outline: false);
      }
      _eyes(ink, pose, -3, 7);
      _smile(ink, 4);
    });
}

void _spark(InkCanvas ink, PetPose pose) {
  Path flame(double scale, double phase) {
    final lick = pose.wave(7, phase) * 4 * scale;
    return Path()
      ..moveTo(0, 26 * scale)
      ..cubicTo(-30 * scale, 26 * scale, -26 * scale, -4 * scale, -10 * scale,
          -14 * scale)
      ..quadraticBezierTo(-8 * scale, -4 * scale, -3 * scale, -6 * scale)
      ..quadraticBezierTo(
          -6 * scale, -26 * scale, 6 * scale + lick, -38 * scale)
      ..cubicTo(8 * scale, -20 * scale, 30 * scale, -10 * scale, 24 * scale,
          10 * scale)
      ..quadraticBezierTo(18 * scale, 26 * scale, 0, 26 * scale)
      ..close();
  }

  ink
    ..oval(const Offset(0, 2), 38, 38, const Color(0x33FF9A2E), outline: false)
    ..path(flame(1, 0), const Color(0xFFFF7A2E));
  ink.canvas
    ..save()
    ..translate(0, 8);
  ink.path(flame(.66, 1), AppColors.yellow, outline: false);
  ink.canvas.restore();
  _eyes(ink, pose, 7, 7);
  _smile(ink, 14, 3.4);
}

// ── Effects ─────────────────────────────────────────────────────────────────
/// Light particles around the pet. Everything is a pure function of [time], so
/// a paused frame and a thumbnail look exactly like the running scene.
void paintEffect(InkCanvas ink, String? id, double time) {
  if (_trendEffects[id] case final fx?) return _paintSparkler(ink, fx, time);
  switch (id) {
    case 'fx_bubbles':
      _rise(ink, time, 9, .16, (at, size, life) {
        _bubble(ink, at, 5 + size * 7);
      });
    case 'fx_hearts':
      _rise(ink, time, 8, .17, (at, size, life) {
        ink.path(
          heartPath(at, 5 + size * 6),
          const Color(0xFFFF6F91).withValues(alpha: _fade(life)),
          width: 2,
          outline: life < .75,
        );
      });
    case 'fx_notes':
      _rise(ink, time, 7, .15, (at, size, life) {
        final color = const [
          AppColors.lavender,
          AppColors.blue,
          AppColors.coral,
        ][(size * 10).floor() % 3];
        ink.rotated(at, math.sin(time * 2 + size * 9) * .25, () {
          _note(ink, at, color);
        });
      });
    case 'fx_snow':
      for (var index = 0; index < 14; index++) {
        final fall = (time * (.09 + index % 3 * .02) + index * .173) % 1;
        final at = Offset(
            _column(index) + math.sin(time * 1.2 + index) * 7, -8 + fall * 214);
        final radius = 2.4 + index % 3 * 1.3;
        ink.oval(at, radius, radius, Colors.white, width: 1.4);
      }
    case 'fx_fireflies':
      for (var index = 0; index < 10; index++) {
        final at = Offset(
          _column(index) + math.sin(time * .8 + index * 2.1) * 14,
          30 + (index * 53) % 160 + math.cos(time * .9 + index * 1.4) * 12,
        );
        final glow = .25 + .75 * math.sin(time * 1.7 + index * 1.9).abs();
        _firefly(ink, at, glow);
      }
    case 'fx_magic':
      const colors = [
        AppColors.yellow,
        AppColors.lavender,
        AppColors.mint,
        Color(0xFF8FC7FF),
      ];
      ink.line(
        Path()
          ..addArc(
              Rect.fromCenter(
                  center: const Offset(100, 150), width: 216, height: 68),
              0,
              math.pi),
        width: 5,
        color: const Color(0x66FFF0A0),
      );
      for (var index = 0; index < 10; index++) {
        final angle = time * .7 + index * math.pi * 2 / 10;
        // A tilted orbit: the near side sits lower and looks larger.
        final near = math.sin(angle);
        final at = Offset(100 + math.cos(angle) * 108, 150 + near * 34);
        // The far half would pass behind the pet, so only its edges show.
        if (near < 0 && (at.dx - 100).abs() < 62) continue;
        ink.rotated(at, time + index, () {
          ink.path(starPath(at, 9 + near * 3), colors[index % 4], width: 2.2);
        });
      }
  }
}

void _bubble(InkCanvas ink, Offset at, double radius) => ink
  ..oval(at, radius, radius, const Color(0x55BDEBFF), width: 2)
  ..line(
    Path()..addArc(Rect.fromCircle(center: at, radius: radius * .6), 3.4, 1.1),
    width: 2,
    color: Colors.white,
  );

void _note(InkCanvas ink, Offset at, Color color) => ink
  ..line(
    Path()
      ..moveTo(at.dx + 4, at.dy)
      ..lineTo(at.dx + 4, at.dy - 18)
      ..quadraticBezierTo(at.dx + 8, at.dy - 13, at.dx + 13, at.dy - 11),
    width: 3,
  )
  ..oval(at, 6, 4.6, color, width: 2.2);

void _firefly(InkCanvas ink, Offset at, double glow) => ink
  ..oval(at, 13, 13, const Color(0xFFFFE94A).withValues(alpha: glow * .5),
      outline: false)
  ..oval(
      at, 4.6, 4.6, const Color(0xFFFFE94A).withValues(alpha: .4 + glow * .6),
      width: 1.8);

void _fireflyUpClose(InkCanvas ink) {
  const light = Color(0xFFFFE94A);
  ink
    ..oval(const Offset(0, 6), 15, 15, light.withValues(alpha: .45),
        outline: false)
    ..oval(const Offset(0, 6), 5.5, 7.5, light, width: 2);
  for (final side in _sides) {
    ink.rotated(const Offset(0, -2), side * .9, () {
      ink.oval(const Offset(0, -9), 3.8, 7.5, const Color(0xFFEAF7FF),
          width: 1.8);
    });
  }
  ink.oval(const Offset(0, -4), 4.6, 4.6, const Color(0xFF5B4A3A), width: 2);
}

void _snowflake(InkCanvas ink) {
  final arms = Path();
  for (var arm = 0; arm < 6; arm++) {
    final angle = arm * math.pi / 3 + math.pi / 6;
    final along = Offset(math.cos(angle), math.sin(angle));
    arms
      ..moveTo(0, 0)
      ..lineTo(along.dx * 14, along.dy * 14);
    for (final turn in const [-.8, .8]) {
      final twig = Offset(math.cos(angle + turn), math.sin(angle + turn)) * 5;
      arms
        ..moveTo(along.dx * 8, along.dy * 8)
        ..lineTo(along.dx * 8 + twig.dx, along.dy * 8 + twig.dy);
    }
  }
  ink
    ..line(arms, width: 5)
    ..line(arms, width: 2.2, color: Colors.white);
}

/// An effect on its own inside a 100 by 100 box: three large particles, since
/// the drifting ones are far too small for a shop tile.
void paintEffectIcon(InkCanvas ink, String? id) {
  const spots = [
    (Offset(36, 58), 1.0),
    (Offset(72, 34), .68),
    (Offset(74, 78), .5),
  ];
  final trend = _trendEffects[id];
  for (final (index, (at, size)) in spots.indexed) {
    final (double scale, void Function() draw) = switch (id) {
      'fx_bubbles' => (2.0, () => _bubble(ink, Offset.zero, 12)),
      'fx_hearts' => (
          2.0,
          () => ink.path(heartPath(Offset.zero, 12), const Color(0xFFFF6F91),
              width: 2)
        ),
      'fx_notes' => (
          2.5,
          () => _note(
                ink,
                const Offset(-3, 8),
                const [
                  AppColors.lavender,
                  AppColors.coral,
                  AppColors.yellow
                ][index],
              )
        ),
      'fx_snow' => (1.6, () => _snowflake(ink)),
      'fx_fireflies' => (2.0, () => _fireflyUpClose(ink)),
      'fx_magic' => (
          2.0,
          () => ink.path(
                starPath(Offset.zero, 13),
                const [
                  AppColors.lavender,
                  AppColors.mint,
                  AppColors.yellow
                ][index],
                width: 2.2,
              )
        ),
      _ => (2.0, () => trend?.draw(ink, index, .6)),
    };
    ink.canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(const [-.12, .16, -.2][index])
      ..scale(scale * size);
    draw();
    ink.canvas.restore();
  }
}

double _fade(double life) => (1 - life) < .3 ? (1 - life) / .3 : 1;

/// Spreads particles to both sides first, so the face stays readable.
double _column(int index) => const [
      -6.0,
      206.0,
      22.0,
      178.0,
      8.0,
      192.0,
      40.0,
      160.0,
      100.0,
      -2.0
    ][index % 10];

void _rise(InkCanvas ink, double time, int count, double speed,
    void Function(Offset at, double size, double life) draw) {
  for (var index = 0; index < count; index++) {
    final life = (time * speed + index * .377) % 1;
    draw(
      Offset(_column(index) + math.sin(time * 1.3 + index * 2) * 6,
          200 - life * 200),
      (index * .37) % 1,
      life,
    );
  }
}
