part of 'background_art.dart';

const _trendScenes = <String?, void Function(_Scene)>{
  'bg_cafe': _cafe,
  'bg_boba': _bobaBar,
  'bg_neon': _neonCity,
  'bg_lofi': _lofiRoom,
  'bg_rooftop': _rooftop,
  'bg_vapor': _vaporwave,
  'bg_arcade': _arcadeRoom,
  'bg_concert': _concert,
  'bg_tulip': _tulipField,
  'bg_lavender': _lavenderHills,
  'bg_balloons': _balloonSky,
  'bg_halong': _haLong,
  'bg_tet': _tet,
  'bg_train': _trainStreet,
  'bg_mushroom': _mushroomWood,
  'bg_picnic': _picnicDay,
  'bg_halloween': _halloween,
  'bg_xmas': _christmas,
  'bg_pool': _poolParty,
  'bg_school': _schoolYard,
  'bg_moon': _moonBase,
  'bg_champion': _championStadium,
};

extension on _Scene {
  /// [x] and [y] are fractions of the scene, [k] a scale in scene units.
  void prop(String name, double x, double y, double k) =>
      paintSceneProp(canvas, name, at(x, y), k * unit, time);

  /// Repeats props every [gap] units, so wide web stages are not left bare.
  void row(List<String> names, double y, double k, double gap,
      {double shift = .5}) {
    final count = math.max(1, (w / (gap * unit)).round());
    for (var i = 0; i < count + 1; i++) {
      prop(names[i % names.length], (i + shift) / count, y, k);
    }
  }

  void ramp(List<Color> colors) => canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(Offset.zero & size));

  void floor(double top, Color color) => ink.path(
      Path()..addRect(Rect.fromLTRB(-w, h * top, w * 2, h * 2)), color);

  void planks(double top, Color color) {
    floor(top, color);
    for (var i = 1; i < 4; i++) {
      final y = h * (top + (1 - top) * i / 4);
      ink.line(
          Path()
            ..moveTo(0, y)
            ..lineTo(w, y),
          width: .5 * unit,
          color: AppColors.ink.withValues(alpha: .25));
    }
  }

  void tiles(double top, Color a, Color b) {
    floor(top, a);
    final cell = 9 * unit;
    for (var row = 0; h * top + row * cell < h; row++) {
      for (var x = row % 2; x * cell < w; x += 2) {
        canvas.drawRect(
            Rect.fromLTWH(
                x * cell, h * top + row * cell + ink.stroke / 2, cell, cell),
            Paint()..color = b);
      }
    }
  }

  void sea(double top, Color color) {
    floor(top, color);
    for (var i = 0; i < 14; i++) {
      final x = w * ((i * .381 + .05) % 1) + math.sin(time + i) * 2 * unit;
      final y = h * (top + .05 + (1 - top) * ((i * .29) % 1));
      ink.line(
          Path()
            ..moveTo(x - 5 * unit, y)
            ..quadraticBezierTo(x - 2.5 * unit, y - 2 * unit, x, y)
            ..quadraticBezierTo(x + 2.5 * unit, y - 2 * unit, x + 5 * unit, y),
          width: .8 * unit,
          color: Colors.white70);
    }
  }

  void flakes(String effect, int count, double k, {bool rise = false}) {
    for (var i = 0; i < count; i++) {
      final t = (time * (.07 + i % 3 * .015) + i * .377) % 1;
      canvas
        ..save()
        ..translate(
            w * ((i * .381 + .06) % 1) + math.sin(time + i * 2) * 4 * unit,
            h * ((rise ? 1 - t : t) * 1.16 - .08))
        ..rotate(math.sin(time * 1.2 + i * 1.7) * .5)
        ..scale(k * unit);
      paintEffectPiece(InkCanvas(canvas), effect, i, time);
      canvas.restore();
    }
  }
}

void _cafe(_Scene s) => s
  ..fill(const Color(0xFFFFE9CF))
  ..planks(.74, const Color(0xFFD9A273))
  ..row(const ['fairy_lights'], .14, 2.2, 60)
  ..prop('rain_window', .2, .62, 2.3)
  ..prop('cafe', .84, .82, 2.5)
  ..prop('plant', .1, .92, 1.8)
  ..prop('cake_slice', .3, .95, 1);

void _bobaBar(_Scene s) => s
  ..fill(const Color(0xFFFFD9E6))
  ..tiles(.76, const Color(0xFFFFF6EC), const Color(0xFFFFC2D6))
  ..row(const ['bunting'], .14, 2.2, 60)
  ..prop('boba_shop', .17, .82, 2.5)
  ..prop('buddy_boba', .88, .9, 2.8)
  ..prop('buddy_boba', .72, .8, 1.6)
  ..flakes('fx_hearts_mini', 7, .26, rise: true);

void _neonCity(_Scene s) => s
  ..ramp(const [Color(0xFF221C47), Color(0xFF6A3C8E)])
  ..stars(24, .4)
  ..row(const ['tower_c', 'tower_b', 'tower_a', 'tower_b'], .8, 2, 24)
  ..floor(.8, const Color(0xFF3A3166))
  ..prop('neon_heart', .14, .94, 2)
  ..prop('neon_star', .87, .94, 2)
  ..flakes('fx_rain', 14, .16);

void _lofiRoom(_Scene s) => s
  ..fill(const Color(0xFFB9A4E3))
  ..planks(.76, const Color(0xFF9A74B8))
  ..row(const ['fairy_lights'], .12, 2, 56)
  ..prop('rain_window', .2, .66, 2.5)
  ..prop('desk_lamp', .86, .56, 1.7)
  ..prop('vinyl', .86, .76, 1.9)
  ..prop('books', .14, .94, 1.6)
  ..prop('buddy_kitten', .86, .95, 1.5)
  ..flakes('fx_notes_mini', 6, .26, rise: true);

void _rooftop(_Scene s) => s
  ..ramp(const [Color(0xFFFF9E80), Color(0xFFFFD9A0)])
  ..prop('retro_sun', .5, .5, 1.8)
  ..row(const ['tower_a', 'tower_b', 'tower_c'], .78, 1.6, 21)
  ..planks(.78, const Color(0xFFB98A6A))
  ..row(const ['fairy_lights'], .2, 2.4, 62)
  ..prop('plant', .1, .93, 2)
  ..prop('parasol', .88, .92, 2.2);

void _vaporwave(_Scene s) {
  s
    ..ramp(const [Color(0xFF7A4BC0), Color(0xFFFF9ED0)])
    ..stars(20, .4)
    ..prop('retro_sun', .5, .66, 2.6)
    ..floor(.64, const Color(0xFF4A2F8C));
  final paint = Paint()
    ..color = const Color(0xFF7CF3FF)
    ..strokeWidth = .6 * s.unit;
  for (var i = -12; i <= 12; i++) {
    s.canvas.drawLine(s.at(.5 + i * .05, .645), s.at(.5 + i * .26, 1), paint);
  }
  for (var i = 0; i < 6; i++) {
    final t = (i + s.time * .5 % 1) / 6;
    final y = s.h * (.645 + t * t * .36);
    s.canvas.drawLine(Offset(0, y), Offset(s.w, y), paint);
  }
  s
    ..prop('palm', .1, .84, 2.8)
    ..prop('palm', .9, .84, -2.8)
    ..prop('column', .22, .92, 1.6)
    ..prop('column', .8, .92, 1.6);
}

void _arcadeRoom(_Scene s) => s
  ..fill(const Color(0xFF55479C))
  ..tiles(.78, const Color(0xFF8F7BEA), const Color(0xFF7460D6))
  ..row(const ['arcade', 'arcade', 'neon_star'], .82, 2.3, 27)
  ..row(const ['pixel_pal'], .26, 1.5, 38)
  ..prop('gamepad', .13, .96, 1.6)
  ..prop('gamepad', .88, .96, 1.6)
  ..flakes('fx_coins', 7, .24);

void _concert(_Scene s) => s
  ..ramp(const [Color(0xFF2B2154), Color(0xFF7A4BA8)])
  ..stars(18, .3)
  ..prop('stage', .5, .76, 3)
  ..floor(.8, const Color(0xFF44357A))
  ..prop('speaker', .1, .84, 2.5)
  ..prop('speaker', .9, .84, 2.5)
  ..row(const ['lightsticks'], 1.02, 1.7, 32)
  ..flakes('fx_confetti', 14, .2);

void _tulipField(_Scene s) => s
  ..fill(const Color(0xFFC6EBFA))
  ..cloud(.1, .14, 1)
  ..cloud(.6, .24, .8)
  ..hill(.62, .03, .5, const Color(0xFFA9DC8C))
  ..prop('windmill', .18, .68, 2.7)
  ..prop('windmill', .84, .66, 1.7)
  ..floor(.7, const Color(0xFF8DCB74))
  ..row(const ['tulips'], .82, 1.5, 24, shift: .1)
  ..row(const ['tulips'], .95, 1.9, 30);

void _lavenderHills(_Scene s) => s
  ..ramp(const [Color(0xFFFFD6C4), Color(0xFFEBD3FF)])
  ..ink.oval(s.at(.78, .22), 9 * s.unit, 9 * s.unit, const Color(0xFFFFC65C))
  ..hill(.56, .05, 1.8, const Color(0xFFC3AEEB))
  ..prop('villa', .16, .66, 1.9)
  ..hill(.68, .03, 4, const Color(0xFFA68CE0))
  ..row(const ['lavender'], .84, 1.6, 27, shift: .1)
  ..row(const ['lavender'], .98, 2, 34)
  ..flakes('fx_butterflies', 5, .2);

void _balloonSky(_Scene s) {
  s
    ..ramp(const [Color(0xFF9FD8FF), Color(0xFFFFE9D6)])
    ..cloud(.05, .5, 1.1)
    ..cloud(.55, .16, .8)
    ..hill(.8, .05, 1.2, const Color(0xFFE9B98A))
    ..hill(.9, .03, 4, const Color(0xFFD99B6C));
  for (final (name, x, y, k) in const [
    ('balloon_pink', .14, .62, 2.1),
    ('balloon_sun', .86, .52, 2.3),
    ('balloon_sky', .32, .3, 1.0),
    ('balloon_sun', .66, .28, .9),
    ('balloon_sky', .92, .86, 1.2),
  ]) {
    s.prop(name, x, y + math.sin(s.time * .6 + x * 9) * .02, k);
  }
}

void _haLong(_Scene s) => s
  ..ramp(const [Color(0xFFBDE9F2), Color(0xFFFFF0D6)])
  ..cloud(.3, .14, .9)
  ..row(const ['karst'], .62, 1.6, 26, shift: .2)
  ..sea(.6, const Color(0xFF5CC0D2))
  ..prop('karst', .1, .8, 2.6)
  ..prop('karst', .93, .78, 2.3)
  ..prop('junk_boat', .26, .92, 1.7)
  ..prop('junk_boat', .8, .95, 2)
  ..prop('dolphin', .5, .74, 1);

void _tet(_Scene s) => s
  ..fill(const Color(0xFFFFD9B8))
  ..row(const ['red_lantern'], .3, 1.8, 30)
  ..planks(.76, const Color(0xFFD9774D))
  ..prop('peach_tree', .15, .86, 2.6)
  ..prop('banh_chung', .69, .84, 1.1)
  ..prop('lion_dance', .86, .97, 1.7)
  ..prop('red_envelope', .3, .96, 1)
  ..flakes('fx_petals', 12, .22);

void _trainStreet(_Scene s) {
  final x = s.drift(.2, 9, 70 * s.unit) / s.w;
  s
    ..fill(const Color(0xFFCDEBFA))
    ..cloud(.2, .14, .9)
    ..row(const ['cafe', 'bakery', 'boba_shop'], .7, 1.9, 33)
    ..floor(.7, const Color(0xFFD9C7A8))
    ..floor(.86, const Color(0xFF9C8B78))
    ..prop('train', x, .86, 2.2)
    ..prop('street_lamp', .07, .98, 2.2)
    ..prop('street_lamp', .94, .98, 2.2);
}

void _mushroomWood(_Scene s) => s
  ..ramp(const [Color(0xFF3C6E78), Color(0xFF7DC1A0)])
  ..row(const ['pine'], .7, 2.4, 20)
  ..hill(.7, .03, 1, const Color(0xFF4F9A78))
  ..prop('mushroom_house', .16, .86, 2.8)
  ..prop('mushroom_pink', .87, .84, 2.3)
  ..prop('mushroom_blue', .74, .92, 1.3)
  ..prop('buddy_snail', .32, .96, 1.1)
  ..flakes('fx_sparkles', 10, .22, rise: true);

void _picnicDay(_Scene s) => s
  ..fill(const Color(0xFFBFE8FF))
  ..cloud(.05, .16, 1)
  ..cloud(.62, .1, .7)
  ..hill(.64, .04, 2.6, const Color(0xFFB9E28E))
  ..prop('kite', .8, .4, 1.8)
  ..prop('round_tree', .1, .78, 2.7)
  ..prop('round_tree', .94, .74, 2)
  ..floor(.76, const Color(0xFF9BD374))
  ..prop('picnic', .82, .95, 2.2)
  ..prop('buddy_toast', .2, .95, 1.6);

void _halloween(_Scene s) => s
  ..ramp(const [Color(0xFF2E2552), Color(0xFFB0638C)])
  ..stars(20, .4)
  ..ink.oval(s.at(.72, .22), 11 * s.unit, 11 * s.unit, const Color(0xFFFFE9A0))
  ..prop('haunted_house', .18, .78, 2.7)
  ..hill(.78, .02, 1, const Color(0xFF54427F))
  ..prop('pumpkin', .86, .9, 2.2)
  ..prop('pumpkin', .7, .84, 1.1)
  ..prop('buddy_ghost', .9, .56 + math.sin(s.time) * .02, 1.6)
  ..prop('buddy_bat', .4, .26, 1.1)
  ..prop('buddy_bat', .6, .16, .8);

void _christmas(_Scene s) => s
  ..fill(const Color(0xFFB9474A))
  ..row(const ['fairy_lights'], .13, 2.2, 60)
  ..prop('rain_window', .84, .62, 1.9)
  ..planks(.78, const Color(0xFFB57A52))
  ..prop('xmas_tree', .16, .88, 2.9)
  ..prop('gifts', .32, .95, 1.4)
  ..prop('snowman', .87, .94, 2)
  ..flakes('fx_stars', 7, .16);

void _poolParty(_Scene s) => s
  ..fill(const Color(0xFFC4EFFF))
  ..cloud(.3, .12, .8)
  ..prop('palm', .07, .6, 2.6)
  ..prop('palm', .95, .58, -2.4)
  ..prop('parasol', .76, .6, 1.7)
  ..floor(.58, const Color(0xFFFFE3AE))
  ..sea(.66, const Color(0xFF5FD2EC))
  ..prop('pool_slide', .22, .76, 1.9)
  ..prop('flamingo', .86, .86, 2.2)
  ..prop('ring_pink', .14, .94, 1.6)
  ..prop('buddy_duck', .7, .97, 1);

void _schoolYard(_Scene s) => s
  ..fill(const Color(0xFFC9ECFF))
  ..cloud(.12, .13, .9)
  ..cloud(.6, .22, .7)
  ..prop('school', .5, .72, 2.7)
  ..prop('round_tree', .06, .74, 2.3)
  ..prop('round_tree', .95, .74, 2.3)
  ..floor(.72, const Color(0xFFA9DC8C))
  ..floor(.84, const Color(0xFFB7B9C9))
  ..prop('school_bus', .85, .94, 2)
  ..prop('blackboard', .15, .96, 1.6)
  ..flakes('fx_letters', 6, .2, rise: true);

/// The prize of the winning class: a golden stage behind a podium.
void _championStadium(_Scene s) {
  s.ramp(const [Color(0xFF26408B), Color(0xFF8C6BD1), Color(0xFFFFC46B)]);
  s.stars(16, .3);
  final beam = Paint()..color = const Color(0x40FFF3B0);
  for (final (from, to) in const [(.08, .4), (.92, .6), (.3, .56), (.7, .44)]) {
    s.canvas.drawPath(
      Path()
        ..moveTo(s.w * from, -4 * s.unit)
        ..lineTo(s.w * (to + .1), s.h * .8)
        ..lineTo(s.w * (to - .1), s.h * .8)
        ..close(),
      beam,
    );
  }
  s
    ..prop('speaker', .07, .78, 2)
    ..prop('speaker', .93, .78, 2)
    ..floor(.76, const Color(0xFFE79A12))
    ..floor(.83, const Color(0xFFFFC62E));
  final base = s.at(.5, .98);
  for (final (x, height, color) in const [
    (-22.0, 13.0, Color(0xFFD5DBE3)),
    (22.0, 9.0, Color(0xFFE8A872)),
    (0.0, 19.0, Color(0xFFFFE58A)),
  ]) {
    s.ink.box(
      Rect.fromLTRB(
        base.dx + (x - 12) * s.unit,
        base.dy - height * s.unit,
        base.dx + (x + 12) * s.unit,
        base.dy + 20 * s.unit,
      ),
      2 * s.unit,
      color,
    );
  }
  for (final x in const [.2, .8]) {
    _trophy(s, s.at(x, .82));
  }
  s.flakes('fx_confetti', 18, .2);
}

void _trophy(_Scene s, Offset foot) {
  final u = s.unit;
  Offset at(double x, double y) => foot + Offset(x * u, y * u);
  const gold = Color(0xFFFFC62E);
  for (final side in const [-1.0, 1.0]) {
    s.ink.line(
      Path()
        ..moveTo(at(side * 4, -15).dx, at(0, -15).dy)
        ..cubicTo(at(side * 9, 0).dx, at(0, -15).dy, at(side * 8, 0).dx,
            at(0, -9).dy, at(side * 2, 0).dx, at(0, -8).dy),
      width: 1.3 * u,
    );
  }
  s.ink
    ..box(Rect.fromPoints(at(-1.2, -8), at(1.2, -2)), 0, gold)
    ..box(Rect.fromPoints(at(-4.5, -3), at(4.5, 0)), u, const Color(0xFF8C5A2B))
    ..path(
      Path()
        ..moveTo(at(-5, -17).dx, at(0, -17).dy)
        ..lineTo(at(5, -17).dx, at(0, -17).dy)
        ..cubicTo(at(5, 0).dx, at(0, -10).dy, at(3, 0).dx, at(0, -7).dy,
            at(0, 0).dx, at(0, -7).dy)
        ..cubicTo(at(-3, 0).dx, at(0, -7).dy, at(-5, 0).dx, at(0, -10).dy,
            at(-5, 0).dx, at(0, -17).dy)
        ..close(),
      gold,
    );
}

void _moonBase(_Scene s) => s
  ..ramp(const [Color(0xFF1F2350), Color(0xFF5A559C)])
  ..stars(34, .7)
  ..prop('earth', .78, .36, 1.5)
  ..hill(.74, .03, .8, const Color(0xFFB4B7D9))
  ..prop('crater', .32, .84, 1.4)
  ..prop('crater', .66, .95, 1.7)
  ..prop('rocket', .15, .84, 2.7)
  ..prop('astronaut', .87, .9, 2.2)
  ..prop('moon_flag', .71, .84, 1.3);
