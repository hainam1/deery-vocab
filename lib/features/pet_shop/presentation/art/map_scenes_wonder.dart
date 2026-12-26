part of 'map_art.dart';

// ── Xứ sở khủng long ───────────────────────────────────────────────────
void _dinoGround(_Map m) {
  m.fill(const Color(0xFFD3E7A0));
  for (final (x, y, rx, ry) in const [
    (16.0, 40.0, 32.0, 12.0),
    (92.0, 70.0, 26.0, 11.0),
    (10.0, 97.0, 28.0, 12.0),
    (92.0, 114.0, 26.0, 9.0),
    (86.0, 166.0, 30.0, 13.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFB9D67E));
  }
  // Volcano.
  m.ink.path(
      Path()
        ..moveTo(-3, 44)
        ..quadraticBezierTo(9, 34, 12, 14)
        ..lineTo(24, 14)
        ..quadraticBezierTo(27, 34, 39, 44)
        ..close(),
      const Color(0xFFA4715A));
  m.ink.path(
      Path()
        ..moveTo(12, 14)
        ..quadraticBezierTo(11, 23, 14, 24)
        ..quadraticBezierTo(16, 20, 17, 30)
        ..quadraticBezierTo(19, 33, 20, 22)
        ..quadraticBezierTo(23, 27, 24, 14)
        ..close(),
      const Color(0xFFFF7A3D));
  m.ink.oval(const Offset(18, 14), 6, 1.9, const Color(0xFFFFB84D));
  void fern(double x, double y, double s) => m.at(x, y, s, () {
        for (final turn in const [-1.2, -.6, 0.0, .6, 1.2]) {
          m.at(0, 0, 1, () {
            m.ink.path(
                Path()
                  ..moveTo(0, 0)
                  ..quadraticBezierTo(-1.8, -4, 0, -8)
                  ..quadraticBezierTo(1.8, -4, 0, 0)
                  ..close(),
                const Color(0xFF55AD62));
          }, turn: turn);
        }
      });
  fern(95, 27, 1);
  fern(68, 9, .7);
  fern(95, 73, 1.1);
  fern(6, 82, .8);
  fern(96, 114, 1);
  fern(58, 111, .7);
  fern(5, 132, 1);
  fern(66, 167, .9);
  // Swamp.
  m.ink.oval(const Offset(19, 152), 19, 11, const Color(0xFF7CCBC0));
  for (final (x, y) in const [(6.0, 147.0), (33.0, 156.0), (13.0, 159.0)]) {
    m.ink.oval(Offset(x, y), 2.4, 1.2, _Map.leaf, width: .5);
  }
  m
    ..rock(83, 71, .9, const Color(0xFFC3A98A))
    ..rock(38, 91, .7, const Color(0xFFC3A98A))
    ..flower(60, 65, AppColors.coral)
    ..flower(46, 138, AppColors.lavender)
    ..flower(50, 88, Colors.white);
}

void _dinoLife(_Map m) {
  // Lava bombs and smoke.
  for (var i = 0; i < 4; i++) {
    final t = m.loop(3.2, i / 4);
    final side = i.isEven ? 1 : -1;
    m.dot(18 + side * t * (6 + i * 2), 13 - math.sin(t * math.pi) * 9 + t * 5,
        1.1 * (1 - t * .5), const Color(0xFFFF7A3D));
    final s = m.loop(6, i / 4);
    m.dot(18 + math.sin(s * 4 + i) * 3, 11 - s * 14, 2 + s * 3.4,
        const Color(0xFF8C8794).withValues(alpha: (1 - s) * .7));
  }
  // Pterosaur.
  final flap = m.wave(4.4);
  m.at(m.across(17, .55), 14 + m.wave(.8, 0, 3), 1.15, () {
    const skin = Color(0xFFE58B6B);
    m
      ..poly([(-1, 0), (-10, -3 - flap * 3.4), (-3, 2)], skin)
      ..poly([(1, 0), (10, -3 - flap * 3.4), (3, 2)], skin);
    m.ink.oval(const Offset(0, .6), 2.2, 2.6, skin);
    m
      ..poly(const [(1.4, -1.4), (7, .4), (1.4, 1)], const Color(0xFFFFD08A))
      ..poly(const [(.4, -1.6), (-4, -4.4), (1.6, -2.4)], skin)
      ..dot(1.2, -.8, .4, AppColors.ink);
  });
  // Long-neck grazing behind the third stop.
  final sway = m.wave(.8, 0, 1.6);
  m.at(15, 98, 1.1, () {
    const skin = Color(0xFF7CB8E0);
    m.ink
      ..limb(
          Path()
            ..moveTo(-7, -5)
            ..quadraticBezierTo(-12, -4, -13, -.4),
          1.8,
          skin)
      ..limb(
          Path()
            ..moveTo(6, -6)
            ..quadraticBezierTo(11, -9, 9 + sway * .4, -16),
          2.8,
          skin);
    for (final x in const [-5.0, -2.0, 3.0, 6.0]) {
      m.ink.limb(
          Path()
            ..moveTo(x, -4)
            ..lineTo(x, 0),
          2,
          skin);
    }
    m.ink
      ..oval(const Offset(0, -6), 8, 4.6, skin)
      ..oval(Offset(10.4 + sway * .4, -17.4), 3, 2, skin);
    m
      ..dot(11 + sway * .4, -18, .5, AppColors.ink)
      ..patch(-2.6, -8, 1.2, .8, const Color(0xFF5E9CC8))
      ..patch(1.4, -8.6, 1, .7, const Color(0xFF5E9CC8))
      ..patch(4, -6.6, .9, .7, const Color(0xFF5E9CC8));
  });
  // An egg about to hatch.
  final crack = math.max(0.0, m.wave(1.1)) * m.wave(26, 0, .09);
  m.at(86, 113, 1, () {
    m.ink.oval(const Offset(0, 0), 8, 2.6, const Color(0xFFC59A5A));
    for (final (x, turn) in [(-3.6, -.15), (3.6, .15)]) {
      m.at(x, 0, 1,
          () => m.ink.oval(const Offset(0, -2.6), 2.4, 3.2, AppColors.cream),
          turn: turn);
    }
    m.at(0, 0, 1, () {
      m.ink.oval(const Offset(0, -3.4), 2.9, 4, const Color(0xFFFFF0C8));
      m
        ..curve(const [-2, -4, -.8, -5.6, 0, -3.8], width: .5)
        ..curve(const [0, -3.8, 1, -5.8, 2, -4], width: .5)
        ..dot(-1, -1.8, .6, _Map.leaf)
        ..dot(1.2, -2, .5, _Map.leaf);
    }, turn: crack);
  });
  // Stegosaurus bathing in the swamp.
  m.at(18 + m.wave(.25, 0, 5), 154, 1.05, () {
    const skin = Color(0xFF8CCB6B);
    for (final (x, y, s) in const [
      (-5.0, -5.6, 2.6),
      (-1.6, -8.0, 3.2),
      (2.0, -7.6, 3.0),
      (5.0, -5.2, 2.2)
    ]) {
      m.poly([(x - s * .7, y + 1.6), (x, y - s), (x + s * .7, y + 1.6)],
          AppColors.duoOrange);
    }
    m.ink.path(
        Path()
          ..moveTo(-12, -1)
          ..quadraticBezierTo(-6, -8, 0, -7.6)
          ..quadraticBezierTo(7, -7, 8, -3.4)
          ..quadraticBezierTo(12.6, -5, 13, -2.4)
          ..quadraticBezierTo(13, 0, 9, 0)
          ..lineTo(-9, 0)
          ..close(),
        skin);
    m
      ..dot(11, -2.8, .45, AppColors.ink)
      ..curve(const [-13, .6, 0, 2.2, 14, .6], width: .9, color: Colors.white);
  });
  // A small but very proud T-rex.
  final hop = m.wave(3, 0).abs();
  m.at(86, 166 - hop * .9, 1.15, () {
    const skin = Color(0xFFE77F6D);
    m.ink
      ..limb(
          Path()
            ..moveTo(-3, -5)
            ..quadraticBezierTo(-8, -4, -10, -1.6),
          2,
          skin)
      ..limb(
          Path()
            ..moveTo(-1.8, -4)
            ..lineTo(-2, 0),
          2.1,
          skin)
      ..limb(
          Path()
            ..moveTo(2, -4)
            ..lineTo(2.2, 0),
          2.1,
          skin)
      ..oval(const Offset(0, -6.4), 4, 5, skin)
      ..box(const Rect.fromLTWH(-3, -16.6, 10, 7), 2.6, skin)
      ..limb(
          Path()
            ..moveTo(3, -7.4)
            ..lineTo(5.4, -6.4 + m.wave(6, 0, .6)),
          1,
          skin);
    m
      ..dot(1.6, -14.2, .7, AppColors.ink)
      ..curve(const [2, -11.2, 4.4, -10.8, 7, -11.8], width: .6)
      ..patch(.4, -5.4, 2, 3, const Color(0xFFFFC2A8));
  });
  m
    ..butterfly(50, 66, AppColors.yellow)
    ..cloud(m.across(54, .8), 77, .85);
}

// ── Lòng biển sâu ───────────────────────────────────────────────────────────
void _oceanGround(_Map m) {
  m.fill(const Color(0xFF58BFE3));
  for (final (top, color) in const [
    (34.0, Color(0xFF3FA7D6)),
    (76.0, Color(0xFF2F8CC4)),
    (118.0, Color(0xFF2773AD)),
  ]) {
    final path = Path()..moveTo(0, mapArtSize.height);
    for (var i = 0; i <= 20; i++) {
      path.lineTo(i * 5.0, top + math.sin(i * .9 + top) * 2.4);
    }
    m.ink.path(
        path
          ..lineTo(100, mapArtSize.height)
          ..close(),
        color,
        outline: false);
  }
  // Ledges of sand that hold the reef.
  void ledge(double x, double y, double rx, double ry) =>
      m.ink.oval(Offset(x, y), rx, ry, const Color(0xFFF3DDA6));
  ledge(98, 74, 20, 7);
  ledge(2, 98, 32, 8);
  ledge(100, 117, 20, 6);
  ledge(8, 169, 40, 13);
  ledge(94, 171, 38, 9);
  void coral(double x, double y, double s, Color color) => m.at(x, y, s, () {
        for (final p in const [
          [0.0, 0.0, 0.0, -5.0, 0.0, -10.0],
          [0.0, -4.0, -4.0, -5.0, -4.4, -9.0],
          [0.0, -5.6, 4.0, -6.4, 4.4, -10.6],
          [-3.6, -6.0, -6.6, -6.6, -7.0, -9.0],
        ]) {
          m.ink.line(
              Path()
                ..moveTo(p[0], p[1])
                ..quadraticBezierTo(p[2], p[3], p[4], p[5]),
              width: 3.2);
        }
        for (final p in const [
          [0.0, 0.0, 0.0, -5.0, 0.0, -10.0],
          [0.0, -4.0, -4.0, -5.0, -4.4, -9.0],
          [0.0, -5.6, 4.0, -6.4, 4.4, -10.6],
          [-3.6, -6.0, -6.6, -6.6, -7.0, -9.0],
        ]) {
          m.curve(p, width: 1.9, color: color);
        }
      });
  coral(92, 70, 1, AppColors.coral);
  coral(11, 94, 1.1, const Color(0xFFF58FB4));
  coral(94, 113, .9, const Color(0xFFFFB84D));
  coral(70, 168, .8, AppColors.lavender);
  for (final (x, y, r, color) in const [
    (24.0, 93.0, 3.4, Color(0xFFFFB84D)),
    (85.0, 114.0, 2.6, AppColors.pink),
    (34.0, 160.0, 3.6, AppColors.coral),
  ]) {
    m.ink.path(
        Path()
          ..addArc(Rect.fromCircle(center: Offset(x, y), radius: r), math.pi,
              math.pi)
          ..close(),
        color);
    m.curve([x - r * .5, y - r * .3, x, y - r * .9, x + r * .5, y - r * .3],
        width: .4);
  }
  // Sunken chest and an anchor.
  m.at(88, 165, 1, () {
    m.ink
      ..box(
          const Rect.fromLTWH(-5.4, -5, 10.8, 5.4), .5, const Color(0xFFB0713C))
      ..oval(const Offset(0, -5.4), 4.4, 1.7, AppColors.yellow);
    m.poly(const [(-5.4, -6), (-7, -11), (3.6, -12.4), (5.4, -6)],
        const Color(0xFFC9864A));
    m.ink.box(const Rect.fromLTWH(-1.2, -4, 2.4, 2.4), .4, AppColors.yellow);
  });
  m.at(12, 160, 1, () {
    m.ink
      ..limb(
          Path()
            ..moveTo(0, -10)
            ..lineTo(0, 0),
          1.2,
          const Color(0xFFB9BDC4))
      ..limb(
          Path()
            ..moveTo(-4.4, -3)
            ..quadraticBezierTo(0, 2.4, 4.4, -3),
          1.2,
          const Color(0xFFB9BDC4))
      ..limb(
          Path()
            ..moveTo(-2.6, -7.6)
            ..lineTo(2.6, -7.6),
          1,
          const Color(0xFFB9BDC4))
      ..oval(const Offset(0, -11.4), 1.4, 1.4, const Color(0xFF2773AD));
  }, turn: .25);
}

void _oceanLife(_Map m) {
  for (final (i, x) in const [12.0, 46.0, 82.0].indexed) {
    final s = m.wave(.4, i * 2.0, 4);
    final ray = Path()
      ..moveTo(x + s, 0)
      ..lineTo(x + 8 + s, 0)
      ..lineTo(x + 20 + s * 2, 66)
      ..lineTo(x + 2 + s * 2, 66)
      ..close();
    m.canvas
        .drawPath(ray, Paint()..color = Colors.white.withValues(alpha: .13));
  }
  // Seaweed.
  for (final (i, (x, y, h)) in const [
    (99.0, 71.0, 13.0),
    (4.0, 94.0, 14.0),
    (31.0, 95.0, 9.0),
    (78.0, 166.0, 12.0),
    (26.0, 162.0, 13.0),
    (3.0, 160.0, 17.0),
  ].indexed) {
    final bend = m.wave(1.1, i * 1.3, 2.4);
    m.ink.limb(
        Path()
          ..moveTo(x, y)
          ..cubicTo(x - 3, y - h * .35, x + 3, y - h * .65, x + bend, y - h),
        1.4,
        const Color(0xFF52B788));
  }
  // Yellow submarine.
  m.at(19 + m.wave(.3, 0, 5), 30 + m.wave(.7, 0, 2.4), 1.2, () {
    final spin = m.wave(12).abs();
    m.ink
      ..oval(Offset(-10.4, -1.8 * spin), .9, 1.9 * spin + .2, AppColors.coral,
          width: .5)
      ..oval(Offset(-10.4, 1.8 * spin), .9, 1.9 * spin + .2, AppColors.coral,
          width: .5)
      ..limb(
          Path()
            ..moveTo(1, -6)
            ..lineTo(1, -10.4)
            ..lineTo(4, -10.4),
          1.1,
          AppColors.coral)
      ..box(const Rect.fromLTWH(-3, -7.4, 6.4, 4), 1.2, AppColors.duoOrange)
      ..box(const Rect.fromLTWH(-9.4, -4.6, 19, 9.2), 4.6, AppColors.yellow);
    for (final x in const [-4.6, 0.0, 4.6]) {
      m.ink.oval(Offset(x, -.4), 1.6, 1.6, const Color(0xFFCDEBFF));
    }
  }, turn: m.wave(.7, 1, .05));
  // Jellyfish pulse.
  for (final (x, y, s, color, phase) in const [
    (87.0, 17.0, 1.1, Color(0xFFF7A4C0), 0.0),
    (94.0, 57.0, .7, AppColors.lavender, 1.7),
    (56.0, 107.0, .6, Color(0xFFF7A4C0), 3.0),
  ]) {
    final beat = m.wave(1.8, phase);
    m.at(x, y - beat * 1.6, s, () {
      for (var i = 0; i < 4; i++) {
        final tx = -3.6 + i * 2.4;
        m.curve([
          tx,
          0,
          tx + m.wave(2, i + phase, 1.8),
          4,
          tx + m.wave(2, i + 1 + phase, 1.8),
          8
        ], width: .9, color: color);
      }
      m.ink.path(
          Path()
            ..moveTo(-5.6 - beat * .5, .6)
            ..quadraticBezierTo(-5.4, -8, 0, -8)
            ..quadraticBezierTo(5.4, -8, 5.6 + beat * .5, .6)
            ..quadraticBezierTo(0, 2, -5.6 - beat * .5, .6)
            ..close(),
          color);
      m.eyes(0, -2.4, 1.6, .5);
    });
  }
  // Fish in schools, and one manta ray underneath.
  void fish(double x, double y, double s, Color color, {bool left = false}) =>
      m.at(x, y, s, () {
        final tail = m.wave(9, x, .7);
        m
          ..poly([(-2.6, 0), (-5.4, -2.2 + tail), (-5.4, 2.2 + tail)], color)
          ..ink.oval(Offset.zero, 3.4, 2.3, color)
          ..curve(const [-.4, -2, .4, 0, -.4, 2],
              width: .8, color: Colors.white)
          ..dot(1.7, -.5, .45, AppColors.ink);
      }, flip: left);
  final a = m.across(21, .1);
  for (final (dx, dy) in const [
    (0.0, 0.0),
    (-8.0, -2.6),
    (-8.0, 3.0),
    (-16.0, .4)
  ]) {
    fish(a + dx, 73 + dy + m.wave(1.4, dx, .8), .8, AppColors.duoOrange);
  }
  final b = 100 - m.across(27, .4);
  for (final (dx, dy) in const [(0.0, 0.0), (8.0, 2.8), (9.0, -2.4)]) {
    fish(b + dx, 139 + dy + m.wave(1.2, dx, .8), .9, AppColors.yellow,
        left: true);
  }
  final wing = m.wave(1.6, 0, 2);
  m.at(m.across(38, .75), 146, 1, () {
    m.ink.path(
        Path()
          ..moveTo(6, 0)
          ..quadraticBezierTo(2, -3, -1, -8 - wing)
          ..quadraticBezierTo(-4, -2, -6, 0)
          ..quadraticBezierTo(-4, 2, -1, 8 + wing)
          ..quadraticBezierTo(2, 3, 6, 0)
          ..close(),
        const Color(0xFF5B6FB5));
    m
      ..curve(const [-6, 0, -9, 1, -12, 0], width: .9)
      ..dot(3.4, -1, .4, Colors.white)
      ..dot(3.4, 1, .4, Colors.white);
  });
  for (var i = 0; i < 18; i++) {
    final t = m.loop(9 + i % 4 * 2.0, i * .317 % 1);
    m.canvas.drawCircle(
        Offset((i * 43.0 % 96) + 2 + math.sin(t * 12 + i) * 1.4, 172 - t * 176),
        .6 + i % 3 * .45,
        Paint()
          ..color = Colors.white.withValues(alpha: .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5);
  }
}

// ── Đêm hội hoa đăng ────────────────────────────────────────────────────────
void _lanternGround(_Map m) {
  m.fill(const Color(0xFF34306B));
  for (final (x, y, rx, ry) in const [
    (14.0, 42.0, 34.0, 13.0),
    (94.0, 68.0, 26.0, 11.0),
    (10.0, 97.0, 32.0, 12.0),
    (92.0, 114.0, 26.0, 9.0),
    (88.0, 166.0, 30.0, 12.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFF433E84));
  }
  m.ink
    ..oval(const Offset(85, 14), 11.6, 11.6, const Color(0xFF4F4A93),
        outline: false)
    ..oval(const Offset(85, 14), 8, 8, const Color(0xFFFFF0B8));
  m
    ..patch(82.4, 12, 1.6, 1.3, const Color(0xFFF1D98C))
    ..patch(87.6, 16.6, 2, 1.5, const Color(0xFFF1D98C));
  // Old-town houses with tiled roofs.
  void shop(double x, double y, double s, Color wall) => m.at(x, y, s, () {
        m.ink
          ..box(const Rect.fromLTWH(-6, -14, 12, 14), .3, wall)
          ..box(const Rect.fromLTWH(-4.6, -5.4, 3.6, 5.4), .3,
              const Color(0xFF7A4A24))
          ..box(const Rect.fromLTWH(.8, -5.4, 3.8, 3.4), .3,
              const Color(0xFFFFE9A6))
          ..box(const Rect.fromLTWH(-4.4, -12.6, 3, 3.2), .3,
              const Color(0xFFFFE9A6))
          ..box(const Rect.fromLTWH(1.4, -12.6, 3, 3.2), .3,
              const Color(0xFFFFE9A6));
        m
          ..poly(const [(-8, -6), (-6.4, -8.6), (6.4, -8.6), (8, -6)],
              const Color(0xFFB4553F))
          ..poly(const [(-8, -13.4), (-5, -18), (5, -18), (8, -13.4)],
              const Color(0xFFB4553F));
      });
  shop(11, 44, 1.1, const Color(0xFFF7C35F));
  shop(28, 46, .95, const Color(0xFFF0A35B));
  shop(8, 95, 1, const Color(0xFFF7C35F));
  shop(93, 72, .85, const Color(0xFFF0A35B));
  // The river of lights and the covered bridge.
  m.ink
    ..oval(const Offset(17, 151), 22, 13.4, const Color(0xFF5A8FD0))
    ..limb(
        Path()
          ..moveTo(80, 116)
          ..quadraticBezierTo(90, 107, 101, 115),
        2.6,
        const Color(0xFFC9694F));
  for (final x in const [85.0, 90.6, 96.4]) {
    m.ink.line(
        Path()
          ..moveTo(x, 111.6)
          ..lineTo(x, 104.6),
        width: .9);
  }
  m.poly(const [(81, 105), (84, 101), (98, 101), (101, 105)],
      const Color(0xFFB4553F));
  m
    ..tree(92, 164, 1.1, const Color(0xFF4C8C74))
    ..tree(77, 168, .85, const Color(0xFF4C8C74))
    ..bush(33, 95, .7, const Color(0xFF4C8C74))
    ..bush(6, 127, .8, const Color(0xFF4C8C74));
}

void _lanternLife(_Map m) {
  for (var i = 0; i < 22; i++) {
    final x = i * 41.0 % 100;
    final y = i * 23.0 % 168;
    m.dot(x, y, .3 + m.wave(2, i * 1.7).abs() * .35, const Color(0xFFFFF3C4));
  }
  // Strings of silk lanterns sway above the streets.
  void garland(Offset from, Offset to, double sag, double phase) {
    final mid = Offset.lerp(from, to, .5)! + Offset(m.wave(.9, phase, 1), sag);
    m.curve([from.dx, from.dy, mid.dx, mid.dy, to.dx, to.dy],
        width: .5, color: const Color(0xFFFFE9A6));
    for (var i = 1; i <= 4; i++) {
      final t = i / 5;
      final p =
          from * ((1 - t) * (1 - t)) + mid * (2 * t * (1 - t)) + to * (t * t);
      m.at(p.dx, p.dy, 1, () {
        const colors = [
          AppColors.coral,
          AppColors.yellow,
          AppColors.mint,
          AppColors.pink
        ];
        m.ink.oval(const Offset(0, 2.6), 1.9, 2.1, colors[i % 4], width: .5);
        m.curve(const [0, 4.6, 0, 5.4, 0, 6.2],
            width: .5, color: colors[i % 4]);
      }, turn: m.wave(1.4, phase + i, .16));
    }
  }

  garland(const Offset(-2, 14), const Offset(41, 9), 9, 0);
  garland(const Offset(48, 66), const Offset(101, 56), 7, 2);
  garland(const Offset(-2, 74), const Offset(24, 80), 5, 1);
  // Sky lanterns rise slowly.
  for (var i = 0; i < 8; i++) {
    final t = m.loop(24, i * .37 % 1);
    m.at((i * 27.0 + 8) % 100 + math.sin(t * 9 + i) * 3, 176 - t * 190,
        .55 + i % 3 * .18, () {
      m.dot(0, -3, 7, const Color(0xFFFFB84D).withValues(alpha: .18));
      m.ink.path(
          Path()
            ..moveTo(-3, 1)
            ..quadraticBezierTo(-5, -8, 0, -8)
            ..quadraticBezierTo(5, -8, 3, 1)
            ..close(),
          const Color(0xFFFFC06B));
      m.dot(0, -.6, 1 + m.wave(8, i.toDouble(), .25), const Color(0xFFFFF3C4));
    });
  }
  // Paper flowers float past the boat.
  for (var i = 0; i < 5; i++) {
    final a = m.time * .16 + i * 1.257;
    final x = 17 + math.cos(a) * 15.6;
    final y = 151 + math.sin(a) * 8.4;
    m
      ..dot(x, y - 1, 3, const Color(0xFFFFE08A).withValues(alpha: .3))
      ..poly([
        (x - 2.2, y),
        (x - 1.4, y - 2),
        (x, y - .8),
        (x + 1.4, y - 2),
        (x + 2.2, y)
      ], const [AppColors.pink, AppColors.coral, AppColors.yellow][i % 3],
          width: .5)
      ..dot(x, y - 1.8, .5, Colors.white);
  }
  m.at(17 + m.wave(.35, 0, 3), 152 + m.wave(1.3, 0, .4), .95, () {
    m.ink.path(
        Path()
          ..moveTo(-8, -2.4)
          ..quadraticBezierTo(0, 1, 8, -2.4)
          ..quadraticBezierTo(5, 2.4, 0, 2.4)
          ..quadraticBezierTo(-5, 2.4, -8, -2.4)
          ..close(),
        _Map.wood);
    m.ink
      ..box(const Rect.fromLTWH(-1.4, -5.4, 3, 4.6), 1.1, AppColors.lavender)
      ..oval(const Offset(5.4, -5), 1.5, 1.7, AppColors.coral, width: .5);
    m.poly(
        const [(-2.8, -5.4), (.1, -8.8), (3, -5.4)], const Color(0xFFF7E3A8));
  });
  for (var i = 0; i < 9; i++) {
    m.dot(
        i * 13.0 % 96 + 4 + m.wave(.6, i * 1.1, 4),
        20 + i * 17.0 + m.wave(.8, i * 2.0, 3),
        .7,
        const Color(0xFFE8FF8A)
            .withValues(alpha: .3 + m.wave(2.4, i.toDouble()).abs() * .7));
  }
}

// ── Du hành vũ trụ ──────────────────────────────────────────────────────────
void _spaceGround(_Map m) {
  m.fill(const Color(0xFF231F52));
  for (final (x, y, rx, ry, color) in const [
    (20.0, 30.0, 38.0, 22.0, Color(0xFF342C73)),
    (88.0, 72.0, 34.0, 18.0, Color(0xFF2B3A7E)),
    (12.0, 98.0, 34.0, 18.0, Color(0xFF442B72)),
    (86.0, 150.0, 40.0, 24.0, Color(0xFF342C73)),
  ]) {
    m.patch(x, y, rx, ry, color);
  }
  // Ringed giant: the ring passes behind the globe, then in front of it.
  const globe = Offset(17, 30);
  final ring = Rect.fromCenter(center: globe, width: 36, height: 10);
  m.ink.rotated(globe, -.35, () {
    void half(double from) {
      final arc = Path()..addArc(ring, from, math.pi);
      m.ink.limb(arc, 2.4, const Color(0xFFFFE0A6));
    }

    half(math.pi);
    m.ink.oval(globe, 11, 11, const Color(0xFFF59E6C));
    m
      ..curve(const [8.6, 24.6, 17, 26.4, 25.4, 24.6],
          width: 1.4, color: const Color(0xFFE07F4E))
      ..curve(const [11, 21.6, 17, 22.8, 23, 21.6],
          width: 1.2, color: const Color(0xFFFFC79A))
      ..curve(const [10, 37.4, 17, 39.4, 24, 37.4],
          width: 1.4, color: const Color(0xFFE07F4E));
    half(0);
  });
  // Cratered moon with a flag.
  m.ink.oval(const Offset(9, 101), 24, 14, const Color(0xFFD7DBEA));
  for (final (x, y, r) in const [
    (4.0, 93.0, 2.6),
    (15.0, 97.0, 3.4),
    (23.0, 103.0, 2.0)
  ]) {
    m.ink.oval(Offset(x, y), r, r * .55, const Color(0xFFB4BAD0), width: .5);
  }
  m.ink.line(
      Path()
        ..moveTo(12, 90)
        ..lineTo(12, 78),
      width: .9,
      color: Colors.white);
  // A teal world and a little pink one.
  m.ink.oval(const Offset(90, 14), 7.6, 7.6, const Color(0xFF6AD3C1));
  m
    ..patch(87.6, 11.4, 3, 1.8, const Color(0xFF9DF0D8))
    ..patch(92.6, 17, 3, 1.6, const Color(0xFF45B29F))
    ..patch(86, 17.4, 1.5, 1, const Color(0xFF9DF0D8));
  m.ink.oval(const Offset(95, 65), 5, 5, const Color(0xFFF58FB4));
  m
    ..patch(93.6, 63.4, 1.4, 1, const Color(0xFFFFC2DC))
    ..patch(96.6, 67, 1.6, 1, const Color(0xFFD96C97));
  // Space station.
  m.at(84, 162, 1.05, () {
    m.ink
      ..box(const Rect.fromLTWH(-15, -4, 9, 7), .5, const Color(0xFF5C9BE0))
      ..box(const Rect.fromLTWH(6, -4, 9, 7), .5, const Color(0xFF5C9BE0))
      ..limb(
          Path()
            ..moveTo(-6, -.5)
            ..lineTo(6, -.5),
          1,
          const Color(0xFFB9BDC4))
      ..box(const Rect.fromLTWH(-4, -6, 8, 11), 2, const Color(0xFFF1F3FA))
      ..oval(const Offset(0, -1), 2, 2, const Color(0xFF8FE0FF));
    for (final x in const [-12.0, -9.0, 9.0, 12.0]) {
      m.curve([x, -4, x, 0, x, 3], width: .4);
    }
    m.curve(const [-15, -.5, -10, -.5, -6, -.5], width: .4);
    m.curve(const [6, -.5, 10, -.5, 15, -.5], width: .4);
  }, turn: -.2);
}

void _spaceLife(_Map m) {
  for (var i = 0; i < 46; i++) {
    final glow = m.wave(1.6 + i % 3 * .5, i * 1.9).abs();
    final spot = Offset(i * 37.7 % 100, i * 61.3 % 171);
    if (i % 9 == 0) {
      m.ink.path(_star(spot, 1.1 + glow, points: 4, inner: .3),
          const Color(0xFFFFF3C4),
          outline: false);
    } else {
      m.dot(spot.dx, spot.dy, .25 + glow * .3, Colors.white);
    }
  }
  // The flag waves although nobody can say why.
  m.ink.path(
      Path()
        ..moveTo(12, 78)
        ..quadraticBezierTo(15, 76.6 + m.wave(3), 18, 78)
        ..lineTo(18, 82)
        ..quadraticBezierTo(15, 80.8 + m.wave(3), 12, 82)
        ..close(),
      AppColors.coral);
  // Rocket on a long diagonal, trailing fire.
  final t = m.loop(13);
  m.at(-14 + t * 130, 76 - t * 62, 1.1, () {
    final fire = 4 + m.wave(18).abs() * 3;
    m
      ..poly([(-2, 6), (0, 7 + fire), (2, 6)], AppColors.duoOrange, width: .5)
      ..poly([(-1, 6), (0, 6 + fire * .55), (1, 6)], AppColors.yellow,
          width: .3)
      ..poly(const [(-3, 1), (-6, 7), (-2.4, 6)], AppColors.coral)
      ..poly(const [(3, 1), (6, 7), (2.4, 6)], AppColors.coral);
    m.ink
      ..path(
          Path()
            ..moveTo(0, -10)
            ..quadraticBezierTo(5, -4, 3, 6)
            ..lineTo(-3, 6)
            ..quadraticBezierTo(-5, -4, 0, -10)
            ..close(),
          Colors.white)
      ..oval(const Offset(0, -1.6), 1.7, 1.7, const Color(0xFF8FE0FF));
    m.poly(const [(-2.3, -6), (0, -10), (2.3, -6)], AppColors.coral);
  }, turn: 1.12);
  // A flying saucer looks for new words.
  final beam = m.wave(1.3).abs();
  m.at(86 + m.wave(.5, 0, 4), 106 + m.wave(1.1, 0, 1.4), 1, () {
    m.canvas.drawPath(
        Path()
          ..moveTo(-3, 2)
          ..lineTo(3, 2)
          ..lineTo(7, 12)
          ..lineTo(-7, 12)
          ..close(),
        Paint()
          ..color = const Color(0xFFFFF3A8).withValues(alpha: .3 + beam * .35));
    m.ink
      ..oval(const Offset(0, -2.6), 4, 4, const Color(0xFFBFF3E4))
      ..oval(const Offset(0, -2.4), 1.8, 2, const Color(0xFF7FD98C), width: .5)
      ..oval(const Offset(0, .4), 9, 2.8, const Color(0xFFB9A2F0));
    m.eyes(0, -2.8, .8, .4);
    for (var i = 0; i < 4; i++) {
      m.dot(
          -5.4 + i * 3.6,
          .8,
          .6,
          (m.time * 3).floor() % 4 == i
              ? AppColors.yellow
              : AppColors.softWhite);
    }
  });
  // An astronaut drifts on a tether.
  final x = 18 + m.wave(.4, 0, 4);
  final y = 148 + m.wave(.6, 1, 3);
  m.curve([-2, 166, 4, 146, x - 3, y + 2], width: .7, color: Colors.white);
  m.at(x, y, 1.25, () {
    m.ink
      ..box(
          const Rect.fromLTWH(-4.6, -2.4, 9.2, 7), 1.6, const Color(0xFFB9BDC4))
      ..limb(
          Path()
            ..moveTo(-3, 0)
            ..lineTo(-6.4, -2.6 + m.wave(1.6)),
          2,
          Colors.white)
      ..limb(
          Path()
            ..moveTo(3, 0)
            ..lineTo(6.4, -3.4 - m.wave(2.4)),
          2,
          Colors.white)
      ..limb(
          Path()
            ..moveTo(-1.6, 5)
            ..lineTo(-2.4, 8.4),
          2.2,
          Colors.white)
      ..limb(
          Path()
            ..moveTo(1.6, 5)
            ..lineTo(2.8, 8),
          2.2,
          Colors.white)
      ..box(const Rect.fromLTWH(-3.4, -1.6, 6.8, 7.4), 2, Colors.white)
      ..oval(const Offset(0, -5), 4.4, 4.2, Colors.white)
      ..box(
          const Rect.fromLTWH(-2.9, -7, 5.8, 4), 1.9, const Color(0xFF5C9BE0));
    m
      ..curve(const [-1.8, -6, -1, -6.4, 0, -6.2],
          width: .6, color: Colors.white)
      ..dot(-1, 2, .6, AppColors.coral)
      ..dot(1, 2, .6, AppColors.yellow);
  }, turn: m.wave(.5, 2, .3));
  // Now and then, a comet.
  final c = m.loop(7) * 3;
  if (c < 1) {
    final p = Offset(104 - c * 90, 116 + c * 34);
    m.ink
      ..line(
          Path()
            ..moveTo(p.dx, p.dy)
            ..lineTo(p.dx + 12, p.dy - 4.6),
          width: 1.3,
          color: const Color(0xFF8FE0FF))
      ..path(_star(p, 2.4), AppColors.yellow, width: .5);
  }
}

// ── Công viên kỳ diệu ───────────────────────────────────────────────────────
void _parkGround(_Map m) {
  m.fill(const Color(0xFFD2F0C0));
  for (final (x, y, rx, ry) in const [
    (16.0, 42.0, 34.0, 11.0),
    (92.0, 70.0, 26.0, 11.0),
    (12.0, 97.0, 32.0, 11.0),
    (92.0, 114.0, 26.0, 8.0),
    (86.0, 166.0, 30.0, 12.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFB5E19D));
  }
  // Ferris wheel stand; the wheel itself turns in the moving layer.
  m.ink
    ..limb(
        Path()
          ..moveTo(18, 23)
          ..lineTo(9, 45),
        1.4,
        const Color(0xFF6D7BD1))
    ..limb(
        Path()
          ..moveTo(18, 23)
          ..lineTo(27, 45),
        1.4,
        const Color(0xFF6D7BD1))
    ..box(const Rect.fromLTWH(5, 44, 26, 3), 1, const Color(0xFF6D7BD1));
  // Circus tent.
  m.at(86, 26, 1.2, () {
    m.poly(const [(-10, 0), (-9, -7), (9, -7), (10, 0)], Colors.white);
    for (final x in const [-9.0, -1.8, 5.4]) {
      m.poly(
          [(x - .2, 0), (x, -7), (x + 3.6, -7), (x + 3.8, 0)], AppColors.coral,
          width: .5);
    }
    m
      ..poly(const [(-11, -6.6), (0, -16), (11, -6.6)], AppColors.coral)
      ..poly(const [(-4, -6.6), (0, -16), (4, -6.6)], Colors.white)
      ..poly(const [(-2.4, 0), (0, -5.4), (2.4, 0)], const Color(0xFF7A3B3B));
  });
  // Coaster track.
  m.ink.line(_coaster(), width: 2.6);
  m.ink.line(_coaster(), width: 1.3, color: AppColors.blue);
  for (final x in const [58.0, 66.0, 85.0, 94.0]) {
    m.ink.line(
        Path()
          ..moveTo(x, 71)
          ..lineTo(x, 65),
        width: .7);
  }
  // Popcorn cart and a pond for swan boats.
  m.at(90, 114, 1, () {
    m
      ..puff(const [(-3, -9.4, 1.8), (0, -10.4, 2), (3, -9.4, 1.8)],
          const Color(0xFFFFF4C8))
      ..ink.box(const Rect.fromLTWH(-5, -9, 10, 7), .5, AppColors.coral);
    for (final x in const [-3.4, 0.0, 3.4]) {
      m.ink.box(Rect.fromLTWH(x - .7, -8.6, 1.4, 6.2), .1, Colors.white,
          outline: false);
    }
    m.ink
      ..oval(const Offset(-3, -.6), 1.7, 1.7, AppColors.yellow)
      ..oval(const Offset(3, -.6), 1.7, 1.7, AppColors.yellow);
  });
  m.ink.oval(const Offset(18, 151), 19, 12, const Color(0xFF7FD0F0));
  m
    ..tree(97, 96, .8)
    ..tree(4, 128, .9)
    ..tree(94, 163, 1)
    ..tree(76, 168, .8)
    ..flower(48, 88, AppColors.coral)
    ..flower(47, 137, AppColors.lavender)
    ..flower(66, 8, Colors.white);
  // Ticket booth.
  m.at(86, 168, 1, () {
    m.ink
      ..box(const Rect.fromLTWH(-4.4, -9, 8.8, 9), .4, AppColors.yellow)
      ..box(const Rect.fromLTWH(-2.8, -7.4, 5.6, 3.4), .4,
          const Color(0xFFCDEBFF))
      ..path(_star(const Offset(0, -2), 1.3), AppColors.coral, width: .4);
    for (var i = 0; i < 5; i++) {
      m.ink.box(Rect.fromLTWH(-5.5 + i * 2.2, -11.4, 2.2, 3), .8,
          i.isEven ? AppColors.coral : Colors.white,
          width: .5);
    }
  });
}

Path _coaster() => Path()
  ..moveTo(50, 71)
  ..quadraticBezierTo(60, 71, 64, 64)
  ..quadraticBezierTo(68, 57.4, 74, 64)
  ..quadraticBezierTo(80, 71, 86, 62)
  ..quadraticBezierTo(91, 55, 101, 66);

void _parkLife(_Map m) {
  // Wheel.
  const hub = Offset(18, 23);
  m.ink.oval(hub, 14.4, 14.4, Colors.transparent, width: 2.4);
  m.canvas.drawCircle(
      hub,
      14.4,
      Paint()
        ..color = AppColors.softWhite
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1);
  for (var i = 0; i < 8; i++) {
    final a = m.time * .28 + i * math.pi / 4;
    final rim = hub + Offset(math.cos(a), math.sin(a)) * 14.4;
    m.ink.line(
        Path()
          ..moveTo(hub.dx, hub.dy)
          ..lineTo(rim.dx, rim.dy),
        width: .7);
    m.at(rim.dx, rim.dy, 1, () {
      m.ink
        ..box(
            const Rect.fromLTWH(-2.4, .6, 4.8, 3.8),
            1.2,
            const [
              AppColors.coral,
              AppColors.yellow,
              AppColors.blue,
              AppColors.mint
            ][i % 4],
            width: .6)
        ..line(
            Path()
              ..moveTo(-2, .8)
              ..lineTo(0, -.8)
              ..lineTo(2, .8),
            width: .6);
    }, turn: m.wave(1.2, i.toDouble(), .1));
  }
  m.ink.path(_star(hub, 3), AppColors.yellow);
  m.at(86, 6.8, 1.2, () {
    m
      ..curve(const [0, 0, 0, -2, 0, -4], width: .7)
      ..poly([(0, -4), (4, -3 + m.wave(5, 0, .5)), (0, -1.8)], AppColors.blue,
          width: .5);
  });
  // Coaster train.
  final metric = _coaster().computeMetrics().single;
  for (var i = 0; i < 3; i++) {
    final at = metric
        .getTangentForOffset(m.loop(5.6) * (metric.length + 18) - i * 4.6);
    if (at == null ||
        m.loop(5.6) * (metric.length + 18) - i * 4.6 < 0 ||
        m.loop(5.6) * (metric.length + 18) - i * 4.6 > metric.length) {
      continue;
    }
    m.at(at.position.dx, at.position.dy, 1, () {
      m.ink
        ..oval(const Offset(0, -4.2), 1.2, 1.2, const Color(0xFFFFD9B0),
            width: .5)
        ..box(const Rect.fromLTWH(-2, -3.6, 4, 2.8), .8,
            i == 0 ? AppColors.coral : AppColors.yellow,
            width: .6);
    }, turn: -at.angle);
  }
  // Carousel.
  m.at(16, 98, 1.1, () {
    m.ink
      ..box(const Rect.fromLTWH(-10, -2, 20, 2.8), 1, AppColors.lavender)
      ..box(const Rect.fromLTWH(-1, -12, 2, 10), .3, AppColors.yellow);
    for (var i = 0; i < 4; i++) {
      final a = m.time * .7 + i * math.pi / 2;
      final x = math.cos(a) * 7.6;
      final near = math.sin(a);
      final y = -5 + m.wave(2.4, i * 1.6, 1);
      m.ink.line(
          Path()
            ..moveTo(x, -12)
            ..lineTo(x, -2),
          width: .6,
          color: AppColors.duoOrange);
      m.at(x, y, .8 + near * .14, () {
        final coat = const [
          Colors.white,
          AppColors.pink,
          AppColors.mint,
          AppColors.softWhite
        ][i];
        m.ink
          ..oval(Offset.zero, 2.6, 1.5, coat, width: .5)
          ..limb(
              Path()
                ..moveTo(1.6, -.6)
                ..lineTo(2.8, -2.6),
              1.2,
              coat);
      }, flip: near < 0);
    }
    m
      ..poly(const [(-11, -11), (0, -18), (11, -11)], AppColors.coral)
      ..poly(const [(-5, -11), (0, -18), (5, -11)], Colors.white)
      ..dot(0, -18.4, 1, AppColors.yellow);
  });
  // Swan boats.
  for (var i = 0; i < 2; i++) {
    final a = m.time * .25 + i * math.pi;
    m.at(18 + math.cos(a) * 10, 152 + math.sin(a) * 5, .95, () {
      m.ink
        ..limb(
            Path()
              ..moveTo(3, -2)
              ..cubicTo(7, -3, 2.6, -7, 5.4, -9),
            1.5,
            Colors.white)
        ..path(
            Path()
              ..moveTo(-6, -3)
              ..quadraticBezierTo(-3, -5, 0, -2.4)
              ..lineTo(4.6, -2.4)
              ..quadraticBezierTo(4, 2, -1, 2)
              ..quadraticBezierTo(-5, 2, -6, -3)
              ..close(),
            i == 0 ? Colors.white : AppColors.pink);
      m
        ..poly(const [(6, -9.6), (8.2, -8.8), (6, -8)], AppColors.duoOrange,
            width: .4)
        ..dot(5.6, -9.4, .35, AppColors.ink);
    }, flip: math.sin(a) > 0);
  }
  // Balloons slip away towards the top.
  for (var i = 0; i < 7; i++) {
    final t = m.loop(19, i * .29 % 1);
    final x = (i * 33.0 + 12) % 100 + math.sin(t * 8 + i) * 2.6;
    final y = 178 - t * 190;
    m
      ..curve([x, y + 3, x + m.wave(2, i.toDouble()), y + 6, x, y + 9],
          width: .4)
      ..ink.oval(
          Offset(x, y),
          2.5,
          3.1,
          const [
            AppColors.coral,
            AppColors.blue,
            AppColors.yellow,
            AppColors.lavender
          ][i % 4]);
    m.dot(x - .8, y - 1, .5, Colors.white);
  }
}

// ── Vương quốc trên mây ─────────────────────────────────────────────────────
void _skyGround(_Map m) {
  m.fill(const Color(0xFFA9DCFB));
  for (final (top, color) in const [
    (56.0, Color(0xFFBFE3FC)),
    (112.0, Color(0xFFD6ECFD))
  ]) {
    final path = Path()..moveTo(0, mapArtSize.height);
    for (var i = 0; i <= 20; i++) {
      path.lineTo(i * 5.0, top + math.sin(i * .8 + top) * 3);
    }
    m.ink.path(
        path
          ..lineTo(100, mapArtSize.height)
          ..close(),
        color,
        outline: false);
  }
  // Rainbow behind the upper stops.
  for (final (i, color) in const [
    AppColors.coral,
    AppColors.yellow,
    AppColors.mint,
    AppColors.blue,
    AppColors.lavender,
  ].indexed) {
    m.canvas.drawArc(
        Rect.fromCircle(center: const Offset(96, 62), radius: 34 - i * 2.6),
        math.pi,
        math.pi * .6,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.7);
  }
  // Castle on its own cloud.
  m.at(18, 41, 1.05, () {
    const wall = Color(0xFFFFF4DC);
    m.ink
      ..box(const Rect.fromLTWH(-10, -16, 5, 14), .3, wall)
      ..box(const Rect.fromLTWH(5, -16, 5, 14), .3, wall)
      ..box(const Rect.fromLTWH(-6, -11, 12, 9), .3, wall)
      ..box(const Rect.fromLTWH(-2.6, -21, 5.2, 11), .3, wall);
    m
      ..poly(const [(-11, -15.6), (-7.5, -23), (-4, -15.6)],
          const Color(0xFFF58FB4))
      ..poly(
          const [(4, -15.6), (7.5, -23), (11, -15.6)], const Color(0xFFF58FB4))
      ..poly(const [(-3.8, -20.6), (0, -29), (3.8, -20.6)], AppColors.lavender);
    m.ink
      ..path(
          Path()
            ..moveTo(-2, -2)
            ..lineTo(-2, -5)
            ..quadraticBezierTo(0, -8.4, 2, -5)
            ..lineTo(2, -2)
            ..close(),
          const Color(0xFF8A6BB0))
      ..oval(const Offset(0, -15.6), 1.1, 1.4, const Color(0xFF8FD3F7),
          width: .5);
    m.puff(const [
      (-12, 0, 4),
      (-6, -1.4, 4.4),
      (0, -.4, 4.6),
      (6.4, -1.2, 4.4),
      (12.4, 0, 3.8)
    ], Colors.white);
  });
  // Floating island with a waterfall.
  m.at(19, 143, 1.1, () {
    m.poly(const [(-14, 0), (-7, 9), (-1, 16), (6, 9), (14, 0)],
        const Color(0xFFB98A6A));
    m.ink.oval(const Offset(0, 0), 14.4, 4.6, const Color(0xFF8FD67F));
    m.ink.box(const Rect.fromLTWH(6.4, 1, 4, 15), .4, const Color(0xFF7FD0F0),
        width: .6);
    m
      ..tree(-7, 0, .8)
      ..tree(2, -1.4, .95, const Color(0xFFF7A4C0))
      ..flower(-1.4, 3, Colors.white);
  });
  m
    ..cloud(92, 116, 1.2)
    ..cloud(90, 166, 1.7)
    ..cloud(72, 170, 1.1)
    ..cloud(6, 88, 1.2)
    ..cloud(96, 72, 1.2)
    ..cloud(65, 62, 1.05);
  for (final stop in mapStops) {
    m.at(stop.dx, stop.dy + 7, 1, () {
      m.puff(const [(-10, 0, 4.2), (-4, 1.6, 5), (4, 1.6, 5), (10, 0, 4.2)],
          Colors.white);
    });
  }
}

void _skyLife(_Map m) {
  // Flags on the castle.
  for (final (x, y, color) in const [
    (10.1, 16.8, AppColors.yellow),
    (25.9, 16.8, AppColors.yellow),
    (18.0, 10.5, AppColors.coral)
  ]) {
    m
      ..curve([x, y, x, y - 1.6, x, y - 3.4], width: .6)
      ..poly([
        (x, y - 3.4),
        (x + 3.6, y - 2.6 + m.wave(5, x, .5)),
        (x, y - 1.4)
      ], color, width: .4);
  }
  // Hot-air balloons.
  void balloon(double x, double y, double s, Color a, Color b, double phase) =>
      m.at(x + m.wave(.35, phase, 3), y + m.wave(.6, phase, 2), s, () {
        m.ink
          ..line(
              Path()
                ..moveTo(-3, -3)
                ..lineTo(-1.6, 2),
              width: .5)
          ..line(
              Path()
                ..moveTo(3, -3)
                ..lineTo(1.6, 2),
              width: .5)
          ..box(const Rect.fromLTWH(-2, 1.6, 4, 3), .6, _Map.wood);
        final skin = Path()
          ..moveTo(-3, -2.6)
          ..cubicTo(-11, -9, -8, -19, 0, -19)
          ..cubicTo(8, -19, 11, -9, 3, -2.6)
          ..close();
        m.ink.path(skin, a);
        m.ink.path(
            Path()
              ..moveTo(-1.2, -2.6)
              ..cubicTo(-5, -9, -4, -17, 0, -19)
              ..cubicTo(4, -17, 5, -9, 1.2, -2.6)
              ..close(),
            b);
      });
  balloon(20, 94, 1, AppColors.coral, AppColors.yellow, 0);
  balloon(87, 109, .8, AppColors.blue, Colors.white, 2);
  balloon(92, 26, .85, AppColors.lavender, const Color(0xFFFFC2DC), 4);
  balloon(84, 158, .9, AppColors.mint, AppColors.yellow, 1);
  // Falling water.
  for (var i = 0; i < 4; i++) {
    final t = m.loop(1.5, i / 4);
    m.curve([
      27.4 + i % 2 * 1.6,
      145 + t * 13,
      27.4 + i % 2 * 1.6,
      146 + t * 13,
      27.4 + i % 2 * 1.6,
      147.4 + t * 13
    ], width: .6, color: Colors.white);
  }
  // A paper plane loops across, birds keep it company.
  final t = m.loop(15, .3);
  final plane = Offset(-10 + t * 120, 68 + math.sin(t * math.pi * 4) * 7);
  m.at(plane.dx, plane.dy, 1, () {
    m
      ..poly(const [(6, -1), (-6, -5), (-2.6, .6)], Colors.white)
      ..poly(const [(6, -1), (-2.6, .6), (-3.6, 4.4)], const Color(0xFFDDEBFA));
  }, turn: math.cos(t * math.pi * 4) * .5);
  final flock = m.across(23, .75);
  for (final (dx, dy) in const [(0.0, 0.0), (-5.0, 2.4), (-5.0, -2.4)]) {
    m.bird(flock + dx, 137 + dy, .9);
  }
  for (var i = 0; i < 12; i++) {
    final glow = m.wave(1.8, i * 1.4).abs();
    m.ink.path(
        _star(Offset(i * 29.0 % 98 + 1, 6 + i * 14.0), .6 + glow * 1.1,
            points: 4, inner: .3),
        const Color(0xFFFFF3A8),
        outline: false);
  }
  m
    ..cloud(m.across(46, .3), 6, .9)
    ..cloud(m.across(58, .8), 124, 1);
}
