import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'accessory_art.dart';
import 'companion_art.dart';
import 'ink_canvas.dart';
import 'map_art.dart' show paintSceneProp;

part 'background_art_more.dart';
part 'background_art_trend.dart';

/// Paints a full-bleed animated scene. [time] is in seconds.
void paintBackground(Canvas canvas, Size size, String? id, double time) {
  canvas
    ..save()
    ..clipRect(Offset.zero & size);
  final scene = _Scene(canvas, size, time);
  switch (id) {
    case 'bg_beach':
      _beach(scene);
    case 'bg_sakura':
      _sakura(scene);
    case 'bg_onsen':
      _onsen(scene);
    case 'bg_galaxy':
      _galaxy(scene);
    default:
      (_moreScenes[id] ?? _trendScenes[id] ?? _meadow)(scene);
  }
  canvas.restore();
}

class _Scene {
  _Scene(this.canvas, this.size, this.time)
      : unit = size.shortestSide / 100,
        ink = InkCanvas(canvas, stroke: math.max(1.2, size.shortestSide / 90));

  final Canvas canvas;
  final Size size;
  final double time;
  final double unit;
  final InkCanvas ink;

  double get w => size.width;
  double get h => size.height;

  void fill(Color color) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = color);

  /// Wraps an endlessly drifting x coordinate around the scene.
  double drift(double start, double speed, double margin) =>
      (start * w + time * speed * unit) % (w + margin * 2) - margin;

  void hill(double top, double amplitude, double phase, Color color) {
    final path = Path()..moveTo(0, h);
    for (var step = 0; step <= 24; step++) {
      final x = w * step / 24;
      path.lineTo(x,
          h * top - math.sin(step / 24 * math.pi * 2 + phase) * amplitude * h);
    }
    ink.path(
        path
          ..lineTo(w, h)
          ..close(),
        color);
  }

  void cloud(double start, double y, double scale) {
    final x = drift(start, 1.6 * scale, 30 * unit);
    final base = Offset(x, h * y);
    final path = Path()
      ..addOval(Rect.fromCircle(center: base, radius: 7 * unit * scale))
      ..addOval(Rect.fromCircle(
          center: base + const Offset(9, -4) * unit * scale,
          radius: 9 * unit * scale))
      ..addOval(Rect.fromCircle(
          center: base + const Offset(19, 0) * unit * scale,
          radius: 7 * unit * scale));
    // Outline first, then fill, so the inner overlaps disappear.
    canvas
      ..drawPath(
          path,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = ink.stroke * 2)
      ..drawPath(path, Paint()..color = Colors.white);
  }
}

void _meadow(_Scene s) {
  s
    ..fill(const Color(0xFFBDE7FB))
    ..ink.oval(Offset(s.w * .83, s.h * .20), 10 * s.unit, 10 * s.unit,
        AppColors.yellow)
    ..cloud(.05, .20, 1)
    ..cloud(.55, .34, .7)
    ..hill(.66, .06, .6, const Color(0xFFA9DC8C))
    ..hill(.80, .04, 3.4, const Color(0xFF7CC576));
  for (var index = 0; index < 9; index++) {
    final x = s.w * (.05 + index * .115);
    final y = s.h * (.86 + (index % 3) * .045);
    final sway = math.sin(s.time * 1.5 + index) * 1.4 * s.unit;
    s.ink
      ..line(
          Path()
            ..moveTo(x, y + 5 * s.unit)
            ..quadraticBezierTo(x, y, x + sway, y - 2 * s.unit),
          width: s.unit,
          color: const Color(0xFF3F8A4B))
      ..oval(
          Offset(x + sway, y - 3 * s.unit),
          2.2 * s.unit,
          2.2 * s.unit,
          const [
            AppColors.pink,
            AppColors.softWhite,
            AppColors.coral
          ][index % 3],
          width: s.unit * .8);
  }
}

void _beach(_Scene s) {
  s
    ..fill(const Color(0xFFFFE3B0))
    ..ink.oval(
        Offset(s.w * .22, s.h * .26), 12 * s.unit, 12 * s.unit, AppColors.coral)
    ..cloud(.6, .16, .8);
  const seas = [Color(0xFF5CC4E8), Color(0xFF35A7D7), Color(0xFF8ADCF0)];
  for (var layer = 0; layer < 3; layer++) {
    final path = Path()..moveTo(0, s.h);
    for (var step = 0; step <= 40; step++) {
      final x = s.w * step / 40;
      final y = s.h * (.50 + layer * .09) +
          math.sin(x / s.unit * .16 + s.time * (1.1 + layer * .4) + layer * 2) *
              1.8 *
              s.unit;
      path.lineTo(x, y);
    }
    s.ink.path(
        path
          ..lineTo(s.w, s.h)
          ..close(),
        seas[layer]);
  }
  s.hill(.80, .02, 1, const Color(0xFFF7D58E));
  final trunk = Offset(s.w * .88, s.h * .84);
  s.ink.limb(
      Path()
        ..moveTo(trunk.dx, trunk.dy)
        ..quadraticBezierTo(
            trunk.dx + 3 * s.unit, s.h * .5, trunk.dx - 5 * s.unit, s.h * .28),
      3.4 * s.unit,
      const Color(0xFFB07A48));
  final crown = Offset(trunk.dx - 5 * s.unit, s.h * .28);
  for (var leaf = 0; leaf < 5; leaf++) {
    final angle =
        math.pi * (1.05 + leaf * .23) + math.sin(s.time * 1.2 + leaf) * .05;
    s.ink.rotated(crown, angle, () {
      s.ink.path(
          Path()
            ..moveTo(crown.dx, crown.dy)
            ..quadraticBezierTo(crown.dx + 12 * s.unit, crown.dy - 7 * s.unit,
                crown.dx + 23 * s.unit, crown.dy + 1 * s.unit)
            ..quadraticBezierTo(crown.dx + 11 * s.unit, crown.dy + 3 * s.unit,
                crown.dx, crown.dy)
            ..close(),
          const Color(0xFF5DB36A));
    });
  }
}

void _sakura(_Scene s) {
  s
    ..fill(const Color(0xFFFFE4EC))
    ..hill(.70, .05, 2.2, const Color(0xFFC9E6B8))
    ..hill(.84, .03, .3, const Color(0xFF9AD29A));
  for (final (x, y, scale) in const [(.10, .72, 1.0), (.92, .70, 1.15)]) {
    final root = Offset(s.w * x, s.h * y);
    final u = s.unit * scale;
    s.ink.limb(
        Path()
          ..moveTo(root.dx, root.dy + 8 * u)
          ..quadraticBezierTo(
              root.dx + 2 * u, root.dy - 12 * u, root.dx, root.dy - 28 * u),
        4 * u,
        const Color(0xFF8A5A44));
    final blossom = Path();
    for (final offset in const [
      Offset(-10, -32),
      Offset(8, -34),
      Offset(-2, -45),
      Offset(14, -45),
      Offset(-15, -44),
      Offset(0, -29),
    ]) {
      blossom.addOval(Rect.fromCircle(
          center: root +
              offset * u +
              Offset(math.sin(s.time * .9 + offset.dy) * .6 * u, 0),
          radius: 11 * u));
    }
    s.canvas
      ..drawPath(
          blossom,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.ink.stroke * 2)
      ..drawPath(blossom, Paint()..color = const Color(0xFFFFB3CB));
  }
  for (var index = 0; index < 18; index++) {
    final fall = (s.time * (5 + index % 4) + index * 17) % 110 / 100;
    final x =
        s.w * ((index * .37) % 1) + math.sin(s.time * 1.1 + index) * 6 * s.unit;
    final at = Offset(x, s.h * fall - 4 * s.unit);
    s.ink.rotated(at, s.time * .9 + index, () {
      s.ink.oval(at, 2.3 * s.unit, 1.4 * s.unit, const Color(0xFFFF8FB1),
          width: s.unit * .5);
    });
  }
}

void _onsen(_Scene s) {
  s
    ..fill(const Color(0xFF3F5B8C))
    ..ink.oval(Offset(s.w * .80, s.h * .20), 9 * s.unit, 9 * s.unit,
        const Color(0xFFFFF1C2));
  for (var index = 0; index < 12; index++) {
    final glow = .4 + .6 * math.sin(s.time * 1.4 + index * 1.7).abs();
    s.ink.oval(
        Offset(s.w * ((index * .29 + .06) % 1), s.h * ((index * .13) % .42)),
        .8 * s.unit,
        .8 * s.unit,
        Colors.white.withValues(alpha: glow),
        outline: false);
  }
  s
    ..hill(.60, .07, 1.4, const Color(0xFF35507A))
    ..hill(.70, .03, 4, const Color(0xFF5F8F84))
    ..ink.oval(Offset(s.w * .5, s.h * .93), s.w * .47, s.h * .19,
        const Color(0xFF7FD6D9));
  for (var ring = 0; ring < 3; ring++) {
    final progress = (s.time * .22 + ring / 3) % 1;
    s.canvas.drawOval(
        Rect.fromCenter(
            center: Offset(s.w * .5, s.h * .92),
            width: s.w * (.3 + progress * .55),
            height: s.h * (.10 + progress * .22)),
        Paint()
          ..color = Colors.white.withValues(alpha: (1 - progress) * .7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.unit);
  }
  for (final (x, r) in const [
    (.04, 9.0),
    (.16, 6.5),
    (.84, 7.0),
    (.97, 10.0),
  ]) {
    s.ink.oval(Offset(s.w * x, s.h * .87), r * s.unit, r * .72 * s.unit,
        const Color(0xFF9AA3AD));
  }
  for (var index = 0; index < 5; index++) {
    final rise = (s.time * .16 + index * .2) % 1;
    final x = s.w * (.18 + index * .16);
    final y = s.h * (.84 - rise * .5);
    s.ink.line(
        Path()
          ..moveTo(x, y)
          ..cubicTo(x - 5 * s.unit, y - 5 * s.unit, x + 5 * s.unit,
              y - 9 * s.unit, x, y - 14 * s.unit),
        width: 2.4 * s.unit,
        color: Colors.white.withValues(alpha: math.sin(rise * math.pi) * .55));
  }
}

void _galaxy(_Scene s) {
  s.fill(const Color(0xFF251E4A));
  s.canvas.drawOval(
      Rect.fromCenter(
          center: Offset(s.w * .3, s.h * .4),
          width: s.w * 1.1,
          height: s.h * .42),
      Paint()..color = const Color(0xFF3A2D6E));
  for (var index = 0; index < 34; index++) {
    final glow = .25 + .75 * math.sin(s.time * 1.3 + index * 2.3).abs();
    final at = Offset(
        s.w * ((index * .381 + .03) % 1), s.h * ((index * .237 + .05) % .8));
    if (index % 9 == 0) {
      s.ink.path(
          starPath(at, 2.6 * s.unit * (.7 + glow * .3)), AppColors.yellow,
          outline: false);
    } else {
      s.ink.oval(
          at, .7 * s.unit, .7 * s.unit, Colors.white.withValues(alpha: glow),
          outline: false);
    }
  }
  final planet =
      Offset(s.w * .82, s.h * .24 + math.sin(s.time * .7) * 1.5 * s.unit);
  s.ink.oval(planet, 10 * s.unit, 10 * s.unit, AppColors.coral);
  s.ink.rotated(planet, -.35, () {
    s.ink.line(
        Path()
          ..addArc(
              Rect.fromCenter(
                  center: planet, width: 34 * s.unit, height: 9 * s.unit),
              -.35,
              math.pi + .7),
        width: 2.4 * s.unit,
        color: AppColors.yellow);
  });
  final flight = (s.time % 5) / 1.1;
  if (flight < 1) {
    final head = Offset(s.w * (.95 - flight * .8), s.h * (.05 + flight * .4));
    s.ink.line(
        Path()
          ..moveTo(head.dx, head.dy)
          ..lineTo(head.dx + 14 * s.unit, head.dy - 8 * s.unit),
        width: 1.6 * s.unit,
        color: Colors.white.withValues(alpha: 1 - flight));
  }
  s
    ..hill(.84, .03, .8, const Color(0xFF6B58B5))
    ..ink.oval(Offset(s.w * .16, s.h * .92), 6 * s.unit, 2.4 * s.unit,
        const Color(0xFF55459A))
    ..ink.oval(Offset(s.w * .86, s.h * .94), 8 * s.unit, 2.8 * s.unit,
        const Color(0xFF55459A));
}
