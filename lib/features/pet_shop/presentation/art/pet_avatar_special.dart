part of 'pet_avatar.dart';

/// Portraits that cannot be bought, only earned in the journey, from the
/// easiest to the hardest.
const specialAvatarIds = [
  'avt_sprout',
  'avt_chef',
  'avt_rain',
  'avt_detective',
  'avt_pirate',
  'avt_ninja',
  'avt_wizard',
  'avt_idol',
  'avt_astronaut',
  'avt_angel',
  'avt_dragonking',
  'avt_rainbow',
];

const _gold = Color(0xFFFFC62E);
const _goldLight = Color(0xFFFFE9A3);
const _ink = AppColors.ink;

/// How a portrait is put together. [ground] and [sparkle] draw in the 100×100
/// circle; [behind] and [front] in the units of the pet, around the pet.
class _Special {
  const _Special({
    required this.pet,
    required this.ground,
    required this.view,
    this.loadout = const {},
    this.happy = true,
    this.tail = true,
    this.behind,
    this.front,
    this.sparkle,
    this.ring,
  });

  final String pet;
  final void Function(Canvas canvas) ground;

  /// The square of the drawing that fills the circle.
  final Rect view;
  final Map<String, String> loadout;
  final bool happy;

  /// Whether the tail shows; cropped by the circle it only looks like a stray
  /// spike beside the face.
  final bool tail;
  final void Function(InkCanvas ink)? behind;
  final void Function(InkCanvas ink)? front;
  final void Function(Canvas canvas)? sparkle;
  final (Color, Color)? ring;
}

const _epicRing = (Color(0xFFB18CFF), Color(0xFFEBDDFF));
const _goldRing = (_gold, Color(0xFFFFF3C4));

const _specials = <String, _Special>{
  'avt_sprout': _Special(
    pet: 'pet_capy',
    view: Rect.fromLTWH(20, -10, 160, 160),
    ground: _meadow,
    front: _bigSprout,
  ),
  'avt_chef': _Special(
    pet: 'pet_miu',
    view: Rect.fromLTWH(8, -32, 184, 184),
    loadout: {'head': 'acc_chef'},
    ground: _gingham,
    front: _chefKit,
    tail: false,
  ),
  'avt_rain': _Special(
    pet: 'pet_frog',
    view: Rect.fromLTWH(8, -10, 184, 184),
    ground: _rainyDay,
    behind: _rainHood,
    front: _rainCoat,
  ),
  'avt_detective': _Special(
    pet: 'pet_fox',
    view: Rect.fromLTWH(10, -16, 180, 180),
    happy: false,
    ground: _mystery,
    front: _detectiveKit,
    tail: false,
  ),
  'avt_pirate': _Special(
    pet: 'pet_shibo',
    view: Rect.fromLTWH(14, -22, 172, 172),
    loadout: {'head': 'acc_pirate'},
    happy: false,
    ground: _openSea,
    front: _eyePatch,
  ),
  'avt_ninja': _Special(
    pet: 'pet_panda',
    view: Rect.fromLTWH(8, -8, 184, 184),
    happy: false,
    ground: _ninjaNight,
    behind: _bandTails,
    front: _ninjaMask,
    ring: _epicRing,
  ),
  'avt_wizard': _Special(
    pet: 'pet_owl',
    view: Rect.fromLTWH(1, -40, 198, 198),
    loadout: {'head': 'acc_wizard'},
    ground: _magicSky,
    front: _wizardRobe,
    sparkle: _magicDust,
    ring: _epicRing,
  ),
  'avt_idol': _Special(
    pet: 'pet_bunny',
    view: Rect.fromLTWH(5, -24, 190, 190),
    ground: _stageLights,
    front: _headset,
    sparkle: _glitter,
    ring: (Color(0xFFFF7FB0), Color(0xFFFFE0EC)),
  ),
  'avt_astronaut': _Special(
    pet: 'pet_pingo',
    view: Rect.fromLTWH(-16, -26, 232, 232),
    ground: _outerSpace,
    behind: _helmetBack,
    front: _helmet,
    ring: (Color(0xFF7FC4FF), Color(0xFFE1F2FF)),
  ),
  'avt_angel': _Special(
    pet: 'pet_unicorn',
    view: Rect.fromLTWH(-9, -36, 218, 218),
    ground: _heaven,
    behind: _angelBack,
    front: _haloFront,
    sparkle: _glitter,
    ring: _goldRing,
  ),
  'avt_dragonking': _Special(
    pet: 'pet_dragon',
    view: Rect.fromLTWH(-9, -38, 218, 218),
    loadout: {'head': 'acc_crown'},
    ground: _royalRays,
    behind: _royalCape,
    front: _ermine,
    tail: false,
    sparkle: _glitter,
    ring: _goldRing,
  ),
  'avt_rainbow': _Special(
    pet: 'pet_deery',
    view: Rect.fromLTWH(0, -26, 200, 200),
    loadout: {'head': 'acc_flower'},
    ground: _rainbowSky,
    front: _antlerStars,
    sparkle: _glitter,
    ring: _goldRing,
  ),
};

void _paintSpecial(Canvas canvas, _Special special) {
  special.ground(canvas);
  final view = special.view;
  canvas
    ..save()
    ..scale(100 / view.width)
    ..translate(-view.left, -view.top);
  final ink = InkCanvas(canvas);
  special.behind?.call(ink);
  canvas.save();
  if (!special.tail) {
    canvas
      ..clipRect(
        const Rect.fromLTRB(148, 124, 260, 260),
        clipOp: ui.ClipOp.difference,
      )
      ..clipRect(
        const Rect.fromLTRB(160, 107, 260, 260),
        clipOp: ui.ClipOp.difference,
      );
  }
  paintPet(
    canvas,
    petId: special.pet,
    pose: PetPose(mood: special.happy ? PetMood.happy : PetMood.calm),
    loadout: special.loadout,
  );
  canvas.restore();
  special.front?.call(ink);
  canvas.restore();
  special.sparkle?.call(canvas);
  if (special.ring case (final color, final light)?) {
    canvas
      ..drawCircle(const Offset(50, 50), 46.6, _stroke(color, 5))
      ..drawCircle(const Offset(50, 50), 46.6, _stroke(light, 1.6))
      ..drawCircle(const Offset(50, 50), 43.7, _stroke(_ink, 1.1));
  }
}

// ── Small shared pieces ─────────────────────────────────────────────────────

Paint _fill(Color color) => Paint()..color = color;

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _sheet(Canvas canvas, List<Color> colors) => canvas.drawRect(
      const Rect.fromLTWH(-50, -50, 200, 200),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(const Rect.fromLTWH(0, 0, 100, 100)),
    );

/// A four-pointed twinkle.
Path _twinkle(Offset at, double r) {
  final path = Path()..moveTo(at.dx, at.dy - r);
  for (final (cx, cy) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
    path.quadraticBezierTo(at.dx, at.dy, at.dx + cx * r, at.dy + cy * r);
  }
  return path..close();
}

Path _star(Offset at, double r, [double turn = 0]) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final angle = -math.pi / 2 + turn + i * math.pi / 5;
    final reach = i.isEven ? r : r * .5;
    final point = at + Offset(math.cos(angle), math.sin(angle)) * reach;
    i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

void _twinkles(Canvas canvas, Color color, List<(double, double, double)> at) {
  for (final (x, y, r) in at) {
    canvas.drawPath(_twinkle(Offset(x, y), r), _fill(color));
  }
}

void _cloud(Canvas canvas, Offset at, double k, Color color) {
  final paint = _fill(color);
  canvas
    ..drawCircle(at + Offset(-7 * k, 0), 5 * k, paint)
    ..drawCircle(at + Offset(0, -3 * k), 7 * k, paint)
    ..drawCircle(at + Offset(8 * k, 0), 5.5 * k, paint)
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(at.dx - 12 * k, at.dy, at.dx + 13.5 * k, at.dy + 5 * k),
        Radius.circular(3 * k),
      ),
      paint,
    );
}

void _rays(Canvas canvas, Color color, {int count = 14, Offset? from}) {
  final centre = from ?? const Offset(50, 52);
  for (var i = 0; i < count; i++) {
    final a = i * 2 * math.pi / count;
    final half = math.pi / count / 2;
    canvas.drawPath(
      Path()
        ..moveTo(centre.dx, centre.dy)
        ..lineTo(centre.dx + math.cos(a - half) * 90,
            centre.dy + math.sin(a - half) * 90)
        ..lineTo(centre.dx + math.cos(a + half) * 90,
            centre.dy + math.sin(a + half) * 90)
        ..close(),
      _fill(color),
    );
  }
}

void _magicDust(Canvas canvas) => _twinkles(canvas, _goldLight, const [
      (15, 40, 5),
      (85, 34, 6),
      (81, 62, 3.4),
      (20, 66, 3.2),
    ]);

void _glitter(Canvas canvas) => _twinkles(canvas, Colors.white, const [
      (14, 36, 5),
      (86, 33, 5.6),
      (90, 58, 3.2),
      (11, 60, 3.4),
      (27, 14, 3),
      (74, 13, 3),
    ]);

// ── Easy: sprout and chef ───────────────────────────────────────────────────

void _meadow(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFCFF3FF), Color(0xFFE9FBD6)]);
  canvas
    ..drawCircle(const Offset(80, 24), 9, _fill(const Color(0xFFFFE08A)))
    ..drawOval(
        const Rect.fromLTWH(-20, 62, 90, 70), _fill(const Color(0xFFB5E58F)))
    ..drawOval(
        const Rect.fromLTWH(40, 68, 90, 70), _fill(const Color(0xFF93D672)));
  _cloud(canvas, const Offset(19, 30), .8, Colors.white);
  for (final (x, y) in const [(12.0, 72.0), (88.0, 76.0), (20.0, 84.0)]) {
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      canvas.drawCircle(Offset(x + math.cos(a) * 2.6, y + math.sin(a) * 2.6),
          1.9, _fill(Colors.white));
    }
    canvas.drawCircle(Offset(x, y), 1.7, _fill(_gold));
  }
}

void _bigSprout(InkCanvas ink) {
  const green = Color(0xFF7CD05B);
  ink.limb(
    Path()
      ..moveTo(100, 44)
      ..quadraticBezierTo(98, 32, 100, 22),
    5,
    green,
  );
  for (final (side, tilt) in const [(-1.0, .12), (1.0, -.1)]) {
    ink.rotated(const Offset(100, 24), side * tilt, () {
      double x(double d) => 100 + side * d;
      ink
        ..path(
          Path()
            ..moveTo(100, 25)
            ..cubicTo(x(8), -2, x(34), -6, x(44), 2)
            ..cubicTo(x(42), 22, x(22), 34, 100, 25)
            ..close(),
          green,
        )
        ..line(
          Path()
            ..moveTo(x(9), 19)
            ..quadraticBezierTo(x(22), 14, x(31), 9),
          width: 2.4,
          color: const Color(0xFF3F8F3A),
        );
    });
  }
  // A drop of dew.
  ink.oval(const Offset(80, 13), 3.4, 3.8, const Color(0xFFDDF6FF), width: 1.6);
}

void _gingham(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFFFF4E3), Color(0xFFFFF4E3)]);
  final stripe = _fill(const Color(0x66FFA7A0));
  for (var i = 0; i < 100; i += 20) {
    canvas
      ..drawRect(Rect.fromLTWH(i.toDouble(), 0, 10, 100), stripe)
      ..drawRect(Rect.fromLTWH(0, i.toDouble(), 100, 10), stripe);
  }
}

void _chefKit(InkCanvas ink) {
  const red = Color(0xFFF2605A);
  // Neckerchief, white jacket below it.
  ink
    ..path(
      Path()
        ..moveTo(62, 126)
        ..quadraticBezierTo(100, 142, 138, 126)
        ..quadraticBezierTo(150, 150, 150, 176)
        ..lineTo(50, 176)
        ..quadraticBezierTo(50, 150, 62, 126)
        ..close(),
      Colors.white,
    )
    ..path(
      Path()
        ..moveTo(66, 122)
        ..quadraticBezierTo(100, 140, 134, 122)
        ..quadraticBezierTo(136, 132, 128, 136)
        ..quadraticBezierTo(100, 148, 72, 136)
        ..quadraticBezierTo(64, 132, 66, 122)
        ..close(),
      red,
    );
  // A wooden spoon with a heart of sauce.
  ink.rotated(const Offset(162, 112), .12, () {
    ink
      ..box(const Rect.fromLTWH(153, 108, 8, 64), 4, const Color(0xFFD69A5B))
      ..oval(const Offset(157, 98), 13, 16, const Color(0xFFE8B377))
      ..oval(const Offset(157, 99), 7.5, 9.5, red, outline: false);
  });
}

// ── Rare: rain, detective, pirate ───────────────────────────────────────────

void _rainyDay(Canvas canvas) {
  _sheet(canvas, const [Color(0xFF8CC8F2), Color(0xFFCDEBFF)]);
  final drop = _stroke(Colors.white, 2.2);
  for (final (x, y) in const [
    (10.0, 36.0), (20.0, 14.0), (32.0, 6.0), (68.0, 5.0), //
    (82.0, 16.0), (90.0, 38.0), (6.0, 60.0), (95.0, 62.0), (50.0, 3.0),
  ]) {
    canvas.drawLine(Offset(x, y), Offset(x - 2, y + 7), drop);
  }
  _cloud(canvas, const Offset(13, 27), .8, const Color(0xFFF4FAFF));
  _cloud(canvas, const Offset(87, 28), .8, const Color(0xFFF4FAFF));
}

const _raincoat = Color(0xFFFFD23F);

void _rainHood(InkCanvas ink) {
  // The hood follows the two eye bumps.
  final hood = Path()
    ..moveTo(100, 30)
    ..cubicTo(108, 14, 146, 12, 152, 42)
    ..cubicTo(182, 56, 184, 112, 158, 138)
    ..lineTo(42, 138)
    ..cubicTo(16, 112, 18, 56, 48, 42)
    ..cubicTo(54, 12, 92, 14, 100, 30)
    ..close();
  ink
    ..path(hood, _raincoat)
    ..path(
      Path()
        ..moveTo(100, 44)
        ..cubicTo(112, 28, 140, 26, 143, 52)
        ..cubicTo(170, 62, 172, 108, 150, 130)
        ..lineTo(50, 130)
        ..cubicTo(28, 108, 30, 62, 57, 52)
        ..cubicTo(60, 26, 88, 28, 100, 44)
        ..close(),
      const Color(0xFFE59E16),
      width: 2.4,
    );
}

void _rainCoat(InkCanvas ink) {
  ink
    ..path(
      Path()
        ..moveTo(52, 124)
        ..quadraticBezierTo(100, 146, 148, 124)
        ..cubicTo(164, 146, 168, 180, 168, 200)
        ..lineTo(32, 200)
        ..cubicTo(32, 180, 36, 146, 52, 124)
        ..close(),
      _raincoat,
    )
    ..line(
      Path()
        ..moveTo(100, 138)
        ..lineTo(100, 200),
      width: 2.8,
    )
    ..oval(const Offset(109, 152), 4.2, 4.2, Colors.white, width: 2.2);
}

void _mystery(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFFFD98A), Color(0xFFFFB860)]);
  final print = _fill(const Color(0x59A15A1E));
  for (final (x, y, turn) in const [
    (13.0, 40.0, .5), (22.0, 22.0, .8), (80.0, 16.0, 2.0), //
    (90.0, 34.0, 2.5), (9.0, 64.0, .1), (93.0, 60.0, 3.0),
  ]) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn)
      ..drawOval(const Rect.fromLTWH(-3, -1, 6, 5), print);
    for (final toe in const [-3.2, 0.0, 3.2]) {
      canvas.drawCircle(Offset(toe, -3.4 - (toe == 0 ? .9 : 0)), 1.4, print);
    }
    canvas.restore();
  }
}

void _detectiveKit(InkCanvas ink) {
  const cloth = Color(0xFFC08A55);
  const dark = Color(0xFF8A5A30);
  // Deerstalker between the ears: brims front and back, flaps tied on top.
  ink
    ..path(
      Path()
        ..moveTo(60, 50)
        ..cubicTo(60, 8, 140, 8, 140, 50)
        ..close(),
      cloth,
    )
    ..line(
      Path()
        ..moveTo(78, 48)
        ..quadraticBezierTo(78, 26, 90, 20)
        ..moveTo(122, 48)
        ..quadraticBezierTo(122, 26, 110, 20)
        ..moveTo(65, 34)
        ..quadraticBezierTo(100, 26, 135, 34),
      width: 2.6,
      color: dark,
    )
    ..path(
      Path()
        ..moveTo(52, 50)
        ..quadraticBezierTo(100, 32, 148, 50)
        ..quadraticBezierTo(150, 64, 138, 62)
        ..quadraticBezierTo(100, 50, 62, 62)
        ..quadraticBezierTo(50, 64, 52, 50)
        ..close(),
      dark,
    );
  for (final side in const [-1.0, 1.0]) {
    ink.path(
      Path()
        ..moveTo(100, 16)
        ..quadraticBezierTo(100 + side * 14, 2, 100 + side * 20, 12)
        ..quadraticBezierTo(100 + side * 20, 24, 100, 16)
        ..close(),
      const Color(0xFFE8574F),
      width: 2.6,
    );
  }
  ink.oval(const Offset(100, 16), 5, 5, const Color(0xFFE8574F), width: 2.6);
  // The magnifier makes one eye huge.
  const lens = Offset(125, 90);
  ink
    ..limb(
      Path()
        ..moveTo(145, 111)
        ..lineTo(159, 127),
      9,
      dark,
    )
    ..oval(lens, 29, 29, _gold)
    ..oval(lens, 22, 22, const Color(0xFFEAF8FF), width: 2.6)
    ..oval(lens, 13, 15, _ink, outline: false)
    ..oval(lens + const Offset(4.5, -5.5), 4.8, 4.8, Colors.white,
        outline: false)
    ..oval(lens + const Offset(-4, 6), 2.4, 2.4, Colors.white, outline: false);
}

void _openSea(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFFFDDA6), Color(0xFFFFC2A1)]);
  canvas.drawCircle(const Offset(50, 48), 34, _fill(const Color(0xFFFFEFC2)));
  for (final (top, color) in const [
    (62.0, Color(0xFF6FC7E8)),
    (72.0, Color(0xFF3FA6D6)),
    (83.0, Color(0xFF2B86BD)),
  ]) {
    final wave = Path()..moveTo(-6, 110);
    wave.lineTo(-6, top);
    for (var x = -6.0; x < 106; x += 14) {
      wave.quadraticBezierTo(x + 7, top - 7, x + 14, top);
    }
    canvas.drawPath(
        wave
          ..lineTo(110, 110)
          ..close(),
        _fill(color));
  }
  final gull = _stroke(_ink, 1.5);
  for (final (x, y) in const [(14.0, 36.0), (86.0, 32.0)]) {
    canvas.drawPath(
      Path()
        ..moveTo(x - 5, y)
        ..quadraticBezierTo(x - 2, y - 4, x, y)
        ..quadraticBezierTo(x + 2, y - 4, x + 5, y),
      gull,
    );
  }
}

void _eyePatch(InkCanvas ink) {
  ink
    ..line(
      Path()
        ..moveTo(47, 72)
        ..quadraticBezierTo(80, 70, 126, 54),
      width: 3.6,
    )
    ..path(
      Path()
        ..moveTo(62, 74)
        ..quadraticBezierTo(78, 68, 92, 74)
        ..quadraticBezierTo(94, 98, 78, 100)
        ..quadraticBezierTo(62, 98, 62, 74)
        ..close(),
      const Color(0xFF33343B),
    )
    ..line(
      Path()
        ..moveTo(68, 79)
        ..quadraticBezierTo(74, 76, 80, 77),
      width: 2.4,
      color: const Color(0xFF7A7C88),
    )
    // Striped shirt and red scarf.
    ..path(
      Path()
        ..moveTo(64, 124)
        ..quadraticBezierTo(100, 142, 136, 124)
        ..quadraticBezierTo(140, 136, 128, 139)
        ..quadraticBezierTo(100, 150, 72, 139)
        ..quadraticBezierTo(60, 136, 64, 124)
        ..close(),
      const Color(0xFFE8574F),
    );
  for (final dot in const [
    Offset(78, 135), Offset(92, 139), Offset(108, 139), Offset(122, 135), //
  ]) {
    ink.oval(dot, 2.4, 2.4, Colors.white, outline: false);
  }
}

// ── Epic: ninja, wizard, idol, astronaut ────────────────────────────────────

void _ninjaNight(Canvas canvas) {
  _sheet(canvas, const [Color(0xFF2C3E78), Color(0xFF6A63B5)]);
  canvas
    ..drawCircle(const Offset(50, 42), 37, _fill(const Color(0x33FFF3C4)))
    ..drawCircle(const Offset(50, 42), 31, _fill(const Color(0xFFFFF0B8)));
  // Bamboo on both sides.
  for (final (x, tilt) in const [(12.0, .08), (90.0, -.1)]) {
    canvas
      ..save()
      ..translate(x, 60)
      ..rotate(tilt)
      ..drawLine(const Offset(0, -60), const Offset(0, 60),
          _stroke(const Color(0xFF63B96B), 5));
    for (final y in const [-28.0, -8.0, 12.0]) {
      canvas.drawLine(Offset(-2.5, y), Offset(2.5, y),
          _stroke(const Color(0xFF357A45), 1.6));
    }
    canvas.restore();
  }
  final blade = _ninjaStar(const Offset(20, 73), 7, .9);
  canvas
    ..drawPath(blade, _fill(Colors.white))
    ..drawPath(blade, _stroke(_ink, 1.3))
    ..drawCircle(const Offset(20, 73), 1.5, _fill(_ink));
  _twinkles(canvas, _goldLight, const [(76, 15, 4), (24, 44, 3), (88, 44, 3)]);
}

Path _ninjaStar(Offset at, double r, double turn) {
  final path = Path();
  for (var i = 0; i < 8; i++) {
    final a = turn + i * math.pi / 4;
    final p = at + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * .36);
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

/// The outline every round head shares.
final _roundHeadPath = Path()
  ..moveTo(100, 42)
  ..cubicTo(140, 42, 160, 64, 158, 92)
  ..cubicTo(156, 120, 130, 130, 100, 130)
  ..cubicTo(70, 130, 44, 120, 42, 92)
  ..cubicTo(40, 64, 60, 42, 100, 42)
  ..close();

const _ninjaRed = Color(0xFFF0524F);

void _bandTails(InkCanvas ink) {
  for (final (dy, dx) in const [(-10.0, 34.0), (14.0, 30.0)]) {
    ink.path(
      Path()
        ..moveTo(148, 62)
        ..quadraticBezierTo(160, 58 + dy, 148 + dx, 56 + dy * 1.6)
        ..lineTo(150 + dx, 68 + dy * 1.6)
        ..quadraticBezierTo(164, 72 + dy, 150, 72)
        ..close(),
      _ninjaRed,
    );
  }
}

void _ninjaMask(InkCanvas ink) {
  final canvas = ink.canvas;
  Path within(Path shape) =>
      Path.combine(PathOperation.intersect, _roundHeadPath, shape);
  ink
    ..path(
      within(Path()
        ..moveTo(30, 104)
        ..quadraticBezierTo(100, 90, 170, 104)
        ..lineTo(170, 140)
        ..lineTo(30, 140)
        ..close()),
      const Color(0xFF3B4C8C),
    )
    ..line(
      Path()
        ..moveTo(60, 114)
        ..quadraticBezierTo(80, 110, 92, 114)
        ..moveTo(140, 116)
        ..quadraticBezierTo(124, 112, 112, 117),
      width: 2.4,
      color: const Color(0xFF24305F),
    )
    ..path(
      within(Path()
        ..moveTo(30, 58)
        ..quadraticBezierTo(100, 44, 170, 58)
        ..lineTo(170, 74)
        ..quadraticBezierTo(100, 60, 30, 74)
        ..close()),
      _ninjaRed,
    )
    ..box(const Rect.fromLTWH(82, 47, 36, 20), 6, const Color(0xFFDDE5F0),
        width: 2.8);
  canvas.drawPath(_star(const Offset(100, 57), 7), _fill(_ninjaRed));
  // Rosy above the mask.
  for (final x in const [58.0, 142.0]) {
    ink.oval(Offset(x, 98), 6, 3.6, const Color(0xB3FF9FA8), outline: false);
  }
}

void _magicSky(Canvas canvas) {
  _sheet(canvas, const [Color(0xFF4B2E91), Color(0xFFC07BE8)]);
  canvas
    ..drawCircle(const Offset(82, 22), 10, _fill(const Color(0xFFFFE9A3)))
    ..drawCircle(const Offset(78, 19), 8.6, _fill(const Color(0xFF6B45AC)));
  _cloud(canvas, const Offset(12, 78), 1.2, const Color(0x99FFD9F5));
  _cloud(canvas, const Offset(90, 80), 1.2, const Color(0x99FFD9F5));
  for (final (x, y, r) in const [
    (22.0, 22.0, 4.0), (12.0, 52.0, 3.0), (90.0, 48.0, 3.0), //
  ]) {
    canvas.drawPath(_star(Offset(x, y), r, .2), _fill(_gold));
  }
}

void _wizardRobe(InkCanvas ink) {
  const robe = Color(0xFF5B49C9);
  for (final side in const [-1.0, 1.0]) {
    double x(double d) => 100 + side * d;
    ink.path(
      Path()
        ..moveTo(100, 134)
        ..quadraticBezierTo(x(26), 134, x(44), 122)
        ..quadraticBezierTo(x(66), 140, x(70), 180)
        ..lineTo(x(18), 180)
        ..close(),
      robe,
    );
  }
  ink.path(_star(const Offset(100, 138), 12), _gold, width: 2.8);
}

void _stageLights(Canvas canvas) {
  _sheet(canvas, const [Color(0xFF8C5BE0), Color(0xFFFF8FBF)]);
  for (final (from, to, color) in const [
    (10.0, 42.0, Color(0x55FFF3B0)),
    (90.0, 58.0, Color(0x55B9F3FF)),
    (50.0, 50.0, Color(0x44FFFFFF)),
  ]) {
    canvas.drawPath(
      Path()
        ..moveTo(from, -6)
        ..lineTo(to + 26, 100)
        ..lineTo(to - 26, 100)
        ..close(),
      _fill(color),
    );
  }
  for (final (x, y, r, turn) in const [
    (13.0, 70.0, 5.0, -.3), (88.0, 72.0, 5.4, .3), (20.0, 46.0, 3.4, .3), //
  ]) {
    canvas
      ..save()
      ..translate(x, y)
      ..rotate(turn)
      ..drawPath(PetAvatarPainter._heart(r), _fill(Colors.white))
      ..restore();
  }
}

void _headset(InkCanvas ink) {
  const pink = Color(0xFFFF5F9E);
  ink
    ..line(
      Path()
        ..moveTo(43, 88)
        ..cubicTo(40, 26, 160, 26, 157, 88),
      width: 12,
    )
    ..line(
      Path()
        ..moveTo(43, 88)
        ..cubicTo(40, 26, 160, 26, 157, 88),
      width: 6,
      color: pink,
    )
    ..line(
      Path()
        ..moveTo(44, 100)
        ..quadraticBezierTo(48, 126, 76, 121),
      width: 4,
    )
    ..oval(const Offset(79, 120), 7, 6, const Color(0xFF454652), width: 2.6);
  for (final side in const [-1.0, 1.0]) {
    ink
      ..box(
          Rect.fromCenter(
              center: Offset(100 + side * 59, 90), width: 21, height: 34),
          10,
          pink)
      ..path(_star(Offset(100 + side * 59, 90), 7), Colors.white,
          outline: false);
  }
  // A star under one eye and a sparkling bow.
  ink
    ..path(_star(const Offset(128, 104), 7.5, .2), _gold, width: 2)
    ..path(
      Path()
        ..moveTo(100, 138)
        ..lineTo(70, 124)
        ..quadraticBezierTo(62, 140, 72, 154)
        ..close(),
      const Color(0xFF8FD8FF),
    )
    ..path(
      Path()
        ..moveTo(100, 138)
        ..lineTo(130, 124)
        ..quadraticBezierTo(138, 140, 128, 154)
        ..close(),
      const Color(0xFF8FD8FF),
    )
    ..oval(const Offset(100, 138), 8, 8, _gold);
}

void _outerSpace(Canvas canvas) {
  _sheet(canvas, const [Color(0xFF151B4F), Color(0xFF4A3F9E)]);
  // A ringed planet and a small moon.
  canvas
    ..drawCircle(const Offset(84, 22), 9, _fill(const Color(0xFFFFB36B)))
    ..drawCircle(const Offset(86.5, 19.5), 3, _fill(const Color(0xFFFFD3A0)))
    ..save()
    ..translate(84, 22)
    ..rotate(-.4)
    ..drawOval(const Rect.fromLTWH(-14, -3.4, 28, 6.8),
        _stroke(const Color(0xFFFFE7C2), 2))
    ..restore()
    ..drawCircle(const Offset(13, 26), 5, _fill(const Color(0xFF8FE3D0)))
    ..drawOval(
        const Rect.fromLTWH(-20, 78, 140, 60), _fill(const Color(0xFFB9BEE6)));
  _twinkles(canvas, Colors.white, const [
    (28, 12, 3.6), (8, 46, 3.4), (93, 48, 3.6), (62, 7, 2.6), //
  ]);
  for (final (x, y) in const [(44.0, 9.0), (18.0, 40.0), (90.0, 62.0)]) {
    canvas.drawCircle(Offset(x, y), 1, _fill(Colors.white));
  }
}

const _dome = Offset(100, 82);

void _helmetBack(InkCanvas ink) {
  for (final side in const [-1.0, 1.0]) {
    ink.box(
      Rect.fromCenter(
          center: Offset(100 + side * 76, 88), width: 20, height: 36),
      8,
      const Color(0xFFFF8A5B),
    );
  }
  ink.oval(_dome, 74, 72, const Color(0xFFDDF1FF), width: 4);
}

void _helmet(InkCanvas ink) {
  // The suit, then the white collar the glass rests in.
  ink
    ..path(
      Path()
        ..moveTo(44, 140)
        ..cubicTo(28, 156, 26, 190, 26, 206)
        ..lineTo(174, 206)
        ..cubicTo(174, 190, 172, 156, 156, 140)
        ..close(),
      const Color(0xFFF6F8FC),
    )
    ..box(const Rect.fromLTWH(44, 134, 112, 20), 10, const Color(0xFFD3DCEB))
    ..box(const Rect.fromLTWH(86, 160, 28, 16), 5, const Color(0xFF5BC0F0),
        width: 2.6);
  final glass = Path()
    ..addOval(Rect.fromCenter(center: _dome, width: 148, height: 144));
  ink.canvas
    ..save()
    ..clipRect(const Rect.fromLTRB(0, -20, 200, 136))
    ..drawPath(glass, _fill(const Color(0x2289D3FF)))
    ..drawPath(glass, _stroke(_ink, 11))
    ..drawPath(glass, _stroke(Colors.white, 5.5))
    ..restore()
    ..drawArc(Rect.fromCenter(center: _dome, width: 122, height: 118), 3.45,
        .75, false, _stroke(const Color(0xD9FFFFFF), 7))
    ..drawArc(Rect.fromCenter(center: _dome, width: 122, height: 118), 4.38, .1,
        false, _stroke(const Color(0xD9FFFFFF), 7));
}

// ── Legendary: angel, dragon king, rainbow ──────────────────────────────────

void _heaven(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFFFE28A), Color(0xFFFFD1E8)]);
  _rays(canvas, const Color(0x80FFFFFF), count: 16);
  canvas.drawCircle(const Offset(50, 48), 34, _fill(const Color(0x99FFFBE6)));
  for (final (x, y, k) in const [
    (14.0, 86.0, 1.5), (86.0, 86.0, 1.5), (50.0, 95.0, 1.8), //
  ]) {
    _cloud(canvas, Offset(x, y), k, Colors.white);
  }
}

void _angelBack(InkCanvas ink) {
  // Two big wings of three rows of feathers.
  for (final side in const [-1.0, 1.0]) {
    double x(double d) => 100 + side * d;
    ink
      ..path(
        Path()
          ..moveTo(x(40), 142)
          ..cubicTo(x(52), 96, x(66), 58, x(92), 44)
          ..cubicTo(x(98), 60, x(96), 70, x(93), 76)
          ..cubicTo(x(98), 86, x(94), 98, x(88), 102)
          ..cubicTo(x(92), 112, x(84), 124, x(77), 126)
          ..cubicTo(x(74), 140, x(58), 150, x(40), 150)
          ..close(),
        Colors.white,
      )
      ..line(
        Path()
          ..moveTo(x(93), 76)
          ..quadraticBezierTo(x(80), 82, x(70), 94)
          ..moveTo(x(88), 102)
          ..quadraticBezierTo(x(76), 106, x(66), 116),
        width: 2.6,
        color: const Color(0xFFBFC8E6),
      );
  }
  _haloRing(ink, back: true);
}

/// The horn grows through the halo.
void _haloRing(InkCanvas ink, {required bool back}) {
  const rect = Rect.fromLTRB(66, 3, 134, 27);
  final start = back ? math.pi : 0.0;
  ink.canvas
    ..drawArc(rect, start, math.pi, false, _stroke(_ink, 13))
    ..drawArc(rect, start, math.pi, false, _stroke(_gold, 7))
    ..drawArc(rect.translate(0, -1), start + .3, math.pi - .6, false,
        _stroke(_goldLight, 2.2));
}

void _haloFront(InkCanvas ink) {
  _haloRing(ink, back: false);
  // A heart locket.
  ink.canvas
    ..save()
    ..translate(100, 142);
  ink.path(PetAvatarPainter._heart(11), const Color(0xFFFF7FA5), width: 3);
  ink.canvas.restore();
}

void _royalRays(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFC8283A), Color(0xFF8E1230)]);
  _rays(canvas, const Color(0xFFFFB92E), count: 12);
  canvas
    ..drawCircle(const Offset(50, 52), 33, _fill(const Color(0xFFFFE08A)))
    ..drawCircle(const Offset(50, 52), 33, _stroke(const Color(0xFFE79A12), 2));
  // Lucky clouds left and right.
  for (final side in const [-1.0, 1.0]) {
    final x = 50 + side * 36;
    canvas.drawPath(
      Path()
        ..moveTo(x - side * 9, 78)
        ..cubicTo(x - side * 9, 68, x + side * 6, 66, x + side * 6, 75)
        ..cubicTo(x + side * 6, 81, x - side * 2, 81, x - side * 1, 76),
      _stroke(Colors.white, 2.6),
    );
  }
}

void _royalCape(InkCanvas ink) {
  for (final side in const [-1.0, 1.0]) {
    double x(double d) => 100 + side * d;
    ink
      ..path(
        Path()
          ..moveTo(100, 112)
          ..lineTo(x(52), 112)
          ..cubicTo(x(84), 116, x(94), 150, x(98), 210)
          ..lineTo(100, 210)
          ..close(),
        const Color(0xFF7B4FD0),
      )
      ..line(
        Path()
          ..moveTo(x(74), 134)
          ..cubicTo(x(82), 146, x(86), 170, x(88), 200),
        width: 4,
        color: _gold,
      );
  }
}

void _ermine(InkCanvas ink) {
  // One scalloped collar, dotted, closed by a jewel.
  final collar = Path()..moveTo(48, 124);
  collar.quadraticBezierTo(100, 150, 152, 124);
  const edge = [
    (160.0, 140.0), (142.0, 156.0), (120.0, 165.0), (100.0, 167.0), //
    (80.0, 165.0), (58.0, 156.0), (40.0, 140.0), (48.0, 124.0),
  ];
  var from = const Offset(152, 124);
  for (final (x, y) in edge) {
    final to = Offset(x, y);
    final out = Offset.lerp(from, to, .5)! - const Offset(100, 100);
    final control = const Offset(100, 100) + out * 1.18;
    collar.quadraticBezierTo(control.dx, control.dy, x, y);
    from = to;
  }
  ink.path(collar..close(), Colors.white);
  for (final (x, y) in const [
    (60.0, 142.0), (78.0, 151.0), (122.0, 151.0), (140.0, 142.0), //
  ]) {
    ink.oval(Offset(x, y), 2.6, 4, _ink, outline: false);
  }
  ink
    ..oval(const Offset(100, 150), 12, 12, _gold)
    ..oval(const Offset(100, 150), 6.5, 6.5, const Color(0xFF3FC1A5),
        width: 2.2)
    ..oval(const Offset(98, 148), 1.8, 1.8, Colors.white, outline: false);
}

const _rainbow = [
  Color(0xFFFF8A8A),
  Color(0xFFFFB870),
  Color(0xFFFFE680),
  Color(0xFFA8E6A1),
  Color(0xFF8FD3FF),
  Color(0xFFC9AEFF),
];

void _rainbowSky(Canvas canvas) {
  _sheet(canvas, const [Color(0xFFFFF1C9), Color(0xFFFFDDF0)]);
  for (var i = 0; i < _rainbow.length; i++) {
    canvas.drawCircle(const Offset(50, 60), 58 - i * 6, _fill(_rainbow[i]));
  }
  canvas.drawCircle(const Offset(50, 60), 22, _fill(const Color(0xFFF3FBFF)));
  for (final (x, y, k) in const [
    (13.0, 86.0, 1.5), (87.0, 86.0, 1.5), (50.0, 97.0, 1.6), //
  ]) {
    _cloud(canvas, Offset(x, y), k, Colors.white);
  }
}

void _antlerStars(InkCanvas ink) {
  for (final (x, y, color) in const [
    (60.0, 12.0, Color(0xFFFF8FB2)),
    (82.0, 15.0, _gold),
    (140.0, 12.0, Color(0xFF8FD3FF)),
    (118.0, 15.0, _gold),
  ]) {
    ink.path(_star(Offset(x, y), 9.5, x < 100 ? -.2 : .2), color, width: 2.4);
  }
  // A rainbow scarf.
  final scarf = Path()
    ..moveTo(62, 116)
    ..quadraticBezierTo(100, 138, 138, 116)
    ..quadraticBezierTo(148, 130, 138, 141)
    ..quadraticBezierTo(100, 160, 62, 141)
    ..quadraticBezierTo(52, 130, 62, 116)
    ..close();
  ink.path(scarf, _rainbow.last);
  ink.canvas
    ..save()
    ..clipPath(scarf);
  for (var i = 0; i < _rainbow.length; i++) {
    final y = 118.0 + i * 4.6;
    ink.canvas.drawPath(
      Path()
        ..moveTo(48, y - 3)
        ..quadraticBezierTo(100, y + 20, 152, y - 3),
      _stroke(_rainbow[i], 5.2),
    );
  }
  ink.canvas.restore();
  ink.line(scarf, width: 3.4);
}
