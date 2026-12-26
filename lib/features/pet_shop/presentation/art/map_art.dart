import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import 'companion_art.dart';
import 'ink_canvas.dart';
import 'pet_art.dart';

part 'map_props.dart';
part 'map_scenes_land.dart';
part 'map_scenes_trend.dart';
part 'map_scenes_wonder.dart';

/// Drawing space of every learning map, 100 units wide.
const mapArtSize = Size(100, 170.73);

/// The seven stops, newest day first, in [mapArtSize] units. Scenes keep their
/// scenery out of the way of these points.
const mapStops = [
  Offset(50, 17.1),
  Offset(76, 41),
  Offset(32, 60.6),
  Offset(72, 85.4),
  Offset(32, 109.3),
  Offset(75, 128.9),
  Offset(50, 152.6),
];

/// The moment shown when animations are off, and on thumbnails.
const stillMapTime = 3.3;

/// Puts the canvas in map units and draws from [top] down.
void paintInMapUnits(Canvas canvas, Size size, double top, VoidCallback draw) {
  canvas
    ..save()
    ..clipRect(Offset.zero & size)
    ..scale(size.width / mapArtSize.width)
    ..translate(0, -top);
  draw();
  canvas.restore();
}

/// The still part of a map: ground, scenery and the trail. An unknown [id]
/// falls back to the forest, so a newer server catalog never breaks the map.
void paintMapGround(Canvas canvas, String? id) {
  final scene = _themes[id] ?? _themes['map_forest']!;
  final map = _Map(canvas, 0);
  scene.ground(map);
  _paintTrail(map, scene.trail);
}

/// The moving part. [time] is in seconds.
void paintMapLife(Canvas canvas, String? id, double time) =>
    (_themes[id] ?? _themes['map_forest']!).life(_Map(canvas, time));

/// Numberless stops for previews, where there are no real days to open.
void paintMapStops(Canvas canvas) {
  final ink = InkCanvas(canvas, stroke: .8);
  for (final (index, stop) in mapStops.indexed) {
    ink
      ..oval(stop + const Offset(0, 1.4), 7, 7, AppColors.ink)
      ..oval(stop, 7, 7, index < 3 ? AppColors.yellow : AppColors.duoGreen)
      ..path(_star(stop, 3.6), AppColors.softWhite, width: .6);
  }
}

typedef _Scene = void Function(_Map map);

class _Theme {
  const _Theme(this.trail, this.ground, this.life);
  final _Trail trail;
  final _Scene ground;
  final _Scene life;
}

/// A drawn road, or only [marks] across water, sky and space.
class _Trail {
  const _Trail({this.road, required this.marks});
  final Color? road;
  final Color marks;
}

final Map<String, _Theme> _themes = {
  'map_forest': const _Theme(
      _Trail(road: Color(0xFFF6E0AE), marks: Color(0xFFD9B878)),
      _forestGround,
      _forestLife),
  'map_desert': const _Theme(
      _Trail(road: Color(0xFFFFF0C2), marks: Color(0xFFE0A84E)),
      _desertGround,
      _desertLife),
  'map_island':
      const _Theme(_Trail(marks: Colors.white), _islandGround, _islandLife),
  'map_snow': const _Theme(_Trail(road: Color(0xFFBFE0F6), marks: Colors.white),
      _snowGround, _snowLife),
  'map_vietnam': const _Theme(
      _Trail(road: Color(0xFFE9A874), marks: Color(0xFFFFD9B0)),
      _vietnamGround,
      _vietnamLife),
  'map_candy': const _Theme(
      _Trail(road: Color(0xFF9A5F3E), marks: Color(0xFFFFC2DC)),
      _candyGround,
      _candyLife),
  'map_dino': const _Theme(
      _Trail(road: Color(0xFFE6C48D), marks: Color(0xFFB98A50)),
      _dinoGround,
      _dinoLife),
  'map_ocean':
      const _Theme(_Trail(marks: Color(0xFFFFF3C4)), _oceanGround, _oceanLife),
  'map_lantern': const _Theme(
      _Trail(road: Color(0xFF7B6BA8), marks: Color(0xFFFFD36B)),
      _lanternGround,
      _lanternLife),
  'map_space':
      const _Theme(_Trail(marks: Color(0xFFBFE6FF)), _spaceGround, _spaceLife),
  'map_park': const _Theme(
      _Trail(road: Color(0xFFFFF6DC), marks: Color(0xFFF8785B)),
      _parkGround,
      _parkLife),
  'map_sky': const _Theme(_Trail(road: Colors.white, marks: Color(0xFFFFA6C4)),
      _skyGround, _skyLife),
  ..._trendThemes,
};

Path _trailPath() {
  final path = Path()..moveTo(mapStops.first.dx, mapStops.first.dy);
  for (var i = 0; i < mapStops.length - 1; i++) {
    final start = mapStops[i];
    final end = mapStops[i + 1];
    final before = i == 0 ? start : mapStops[i - 1];
    final after = i + 2 < mapStops.length ? mapStops[i + 2] : end;
    final first = start + (end - before) / 5;
    final second = end - (after - start) / 5;
    path.cubicTo(first.dx, first.dy, second.dx, second.dy, end.dx, end.dy);
  }
  return path;
}

void _paintTrail(_Map map, _Trail trail) {
  final path = _trailPath();
  final road = trail.road;
  if (road != null) map.ink.limb(path, 6, road);
  for (final metric in path.computeMetrics()) {
    for (var at = 2.0; at < metric.length; at += 6) {
      final dash = metric.extractPath(at, math.min(at + 2.8, metric.length));
      if (road == null) map.ink.line(dash, width: 3.1);
      map.ink.line(dash, width: road == null ? 1.7 : 1.1, color: trail.marks);
    }
  }
}

Path _star(Offset center, double radius, {int points = 5, double inner = .46}) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final angle = -math.pi / 2 + i * math.pi / points;
    final point = center +
        Offset(math.cos(angle), math.sin(angle)) *
            (i.isEven ? radius : radius * inner);
    i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

/// Shared props. Every prop stands on (x, y) and grows upwards from there.
class _Map {
  _Map(this.canvas, this.time) : ink = InkCanvas(canvas, stroke: .7);

  final Canvas canvas;
  final double time;
  final InkCanvas ink;

  static const wood = Color(0xFFA9714B);
  static const leaf = Color(0xFF5DB56A);

  double wave(double speed, [double phase = 0, double size = 1]) =>
      math.sin(time * speed + phase) * size;

  /// Endless progress from 0 to 1, once every [seconds].
  double loop(double seconds, [double phase = 0]) =>
      (time / seconds + phase) % 1;

  /// An x that drifts across the map and comes back in on the other side.
  double across(double seconds, [double phase = 0, double margin = 16]) =>
      loop(seconds, phase) * (mapArtSize.width + margin * 2) - margin;

  /// Runs past the bottom edge: large text can make the map a little taller.
  void fill(Color color) => canvas.drawRect(
      Offset.zero & const Size(100, 260), Paint()..color = color);

  void at(double x, double y, double scale, VoidCallback draw,
      {double turn = 0, bool flip = false}) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn)
      ..scale(flip ? -scale : scale, scale);
    draw();
    canvas.restore();
  }

  void dot(double x, double y, double radius, Color color) =>
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = color);

  /// A soft patch of ground without an outline.
  void patch(double x, double y, double rx, double ry, Color color) =>
      ink.oval(Offset(x, y), rx, ry, color, outline: false);

  void poly(List<(double, double)> points, Color color, {double? width}) {
    final path = Path()..moveTo(points.first.$1, points.first.$2);
    for (final (x, y) in points.skip(1)) {
      path.lineTo(x, y);
    }
    ink.path(path..close(), color, width: width);
  }

  void curve(List<double> p,
          {double width = .7, Color color = AppColors.ink}) =>
      ink.line(
          Path()
            ..moveTo(p[0], p[1])
            ..quadraticBezierTo(p[2], p[3], p[4], p[5]),
          width: width,
          color: color);

  /// Overlapping circles with one shared outline: clouds, bushes, smoke.
  void puff(List<(double, double, double)> circles, Color color) {
    final path = Path();
    for (final (x, y, r) in circles) {
      path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    }
    canvas
      ..drawPath(
          path,
          Paint()
            ..color = AppColors.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4)
      ..drawPath(path, Paint()..color = color);
  }

  void cloud(double x, double y, double s, [Color color = Colors.white]) => at(
      x,
      y,
      s,
      () => puff(const [(-5, 0, 3.2), (0, -2, 4.6), (5.4, 0, 3.4)], color));

  void bush(double x, double y, double s, [Color color = leaf]) => at(
      x,
      y,
      s,
      () =>
          puff(const [(-3.4, -2, 2.6), (0, -3.4, 3.4), (3.6, -2, 2.6)], color));

  void pine(double x, double y, double s,
          {Color color = const Color(0xFF4FA862),
          bool snow = false,
          double turn = 0}) =>
      at(x, y, s, () {
        ink.box(const Rect.fromLTWH(-1.1, -3, 2.2, 3.6), .4, wood);
        for (final (half, top, base) in const [
          (6.0, -10.0, -2.4),
          (5.0, -13.6, -6.4),
          (3.8, -17.0, -10.4),
        ]) {
          poly([(-half, base), (0, top), (half, base)], color);
        }
        if (snow) {
          poly(const [
            (-1.9, -13.7),
            (0, -17),
            (1.9, -13.7),
            (.6, -13),
            (-.5, -14)
          ], Colors.white);
        }
      }, turn: turn);

  void tree(double x, double y, double s,
          [Color color = const Color(0xFF7CC576)]) =>
      at(x, y, s, () {
        ink.box(const Rect.fromLTWH(-1, -7, 2, 7.4), .4, wood);
        puff(const [(-3.6, -9, 3.4), (3.6, -9, 3.4), (0, -12.4, 4.2)], color);
      });

  void palm(double x, double y, double s, {double sway = 0}) => at(x, y, s, () {
        ink.limb(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(-1.4, -7, 1 + sway, -13),
            1.5,
            wood);
        for (final angle in const [-2.9, -2.2, -1.3, -.5, .2]) {
          at(1 + sway, -13, 1, () {
            ink.path(
                Path()
                  ..moveTo(0, 0)
                  ..quadraticBezierTo(4, -3, 8, 1)
                  ..quadraticBezierTo(4, 1, 0, 0)
                  ..close(),
                leaf);
          }, turn: angle + sway * .06);
        }
        dot(.4 + sway, -12.2, .9, AppColors.capyBrown);
        dot(2 + sway, -12, .9, AppColors.capyBrown);
      });

  void rock(double x, double y, double s,
          [Color color = const Color(0xFFB9BDC4)]) =>
      at(
          x,
          y,
          s,
          () => poly(
              const [(-4, 0), (-3, -3), (0, -4.4), (3, -3), (4.4, 0)], color));

  void flower(double x, double y, Color color) {
    curve([x, y, x, y - 1.4, x, y - 2.4], color: const Color(0xFF3F8A4B));
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * .4;
      dot(x + math.cos(a) * .9, y - 3 + math.sin(a) * .9, .7, color);
    }
    dot(x, y - 3, .6, AppColors.yellow);
  }

  void house(double x, double y, double s,
          {required Color wall, required Color roof, bool snow = false}) =>
      at(x, y, s, () {
        ink
          ..box(const Rect.fromLTWH(3.2, -14, 2.2, 5), .3, wood)
          ..box(const Rect.fromLTWH(-6, -7, 12, 7), .4, wall)
          ..box(const Rect.fromLTWH(-1.4, -4.6, 2.8, 4.6), .3, wood)
          ..box(const Rect.fromLTWH(2.6, -5, 2.4, 2.4), .3, AppColors.yellow)
          ..box(const Rect.fromLTWH(-5, -5, 2.4, 2.4), .3, AppColors.yellow);
        poly(const [(-7.6, -6.6), (-4, -12.4), (4, -12.4), (7.6, -6.6)], roof);
        if (snow) {
          poly(const [
            (-5.4, -10),
            (-4, -12.8),
            (4, -12.8),
            (5.4, -10),
            (2, -10.8),
            (-1, -9.8),
            (-3, -10.8)
          ], Colors.white);
        }
      });

  void smoke(double x, double y, {Color color = Colors.white, double s = 1}) {
    for (var i = 0; i < 3; i++) {
      final t = loop(3.6, i / 3);
      dot(x + math.sin(t * 5 + i) * 1.4 * s, y - t * 11 * s, (.8 + t * 1.8) * s,
          color.withValues(alpha: (1 - t) * .9));
    }
  }

  /// A bird far away: two strokes that flap.
  void bird(double x, double y, double s, [Color color = AppColors.ink]) {
    final lift = wave(7, x) * 1.2;
    at(x, y, s, () {
      curve([-3, -lift, -1.4, -1.6, 0, 0], color: color);
      curve([0, 0, 1.4, -1.6, 3, -lift], color: color);
    });
  }

  void butterfly(double x, double y, Color color) {
    final open = .35 + wave(9, x).abs() * .65;
    at(x + wave(.9, y, 5), y + wave(1.4, x, 2.4), 1, () {
      ink
        ..oval(Offset(-1.2 * open, -.4), 1.3 * open, 1.5, color, width: .4)
        ..oval(Offset(1.2 * open, -.4), 1.3 * open, 1.5, color, width: .4);
      curve(const [0, -1.4, 0, 0, 0, 1.2], width: .6);
    });
  }

  void eyes(double x, double y, double gap, [double r = .55]) {
    dot(x - gap, y, r, AppColors.ink);
    dot(x + gap, y, r, AppColors.ink);
  }
}
