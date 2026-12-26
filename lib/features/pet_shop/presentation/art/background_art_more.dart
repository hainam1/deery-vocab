part of 'background_art.dart';

const _moreScenes = <String?, void Function(_Scene)>{
  'bg_autumn': _autumn,
  'bg_rice': _riceTerraces,
  'bg_library': _library,
  'bg_snow': _snowVillage,
  'bg_candy': _candyLand,
  'bg_ocean': _ocean,
  'bg_lantern': _lanternStreet,
  'bg_castle': _cloudCastle,
  'bg_aurora': _aurora,
};

extension on _Scene {
  Offset at(double x, double y) => Offset(w * x, h * y);

  /// Overlapping circles joined into one outlined shape.
  void clump(Iterable<(Offset, double)> balls, Color color) {
    final path = Path();
    for (final (center, radius) in balls) {
      path.addOval(Rect.fromCircle(center: center, radius: radius));
    }
    ink
      ..line(path, width: ink.stroke * 2)
      ..path(path, color, outline: false);
  }

  void stars(int count, double depth) {
    for (var index = 0; index < count; index++) {
      final glow = .3 + .7 * math.sin(time * 1.3 + index * 2.3).abs();
      ink.oval(at((index * .381 + .03) % 1, (index * .237 + .04) % depth),
          .7 * unit, .7 * unit, Colors.white.withValues(alpha: glow),
          outline: false);
    }
  }
}

void _autumn(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFFFFE9C4))
    ..ink.oval(s.at(.5, .24), 11 * u, 11 * u, const Color(0xFFFFC65C))
    ..hill(.64, .05, 1.1, const Color(0xFFF2B45F))
    ..hill(.80, .03, 3.6, const Color(0xFFE08A3C));
  const crowns = [Color(0xFFE8623A), Color(0xFFF7A531), Color(0xFFD9482F)];
  for (final (index, x, y, scale) in const [
    (0, .08, .78, 1.1),
    (1, .27, .69, .75),
    (2, .93, .77, 1.15),
    (1, .75, .68, .8),
  ]) {
    final root = s.at(x, y);
    final k = u * scale;
    final sway = math.sin(s.time * .9 + index) * .7 * k;
    s
      ..ink.limb(
          Path()
            ..moveTo(root.dx, root.dy + 6 * k)
            ..lineTo(root.dx, root.dy - 20 * k),
          4 * k,
          const Color(0xFF80513A))
      ..clump([
        (root + Offset(-9 * k + sway, -26 * k), 10 * k),
        (root + Offset(9 * k + sway, -26 * k), 10 * k),
        (root + Offset(sway * 1.5, -38 * k), 11 * k),
      ], crowns[index]);
  }
  for (var index = 0; index < 14; index++) {
    final fall = (s.time * (5 + index % 3) + index * 23) % 112 / 100;
    final at = Offset(
        s.w * ((index * .41 + .05) % 1) +
            math.sin(s.time * 1.2 + index) * 7 * u,
        s.h * fall - 5 * u);
    s.ink.rotated(at, math.sin(s.time * 1.4 + index) * 1.1, () {
      s.ink.path(
          Path()
            ..moveTo(at.dx - 3.4 * u, at.dy)
            ..quadraticBezierTo(at.dx, at.dy - 3.4 * u, at.dx + 3.4 * u, at.dy)
            ..quadraticBezierTo(at.dx, at.dy + 3.4 * u, at.dx - 3.4 * u, at.dy)
            ..close(),
          crowns[index % 3],
          width: u * .6);
    });
  }
}

void _riceTerraces(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFFCFEFF5))
    ..ink.oval(s.at(.78, .20), 9 * u, 9 * u, const Color(0xFFFFC65C))
    ..cloud(.15, .16, .8)
    ..ink.path(
        Path()
          ..moveTo(0, s.h * .56)
          ..lineTo(s.w * .20, s.h * .30)
          ..lineTo(s.w * .40, s.h * .52)
          ..lineTo(s.w * .62, s.h * .26)
          ..lineTo(s.w * .86, s.h * .50)
          ..lineTo(s.w, s.h * .40)
          ..lineTo(s.w, s.h)
          ..lineTo(0, s.h)
          ..close(),
        const Color(0xFF7FB89B));
  const steps = [
    Color(0xFFBFD964),
    Color(0xFFE3D25A),
    Color(0xFF9CCB55),
    Color(0xFFF0C948),
    Color(0xFF84BC4C),
  ];
  for (var step = 0; step < steps.length; step++) {
    final top = .50 + step * .095;
    final path = Path()..moveTo(0, s.h);
    for (var i = 0; i <= 30; i++) {
      final x = i / 30;
      final wave = math.sin(x * math.pi * 2 + step * 1.3) * .032 +
          math.sin(x * math.pi * 5 + step) * .010;
      path.lineTo(s.w * x, s.h * (top + wave));
    }
    s.ink.path(
        path
          ..lineTo(s.w, s.h)
          ..close(),
        steps[step]);
    // Rice nodding in the wind along each terrace.
    for (var i = 0; i < 12; i++) {
      final x = (i + .5) / 12;
      final wave = math.sin(x * math.pi * 2 + step * 1.3) * .032 +
          math.sin(x * math.pi * 5 + step) * .010;
      final foot = s.at(x, top + wave + .052);
      final sway = math.sin(s.time * 1.6 + x * 6 + step) * 1.6 * u;
      s.ink.line(
          Path()
            ..moveTo(foot.dx, foot.dy)
            ..quadraticBezierTo(
                foot.dx, foot.dy - 3 * u, foot.dx + sway, foot.dy - 5 * u),
          width: u * .8,
          color: const Color(0x8856752B));
    }
  }
}

void _library(_Scene s) {
  final u = s.unit;
  s.fill(const Color(0xFF8A5A3C));
  const spines = [
    Color(0xFFE8623A),
    Color(0xFF4AA8E0),
    Color(0xFFFFC928),
    Color(0xFF5CC9A0),
    Color(0xFFC9A2F2),
    Color(0xFFF7E3BF),
  ];
  const shelves = 4;
  for (var row = 0; row < shelves; row++) {
    final floor = s.h * (.21 + row * .20);
    s.canvas.drawRect(Rect.fromLTRB(0, floor - s.h * .17, s.w, floor),
        Paint()..color = const Color(0xFF5C3825));
    var x = 2 * u;
    for (var book = 0; x < s.w; book++) {
      final seed = (book * 7 + row * 5) % 11;
      final width = (5 + seed % 4) * u;
      // A gap now and then keeps the shelf from looking printed.
      if (seed == 6) {
        x += width;
        continue;
      }
      final height = s.h * (.105 + seed % 5 * .010);
      s.ink
        ..box(Rect.fromLTWH(x, floor - height, width, height), u * .8,
            spines[(book + row * 2) % spines.length],
            width: u * .9)
        ..line(
            Path()
              ..moveTo(x + width * .25, floor - height * .72)
              ..lineTo(x + width * .75, floor - height * .72),
            width: u * .8,
            color: const Color(0x99FFFFFF));
      x += width + u * .5;
    }
    s.ink.box(
        Rect.fromLTWH(-4, floor, s.w + 8, 3.4 * u), 0, const Color(0xFFB98254),
        width: u);
  }
  s.ink
    ..box(Rect.fromLTWH(-4, s.h * .84, s.w + 8, s.h * .2), 0,
        const Color(0xFFD9A066))
    ..oval(s.at(.5, .93), s.w * .40, s.h * .055, const Color(0xFFC44A3E))
    ..oval(s.at(.5, .93), s.w * .34, s.h * .038, const Color(0xFFE57A58),
        outline: false);
  // A warm lamp and dust drifting through its light.
  final lamp = s.at(.86, .10);
  s
    ..canvas.drawPath(
        Path()
          ..moveTo(lamp.dx - 7 * u, lamp.dy)
          ..lineTo(lamp.dx - 30 * u, s.h)
          ..lineTo(lamp.dx + 20 * u, s.h)
          ..lineTo(lamp.dx + 7 * u, lamp.dy)
          ..close(),
        Paint()..color = const Color(0x2EFFF0A8))
    ..ink.line(
        Path()
          ..moveTo(lamp.dx, 0)
          ..lineTo(lamp.dx, lamp.dy - 5 * u),
        width: u)
    ..ink.path(
        Path()
          ..moveTo(lamp.dx - 4 * u, lamp.dy - 6 * u)
          ..lineTo(lamp.dx + 4 * u, lamp.dy - 6 * u)
          ..lineTo(lamp.dx + 9 * u, lamp.dy + 2 * u)
          ..lineTo(lamp.dx - 9 * u, lamp.dy + 2 * u)
          ..close(),
        const Color(0xFFFFD36B));
  for (var index = 0; index < 10; index++) {
    final drift = (s.time * .05 + index * .137) % 1;
    s.ink.oval(
        Offset(lamp.dx - 14 * u + math.sin(s.time * .7 + index * 2) * 12 * u,
            s.h * (.2 + drift * .7)),
        .7 * u,
        .7 * u,
        Colors.white.withValues(alpha: math.sin(drift * math.pi) * .7),
        outline: false);
  }
}

void _snowVillage(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFF6F8FC4))
    ..stars(12, .3)
    ..ink.oval(s.at(.82, .18), 8 * u, 8 * u, const Color(0xFFFFF6D6))
    ..hill(.56, .07, .4, const Color(0xFFA9C2E4))
    ..hill(.70, .03, 2.6, const Color(0xFFDCE8F6));
  for (final (x, y, scale, wall) in const [
    (.16, .74, 1.0, Color(0xFFE8845C)),
    (.84, .73, 1.1, Color(0xFF6FB5C9)),
    (.36, .68, .62, Color(0xFFF1C672)),
  ]) {
    final foot = s.at(x, y);
    final k = u * scale;
    final glow = .8 + math.sin(s.time * 1.8 + x * 9) * .2;
    s.ink
      ..box(Rect.fromLTWH(foot.dx + 5 * k, foot.dy - 35 * k, 5 * k, 14 * k),
          k * .5, const Color(0xFFB06A50))
      ..box(Rect.fromLTWH(foot.dx - 13 * k, foot.dy - 19 * k, 26 * k, 21 * k),
          k, wall)
      ..path(
          Path()
            ..moveTo(foot.dx - 19 * k, foot.dy - 17 * k)
            ..quadraticBezierTo(
                foot.dx, foot.dy - 44 * k, foot.dx + 19 * k, foot.dy - 17 * k)
            ..quadraticBezierTo(
                foot.dx, foot.dy - 22 * k, foot.dx - 19 * k, foot.dy - 17 * k)
            ..close(),
          Colors.white)
      ..box(Rect.fromLTWH(foot.dx - 9 * k, foot.dy - 14 * k, 8 * k, 8 * k), k,
          Color.lerp(const Color(0xFFFFB84A), const Color(0xFFFFF0A0), glow)!,
          width: k)
      ..box(Rect.fromLTWH(foot.dx + 2 * k, foot.dy - 13 * k, 7 * k, 15 * k), k,
          const Color(0xFF7A4B36),
          width: k);
    for (var puff = 0; puff < 3; puff++) {
      final rise = (s.time * .22 + puff / 3 + x) % 1;
      s.ink.oval(
          Offset(foot.dx + 7 * k + math.sin(rise * 5) * 3 * k,
              foot.dy - (37 + rise * 22) * k),
          (2 + rise * 3) * k,
          (2 + rise * 3) * k,
          Colors.white.withValues(alpha: (1 - rise) * .8),
          outline: false);
    }
  }
  s.hill(.84, .025, .9, Colors.white);
  for (var index = 0; index < 26; index++) {
    final fall = (s.time * (6 + index % 4 * 1.5) + index * 19) % 106 / 100;
    s.ink.oval(
        Offset(
            s.w * ((index * .377) % 1) + math.sin(s.time * .9 + index) * 4 * u,
            s.h * fall - 3 * u),
        (.9 + index % 3 * .4) * u,
        (.9 + index % 3 * .4) * u,
        Colors.white,
        outline: false);
  }
}

void _candyLand(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFFFFD9EA))
    ..cloud(.1, .16, .9)
    ..cloud(.65, .26, .7)
    ..hill(.64, .07, 2.4, const Color(0xFFBFEBD6))
    ..hill(.80, .04, .2, const Color(0xFFFFF4D8));
  for (final (x, y, scale, color) in const [
    (.12, .82, 1.1, Color(0xFFFF6F91)),
    (.90, .82, 1.2, Color(0xFF7FB8F8)),
    (.76, .72, .7, Color(0xFFC9A2F2)),
    (.28, .71, .65, Color(0xFFFFB02E)),
  ]) {
    final k = u * scale;
    final foot = s.at(x, y);
    final top =
        foot + Offset(math.sin(s.time * 1.1 + x * 8) * 1.4 * k, -34 * k);
    s.ink
      ..limb(
          Path()
            ..moveTo(foot.dx, foot.dy)
            ..lineTo(top.dx, top.dy),
          2.6 * k,
          Colors.white)
      ..oval(top, 13 * k, 13 * k, color);
    // The lollipop's swirl turns very slowly.
    final swirl = Path();
    for (var i = 0; i <= 40; i++) {
      final angle = i / 40 * math.pi * 4.5 + s.time * .5;
      final radius = i / 40 * 11 * k;
      final point = top + Offset(math.cos(angle), math.sin(angle)) * radius;
      i == 0
          ? swirl.moveTo(point.dx, point.dy)
          : swirl.lineTo(point.dx, point.dy);
    }
    s.ink.line(swirl, width: 2.4 * k, color: Colors.white);
  }
  const drops = [Color(0xFFFF8FB1), Color(0xFF8BE0C4), Color(0xFFFFD36B)];
  for (var index = 0; index < 9; index++) {
    final at = s.at(.05 + index * .115, .90 + index % 2 * .05);
    s.ink
      ..path(
          Path()
            ..moveTo(at.dx - 5 * u, at.dy)
            ..quadraticBezierTo(
                at.dx - 5 * u, at.dy - 8 * u, at.dx, at.dy - 9 * u)
            ..quadraticBezierTo(
                at.dx + 5 * u, at.dy - 8 * u, at.dx + 5 * u, at.dy)
            ..close(),
          drops[index % 3])
      ..oval(at + Offset(-1.6 * u, -5 * u), u, 1.6 * u, const Color(0xBBFFFFFF),
          outline: false);
  }
}

void _ocean(_Scene s) {
  final u = s.unit;
  s.canvas.drawRect(
      Offset.zero & s.size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF59C9EC), Color(0xFF1F6FB5)],
        ).createShader(Offset.zero & s.size));
  for (var ray = 0; ray < 4; ray++) {
    final x = s.w * (.12 + ray * .25) + math.sin(s.time * .4 + ray) * 4 * u;
    s.canvas.drawPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(x + 9 * u, 0)
          ..lineTo(x - 8 * u, s.h * .8)
          ..lineTo(x - 26 * u, s.h * .8)
          ..close(),
        Paint()
          ..color = Colors.white
              .withValues(alpha: .10 + .05 * math.sin(s.time * .8 + ray)));
  }
  const coats = [Color(0xFFFF9A2E), Color(0xFFFFD36B), Color(0xFFFF8FB1)];
  for (var fish = 0; fish < 5; fish++) {
    final speed = 5.0 + fish % 3 * 2;
    final right = fish.isEven;
    final span = s.w + 40 * u;
    final along = (fish * .27 * s.w + s.time * speed * u) % span - 20 * u;
    final at = Offset(right ? along : s.w - along,
        s.h * (.14 + fish * .115) + math.sin(s.time * 1.6 + fish) * 2 * u);
    final d = right ? 1.0 : -1.0;
    final tail = math.sin(s.time * 8 + fish) * 1.6 * u;
    s.ink
      ..path(
          Path()
            ..moveTo(at.dx - d * 6 * u, at.dy)
            ..lineTo(at.dx - d * 12 * u, at.dy - 5 * u + tail)
            ..lineTo(at.dx - d * 12 * u, at.dy + 5 * u + tail)
            ..close(),
          coats[fish % 3])
      ..oval(at, 7.5 * u, 4.8 * u, coats[fish % 3])
      ..line(
          Path()
            ..moveTo(at.dx, at.dy - 4 * u)
            ..lineTo(at.dx, at.dy + 4 * u),
          width: 1.8 * u,
          color: Colors.white)
      ..oval(at + Offset(d * 4 * u, -1.2 * u), .9 * u, 1.1 * u, AppColors.ink,
          outline: false);
  }
  s.hill(.84, .025, 2, const Color(0xFFF3DDA2));
  for (final (x, color, scale) in const [
    (.07, Color(0xFFFF6F61), 1.2),
    (.92, Color(0xFFC678E8), 1.25),
    (.24, Color(0xFFFFB02E), .75),
  ]) {
    final foot = s.at(x, .90);
    final k = u * scale;
    final branch = Path();
    for (final (dx, dy) in const [
      (-10.0, -22.0),
      (0.0, -31.0),
      (10.0, -21.0),
    ]) {
      final sway = math.sin(s.time + dx) * .8 * k;
      branch
        ..moveTo(foot.dx, foot.dy)
        ..quadraticBezierTo(foot.dx + dx * .2 * k, foot.dy + dy * .7 * k,
            foot.dx + dx * k + sway, foot.dy + dy * k);
    }
    s.ink.limb(branch, 5 * k, color);
  }
  for (var weed = 0; weed < 4; weed++) {
    final foot = s.at(.70 + weed * .045, .93);
    final path = Path()..moveTo(foot.dx, foot.dy);
    for (var step = 1; step <= 8; step++) {
      path.lineTo(foot.dx + math.sin(s.time * 1.5 + step * .7 + weed) * 1.8 * u,
          foot.dy - step * (2.6 + weed % 2) * u);
    }
    s.ink.limb(path, 2.6 * u, const Color(0xFF4FB46E));
  }
  for (var bubble = 0; bubble < 9; bubble++) {
    final rise = (s.time * (.08 + bubble % 3 * .03) + bubble * .21) % 1;
    s.ink.oval(
        Offset(
            s.w * ((bubble * .31 + .1) % 1) +
                math.sin(s.time * 2 + bubble) * 2 * u,
            s.h * (.9 - rise * .95)),
        (1.4 + bubble % 3) * u,
        (1.4 + bubble % 3) * u,
        const Color(0x44FFFFFF),
        width: u * .6);
  }
}

void _lanternStreet(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFF2B2A57))
    ..stars(16, .34)
    ..ink.oval(s.at(.5, .15), 8 * u, 8 * u, const Color(0xFFFFF1C2));
  // Yellow old-town houses on both banks.
  for (final (left, width, height, wall) in const [
    (-.02, .22, .44, Color(0xFFF2B84B)),
    (.19, .18, .36, Color(0xFFE79F43)),
    (.63, .19, .37, Color(0xFFF2C35C)),
    (.81, .22, .46, Color(0xFFE9A746)),
  ]) {
    final base = s.h * .70;
    final box = Rect.fromLTWH(
        s.w * left, base - s.h * height, s.w * width, s.h * height);
    s.ink
      ..box(box, 0, wall)
      ..path(
          Path()
            ..moveTo(box.left - 3 * u, box.top + 2 * u)
            ..quadraticBezierTo(box.center.dx, box.top - 13 * u,
                box.right + 3 * u, box.top + 2 * u)
            ..close(),
          const Color(0xFF7E3F34));
    for (final x in const [.28, .72]) {
      final window = Rect.fromCenter(
          center: Offset(box.left + box.width * x, box.top + box.height * .36),
          width: box.width * .24,
          height: box.height * .26);
      s.ink
        ..box(window, u, const Color(0xFFFFF0A0), width: u)
        ..line(
            Path()
              ..moveTo(window.center.dx, window.top)
              ..lineTo(window.center.dx, window.bottom),
            width: u * .8);
    }
    s.ink.box(
        Rect.fromCenter(
            center: Offset(box.center.dx, box.bottom - box.height * .16),
            width: box.width * .32,
            height: box.height * .32),
        u,
        const Color(0xFF5B3A36),
        width: u);
  }
  s.ink.box(Rect.fromLTWH(-4, s.h * .70, s.w + 8, s.h * .34), 0,
      const Color(0xFF26406F));
  const paper = [
    Color(0xFFFF5F4A),
    Color(0xFFFFC928),
    Color(0xFFFF8FB1),
    Color(0xFF6CD0B4),
  ];
  for (var row = 0; row < 2; row++) {
    final wire = Path();
    double wireY(double x) =>
        s.h * (.10 + row * .13 + math.sin(x * math.pi) * .10);
    for (var i = 0; i <= 20; i++) {
      final x = i / 20;
      i == 0 ? wire.moveTo(0, wireY(0)) : wire.lineTo(s.w * x, wireY(x));
    }
    s.ink.line(wire, width: u * .7);
    for (var i = 0; i < 6; i++) {
      final x = (i + .5 + row * .3) / 6.4;
      final hook = Offset(s.w * x, wireY(x));
      final color = paper[(i + row) % 4];
      s.ink.rotated(hook, math.sin(s.time * 1.3 + i + row) * .14, () {
        final at = hook + Offset(0, 7 * u);
        s.ink
          ..oval(at, 10 * u, 10 * u, color.withValues(alpha: .28),
              outline: false)
          ..oval(at, 5.4 * u, 4.8 * u, color, width: u)
          ..line(
              Path()
                ..moveTo(at.dx, at.dy - 4.6 * u)
                ..lineTo(at.dx, at.dy + 4.6 * u),
              width: u * .6,
              color: const Color(0x66000000))
          ..line(
              Path()
                ..moveTo(at.dx, at.dy + 5 * u)
                ..lineTo(at.dx, at.dy + 9 * u),
              width: u,
              color: const Color(0xFFFFC928));
      });
    }
  }
  // Reflections, then paper boats with candles drifting past.
  for (var index = 0; index < 10; index++) {
    final x = s.w * ((index * .11 + .04) % 1);
    final y = s.h * (.76 + index % 4 * .055);
    final reach = (5 + math.sin(s.time * 2 + index) * 2) * u;
    s.ink.line(
        Path()
          ..moveTo(x - reach, y)
          ..lineTo(x + reach, y),
        width: u,
        color: paper[index % 4].withValues(alpha: .55));
  }
  for (var boat = 0; boat < 3; boat++) {
    final x = s.drift(.1 + boat * .36, 1.8, 10 * u);
    final at = Offset(
        x, s.h * (.80 + boat * .06) + math.sin(s.time * 1.4 + boat) * .8 * u);
    s.ink
      ..oval(at + Offset(0, -4 * u), 6 * u, 6 * u, const Color(0x55FFE27A),
          outline: false)
      ..path(
          Path()
            ..moveTo(at.dx - 6 * u, at.dy - 2 * u)
            ..lineTo(at.dx + 6 * u, at.dy - 2 * u)
            ..lineTo(at.dx + 3.6 * u, at.dy + 2 * u)
            ..lineTo(at.dx - 3.6 * u, at.dy + 2 * u)
            ..close(),
          const Color(0xFFFFB3CB),
          width: u)
      ..oval(
          at + Offset(0, -4.6 * u), 1.4 * u, 2.4 * u, const Color(0xFFFFE27A),
          outline: false);
  }
}

void _cloudCastle(_Scene s) {
  final u = s.unit;
  s.canvas.drawRect(
      Offset.zero & s.size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9CC9FF), Color(0xFFFFE3EF)],
        ).createShader(Offset.zero & s.size));
  // A rainbow behind the towers.
  const bands = [
    Color(0xFFFF8F8F),
    Color(0xFFFFC46B),
    Color(0xFFFFF08A),
    Color(0xFF9BE3A8),
    Color(0xFF95C6FF),
  ];
  for (var band = 0; band < bands.length; band++) {
    s.canvas.drawArc(
        Rect.fromCenter(
            center: s.at(.5, .74),
            width: s.w * .98 - band * 7 * u,
            height: s.h * 1.16 - band * 7 * u),
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = bands[band].withValues(alpha: .75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6 * u);
  }
  final lift = math.sin(s.time * .7) * 1.4 * u;
  final base = s.h * .72 + lift;
  void tower(double x, double width, double height, Color roof) {
    final cx = s.w * x;
    s.ink
      ..box(
          Rect.fromLTWH(cx - width * u / 2, base - height * u, width * u,
              height * u + 4 * u),
          u,
          const Color(0xFFFFFAF2))
      ..path(
          Path()
            ..moveTo(cx - (width / 2 + 3) * u, base - height * u)
            ..lineTo(cx, base - (height + width * 1.2) * u)
            ..lineTo(cx + (width / 2 + 3) * u, base - height * u)
            ..close(),
          roof)
      ..box(
          Rect.fromCenter(
              center: Offset(cx, base - height * u * .72),
              width: 4 * u,
              height: 7 * u),
          2 * u,
          const Color(0xFF6A7FB8),
          width: u);
    final pole = Offset(cx, base - (height + width * 1.2) * u);
    final wave = math.sin(s.time * 4 + x * 8) * 1.2 * u;
    s.ink
      ..line(
          Path()
            ..moveTo(pole.dx, pole.dy)
            ..lineTo(pole.dx, pole.dy - 7 * u),
          width: u)
      ..path(
          Path()
            ..moveTo(pole.dx, pole.dy - 7 * u)
            ..lineTo(pole.dx + 8 * u, pole.dy - 5.4 * u + wave)
            ..lineTo(pole.dx, pole.dy - 3 * u)
            ..close(),
          AppColors.yellow,
          width: u * .8);
  }

  s.ink.box(Rect.fromLTRB(s.w * .16, base - 22 * u, s.w * .84, base + 4 * u), u,
      const Color(0xFFF4ECFA));
  tower(.16, 14, 34, const Color(0xFFFF8FB1));
  tower(.84, 14, 34, const Color(0xFFFF8FB1));
  tower(.32, 12, 46, const Color(0xFF8F9CF0));
  tower(.68, 12, 46, const Color(0xFF8F9CF0));
  for (final (y, spread) in const [(.80, 7.0), (.92, 0.0)]) {
    s.clump([
      for (var ball = 0; ball < 9; ball++)
        (
          Offset(
              s.w * ball / 8 +
                  math.sin(s.time * .5 + ball + y * 9) * 1.6 * u +
                  spread * u,
              s.h * y + (ball % 2) * 3 * u),
          (10 + ball % 3 * 2) * u
        ),
    ], y < .9 ? const Color(0xFFFFF3F8) : Colors.white);
  }
  s.ink.box(Rect.fromLTWH(-4, s.h * .93, s.w + 8, s.h * .1), 0, Colors.white,
      outline: false);
}

void _aurora(_Scene s) {
  final u = s.unit;
  s
    ..fill(const Color(0xFF10234A))
    ..stars(26, .6);
  // Violet high up, green along the lower edge, as in the real sky.
  const lights = [Color(0xFFB67BFF), Color(0xFF5FC8FF), Color(0xFF4DF0B4)];
  for (var band = 0; band < 3; band++) {
    // Each curtain is a strip whose lower edge drifts and whose top fades.
    final top = s.h * (.02 + band * .06);
    double edge(double x) =>
        s.h * (.34 + band * .09) +
        math.sin(x * 5 + s.time * (.5 + band * .13) + band * 2) * 7 * u +
        math.sin(x * 11 - s.time * .7 + band) * 3 * u;
    final curtain = Path()..moveTo(0, top);
    for (var i = 0; i <= 32; i++) {
      curtain.lineTo(s.w * i / 32, edge(i / 32));
    }
    curtain
      ..lineTo(s.w, top)
      ..close();
    s.canvas.drawPath(
        curtain,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              lights[band].withValues(alpha: 0),
              lights[band].withValues(alpha: .78),
            ],
          ).createShader(Rect.fromLTRB(0, top, s.w, s.h * (.38 + band * .09))));
  }
  s.ink.path(
      Path()
        ..moveTo(0, s.h * .74)
        ..lineTo(s.w * .16, s.h * .52)
        ..lineTo(s.w * .32, s.h * .70)
        ..lineTo(s.w * .52, s.h * .56)
        ..lineTo(s.w * .70, s.h * .71)
        ..lineTo(s.w * .87, s.h * .50)
        ..lineTo(s.w, s.h * .66)
        ..lineTo(s.w, s.h)
        ..lineTo(0, s.h)
        ..close(),
      const Color(0xFF2C4A78));
  s.hill(.80, .025, 1.2, const Color(0xFFE6F2FB));
  for (final (x, scale) in const [
    (.07, 1.15),
    (.19, .8),
    (.93, 1.25),
    (.81, .85),
  ]) {
    final foot = s.at(x, .86);
    final k = u * scale;
    for (var tier = 0; tier < 3; tier++) {
      final y = foot.dy - tier * 8 * k;
      final half = (11 - tier * 2.6) * k;
      s.ink.path(
          Path()
            ..moveTo(foot.dx - half, y)
            ..lineTo(foot.dx, y - 14 * k)
            ..lineTo(foot.dx + half, y)
            ..close(),
          const Color(0xFF2E6B62));
    }
  }
}
