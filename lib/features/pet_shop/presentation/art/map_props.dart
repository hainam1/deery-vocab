part of 'map_art.dart';

/// Draws one prop of the trend maps for another scene. It stands on [at] and
/// is roughly 14 units tall before [scale]; a negative scale mirrors it.
void paintSceneProp(
    Canvas canvas, String prop, Offset at, double scale, double time) {
  _Map(canvas, time).prop(prop, at.dx, at.dy, scale);
}

const _pink = Color(0xFFFF9EBC);
const _mint = Color(0xFF8FE0C4);
const _violet = Color(0xFFB79CF2);
const _night = Color(0xFF3B3563);
const _sun = Color(0xFFFFD23F);
const _cherry = Color(0xFFE8483F);
const _sky = Color(0xFF8CCBFF);

extension on _Map {
  void prop(String name, double x, double y, double scale) =>
      at(x, y, scale.abs(), () {
        if (name.startsWith('buddy_')) {
          at(0, -6.4, .22,
              () => paintBuddy(InkCanvas(canvas), name, PetPose(time: time)));
        } else if (name.startsWith('pet_')) {
          at(0, 0, .075, () {
            canvas.translate(-100, -212);
            paintPet(canvas, petId: name, pose: PetPose(time: time));
          });
        } else {
          _props[name]!(this);
        }
      }, flip: scale < 0);

  void box(double x, double y, double w, double h, double r, Color color,
          [double? width]) =>
      ink.box(Rect.fromLTWH(x, y, w, h), r, color, width: width);

  void oval(double x, double y, double rx, double ry, Color color,
          [double? width]) =>
      ink.oval(Offset(x, y), rx, ry, color, width: width);

  void rod(double x1, double y1, double x2, double y2, double w, Color color) =>
      ink.limb(
          Path()
            ..moveTo(x1, y1)
            ..lineTo(x2, y2),
          w,
          color);

  void smile(double x, double y, [double gap = 1.6]) {
    eyes(x, y, gap);
    curve([x - .8, y + 1, x, y + 1.9, x + .8, y + 1], width: .5);
  }

  void glow(double x, double y, double r, Color color) =>
      dot(x, y, r, color.withValues(alpha: .28 + wave(3, x).abs() * .22));

  /// Petals, stars, coins… of the shop effects drifting over the whole map.
  void flakes(String effect, int count, double scale, {bool rise = false}) {
    for (var i = 0; i < count; i++) {
      final t = loop(11 + i % 4 * 2.0, i * .377);
      at((i * 38.2 + 6) % 100 + wave(1.1, i * 2.0, 3),
          (rise ? 1 - t : t) * 190 - 10, scale, () {
        paintEffectPiece(InkCanvas(canvas), effect, i, time);
      }, turn: wave(1.2, i * 1.7, .5));
    }
  }
}

// ── Building blocks ─────────────────────────────────────────────────────────
void _stall(_Map m, Color wall, Color stripe, VoidCallback sign) {
  m
    ..box(-7, -9, 14, 9, .6, wall)
    ..box(-5.6, -6.6, 6, 3.6, .4, const Color(0xFFD6F1FF))
    ..box(1.8, -6.8, 3.8, 6.8, .4, _Map.wood)
    ..dot(4.8, -3.2, .4, _sun);
  for (var i = 0; i < 5; i++) {
    final x = -8.0 + i * 3.2;
    m.ink.path(
        Path()
          ..moveTo(x, -11.6)
          ..lineTo(x + 3.2, -11.6)
          ..lineTo(x + 3.2, -8.6)
          ..arcToPoint(Offset(x, -8.6), radius: const Radius.circular(1.6))
          ..close(),
        i.isEven ? stripe : Colors.white,
        width: .5);
  }
  m
    ..box(-4.4, -16, 8.8, 4.8, 1.2, Colors.white)
    ..at(0, -13.6, 1, sign);
}

void _tower(_Map m, double w, double h, Color wall, Color light) {
  m.box(-w / 2, -h, w, h, .6, wall);
  final columns = (w / 3).floor();
  for (var row = 0; row * 3 + 4 < h; row++) {
    for (var c = 0; c < columns; c++) {
      final on = math.sin(m.time * .7 + row * 2.3 + c * 4.1 + w) > -.45;
      m.canvas.drawRect(
          Rect.fromLTWH(
              (c - (columns - 1) / 2) * 2.7 - .8, -h + 1.6 + row * 3, 1.6, 1.6),
          Paint()..color = on ? light : AppColors.ink.withValues(alpha: .35));
    }
  }
}

void _neon(_Map m, Color color, Path shape) {
  final on = math.sin(m.time * 6) > -.92;
  m
    ..rod(0, 0, 0, -6, 1, const Color(0xFF6B6690))
    ..box(-5.6, -16, 11.2, 10.4, 1.6, const Color(0xFF2B2748))
    ..glow(0, -10.8, 5.6, color)
    ..ink.line(shape, width: 1.3, color: on ? color : const Color(0xFF6B6690));
  if (on) m.ink.line(shape, width: .4, color: Colors.white);
}

void _toadstool(_Map m, Color cap, {bool door = false}) {
  m.ink
    ..path(
        Path()
          ..moveTo(-3, -7)
          ..quadraticBezierTo(-4.6, 0, -3.6, 0)
          ..lineTo(3.6, 0)
          ..quadraticBezierTo(4.6, 0, 3, -7)
          ..close(),
        const Color(0xFFFFF3D6))
    ..path(
        Path()
          ..moveTo(-8, -6)
          ..cubicTo(-8, -18, 8, -18, 8, -6)
          ..quadraticBezierTo(0, -3.8, -8, -6)
          ..close(),
        cap);
  for (final (x, y, r) in const [
    (-4.4, -8.6, 1.3),
    (.4, -11.8, 1.6),
    (4.8, -8.4, 1.1)
  ]) {
    m.dot(x, y, r, Colors.white);
  }
  if (door) {
    m
      ..box(-1.4, -3.6, 2.8, 3.6, 1.3, _Map.wood, .5)
      ..dot(.6, -1.6, .3, _sun);
  } else {
    m.smile(0, -3.2, 1.3);
  }
}

void _balloonProp(_Map m, Color a, Color b) {
  m.at(0, m.wave(1, a.r * 9, .8), 1, () {
    m
      ..curve(const [-2, -5, -2, -4, -1.6, -3])
      ..curve(const [2, -5, 2, -4, 1.6, -3])
      ..box(-2, -3.2, 4, 3.2, .8, _Map.wood);
    final skin = Path()
      ..moveTo(-2.4, -5)
      ..cubicTo(-11, -12, -7, -20, 0, -20)
      ..cubicTo(7, -20, 11, -12, 2.4, -5)
      ..close();
    m.ink
      ..path(skin, a)
      ..path(
          Path()
            ..moveTo(-1.2, -5)
            ..cubicTo(-4.6, -11, -3, -18, 0, -20)
            ..cubicTo(3, -18, 4.6, -11, 1.2, -5)
            ..close(),
          b,
          width: .5);
  });
}

void _float(_Map m, Color ring, Color dots) {
  m.at(0, m.wave(1.6, ring.b * 9, .4), 1, () {
    m.oval(0, -3, 7, 3.6, ring);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + .3;
      m.dot(math.cos(a) * 5, -3 + math.sin(a) * 2.5, .5, dots);
    }
    m.oval(0, -3.3, 2.8, 1.2, const Color(0xFF6FD3EC));
  });
}

final Map<String, _Scene> _props = {
  // Streets.
  'cafe': (m) =>
      _stall(m, const Color(0xFFFFE6C4), const Color(0xFFB9805A), () {
        m
          ..box(-1.8, -1.2, 3.2, 2.4, .6, const Color(0xFFB9805A), .5)
          ..curve(const [1.4, -.8, 2.8, 0, 1.4, .8], width: .5);
      }),
  'boba_shop': (m) => _stall(m, const Color(0xFFFFE3EE), _pink, () {
        m
          ..poly(const [
            (-1.4, -1.2),
            (1.4, -1.2),
            (1, 1.6),
            (-1, 1.6)
          ], const Color(0xFFE2B483), width: .5)
          ..curve(const [.2, -1.2, .4, -1.8, .9, -2.2], width: .6)
          ..dot(-.4, 1, .4, AppColors.ink)
          ..dot(.5, 1, .4, AppColors.ink);
      }),
  'bakery': (m) =>
      _stall(m, const Color(0xFFFFF3D0), const Color(0xFFFFB44D), () {
        m.ink.limb(
            Path()
              ..moveTo(-2, .8)
              ..quadraticBezierTo(0, -1.6, 2, .8),
            1.3,
            const Color(0xFFE79A45));
      }),
  'arcade_hall': (m) =>
      _stall(m, const Color(0xFFC8B8FF), const Color(0xFF6A5AE0), () {
        m
          ..dot(-1.6, 0, .8, _cherry)
          ..dot(.2, 0, .8, _sun)
          ..dot(2, 0, .8, const Color(0xFF45C08A));
      }),
  'tower_a': (m) => _tower(m, 9, 24, const Color(0xFF5B4E9B), _sun),
  'tower_b': (m) =>
      _tower(m, 11, 17, const Color(0xFF7A4B9A), const Color(0xFFFF9ED8)),
  'tower_c': (m) =>
      _tower(m, 7, 30, const Color(0xFF41518F), const Color(0xFF8FF0FF)),
  'neon_heart': (m) => _neon(
      m,
      const Color(0xFFFF6FB5),
      Path()
        ..moveTo(0, -7.6)
        ..cubicTo(-6, -11, -3, -16, 0, -12.4)
        ..cubicTo(3, -16, 6, -11, 0, -7.6)),
  'neon_star': (m) =>
      _neon(m, const Color(0xFF6FF0FF), _star(const Offset(0, -10.6), 3.6)),
  'neon_moon': (m) => _neon(
      m,
      const Color(0xFFFFE66F),
      Path()
        ..moveTo(1.6, -14)
        ..cubicTo(-5, -14, -5, -7, 1.6, -7.4)
        ..cubicTo(-1.4, -9, -1.4, -12.4, 1.6, -14)),
  'street_lamp': (m) {
    m
      ..glow(0, -14, 4.6, _sun)
      ..rod(0, 0, 0, -12, .9, const Color(0xFF55527A))
      ..oval(0, -14, 2, 2.2, const Color(0xFFFFF0A8));
  },
  'bunting': (m) {
    m.curve(const [-14, -4, 0, 2, 14, -4]);
    for (var i = 0; i < 6; i++) {
      final x = -11.6 + i * 4.6;
      final y = -4 + 3 * (1 - (x / 14) * (x / 14));
      m.poly([
        (x - 1.5, y),
        (x + 1.5, y),
        (x + m.wave(2, x, .4), y + 3.4)
      ], [_pink, _sun, _mint, _sky, _violet, AppColors.coral][i], width: .5);
    }
  },
  'fairy_lights': (m) {
    m.curve(const [-14, -4, 0, 2, 14, -4]);
    for (var i = 0; i < 7; i++) {
      final x = -12.0 + i * 4;
      final y = -3.2 + 3 * (1 - (x / 14) * (x / 14));
      final color = [_sun, _pink, _mint, _sky][i % 4];
      if (math.sin(m.time * 3 + i * 1.7) > -.3) m.glow(x, y + 1, 2.2, color);
      m.oval(x, y + 1, .9, 1.2, color, .4);
    }
  },
  // A quiet desk.
  'vinyl': (m) {
    m
      ..box(-7, -4, 14, 4, .8, _Map.wood)
      ..box(-6.4, -11.4, 12.8, 7.6, .8, const Color(0xFFFFD9B0))
      ..oval(-1.4, -7.6, 3.3, 3.3, const Color(0xFF2B2748), .5)
      ..oval(-1.4, -7.6, 1.2, 1.2, AppColors.coral, .3)
      ..rod(4.4, -10, 1.6, -6.4, .5, Colors.white);
    final a = m.time * 2;
    m
      ..dot(-1.4 + math.cos(a) * 2.3, -7.6 + math.sin(a) * 2.3, .35,
          Colors.white70)
      ..dot(-4, -2, .5, _sun)
      ..dot(4, -2, .5, _mint);
  },
  'cassette': (m) {
    m
      ..box(-7, -9, 14, 9, 1.2, _pink)
      ..box(-5.4, -7.6, 10.8, 4.4, .8, Colors.white, .5);
    for (final x in const [-2.6, 2.6]) {
      m.oval(x, -5.4, 1.5, 1.5, _night, .4);
      final a = m.time * 3;
      m.dot(x + math.cos(a) * .8, -5.4 + math.sin(a) * .8, .35, Colors.white);
    }
    m.poly(const [(-4, 0), (-3, -2), (3, -2), (4, 0)], _violet, width: .5);
  },
  'books': (m) {
    for (final (i, (x, w, color)) in const [
      (-6.0, 12.0, _sky),
      (-5.0, 11.0, _pink),
      (-6.4, 11.6, _mint),
      (-4.4, 9.0, _sun),
    ].indexed) {
      m
        ..box(x, -2.6 - i * 2.6, w, 2.6, .5, color)
        ..curve([
          x + 1.6,
          -1.3 - i * 2.6,
          x + 2,
          -1.3 - i * 2.6,
          x + w - 1.6,
          -1.3 - i * 2.6
        ], width: .4, color: Colors.white);
    }
  },
  'desk_lamp': (m) {
    m
      ..ink.path(
          Path()
            ..moveTo(2, -10)
            ..lineTo(9, 0)
            ..lineTo(-3, 0)
            ..close(),
          const Color(0xFFFFF0A8)
              .withValues(alpha: .35 + m.wave(2).abs() * .15),
          outline: false)
      ..oval(-4, -.6, 3, .9, const Color(0xFF55527A))
      ..rod(-4, -1, -5, -8, .7, const Color(0xFF55527A))
      ..rod(-5, -8, 0, -12, .7, const Color(0xFF55527A))
      ..poly(const [(-1.4, -13.4), (1.2, -14), (4.4, -9.4), (-.6, -8.4)],
          AppColors.coral);
  },
  'plant': (m) {
    for (final (i, turn) in const [-.9, -.4, .1, .6, 1.0].indexed) {
      m.at(0, -5, 1, () {
        m.ink.path(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(-2.6, -5, 0, -9)
              ..quadraticBezierTo(2.6, -5, 0, 0)
              ..close(),
            i.isEven ? _Map.leaf : const Color(0xFF86CF7E));
      }, turn: turn + m.wave(1.2, i * 1.0, .05));
    }
    m.poly(const [(-3.4, -5.4), (3.4, -5.4), (2.6, 0), (-2.6, 0)],
        const Color(0xFFF0915E));
  },
  'rain_window': (m) {
    m
      ..box(-8, -18, 16, 16, 1, const Color(0xFFE9C79A))
      ..box(-6.6, -16.6, 13.2, 13.2, .6, const Color(0xFF4B5590), .5)
      ..dot(3, -13, 1.8, const Color(0xFFFFF0A8));
    for (var i = 0; i < 7; i++) {
      final t = m.loop(1.6, i * .37);
      m.curve([
        -5.6 + i * 1.8,
        -16 + t * 11,
        -5.7 + i * 1.8,
        -15.4 + t * 11,
        -5.8 + i * 1.8,
        -14.6 + t * 11
      ], width: .4, color: _sky);
    }
    m
      ..rod(0, -16.4, 0, -3.6, .3, const Color(0xFFE9C79A))
      ..box(-9, -3, 18, 1.8, .5, const Color(0xFFE9C79A));
  },
  // Games.
  'arcade': (m) {
    m
      ..box(-4.6, -17, 9.2, 17, 1, const Color(0xFF6A5AE0))
      ..box(-4.6, -17, 9.2, 3.4, 1, _pink)
      ..box(-3.5, -12.6, 7, 5.4, .5, const Color(0xFF241F45), .5)
      ..poly(const [(-5.2, -5.6), (5.2, -5.6), (4.6, -7), (-4.6, -7)], _sun,
          width: .5)
      ..rod(-2.4, -6.4, -2.4, -8, .4, Colors.white)
      ..dot(-2.4, -8.2, .7, _cherry)
      ..dot(1, -6.4, .5, _cherry)
      ..dot(2.8, -6.4, .5, _mint);
    final hop = m.wave(5).abs() * 1.4;
    m
      ..dot(-1.6 + m.wave(1.4, 0, 1), -8.6 - hop, .8, _sun)
      ..dot(2, -9 - m.wave(3).abs(), .5, _mint)
      ..box(-1.4, -4, 2.8, 2, .3, const Color(0xFF241F45), .4);
  },
  'gamepad': (m) {
    m.at(0, m.wave(2, 0, .6), 1, () {
      m.ink.path(
          Path()
            ..moveTo(-4, -8)
            ..lineTo(4, -8)
            ..cubicTo(9, -8, 9.6, 0, 6.6, 0)
            ..quadraticBezierTo(5, 0, 3.4, -2.6)
            ..lineTo(-3.4, -2.6)
            ..quadraticBezierTo(-5, 0, -6.6, 0)
            ..cubicTo(-9.6, 0, -9, -8, -4, -8)
            ..close(),
          Colors.white);
      m
        ..rod(-5.6, -5.2, -2.6, -5.2, .7, _night)
        ..rod(-4.1, -6.7, -4.1, -3.7, .7, _night)
        ..dot(3.2, -5.2, .8, _pink)
        ..dot(5.4, -5.2, .8, _sky)
        ..dot(4.3, -6.6, .8, _sun);
    });
  },
  'pixel_pal': (m) {
    const rows = [
      '00100100',
      '01111110',
      '11011011',
      '11111111',
      '01111110',
      '10100101'
    ];
    m.at(m.wave(1.4, 0, 2), (m.time * 2).floor().isEven ? 0 : -.8, 1, () {
      for (final grow in const [.6, 0.0]) {
        for (final (y, row) in rows.indexed) {
          for (var x = 0; x < 8; x++) {
            if (row[x] == '0') continue;
            m.canvas.drawRect(
                Rect.fromLTWH(x * 1.3 - 5.2, y * 1.3 - 7.8, 1.36, 1.36)
                    .inflate(grow),
                Paint()
                  ..color = grow > 0 ? AppColors.ink : const Color(0xFF6BE58F));
          }
        }
      }
    });
  },
  // Live music.
  'stage': (m) {
    for (final (i, x) in const [-8.0, 0.0, 8.0].indexed) {
      final color = [_pink, _sun, _sky][i];
      m.at(x, -16, 1, () {
        m.ink.path(
            Path()
              ..lineTo(-4, 15)
              ..lineTo(4, 15)
              ..close(),
            color.withValues(alpha: .4),
            outline: false);
      }, turn: m.wave(1.4, i * 2.0, .3));
    }
    m
      ..rod(-12, 0, -12, -17, 1, const Color(0xFF6B6690))
      ..rod(12, 0, 12, -17, 1, const Color(0xFF6B6690))
      ..rod(-12, -17, 12, -17, 1, const Color(0xFF6B6690))
      ..box(-13, -3.4, 26, 3.4, .5, _violet);
    for (final (i, x) in const [-9.0, -3.0, 3.0, 9.0].indexed) {
      m.dot(x, -1.7, .7, (m.time * 3).floor() % 4 == i ? _sun : Colors.white);
    }
  },
  'speaker': (m) {
    final beat = 1 + math.max(0.0, m.wave(7)) * .16;
    m
      ..box(-4, -14, 8, 14, 1, _night)
      ..oval(0, -10.6, 1.8 * beat, 1.8 * beat, _pink, .5)
      ..oval(0, -4.6, 2.9 * beat, 2.9 * beat, _sky, .5)
      ..dot(0, -4.6, 1, _night);
  },
  'lightsticks': (m) {
    for (final (i, x) in const [-6.0, -2.0, 2.0, 6.0].indexed) {
      m.at(x, 0, 1, () {
        final color = [_pink, _mint, _sun, _violet][i];
        m
          ..glow(0, -9, 3, color)
          ..rod(0, 0, 0, -5.4, 1, Colors.white)
          ..oval(0, -8.6, 2, 2.4, color);
      }, turn: m.wave(2.6, 0, .28));
    }
  },
  // A day outside.
  'picnic': (m) {
    m.poly(const [(-9, 0), (-6, -5), (8, -5), (10, 0)], _cherry);
    for (final x in const [-4.6, 0.0, 4.6]) {
      m.curve([x * .95, -5, x, -2.5, x * 1.1, 0], color: Colors.white);
    }
    m
      ..curve(const [-7.4, -2.6, 0, -2.6, 9, -2.6], color: Colors.white)
      ..curve(const [-6, -6.4, -3.4, -12, -.8, -6.4], width: 1)
      ..box(-7, -7, 7, 4.6, .8, const Color(0xFFD9A05B))
      ..ink.path(
          Path()
            ..moveTo(2, -4.6)
            ..arcToPoint(const Offset(8, -4.6),
                radius: const Radius.circular(3))
            ..close(),
          const Color(0xFFFF6B6B));
    for (final x in const [3.6, 5.0, 6.4]) {
      m.dot(x, -5.4, .3, AppColors.ink);
    }
  },
  'kite': (m) {
    final x = m.wave(.9, 0, 3);
    final y = m.wave(1.3, 0, 1.4);
    m
      ..curve([x, y - 6, 4, 2, 0, 8], width: .4)
      ..poly([(x, y - 16), (x + 5, y - 10), (x, y - 4), (x - 5, y - 10)],
          AppColors.coral)
      ..poly([(x, y - 16), (x + 5, y - 10), (x, y - 10)], _sun, width: .5)
      ..poly([(x, y - 4), (x - 5, y - 10), (x, y - 10)], _sky, width: .5);
  },
  'tulips': (m) {
    for (final (i, x) in const [-7.0, -3.5, 0.0, 3.5, 7.0].indexed) {
      m.at(x, 0, 1, () {
        m
          ..curve(const [0, 0, 0, -3, 0, -6],
              width: 1, color: const Color(0xFF3F8A4B))
          ..poly(const [(0, -1), (2, -5), (1.6, -1)], _Map.leaf, width: .4)
          ..ink.path(
              Path()
                ..moveTo(-2, -9.6)
                ..lineTo(-1, -8.4)
                ..lineTo(0, -10)
                ..lineTo(1, -8.4)
                ..lineTo(2, -9.6)
                ..cubicTo(2.6, -5, -2.6, -5, -2, -9.6)
                ..close(),
              [_pink, _sun, _cherry, _violet, AppColors.coral][i],
              width: .5);
      }, turn: m.wave(1.6, i * .6, .06));
    }
  },
  'windmill': (m) {
    m
      ..poly(
          const [(-5, 0), (-3, -13), (3, -13), (5, 0)], const Color(0xFFFFF3DC))
      ..poly(const [(-4, -12.6), (0, -17.4), (4, -12.6)], _cherry)
      ..box(-1.4, -4, 2.8, 4, 1.2, _Map.wood, .5)
      ..box(-1, -9, 2, 2, .3, _sky, .5);
    for (var i = 0; i < 4; i++) {
      m.at(0, -13.4, 1, () {
        m
          ..rod(0, 0, 0, -9, .4, _Map.wood)
          ..box(.2, -9.4, 2.6, 7, .3, Colors.white, .5);
      }, turn: m.time * .7 + i * math.pi / 2);
    }
    m.oval(0, -13.4, .9, .9, _sun, .5);
  },
  'balloon_pink': (m) => _balloonProp(m, _pink, Colors.white),
  'balloon_sun': (m) => _balloonProp(m, AppColors.coral, _sun),
  'balloon_sky': (m) => _balloonProp(m, _sky, _violet),
  // Việt Nam.
  'karst': (m) {
    m.ink
      ..path(
          Path()
            ..moveTo(-8, 0)
            ..cubicTo(-10, -12, -6, -22, -1, -21)
            ..cubicTo(3, -20, 2, -14, 5, -14)
            ..cubicTo(9, -14, 9, -5, 9, 0)
            ..close(),
          const Color(0xFF7FA98F))
      ..path(
          Path()
            ..moveTo(-7.4, -13)
            ..cubicTo(-7, -20, -4, -22, -1, -21)
            ..cubicTo(2, -20, 1.6, -16, 3, -14.4)
            ..quadraticBezierTo(-1, -17, -3, -12)
            ..quadraticBezierTo(-5, -15, -7.4, -13)
            ..close(),
          const Color(0xFF66B97A),
          outline: false);
    m
      ..curve(const [-4, -8, -3.4, -5, -4, -2], width: .5)
      ..curve(const [2, -10, 2.8, -6, 2, -3], width: .5);
  },
  'junk_boat': (m) {
    m.at(0, m.wave(1.4, 0, .5), 1, () {
      m.rod(0, -3, 0, -17, .5, _Map.wood);
      for (final side in const [-1.0, 1.0]) {
        m.ink.path(
            Path()
              ..moveTo(side * .6, -16)
              ..quadraticBezierTo(side * 8, -13, side * 7, -4)
              ..lineTo(side * .6, -4)
              ..close(),
            const Color(0xFFE8703F));
        m
          ..curve([side * .8, -12, side * 3, -12.4, side * 6, -11], width: .4)
          ..curve([side * .8, -8, side * 3, -8.4, side * 7, -7.4], width: .4);
      }
      m.poly(const [(-9, -4), (9, -4), (6, 0), (-6, 0)], _Map.wood);
    }, turn: m.wave(1.2, 0, .05));
  },
  'peach_tree': (m) {
    m
      ..rod(0, -4, 0, -8, 1.4, _Map.wood)
      ..rod(0, -8, -4, -13, .9, _Map.wood)
      ..rod(0, -8, 4, -13, .9, _Map.wood)
      ..puff(const [(-4, -13, 3.6), (4, -13, 3.6), (0, -16.4, 4)], _pink)
      ..poly(const [(-3.4, -4.4), (3.4, -4.4), (2.6, 0), (-2.6, 0)], _cherry);
    for (final (x, y) in const [
      (-5.0, -13.0),
      (-1.0, -17.0),
      (3.0, -15.0),
      (5.4, -12.0),
      (0.0, -13.0)
    ]) {
      m
        ..dot(x, y, .9, const Color(0xFFFF5D8F))
        ..dot(x, y, .35, _sun);
    }
  },
  'banh_chung': (m) {
    m
      ..box(-6, -11, 12, 11, 1, const Color(0xFF4F9D54))
      ..box(-6, -6.6, 12, 1.8, 0, const Color(0xFFF3D98B), .5)
      ..box(-.9, -11, 1.8, 11, 0, const Color(0xFFF3D98B), .5)
      ..box(-3, -8.4, 6, 5.2, .5, _cherry, .5)
      ..ink.path(_star(const Offset(0, -5.8), 1.8), _sun, width: .3);
  },
  'lion_dance': (m) {
    m.at(m.wave(2.4, 0, 1), -m.wave(4.8).abs() * 1.6, 1, () {
      m.ink.path(
          Path()
            ..moveTo(4, -9)
            ..quadraticBezierTo(16, -12, 15, -2)
            ..quadraticBezierTo(10, -1, 4, -2)
            ..close(),
          _sun);
      m
        ..curve(const [7, -10, 8, -6, 7, -2], color: _cherry)
        ..curve(const [11, -10, 12, -6, 11, -2], color: _cherry)
        ..puff(const [
          (-6, -5, 2.6),
          (-6, -10, 2.6),
          (0, -13.4, 3),
          (5.4, -10, 2.6),
          (5.4, -5, 2.6)
        ], Colors.white)
        ..oval(0, -7, 6, 5.6, _cherry)
        ..oval(-2.4, -8.4, 1.6, 1.8, Colors.white, .5)
        ..oval(2.4, -8.4, 1.6, 1.8, Colors.white, .5)
        ..eyes(0, -8, 2.2, .8)
        ..box(-3.4, -4.8, 6.8, 2.4 + m.wave(6).abs(), 1.1, _sun, .5)
        ..dot(0, -12.4, 1, _mint)
        ..rod(-3, -1.6, -3, 0, 1, _sun)
        ..rod(2.6, -1.6, 2.6, 0, 1, _sun);
    });
  },
  'red_envelope': (m) {
    m
      ..box(-4, -12, 8, 12, .8, _cherry)
      ..poly(
          const [(-4, -11.6), (4, -11.6), (0, -7.4)], const Color(0xFFFF7A6B),
          width: .5)
      ..oval(0, -5.4, 1.9, 1.9, _sun, .5);
  },
  'firecracker': (m) {
    m.curve(const [0, -18, .6, -10, 0, 0], width: .5);
    for (var i = 0; i < 5; i++) {
      for (final side in const [-1.0, 1.0]) {
        m.at(0, -15.0 + i * 3.2, 1, () {
          m.box(-.9, 0, 1.8, 3.4, .5, i.isEven ? _cherry : _sun, .4);
        }, turn: side * (-1 + m.wave(3, i * 1.0, .1)));
      }
    }
    final s = m.wave(9).abs();
    m.ink.path(_star(const Offset(0, 1), 1.6 + s, points: 7), _sun, width: .4);
  },
  'red_lantern': (m) {
    m.at(0, -16, 1, () {
      m
        ..glow(0, 6, 6, _sun)
        ..curve(const [0, 0, 0, 1, 0, 2])
        ..oval(0, 6, 5, 4.2, _cherry)
        ..oval(0, 6, 2.2, 4.2, const Color(0xFFFF7A5C), .4)
        ..box(-2, 1.4, 4, 1.2, .3, _sun, .4)
        ..box(-2, 9.6, 4, 1.2, .3, _sun, .4)
        ..curve(const [-.8, 11, -.8, 13, -1, 14.6], color: _cherry)
        ..curve(const [.8, 11, .8, 13, 1, 14.6], color: _cherry);
    }, turn: m.wave(1.4, 0, .1));
  },
  'villa': (m) => m.house(0, 0, 1.3,
      wall: const Color(0xFFFFF0C9), roof: const Color(0xFFE88A6A)),
  'lavender': (m) {
    for (var i = 0; i < 7; i++) {
      m.at(-7.5 + i * 2.5, 0, 1, () {
        m.curve(const [0, 0, 0, -3, 0, -5], color: const Color(0xFF3F8A4B));
        for (var j = 0; j < 4; j++) {
          m.oval(0, -5.0 - j * 1.4, 1.1 - j * .16, 1,
              i.isEven ? _violet : const Color(0xFF9478E0), .35);
        }
      }, turn: m.wave(1.4, i * .5, .08));
    }
  },
  'train': (m) {
    for (final (i, color) in const [_mint, _sun, _pink].indexed) {
      final x = -16.0 + i * 11;
      m
        ..box(x, -8, 10, 6.6, 1.2, color)
        ..box(x + 1.2, -6.6, 3, 2.6, .5, Colors.white, .5)
        ..box(x + 5.6, -6.6, 3, 2.6, .5, Colors.white, .5)
        ..oval(x + 2.6, -1.2, 1.2, 1.2, _night, .5)
        ..oval(x + 7.4, -1.2, 1.2, 1.2, _night, .5);
    }
    m
      ..box(13, -11, 3, 3.4, .4, _night)
      ..smoke(14.6, -12, s: .8);
  },
  // Woods and sweets.
  'mushroom_house': (m) => _toadstool(m, _cherry, door: true),
  'mushroom_pink': (m) => _toadstool(m, _pink),
  'mushroom_blue': (m) => _toadstool(m, const Color(0xFF6FA8F0)),
  'cupcake': (m) {
    m
      ..poly(const [(-5, -6), (5, -6), (3.6, 0), (-3.6, 0)], _sky)
      ..curve(const [-2.4, -5.6, -2, -3, -1.6, -.4], width: .4)
      ..curve(const [2.4, -5.6, 2, -3, 1.6, -.4], width: .4)
      ..puff(const [(-3.4, -7, 2.4), (3.4, -7, 2.4), (0, -9.4, 3.4)], _pink)
      ..oval(0, -13.4, 1.4, 1.4, _cherry, .5);
  },
  'croissant': (m) {
    m.at(0, -4, 1, () {
      for (final (x, y, r) in const [
        (-6.4, 1.6, 1.8),
        (6.4, 1.6, 1.8),
        (-4.0, -1.0, 2.6),
        (4.0, -1.0, 2.6),
        (0.0, -2.0, 3.4)
      ]) {
        m.oval(x, y, r, r * 1.05, const Color(0xFFE79A45), .6);
      }
      m.smile(0, -2, 1.2);
    });
  },
  'cake': (m) {
    m
      ..box(-7, -6, 14, 6, 1, const Color(0xFFFFE3AE))
      ..box(-7, -7.6, 14, 3, 1.4, _pink)
      ..box(-4.6, -12, 9.2, 5, 1, const Color(0xFFFFF3DC))
      ..box(-4.6, -13.2, 9.2, 2.6, 1.2, _mint);
    for (final x in const [-2.6, 0.0, 2.6]) {
      m
        ..rod(x, -13.4, x, -15.4, .5, Colors.white)
        ..oval(x, -17 + m.wave(9, x, .15), .6, 1, _sun, .3);
    }
  },
  'cake_slice': (m) {
    m
      ..poly(
          const [(-7, -4), (6, -8), (6, 0), (-7, 0)], const Color(0xFFFFE3AE))
      ..poly(const [(-7, -4), (2, -9.4), (6, -8)], _pink)
      ..curve(const [-6.6, -2, 0, -3, 5.6, -4], color: _cherry)
      ..oval(1.6, -10, 1.5, 1.5, _cherry, .5);
  },
  'ice_cone': (m) {
    m
      ..poly(const [(-3.4, -7), (3.4, -7), (0, 0)], const Color(0xFFE9B06A))
      ..puff(const [(-1.8, -8.6, 2.8), (1.8, -8.6, 2.8), (0, -12, 2.8)], _mint)
      ..dot(-1.4, -10.4, .4, _Map.wood)
      ..dot(1, -12.4, .4, _Map.wood)
      ..oval(.4, -15.4, 1, 1, _cherry, .5);
  },
  // Street food.
  'pho': (m) {
    m
      ..smoke(-2, -8, s: .7)
      ..smoke(3, -8, s: .6)
      ..rod(3, -7, 9, -13, .5, _Map.wood)
      ..rod(4.4, -7, 10.4, -12.4, .5, _Map.wood)
      ..ink.path(
          Path()
            ..moveTo(-8, -7)
            ..quadraticBezierTo(-6, 0, -3, 0)
            ..lineTo(3, 0)
            ..quadraticBezierTo(6, 0, 8, -7)
            ..close(),
          Colors.white)
      ..oval(0, -7, 8, 2.2, const Color(0xFFF3C27A))
      ..curve(const [-5, -7, -3, -8.4, -1, -7], color: Colors.white)
      ..curve(const [-2, -6.6, 0, -7.8, 2, -6.4], color: Colors.white)
      ..dot(3.6, -7.2, .9, const Color(0xFFB5544A))
      ..dot(-3, -6.4, .5, _Map.leaf)
      ..dot(1.2, -7.6, .5, _Map.leaf)
      ..curve(const [-5, -3.6, 0, -1.6, 5, -3.6], color: _sky);
  },
  'pizza': (m) {
    m
      ..poly(const [(-6.4, -11), (6.4, -11), (0, 0)], const Color(0xFFFFD45C))
      ..rod(-6, -11, 6, -11, 2, const Color(0xFFD98A3D));
    for (final (x, y) in const [(-2.0, -8.0), (2.4, -7.6), (0.0, -4.0)]) {
      m.oval(x, y, 1.2, 1.2, _cherry, .4);
    }
  },
  'sushi': (m) {
    m
      ..box(-8, -2, 16, 2, .4, _Map.wood)
      ..box(-6.6, -6, 5.6, 4, 1.4, Colors.white)
      ..box(-7.2, -8, 6.6, 3, 1.4, AppColors.coral)
      ..box(1, -8, 6, 6, 1, const Color(0xFF33403A))
      ..oval(4, -7.6, 2.6, 1.2, Colors.white, .5)
      ..dot(4, -7.6, .8, AppColors.coral);
  },
  'food_cart': (m) {
    m
      ..rod(-6, -6, -6, -14, .5, _Map.wood)
      ..rod(6, -6, 6, -14, .5, _Map.wood);
    for (var i = 0; i < 5; i++) {
      m.box(-8.0 + i * 3.2, -16.4, 3.2, 3.4, .5,
          i.isEven ? _cherry : Colors.white, .5);
    }
    m
      ..box(-7.4, -7.4, 14.8, 5.4, .6, _sun)
      ..oval(-2.6, -8.4, 3, 1.3, const Color(0xFFE79A45), .5)
      ..oval(3, -8.4, 3, 1.3, const Color(0xFFE79A45), .5)
      ..oval(-4.4, -1.6, 1.8, 1.8, _night, .6)
      ..oval(4.4, -1.6, 1.8, 1.8, _night, .6)
      ..dot(-4.4, -1.6, .5, Colors.white)
      ..dot(4.4, -1.6, .5, Colors.white)
      ..smoke(0, -10, s: .5);
  },
  // Holidays.
  'pumpkin': (m) {
    final lit = Color.lerp(
        const Color(0xFFFFB13D), const Color(0xFFFFF08A), m.wave(4).abs())!;
    m
      ..rod(0, -9, 1, -11, 1, const Color(0xFF5B8C3A))
      ..oval(-3.6, -4.8, 3.4, 4.6, const Color(0xFFF08A2E))
      ..oval(3.6, -4.8, 3.4, 4.6, const Color(0xFFF08A2E))
      ..oval(0, -4.8, 3.8, 5, const Color(0xFFFF9F45))
      ..poly(const [(-3.4, -5), (-2, -7.4), (-.8, -5)], lit, width: .4)
      ..poly(const [(3.4, -5), (2, -7.4), (.8, -5)], lit, width: .4)
      ..poly(const [
        (-3.4, -3.4),
        (-1.2, -2.8),
        (0, -3.4),
        (1.2, -2.8),
        (3.4, -3.4),
        (0, -.8)
      ], lit, width: .4);
  },
  'haunted_house': (m) {
    m
      ..box(-7, -9, 14, 9, .4, const Color(0xFF6F5BA8))
      ..box(1, -17, 5, 9, .4, const Color(0xFF6F5BA8))
      ..poly(const [(-8.4, -8.6), (-3, -14.6), (2, -8.6)], _night)
      ..poly(const [(0, -16.4), (3.5, -22), (7, -16.4)], _night)
      ..box(-4.6, -5, 3.4, 5, 1.6, _night, .5);
    for (final (x, y) in const [(2.6, -14.0), (2.0, -6.0), (-3.8, -11.4)]) {
      m.box(x, y, 1.8, 2, .3,
          math.sin(m.time * 2 + x * 3) > -.5 ? _sun : _night, .4);
    }
  },
  'xmas_tree': (m) {
    m
      ..pine(0, 0, 1.15)
      ..ink.path(_star(const Offset(0, -20), 2.2), _sun, width: .5);
    for (final (i, (x, y)) in const [
      (-3.4, -5.0),
      (2.0, -5.6),
      (-1.0, -9.4),
      (2.4, -10.4),
      (-.4, -14.0),
      (4.6, -4.4)
    ].indexed) {
      final color = [_cherry, _sun, _sky, _pink][i % 4];
      if (math.sin(m.time * 3 + i * 2) > 0) m.glow(x, y, 1.8, color);
      m.dot(x, y, .8, color);
    }
  },
  'gifts': (m) {
    m
      ..box(-7, -7, 8, 7, .5, _cherry)
      ..box(-3.8, -7, 1.6, 7, 0, _sun, .4)
      ..box(0, -4.8, 7, 4.8, .5, _mint)
      ..box(2.8, -4.8, 1.4, 4.8, 0, Colors.white, .4)
      ..oval(-4.4, -8, 1.6, 1.1, _sun, .5)
      ..oval(-1.6, -8, 1.6, 1.1, _sun, .5);
  },
  'snowman': (m) {
    m.at(0, 0, 1, () {
      m
        ..oval(0, -4, 4.6, 4.2, Colors.white)
        ..oval(0, -10.4, 3.4, 3.2, Colors.white)
        ..box(-3.2, -8.4, 6.4, 1.6, .8, _cherry, .5)
        ..box(1, -7.6, 1.6, 3.4, .5, _cherry, .5)
        ..eyes(0, -11, 1.2, .45)
        ..poly(
            const [(0, -10.4), (2.6, -9.8), (0, -9.6)], const Color(0xFFFF9A3D),
            width: .4)
        ..box(-2.2, -16.4, 4.4, 3.4, .4, _night)
        ..box(-3.6, -13.4, 7.2, 1, .4, _night)
        ..dot(0, -4.6, .45, AppColors.ink)
        ..dot(0, -2.8, .45, AppColors.ink);
    }, turn: m.wave(1.6, 0, .05));
  },
  'candy_cane': (m) {
    final hook = Path()
      ..moveTo(0, 0)
      ..lineTo(0, -10)
      ..arcToPoint(const Offset(6, -10), radius: const Radius.circular(3))
      ..lineTo(6, -8.6);
    m.ink.limb(hook, 2, Colors.white);
    for (final metric in hook.computeMetrics()) {
      for (var at = 1.0; at < metric.length; at += 3) {
        m.ink
            .line(metric.extractPath(at, at + 1.2), width: 1.9, color: _cherry);
      }
    }
  },
  // Pool party.
  'flamingo': (m) {
    m.at(0, m.wave(1.6, 0, .5), 1, () {
      m
        ..oval(0, -2.6, 7.6, 3, _pink)
        ..oval(1.4, -3.2, 3, 1.1, const Color(0xFF6FD3EC), .5)
        ..ink.limb(
            Path()
              ..moveTo(-5, -4)
              ..cubicTo(-11, -9, -2, -10, -5, -14),
            2,
            _pink)
        ..oval(-5.4, -14.6, 2.2, 1.9, _pink)
        ..poly(const [(-7.2, -15), (-9.6, -13), (-7, -13.4)], AppColors.ink,
            width: .4)
        ..dot(-5.8, -15, .45, AppColors.ink);
    });
  },
  'ring_sun': (m) => _float(m, _sun, Colors.white),
  'ring_pink': (m) => _float(m, _pink, _cherry),
  'pool_slide': (m) {
    m
      ..rod(6, 0, 6, -15, .8, const Color(0xFF9AA3B8))
      ..rod(2.6, 0, 2.6, -13, .8, const Color(0xFF9AA3B8));
    for (var y = -3.0; y > -14; y -= 3) {
      m.rod(2.6, y, 6, y, .5, const Color(0xFF9AA3B8));
    }
    m
      ..ink.limb(
          Path()
            ..moveTo(5, -15)
            ..cubicTo(-3, -14, 0, -3, -9, -1),
          3,
          _sun)
      ..curve(const [-10, 0, -11, -3, -13, -1], color: Colors.white)
      ..curve(const [-9, 1, -10, 3, -12, 2], color: Colors.white);
  },
  'parasol': (m) {
    m.rod(0, 0, 0, -12, .7, Colors.white);
    for (final (i, (a, b)) in const [
      (-8.0, -4.6),
      (-4.6, -1.4),
      (-1.4, 1.4),
      (1.4, 4.6),
      (4.6, 8.0)
    ].indexed) {
      m.ink.path(
          Path()
            ..moveTo(0, -17)
            ..quadraticBezierTo(a, -16, a, -10)
            ..quadraticBezierTo((a + b) / 2, -11.4, b, -10)
            ..quadraticBezierTo(b, -16, 0, -17)
            ..close(),
          i.isEven ? AppColors.coral : Colors.white,
          width: .5);
    }
  },
  // School days.
  'school': (m) {
    m
      ..box(-11, -8, 22, 8, .4, const Color(0xFFFFE3AE))
      ..box(-4, -12, 8, 12, .4, const Color(0xFFFFF0CF))
      ..poly(const [(-5.4, -11.6), (0, -16), (5.4, -11.6)], _cherry)
      ..oval(0, -9.4, 1.6, 1.6, Colors.white, .5)
      ..curve(const [0, -10.4, 0, -9.4, .8, -9.4], width: .4)
      ..box(-1.6, -4.6, 3.2, 4.6, .3, _Map.wood, .5)
      ..rod(0, -16, 0, -21, .3, _Map.wood)
      ..ink.path(
          Path()
            ..moveTo(.3, -21)
            ..quadraticBezierTo(2.6, -22 + m.wave(4, 0, .5), 5, -20.6)
            ..lineTo(5, -18)
            ..quadraticBezierTo(2.6, -19 + m.wave(4, 0, .5), .3, -18.2)
            ..close(),
          _cherry,
          width: .5);
    for (final x in const [-9.4, -6.6, 4.8, 7.6]) {
      m.box(x, -6, 1.9, 2.6, .3, _sky, .4);
    }
  },
  'school_bus': (m) {
    m.at(0, m.wave(9, 0, .15), 1, () {
      m
        ..box(-9, -9.6, 16, 8, 1.4, _sun)
        ..box(6, -6, 4, 4.4, 1, _sun)
        ..curve(const [-9, -4, 0, -4, 10, -4], width: .5);
      for (final x in const [-7.6, -3.8, 0.0, 3.6]) {
        m.box(x, -8.4, 2.8, 2.8, .5, _sky, .5);
      }
    });
    m
      ..oval(-5, -1.4, 1.7, 1.7, _night, .6)
      ..oval(5, -1.4, 1.7, 1.7, _night, .6)
      ..dot(-5, -1.4, .5, Colors.white)
      ..dot(5, -1.4, .5, Colors.white);
  },
  'pencil': (m) {
    m.at(0, 0, 1, () {
      m
        ..box(-1.8, -15, 3.6, 11.4, .2, _sun)
        ..curve(const [0, -14.6, 0, -9, 0, -3.8], width: .4)
        ..box(-1.8, -17, 3.6, 2.4, .8, _pink)
        ..poly(
            const [(-1.8, -3.8), (1.8, -3.8), (0, 0)], const Color(0xFFFFE3C2))
        ..poly(const [(-.7, -1.4), (.7, -1.4), (0, 0)], AppColors.ink,
            width: .3);
    }, turn: .22 + m.wave(2, 0, .06));
  },
  'blackboard': (m) {
    m
      ..rod(-6, 0, -5, -5, .7, _Map.wood)
      ..rod(6, 0, 5, -5, .7, _Map.wood)
      ..box(-8, -15, 16, 11, .6, _Map.wood)
      ..box(-6.8, -13.8, 13.6, 8.6, .3, const Color(0xFF3F7A62), .4)
      ..ink.line(
          Path()
            ..moveTo(-5, -7)
            ..lineTo(-3.4, -12)
            ..lineTo(-1.8, -7)
            ..moveTo(-4.4, -9)
            ..lineTo(-2.4, -9)
            ..moveTo(.2, -7)
            ..lineTo(.2, -12)
            ..cubicTo(3, -12, 3, -9.6, .2, -9.6)
            ..cubicTo(3.6, -9.6, 3.6, -7, .2, -7),
          width: .6,
          color: Colors.white)
      ..ink.path(_star(const Offset(5, -11.6), 1), _sun, width: .2);
  },
  // Off to the moon.
  'crater': (m) {
    m
      ..oval(0, -2, 7, 3, const Color(0xFFB9BCD6))
      ..oval(0, -1.4, 4.8, 1.8, const Color(0xFF9296BC), .4);
  },
  'rocket': (m) {
    m.at(0, m.wave(2, 0, .8) - 3, 1, () {
      m
        ..ink.path(
            Path()
              ..moveTo(-1.8, -1)
              ..lineTo(0, 3 + m.wave(17).abs() * 1.6)
              ..lineTo(1.8, -1)
              ..close(),
            const Color(0xFFFFB13D),
            width: .5)
        ..poly(const [(-2.6, -6), (-5.6, -.6), (-2, -2)], _cherry)
        ..poly(const [(2.6, -6), (5.6, -.6), (2, -2)], _cherry)
        ..ink.path(
            Path()
              ..moveTo(0, -17)
              ..cubicTo(5, -12, 4, -5, 2.4, -1)
              ..lineTo(-2.4, -1)
              ..cubicTo(-4, -5, -5, -12, 0, -17)
              ..close(),
            Colors.white)
        ..oval(0, -9, 1.8, 1.8, _sky, .6)
        ..curve(const [-2.8, -4, 0, -3.2, 2.8, -4], color: _cherry);
    });
  },
  'astronaut': (m) {
    final hop = m.wave(1.6).abs() * 2.4;
    m
      ..patch(0, 0, 4, 1, const Color(0x33000000))
      ..at(0, -hop, 1, () {
        m
          ..box(-4, -7, 8, 5, 1, const Color(0xFF9AA3B8))
          ..rod(-1.6, -2.4, -1.6, -.6, 1.6, Colors.white)
          ..rod(1.6, -2.4, 1.6, -.6, 1.6, Colors.white)
          ..box(-3, -7, 6, 5, 1.6, Colors.white)
          ..rod(2.8, -6, 5.4, -8.4 - m.wave(5).abs(), 1.4, Colors.white)
          ..oval(0, -10.4, 4.2, 3.9, Colors.white)
          ..oval(0, -10.2, 3, 2.6, const Color(0xFFFFE3C2), .5)
          ..smile(0, -10.6, 1.2)
          ..dot(-1, -4.6, .5, _cherry);
      });
  },
  'moon_flag': (m) {
    m
      ..rod(0, 0, 0, -15, .5, Colors.white)
      ..ink.path(
          Path()
            ..moveTo(.3, -15)
            ..quadraticBezierTo(4, -16.4 + m.wave(2.6), 9, -14.4)
            ..lineTo(9, -8.6)
            ..quadraticBezierTo(4, -10.6 + m.wave(2.6), .3, -9)
            ..close(),
          _pink)
      ..ink.path(_star(const Offset(4.6, -12), 1.8), _sun, width: .4);
  },
  'rover': (m) {
    m
      ..rod(-3, -6, -3, -11, .4, Colors.white)
      ..oval(-3, -12, 2.2, 1.2, _sky, .5)
      ..box(-7, -7, 14, 4, 1, _sun)
      ..box(1, -10, 5, 3.6, .8, _mint, .5);
    for (final x in const [-5.0, 0.0, 5.0]) {
      m
        ..oval(x, -1.6, 1.7, 1.7, _night, .6)
        ..dot(x + math.cos(m.time * 3) * .8, -1.6 + math.sin(m.time * 3) * .8,
            .35, Colors.white);
    }
  },
  'earth': (m) {
    m
      ..oval(0, -7, 7, 7, const Color(0xFF58B4F0))
      ..ink.path(
          Path()
            ..moveTo(-5, -10)
            ..quadraticBezierTo(-1, -13.4, 1, -10)
            ..quadraticBezierTo(-1, -7, -3, -7.4)
            ..close()
            ..moveTo(1, -6)
            ..quadraticBezierTo(6, -8, 5.4, -4)
            ..quadraticBezierTo(2, -1, 1, -6)
            ..close(),
          const Color(0xFF6CC45B),
          width: .4)
      ..smile(0, -7.4, 2);
  },
  // Retro dream.
  'column': (m) {
    m
      ..box(-4, -1.8, 8, 1.8, .3, Colors.white)
      ..box(-2.8, -14, 5.6, 12.2, .2, const Color(0xFFF3E6FF))
      ..curve(const [-1, -13.4, -1, -8, -1, -2.2], width: .4)
      ..curve(const [1, -13.4, 1, -8, 1, -2.2], width: .4)
      ..box(-4, -16, 8, 2.2, .9, Colors.white);
  },
  'retro_sun': (m) {
    final disc = Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, -10), radius: 10));
    m.ink.path(disc, const Color(0xFFFF8A5C));
    m.canvas
      ..save()
      ..clipPath(disc);
    m.canvas.drawRect(const Rect.fromLTWH(-10, -20, 20, 9),
        Paint()..color = const Color(0xFFFFD25C));
    for (var i = 0; i < 5; i++) {
      final y = -9 + (i + m.loop(4)) * 1.9;
      m.canvas.drawRect(Rect.fromLTWH(-10, y, 20, .35 + i * .22),
          Paint()..color = const Color(0xFF8A4BB8));
    }
    m.canvas.restore();
  },
  'dolphin': (m) {
    final t = m.loop(3.4);
    m.at(-8 + t * 16, -math.sin(t * math.pi) * 9, 1, () {
      m
        ..ink.path(
            Path()
              ..moveTo(7, 0)
              ..quadraticBezierTo(2, -6, -6, -1)
              ..lineTo(-9.4, -2.6)
              ..lineTo(-8.4, 1.4)
              ..lineTo(-5.6, 1)
              ..quadraticBezierTo(1, 3.4, 7, 0)
              ..close(),
            const Color(0xFF7FC4FF))
        ..poly(
            const [(0, -3.4), (-3, -6.2), (-3, -2.8)], const Color(0xFF7FC4FF),
            width: .5)
        ..dot(4, -1, .45, AppColors.ink);
    }, turn: (t - .5) * 1.5);
  },
  'palm': (m) => m.palm(0, 0, 1.1, sway: m.wave(1, 0, .6)),
  'pine': (m) => m.pine(0, 0, 1.1),
  'blossom': (m) => m.tree(0, 0, 1.15, _pink),
  'round_tree': (m) => m.tree(0, 0, 1.1),
};
