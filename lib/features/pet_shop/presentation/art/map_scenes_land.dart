part of 'map_art.dart';

// ── Rừng xanh ───────────────────────────────────────────────────────────────
void _forestGround(_Map m) {
  m.fill(const Color(0xFFD3EDB0));
  for (final (x, y, rx, ry) in const [
    (16.0, 26.0, 30.0, 17.0),
    (92.0, 66.0, 26.0, 14.0),
    (10.0, 92.0, 26.0, 13.0),
    (90.0, 112.0, 24.0, 11.0),
    (84.0, 164.0, 32.0, 15.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFBCE394));
  }
  // The duck pond.
  m.ink
    ..oval(const Offset(19, 149), 18.5, 11.5, const Color(0xFFF6E0AE))
    ..oval(const Offset(19, 148.4), 15.6, 9, const Color(0xFF7FD0F0));
  for (final (x, y) in const [(9.0, 145.0), (29.0, 151.0), (12.0, 153.0)]) {
    m.ink.oval(Offset(x, y), 2, 1.1, _Map.leaf, width: .5);
  }
  m
    ..pine(8, 24, 1.05)
    ..pine(30, 21, .8, color: const Color(0xFF6BC07A))
    ..pine(19, 30, 1.25)
    ..pine(6, 40, .9, color: const Color(0xFF6BC07A))
    ..house(84, 24, 1.15, wall: const Color(0xFFFFE7BE), roof: AppColors.coral)
    ..pine(97, 27, .8)
    ..pine(94, 73, 1.05)
    ..tree(84, 69, .8)
    ..pine(6, 94, 1.1)
    ..tree(16, 92, .95)
    ..bush(29, 90, .8)
    ..tree(92, 113, .95)
    ..bush(82, 113, .7)
    ..pine(80, 166, 1.1)
    ..pine(94, 160, 1.3, color: const Color(0xFF6BC07A))
    ..tree(7, 128, .85)
    ..bush(33, 135, .75)
    ..rock(35, 158, .8);
  // Signpost.
  m.at(20, 45, 1, () {
    m.ink
      ..box(const Rect.fromLTWH(-.8, -7, 1.6, 7), .3, _Map.wood)
      ..box(const Rect.fromLTWH(-6, -10, 12, 5), 1, const Color(0xFFE0A877))
      ..path(_star(const Offset(0, -7.5), 1.7), AppColors.yellow, width: .4);
  });
  // Mushrooms.
  for (final (x, y, s) in const [
    (90.0, 98.0, 1.0),
    (94.5, 99.0, .7),
    (25.0, 75.0, .7)
  ]) {
    m.at(x, y, s, () {
      m.ink
        ..box(const Rect.fromLTWH(-1.1, -3, 2.2, 3), .8, AppColors.cream)
        ..path(
            Path()
              ..moveTo(-3.4, -2.6)
              ..quadraticBezierTo(0, -8, 3.4, -2.6)
              ..close(),
            AppColors.coral);
      m
        ..dot(-1, -4, .5, Colors.white)
        ..dot(1.1, -3.7, .45, Colors.white);
    });
  }
  for (final (i, (x, y)) in const [
    (38.0, 40.0),
    (12.0, 57.0),
    (60.0, 65.0),
    (48.0, 88.0),
    (12.0, 108.0),
    (58.0, 110.0),
    (46.0, 134.0),
    (68.0, 168.0),
    (97.0, 46.0),
    (66.0, 8.0),
  ].indexed) {
    m.flower(
        x, y, const [Colors.white, AppColors.coral, AppColors.lavender][i % 3]);
  }
}

void _forestLife(_Map m) {
  m.smoke(88.9, 8);
  // Two ducks keep circling the pond.
  for (final (i, color)
      in const [AppColors.softWhite, AppColors.yellow].indexed) {
    final a = m.time * .35 + i * math.pi;
    m.at(19 + math.cos(a) * 9, 149 + math.sin(a) * 4, .95, () {
      m.curve(const [-4, 1.2, 0, 2.2, 4, 1.2], color: Colors.white);
      m.ink
        ..path(
            Path()
              ..moveTo(-3.4, -1.4)
              ..quadraticBezierTo(-1, 2.4, 2.4, .4)
              ..quadraticBezierTo(3, -1.4, 1, -1.6)
              ..quadraticBezierTo(-1, -.4, -3.4, -1.4)
              ..close(),
            color)
        ..oval(const Offset(2, -2.6), 1.6, 1.5, color);
      m
        ..poly(const [(3.4, -2.8), (5, -2.2), (3.4, -1.8)], AppColors.duoOrange,
            width: .4)
        ..dot(2.4, -3, .35, AppColors.ink);
    }, flip: math.sin(a) > 0);
  }
  m
    ..butterfly(40, 46, AppColors.lavender)
    ..butterfly(88, 88, AppColors.yellow)
    ..butterfly(52, 138, AppColors.pink);
  final flock = m.across(26, .2);
  for (final (dx, dy) in const [(0.0, 0.0), (-5.0, 2.4), (-5.0, -2.4)]) {
    m.bird(flock + dx, 70 + dy + m.wave(.6, 0, 2), .8);
  }
  m
    ..cloud(m.across(48, .1), 6, 1.1)
    ..cloud(m.across(60, .62), 78, .85)
    ..cloud(m.across(54, .35), 121, 1);
}

// ── Sa mạc cổ đại ───────────────────────────────────────────────────────────
void _desertGround(_Map m) {
  m.fill(const Color(0xFFFBDD96));
  for (final (x, y, rx, ry) in const [
    (20.0, 46.0, 42.0, 13.0),
    (86.0, 72.0, 34.0, 11.0),
    (12.0, 100.0, 34.0, 11.0),
    (88.0, 118.0, 30.0, 9.0),
    (80.0, 168.0, 36.0, 13.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFF6CB74));
  }
  m.ink
    ..oval(const Offset(86, 13), 9.6, 9.6, const Color(0xFFFFE9A6),
        outline: false)
    ..oval(const Offset(86, 13), 6.6, 6.6, AppColors.yellow);
  void pyramid(double x, double y, double s) => m.at(x, y, s, () {
        m
          ..poly(const [(-13, 0), (0, -19), (13, 0)], const Color(0xFFF2B45A))
          ..poly(const [(0, -19), (13, 0), (4, 0)], const Color(0xFFD9933F));
        for (final row in const [-4.6, -9.0, -13.4]) {
          m.curve([-13 - row * .68, row, -6, row + .3, 2.4 + row * .1, row],
              width: .4);
        }
        m.ink.box(const Rect.fromLTWH(-3.6, -3.6, 3, 3.6), .3,
            const Color(0xFF7A4A24));
      });
  pyramid(29, 38, .8);
  pyramid(15, 46, 1.05);
  void cactus(double x, double y, double s) => m.at(x, y, s, () {
        const green = Color(0xFF58AE66);
        m.ink
          ..limb(
              Path()
                ..moveTo(-3.6, -7)
                ..lineTo(-3.6, -4.6)
                ..lineTo(0, -4),
              1.7,
              green)
          ..limb(
              Path()
                ..moveTo(3.6, -9)
                ..lineTo(3.6, -6)
                ..lineTo(0, -5.4),
              1.7,
              green)
          ..limb(
              Path()
                ..moveTo(0, -.4)
                ..lineTo(0, -11),
              2.8,
              green);
        m.dot(0, -12.4, 1, AppColors.pink);
      });
  cactus(95, 62, 1);
  cactus(86, 70, .7);
  cactus(10, 80, .8);
  cactus(94, 112, .9);
  cactus(48, 141, .7);
  // Oasis.
  m.ink
    ..oval(const Offset(19, 149), 18, 10.5, const Color(0xFFA8D67C))
    ..oval(const Offset(19, 149.5), 13, 6.6, const Color(0xFF6CCBEA));
  m
    ..palm(6, 148, 1)
    ..palm(33, 146, .85)
    ..bush(9, 160, .6)
    ..bush(30, 160, .5);
  // A ruin half buried in the sand.
  for (final (x, h) in const [(74.0, 9.0), (83.0, 13.0), (92.0, 6.0)]) {
    m.ink
      ..box(
          Rect.fromLTWH(x - 1.8, 166 - h, 3.6, h), .3, const Color(0xFFFFF0C8))
      ..box(Rect.fromLTWH(x - 2.8, 164.6 - h, 5.6, 2), .4,
          const Color(0xFFFFE3A0))
      ..box(Rect.fromLTWH(x - 2.8, 165, 5.6, 2), .4, const Color(0xFFFFE3A0));
  }
  m
    ..rock(54, 110, .8, const Color(0xFFE0A860))
    ..rock(60, 64, .7, const Color(0xFFE0A860))
    ..rock(66, 9, .6, const Color(0xFFE0A860));
  m.curve(const [40, 88, 45, 86, 50, 88],
      width: .5, color: const Color(0xFFD9A24E));
  m.curve(const [70, 108, 76, 106, 82, 108],
      width: .5, color: const Color(0xFFD9A24E));
}

void _desertLife(_Map m) {
  for (var i = 0; i < 8; i++) {
    m.ink.rotated(
        const Offset(86, 13),
        m.time * .15 + i * math.pi / 4,
        () => m.curve(const [86, 2, 86, 1, 86, -.4],
            width: 1, color: AppColors.duoOrange));
  }
  // The caravan crosses between two stops.
  final x = m.across(46, .28);
  for (final (i, dx) in const [0.0, -14.0].indexed) {
    final step = m.wave(4, i * 1.5);
    m.at(x + dx, 95, i == 0 ? 1 : .8, () {
      const fur = Color(0xFFD99A5B);
      for (final (leg, phase) in const [
        (-3.0, 1.0),
        (-1.4, -1.0),
        (2.0, 1.0),
        (3.4, -1.0)
      ]) {
        m.ink.limb(
            Path()
              ..moveTo(leg, -4)
              ..lineTo(leg + step * phase * .9, 0),
            .9,
            fur);
      }
      m.ink
        ..limb(
            Path()
              ..moveTo(4, -5.4)
              ..quadraticBezierTo(7.4, -4, 7, -9),
            1.5,
            fur)
        ..path(
            Path()
              ..moveTo(-5, -4)
              ..quadraticBezierTo(-5, -7.4, -2.8, -7.6)
              ..quadraticBezierTo(-1.6, -10.8, -.2, -7.8)
              ..quadraticBezierTo(1.4, -10.8, 2.6, -7.6)
              ..quadraticBezierTo(5.4, -7, 5, -4)
              ..close(),
            fur)
        ..oval(Offset(8, -9.6 + step * .2), 2, 1.3, fur)
        ..box(const Rect.fromLTWH(-1.6, -8, 3.4, 3.4), .6, AppColors.coral);
      m.dot(8.2, -10, .35, AppColors.ink);
    });
  }
  // Tumbleweed.
  final roll = m.across(13, .5);
  m.at(roll, 73.6 - m.wave(3).abs() * 2.4, 1, () {
    m.ink.oval(Offset.zero, 2.6, 2.6, const Color(0xFFD9A860), width: .5);
    m
      ..curve(const [-2, -1, 0, 1.6, 2, -1], width: .5)
      ..curve(const [-1.4, 1.6, 0, -2, 1.4, 1.6], width: .5);
  }, turn: m.time * 4);
  for (var i = 0; i < 9; i++) {
    final t = m.loop(9, i / 9);
    m.dot(t * 110 - 5, 24 + i * 17 + math.sin(t * 8 + i) * 2, .45,
        const Color(0xFFE3A54A));
  }
  m.cloud(m.across(64, .4), 7, .8);
}

// ── Quần đảo kho báu ────────────────────────────────────────────────────────
void _islandGround(_Map m) {
  m.fill(const Color(0xFF7AD3EE));
  for (final (x, y, rx, ry) in const [
    (18.0, 30.0, 28.0, 14.0),
    (92.0, 66.0, 20.0, 12.0),
    (14.0, 94.0, 24.0, 12.0),
    (90.0, 110.0, 20.0, 9.0),
    (14.0, 150.0, 24.0, 16.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFF5CC3E6));
  }
  for (final (i, stop) in mapStops.indexed) {
    final wide = i.isEven ? 17.0 : 16.0;
    m.patch(stop.dx, stop.dy + 7, wide + 3.4, 12.6, const Color(0xFFB5ECF7));
    m.ink.oval(stop + const Offset(0, 6.4), wide, 10, const Color(0xFFFFE6A8));
    m.patch(
        stop.dx - 2, stop.dy + 3.4, wide * .62, 5.4, const Color(0xFFA9DC8C));
  }
  m
    ..palm(39, 20, .75)
    ..palm(89, 44, .85)
    ..palm(20, 63, .8)
    ..palm(84, 87, .75)
    ..palm(20, 112, .85)
    ..palm(87, 131, .75)
    ..rock(44, 65, .6)
    ..rock(61, 89, .6);
  // Lighthouse.
  m.at(88, 23, 1.05, () {
    m.ink.oval(const Offset(0, 0), 8, 2.8, const Color(0xFFB9BDC4));
    m
      ..poly(const [(-3.4, -.6), (-2.2, -13), (2.2, -13), (3.4, -.6)],
          Colors.white)
      ..poly(const [(-3, -4.2), (-2.7, -7.6), (2.7, -7.6), (3, -4.2)],
          AppColors.coral)
      ..poly(const [(-2.4, -10.6), (-2.2, -13), (2.2, -13), (2.4, -10.6)],
          AppColors.coral);
    m.ink.box(const Rect.fromLTWH(-2, -16.4, 4, 3.4), .4, AppColors.yellow);
    m.poly(const [(-2.8, -16.2), (0, -19), (2.8, -16.2)], AppColors.coral);
  });
  // The treasure and the cross that marks it.
  m.at(84, 163, 1.1, () {
    m.ink.oval(const Offset(0, .6), 13, 4.6, const Color(0xFFFFE6A8));
    m.ink
      ..box(const Rect.fromLTWH(-5, -5, 10, 5.4), .5, const Color(0xFFB0713C))
      ..path(
          Path()
            ..moveTo(-5, -5)
            ..quadraticBezierTo(-5, -9.4, 0, -9.4)
            ..quadraticBezierTo(5, -9.4, 5, -5)
            ..close(),
          const Color(0xFFC9864A))
      ..box(const Rect.fromLTWH(-1.3, -6.2, 2.6, 3), .4, AppColors.yellow);
    m
      ..curve(const [7.4, -2.6, 8.6, -1.4, 9.8, -.2],
          width: 1.1, color: AppColors.coral)
      ..curve(const [9.8, -2.6, 8.6, -1.4, 7.4, -.2],
          width: 1.1, color: AppColors.coral);
  });
}

void _islandLife(_Map m) {
  for (var i = 0; i < 16; i++) {
    final x = (i * 37.0) % 100;
    final y = 6 + i * 10.4;
    final s = m.wave(1.3, i.toDouble(), 1.6);
    m.curve([x - 3 + s, y, x - 1.5 + s, y - 1.5, x + s, y],
        width: .6, color: Colors.white);
    m.curve([x + s, y, x + 1.5 + s, y - 1.5, x + 3 + s, y],
        width: .6, color: Colors.white);
  }
  // Pirate ship.
  m.at(18 + m.wave(.22, 0, 7), 42 + m.wave(1.6, 0, .6), 1.15, () {
    m.ink
      ..line(
          Path()
            ..moveTo(0, -3)
            ..lineTo(0, -19),
          width: 1.1)
      ..path(
          Path()
            ..moveTo(-7, -16.4)
            ..quadraticBezierTo(1, -12, -7, -6)
            ..lineTo(5.4, -6)
            ..quadraticBezierTo(11, -11, 5.4, -16.4)
            ..close(),
          AppColors.softWhite);
    m
      ..dot(1.2, -11.6, 2, AppColors.ink)
      ..dot(.5, -11.8, .5, Colors.white)
      ..dot(1.9, -11.8, .5, Colors.white)
      ..poly([
        (0, -19),
        (5.6, -18 + m.wave(5, 0, .6)),
        (0, -16.8)
      ], AppColors.coral, width: .5);
    m.ink.path(
        Path()
          ..moveTo(-10, -4)
          ..lineTo(10.6, -4)
          ..quadraticBezierTo(9, 2.6, 5, 2.6)
          ..lineTo(-6, 2.6)
          ..quadraticBezierTo(-9.4, 2, -10, -4)
          ..close(),
        _Map.wood);
    for (final x in const [-5.0, -1.0, 3.0]) {
      m.dot(x, -1, .8, AppColors.yellow);
    }
    m.curve(const [-11, 3.4, 0, 5.4, 11, 3.4], width: .9, color: Colors.white);
  }, turn: m.wave(1.2, 0, .05));
  // Whale with a spout.
  final breath = m.loop(4.4);
  m.at(13, 90 + m.wave(1, 0, .7), 1.15, () {
    m.ink.path(
        Path()
          ..moveTo(-8, 0)
          ..quadraticBezierTo(-8, -7.4, 0, -7)
          ..quadraticBezierTo(5.4, -6.4, 7, -3)
          ..lineTo(9.4, -6.4)
          ..quadraticBezierTo(11.6, -5, 9.6, -1.6)
          ..quadraticBezierTo(7.6, 1.6, 3, 1.4)
          ..lineTo(-4, 1.4)
          ..quadraticBezierTo(-7.6, 1.4, -8, 0)
          ..close(),
        const Color(0xFF4F83C9));
    m
      ..patch(-3.4, .2, 3.6, 1, const Color(0xFFDDF0FF))
      ..dot(-5, -2.6, .55, AppColors.ink);
    if (breath < .5) {
      final h = math.sin(breath * 2 * math.pi) * 5;
      m
        ..curve([-2.6, -7.4, -2.6, -8 - h, -5, -7.6 - h],
            width: 1.1, color: Colors.white)
        ..curve([-2.6, -7.4, -2.6, -8 - h, 0, -7.6 - h],
            width: 1.1, color: Colors.white);
    }
  });
  // Shark fins on patrol, and a bottle with a message.
  final fin = m.across(20, .3);
  m.poly([(fin - 3, 114), (fin + 2.4, 107.4), (fin + 3.4, 114)],
      const Color(0xFF7E93A8));
  m.at(17, 143 + m.wave(1.7, 1, 1), 1, () {
    m.ink
      ..box(const Rect.fromLTWH(-4, -2, 7, 4), 1.8, const Color(0xFFC8F2D4))
      ..box(const Rect.fromLTWH(3, -1, 2.6, 2), .4, _Map.wood)
      ..box(const Rect.fromLTWH(-2.6, -1.1, 4, 2.2), .3, AppColors.softWhite,
          width: .4);
  }, turn: -.35 + m.wave(1.4, 0, .15));
  // An octopus waves from the corner.
  m.at(17, 163 + m.wave(1.1, 2, .8), 1, () {
    for (var i = 0; i < 4; i++) {
      final x = -4.2 + i * 2.8;
      m.ink.limb(
          Path()
            ..moveTo(x, -1)
            ..quadraticBezierTo(x + m.wave(2.2, i * 1.0, 1.6), 2,
                x + m.wave(2.2, i + 1.0, 2), 4),
          1.4,
          const Color(0xFFF08A8A));
    }
    m.ink.oval(const Offset(0, -4), 5.4, 5, const Color(0xFFF08A8A));
    m
      ..eyes(0, -4, 1.8, .7)
      ..curve(const [-1, -2.2, 0, -1.4, 1, -2.2], width: .5);
  });
  m
    ..bird(m.across(22, .1), 5, 1)
    ..bird(m.across(22, .16), 9, .8)
    ..cloud(m.across(56, .7), 74, .9);
}

// ── Thung lũng tuyết ────────────────────────────────────────────────────────
void _snowGround(_Map m) {
  m.fill(const Color(0xFFEFF8FF));
  for (final (x, y, rx, ry) in const [
    (16.0, 36.0, 34.0, 15.0),
    (92.0, 70.0, 28.0, 12.0),
    (8.0, 96.0, 28.0, 13.0),
    (92.0, 114.0, 26.0, 9.0),
    (86.0, 166.0, 30.0, 14.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFD6EBFA));
  }
  const green = Color(0xFF5FA58C);
  m
    ..pine(7, 24, 1, color: green, snow: true)
    ..pine(29, 23, .85, color: green, snow: true)
    ..house(86, 25, 1.2,
        wall: const Color(0xFFD98A66),
        roof: const Color(0xFF6FA7D8),
        snow: true)
    ..pine(70, 9, .5, color: green, snow: true)
    ..pine(94, 72, 1.1, color: green, snow: true)
    ..pine(83, 69, .75, color: green, snow: true)
    ..pine(6, 92, 1.05, color: green, snow: true)
    ..pine(94, 114, .9, color: green, snow: true)
    ..pine(4, 132, .9, color: green, snow: true)
    ..rock(54, 111, .7, const Color(0xFFDCE8F2));
  // Igloo.
  m.at(19, 43, 1.15, () {
    m.ink.path(
        Path()
          ..moveTo(-9, 0)
          ..quadraticBezierTo(-9, -11, 0, -11)
          ..quadraticBezierTo(9, -11, 9, 0)
          ..close(),
        Colors.white);
    m
      ..curve(const [-8.4, -4, 0, -5.4, 8.4, -4],
          width: .5, color: const Color(0xFF8DBBDD))
      ..curve(const [-6, -8, 0, -9, 6, -8],
          width: .5, color: const Color(0xFF8DBBDD))
      ..curve(const [-3, -4.6, -3, -6.4, -3, -8.4],
          width: .5, color: const Color(0xFF8DBBDD))
      ..curve(const [4, -4.6, 4, -6.4, 4, -8.4],
          width: .5, color: const Color(0xFF8DBBDD));
    m.ink.path(
        Path()
          ..moveTo(-3, 0)
          ..quadraticBezierTo(-3, -5, 0, -5)
          ..quadraticBezierTo(3, -5, 3, 0)
          ..close(),
        const Color(0xFF4E7FA8));
  });
  // Frozen lake.
  m.ink.oval(const Offset(20, 151), 18, 11, const Color(0xFFA9DDF5));
  m
    ..curve(const [10, 146, 14, 149, 12, 153], width: .5, color: Colors.white)
    ..curve(const [26, 155, 30, 152, 32, 154], width: .5, color: Colors.white);
  // Snowman.
  m.at(84, 166, 1.1, () {
    m.ink
      ..oval(const Offset(0, -4), 5.6, 5, Colors.white)
      ..oval(const Offset(0, -11), 4, 3.8, Colors.white)
      ..box(const Rect.fromLTWH(-4.4, -9.2, 8.8, 1.9), .8, AppColors.coral)
      ..box(
          const Rect.fromLTWH(-3.8, -15, 7.6, 1.4), .4, const Color(0xFF4E5A78))
      ..box(
          const Rect.fromLTWH(-2.4, -19, 4.8, 4.2), .4, const Color(0xFF4E5A78))
      ..line(
          Path()
            ..moveTo(-5, -5)
            ..lineTo(-9, -9),
          width: .9,
          color: _Map.wood)
      ..line(
          Path()
            ..moveTo(5, -5)
            ..lineTo(9, -10),
          width: .9,
          color: _Map.wood);
    m
      ..eyes(0, -12, 1.4)
      ..poly(const [(0, -11.4), (3.6, -10.8), (0, -10.4)], AppColors.duoOrange,
          width: .4)
      ..dot(0, -5, .5, AppColors.ink)
      ..dot(0, -3, .5, AppColors.ink);
  });
}

void _snowLife(_Map m) {
  m.smoke(91.1, 8);
  // A penguin skates figure eights.
  final a = m.time * .6;
  m.at(20 + math.sin(a) * 11, 152 + math.sin(a * 2) * 4, .95, () {
    m.ink
      ..oval(const Offset(-1.6, .4), 1.5, .7, AppColors.duoOrange, width: .4)
      ..oval(const Offset(1.6, .4), 1.5, .7, AppColors.duoOrange, width: .4)
      ..oval(const Offset(0, -4.4), 3.8, 5, const Color(0xFF45536E))
      ..oval(const Offset(0, -3.6), 2.5, 3.6, Colors.white, outline: false)
      ..box(const Rect.fromLTWH(-3.6, -6.4, 7.2, 1.5), .7, AppColors.coral,
          width: .4);
    m
      ..eyes(0, -7.6, 1.2, .5)
      ..poly(const [(-.7, -7), (.7, -7), (0, -6.2)], AppColors.duoOrange,
          width: .3);
  }, turn: math.cos(a) * .22);
  // Two foxes chase each other over the hill.
  final x = m.across(24, .6);
  for (final dx in const [0.0, -13.0]) {
    m.at(x + dx, 95 - m.wave(5, dx).abs() * 2, .9, () {
      const fur = Color(0xFFF39A54);
      m.ink
        ..limb(
            Path()
              ..moveTo(-4, -3)
              ..quadraticBezierTo(-8, -6, -9, -3.4),
            1.8,
            fur)
        ..oval(const Offset(-.6, -3), 4.4, 2.2, fur)
        ..oval(const Offset(4, -4.6), 2.2, 2, fur);
      m
        ..poly(const [(2.6, -6), (3, -8.4), (4.4, -6.4)], fur, width: .5)
        ..poly(const [(4.6, -6.4), (5.8, -8.2), (6, -5.8)], fur, width: .5)
        ..dot(4.8, -4.8, .4, AppColors.ink)
        ..dot(6.2, -4, .45, AppColors.ink);
    });
  }
  for (var i = 0; i < 34; i++) {
    final t = m.loop(11 + i % 4 * 2.0, i * .379 % 1);
    m.dot((i * 29.7 % 100) + math.sin(t * 9 + i) * 2.4, t * 180 - 4,
        .55 + (i % 3) * .28, i.isEven ? Colors.white : const Color(0xFFA9D3EF));
  }
}

// ── Quê hương Việt Nam ──────────────────────────────────────────────────────
void _vietnamGround(_Map m) {
  m.fill(const Color(0xFFD5EC9F));
  for (final (x, y, rx, ry) in const [
    (92.0, 68.0, 26.0, 11.0),
    (8.0, 96.0, 28.0, 12.0),
    (90.0, 112.0, 26.0, 9.0),
    (86.0, 166.0, 30.0, 12.0),
  ]) {
    m.patch(x, y, rx, ry, const Color(0xFFBFE07F));
  }
  // Terraces, one step above the other.
  for (final (x, y, rx, ry, color) in const [
    (13.0, 40.0, 27.0, 9.6, Color(0xFFE8D36A)),
    (12.0, 33.0, 22.0, 8.4, Color(0xFFBBD85F)),
    (11.0, 26.6, 17.0, 7.0, Color(0xFFF0DE7C)),
    (10.0, 21.0, 12.0, 5.4, Color(0xFFA8CE58)),
    (9.0, 16.6, 7.0, 3.6, Color(0xFFF0DE7C)),
  ]) {
    m.ink
      ..oval(Offset(x, y + 1.6), rx, ry, const Color(0xFFB98A4E))
      ..oval(Offset(x, y), rx, ry, color);
  }
  for (final (x, y) in const [
    (26.0, 41.0),
    (14.0, 44.0),
    (25.0, 33.0),
    (20.0, 26.0),
    (4.0, 38.0)
  ]) {
    m.curve([x - 2.4, y, x, y - .8, x + 2.4, y],
        width: .5, color: const Color(0xFF7FA03C));
  }
  // Limestone peaks standing in the bay.
  m.ink.oval(const Offset(87, 22), 17, 7, const Color(0xFF7FD0E8));
  void peak(double x, double y, double s) => m.at(x, y, s, () {
        m.ink.path(
            Path()
              ..moveTo(-4.6, 0)
              ..quadraticBezierTo(-5, -11, -1, -14)
              ..quadraticBezierTo(3.4, -14.6, 4.6, 0)
              ..close(),
            const Color(0xFF7FA58C));
        m.puff(const [(-1.6, -13, 1.8), (1, -13.8, 2), (2.4, -11.6, 1.6)],
            _Map.leaf);
      });
  peak(94, 21, 1.1);
  peak(78, 22, .75);
  peak(86, 25, .95);
  // Thatched house under a banana tree.
  m.at(27, 94, 1.1, () {
    for (final angle in const [-2.5, -1.8, -1.2, -.6]) {
      m.at(-10, -6, 1, () {
        m.ink.path(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(4, -3.4, 9, 0)
              ..quadraticBezierTo(4, 2, 0, 0)
              ..close(),
            const Color(0xFF6CBF62));
      }, turn: angle);
    }
    m.ink
      ..limb(
          Path()
            ..moveTo(-10, 0)
            ..lineTo(-10, -6),
          1.6,
          const Color(0xFFA5C96A))
      ..box(const Rect.fromLTWH(-6, -6, 12, 6), .4, const Color(0xFFF3D49A))
      ..box(const Rect.fromLTWH(-1.5, -4.6, 3, 4.6), .3, _Map.wood)
      ..box(
          const Rect.fromLTWH(-5, -4.6, 2.2, 2.2), .3, const Color(0xFF7A4A24))
      ..path(
          Path()
            ..moveTo(-8.6, -5)
            ..quadraticBezierTo(-4, -8, -3.6, -12)
            ..lineTo(3.6, -12)
            ..quadraticBezierTo(4, -8, 8.6, -5)
            ..close(),
          const Color(0xFFD9A750));
    for (final x in const [-3.6, 0.0, 3.6]) {
      m.curve([x * .6, -11, x, -8, x * 1.6, -5.8],
          width: .4, color: const Color(0xFF9A6C28));
    }
  });
  // Lotus pond.
  m.ink.oval(const Offset(19, 149), 19, 12.4, const Color(0xFF78CBE0));
  for (final (x, y, r) in const [
    (8.0, 143.0, 3.0),
    (31.0, 146.0, 2.6),
    (28.0, 156.0, 3.2),
    (12.0, 157.0, 2.4)
  ]) {
    m.ink.oval(Offset(x, y), r, r * .5, const Color(0xFF63B467), width: .5);
  }
  for (final (x, y) in const [(9.0, 141.6), (28.6, 154.0), (33.0, 144.6)]) {
    m.at(x, y, 1, () {
      for (final turn in const [-.8, .8, -.35, .35, 0.0]) {
        m.at(0, 0, 1, () {
          m.ink.oval(const Offset(0, -2), .95, 2, const Color(0xFFF7A4C0),
              width: .4);
        }, turn: turn);
      }
    });
  }
  // Bamboo.
  for (final (x, h) in const [
    (80.0, 17.0),
    (85.0, 22.0),
    (90.0, 19.0),
    (95.0, 24.0)
  ]) {
    m.ink.limb(
        Path()
          ..moveTo(x, 168)
          ..lineTo(x + 1, 168 - h),
        1.3,
        const Color(0xFF7DBB55));
    for (var y = 168 - h + 3; y < 166; y += 5) {
      m
        ..curve([x + .1, y, x + .8, y, x + 1.4, y], width: .5)
        ..poly([
          (x + .6, y - 1),
          (x + 4.6, y - 3),
          (x + 2.6, y - .4)
        ], const Color(0xFF63B467), width: .4)
        ..poly([
          (x + .4, y + 1),
          (x - 3.6, y - .8),
          (x - 1.8, y + 1.6)
        ], const Color(0xFF63B467), width: .4);
    }
  }
  m
    ..tree(94, 70, .9)
    ..tree(6, 124, .85)
    ..bush(84, 71, .7)
    ..flower(48, 86, Colors.white)
    ..flower(60, 66, AppColors.yellow)
    ..flower(47, 137, AppColors.coral);
}

void _vietnamLife(_Map m) {
  // Sampan with a rower in a conical hat.
  m.at(19 + m.wave(.3, 0, 7), 151 + m.wave(1.6, 0, .4), 1, () {
    m.ink
      ..line(
          Path()
            ..moveTo(3, -6)
            ..lineTo(8 + m.wave(1.8), 2.4),
          width: .7,
          color: _Map.wood)
      ..box(const Rect.fromLTWH(-1.4, -6, 4, 5), 1.4, const Color(0xFF8A5BB5));
    m.poly(const [(-3, -6), (.6, -10), (4.2, -6)], const Color(0xFFF7E3A8));
    m.ink.path(
        Path()
          ..moveTo(-8.4, -2.4)
          ..quadraticBezierTo(0, 1.4, 8.4, -2.4)
          ..quadraticBezierTo(5, 2.4, 0, 2.4)
          ..quadraticBezierTo(-5, 2.4, -8.4, -2.4)
          ..close(),
        _Map.wood);
  });
  // The buffalo flicks its tail; an egret rides along.
  m.at(88, 112, 1.05, () {
    const hide = Color(0xFF7D7A86);
    m.ink.limb(
        Path()
          ..moveTo(6, -5)
          ..quadraticBezierTo(8.6, -4, 8 + m.wave(3, 0, 1.2), -.6),
        .7,
        hide);
    for (final x in const [-4.0, -1.8, 2.6, 4.8]) {
      m.ink.limb(
          Path()
            ..moveTo(x, -3)
            ..lineTo(x, 0),
          1.5,
          hide);
    }
    m.ink
      ..oval(const Offset(.6, -5), 6.4, 3.4, hide)
      ..oval(Offset(-6.6, -5.4 + m.wave(1.2, 0, .5)), 2.8, 2.3, hide);
    final nod = m.wave(1.2, 0, .5);
    m
      ..curve([-8, -7 + nod, -11.6, -8 + nod, -9.4, -10.4 + nod], width: 1)
      ..curve([-5.4, -7.2 + nod, -3, -9 + nod, -5.6, -10.6 + nod], width: 1)
      ..dot(-7.4, -5.8 + nod, .4, Colors.white);
    m.ink
      ..oval(const Offset(2, -9.8), 1.8, 1.1, Colors.white, width: .5)
      ..line(
          Path()
            ..moveTo(.6, -10)
            ..quadraticBezierTo(-1, -11.4, -.2, -12.6),
          width: .8);
    m.poly(const [(-.4, -13), (-2.4, -12.4), (-.2, -12)], AppColors.yellow,
        width: .3);
  });
  // Kites on their strings.
  for (final (x, y, ground, color, phase) in const [
    (40.0, 36.0, Offset(46, 52), AppColors.coral, 0.0),
    (92.0, 50.0, Offset(97, 67), Color(0xFFFFB84D), 2.0),
  ]) {
    final kite = Offset(x + m.wave(.9, phase, 3), y + m.wave(1.3, phase, 2));
    m.curve([kite.dx, kite.dy + 3, x, ground.dy - 4, ground.dx, ground.dy],
        width: .4);
    m.at(kite.dx, kite.dy, 1, () {
      m
        ..curve([0, 4, m.wave(4, 0, 3), 7, m.wave(4, 1, 2), 10],
            width: .8, color: color)
        ..poly(const [(0, -5), (4, 0), (0, 4.6), (-4, 0)], color)
        ..curve(const [0, -5, 0, 0, 0, 4.6], width: .4)
        ..curve(const [-4, 0, 0, 0, 4, 0], width: .4);
    }, turn: m.wave(1.3, phase, .2));
  }
  final flock = m.across(24, .4);
  for (final (dx, dy) in const [(0.0, 0.0), (-6.0, 2.0), (-11.0, 5.0)]) {
    m.bird(flock + dx, 74 + dy, 1.1);
  }
  m
    ..smoke(29, 79)
    ..butterfly(52, 134, AppColors.yellow)
    ..cloud(m.across(52, .3), 7, 1);
}

// ── Vương quốc kẹo ──────────────────────────────────────────────────────────
void _candyGround(_Map m) {
  m.fill(const Color(0xFFFFE3EF));
  for (final (x, y, rx, ry, color) in const [
    (14.0, 40.0, 32.0, 13.0, Color(0xFFFFC9DF)),
    (92.0, 70.0, 26.0, 12.0, Color(0xFFD9F5E6)),
    (10.0, 96.0, 28.0, 13.0, Color(0xFFE6D8FA)),
    (92.0, 112.0, 26.0, 9.0, Color(0xFFFFC9DF)),
    (86.0, 166.0, 32.0, 14.0, Color(0xFFD9F5E6)),
  ]) {
    m.patch(x, y, rx, ry, color);
  }
  // Ice-cream mountains.
  void cone(double x, double y, double s, Color cream) => m.at(x, y, s, () {
        m
          ..poly(const [(-6, 0), (-3.6, -9), (3.6, -9), (6, 0)],
              const Color(0xFFE9B36B))
          ..curve(const [-4.6, -5, 0, -4, 4.6, -5], width: .4)
          ..curve(const [-2, 0, -1, -5, -2, -9], width: .4)
          ..curve(const [2, 0, 1, -5, 2, -9], width: .4)
          ..puff([(-3.4, -11, 3.4), (3.4, -11, 3.4), (0, -15.4, 4)], cream)
          ..dot(.6, -20, 1.4, AppColors.coral);
      });
  cone(10, 41, 1.25, const Color(0xFFFFF4DC));
  cone(26, 45, .95, const Color(0xFFA8E6CF));
  // Gingerbread house.
  m.at(86, 26, 1.25, () {
    m.ink.box(
        const Rect.fromLTWH(-6, -7.6, 12, 7.6), .6, const Color(0xFFC98249));
    m.poly(const [(-8, -7), (0, -15), (8, -7)], Colors.white);
    m.ink.box(const Rect.fromLTWH(-1.6, -5, 3.2, 5), 1.2, AppColors.coral);
    for (final (x, y, color) in const [
      (-4.0, -9.0, AppColors.mint),
      (0.0, -11.6, AppColors.coral),
      (4.0, -9.0, AppColors.blue),
      (-4.0, -4.0, AppColors.yellow),
      (4.0, -4.0, AppColors.yellow),
    ]) {
      m.ink.oval(Offset(x, y), 1, 1, color, width: .4);
    }
  });
  void cane(double x, double y, double s, {bool flip = false}) =>
      m.at(x, y, s, () {
        final hook = Path()
          ..moveTo(0, 0)
          ..lineTo(0, -10)
          ..quadraticBezierTo(0, -14, 3.4, -14)
          ..quadraticBezierTo(6.4, -14, 6.4, -10.6);
        m.ink.limb(hook, 2, Colors.white);
        for (final metric in hook.computeMetrics()) {
          for (var d = 1.0; d < metric.length; d += 3.4) {
            m.canvas.drawPath(
                metric.extractPath(d, d + 1.6),
                Paint()
                  ..color = AppColors.coral
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2);
          }
        }
      }, flip: flip);
  cane(95, 74, 1);
  cane(4, 82, .8);
  cane(97, 164, 1.1, flip: true);
  cane(50, 142, .65);
  // Doughnut and cupcake.
  m.at(22, 93, 1.15, () {
    m.ink
      ..oval(const Offset(0, -4), 7.4, 5, const Color(0xFFE9B36B))
      ..oval(const Offset(0, -5), 6.6, 4, const Color(0xFFF58FB4))
      ..oval(const Offset(0, -5), 2, 1.2, const Color(0xFFE6D8FA));
    for (final (x, y, color) in const [
      (-4.4, -5.6, AppColors.yellow),
      (-2.4, -7.4, Colors.white),
      (2.4, -7.4, AppColors.blue),
      (4.6, -5.4, AppColors.yellow),
      (3.0, -3.0, Colors.white),
      (-3.2, -3.0, AppColors.blue),
    ]) {
      m.dot(x, y, .6, color);
    }
  });
  m.at(90, 114, 1, () {
    m
      ..poly(const [(-4, 0), (-5.4, -5.4), (5.4, -5.4), (4, 0)], AppColors.blue)
      ..puff(const [(-3, -7, 2.8), (3, -7, 2.8), (0, -9.6, 3)], Colors.white)
      ..dot(0, -13, 1.2, AppColors.coral);
  });
  // Strawberry-milk lake with marshmallows.
  m.ink
    ..oval(const Offset(19, 150), 19, 12, const Color(0xFFFFF4DC))
    ..oval(const Offset(19, 150), 16, 9.4, const Color(0xFFFFA9C8));
  for (final (x, y) in const [
    (88.0, 66.0),
    (83.0, 70.0),
    (62.0, 66.0),
    (54.0, 109.0)
  ]) {
    m.ink.path(
        Path()
          ..moveTo(x - 2.6, y)
          ..quadraticBezierTo(x, y - 6.4, x + 2.6, y)
          ..close(),
        const Color(0xFF8BE0B8));
  }
}

void _candyLife(_Map m) {
  void lolly(double x, double y, double s, Color a, double phase) =>
      m.at(x, y, s, () {
        m.ink
          ..limb(
              Path()
                ..moveTo(0, 0)
                ..lineTo(0, -11),
              1,
              Colors.white)
          ..oval(const Offset(0, -15), 5.4, 5.4, a);
        for (var i = 0; i < 5; i++) {
          m.at(0, -15, 1, () {
            m.curve(const [0, 0, 3.4, -1, 4.4, 2.2],
                width: 1.1, color: Colors.white);
          }, turn: m.time * .8 + phase + i * math.pi * .4);
        }
      }, turn: m.wave(1.2, phase, .06));
  lolly(38, 44, .85, const Color(0xFFF58FB4), 0);
  lolly(86, 72, .8, const Color(0xFF7FC8F8), 1);
  lolly(7, 126, 1, AppColors.lavender, 2);
  lolly(82, 166, 1.15, const Color(0xFFFFB84D), 3);
  // Gummy bears bounce by the lake, one floats on a marshmallow.
  void gummy(double x, double y, double s, Color color, double phase) {
    final hop = m.wave(3.4, phase).abs();
    m.at(x, y - hop * 3, s, () {
      m.puff([
        (-2.2, -.6, 1.4),
        (2.2, -.6, 1.4),
        (0, -3, 3),
        (0, -7.4, 2.7),
        (-2.2, -9.6, 1.2),
        (2.2, -9.6, 1.2),
        (-3, -4.4, 1.2),
        (3, -4.4, 1.2),
      ], color);
      m
        ..eyes(0, -7.8, 1, .45)
        ..dot(0, -6.8, .4, AppColors.ink);
    });
  }

  gummy(36, 137, .8, const Color(0xFF7FD98C), 0);
  gummy(94, 160, .8, AppColors.coral, 1.4);
  m.at(17 + m.wave(.4, 0, 6), 153 + m.wave(1.5, 0, .5), 1, () {
    m.ink.box(const Rect.fromLTWH(-4.6, -2.4, 9.2, 4), 1.6, Colors.white);
  });
  gummy(17 + m.wave(.4, 0, 6), 150.6 + m.wave(1.5, 0, .5), .7,
      const Color(0xFFFFB84D), 9);
  for (var i = 0; i < 18; i++) {
    final t = m.loop(13, i / 18);
    m.at((i * 31.0 % 100) + math.sin(t * 7 + i) * 3, t * 180 - 5, 1, () {
      m.ink.line(
          Path()
            ..moveTo(-.8, 0)
            ..lineTo(.8, 0),
          width: .8,
          color: const [
            AppColors.coral,
            AppColors.blue,
            AppColors.yellow,
            AppColors.lavender
          ][i % 4]);
    }, turn: t * 9 + i);
  }
  m
    ..cloud(m.across(50, .15), 6, 1, const Color(0xFFFFC2DC))
    ..cloud(m.across(58, .7), 76, .8, const Color(0xFFCDEBFF));
}
