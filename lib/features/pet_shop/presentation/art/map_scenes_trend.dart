part of 'map_art.dart';

/// Where a prop stands: name, x, y and scale. Negative scale mirrors it.
typedef _Spot = (String, double, double, double);

/// A map assembled from [_props]. Props of [alive] are redrawn every frame.
_Theme _kit(
  _Trail trail,
  _Scene floor, {
  List<_Spot> still = const [],
  List<_Spot> alive = const [],
  required _Scene air,
}) =>
    _Theme(trail, (m) {
      floor(m);
      _place(m, still);
    }, (m) {
      _place(m, alive);
      air(m);
    });

void _place(_Map m, List<_Spot> spots) {
  for (final (name, x, y, scale) in spots) {
    m.prop(name, x, y, scale);
  }
}

void _blobs(_Map m, Color color) {
  for (final (x, y, rx, ry) in const [
    (14.0, 34.0, 30.0, 11.0),
    (90.0, 20.0, 26.0, 10.0),
    (90.0, 68.0, 26.0, 11.0),
    (8.0, 94.0, 26.0, 12.0),
    (92.0, 112.0, 24.0, 10.0),
    (22.0, 140.0, 30.0, 11.0),
    (80.0, 168.0, 32.0, 12.0),
  ]) {
    m.patch(x, y, rx, ry, color);
  }
}

void _checker(_Map m, Color color, double cell) {
  final paint = Paint()..color = color;
  for (var y = 0; y * cell < 260; y++) {
    for (var x = y % 2; x * cell < 100; x += 2) {
      m.canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
    }
  }
}

void _grid(_Map m, Color color, double cell) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = .5;
  for (var at = cell / 2; at < 260; at += cell) {
    if (at < 100) m.canvas.drawLine(Offset(at, 0), Offset(at, 260), paint);
    m.canvas.drawLine(Offset(0, at), Offset(100, at), paint);
  }
}

void _specks(_Map m, List<Color> colors, double radius) {
  for (var i = 0; i < 46; i++) {
    m.dot((i * 38.2 + 5) % 100, (i * 61.8 + 9) % 176, radius,
        colors[i % colors.length]);
  }
}

void _twinkle(_Map m, [Color color = Colors.white]) {
  for (var i = 0; i < 22; i++) {
    m.dot((i * 38.2 + 9) % 100, (i * 53.7 + 6) % 172, .55,
        color.withValues(alpha: .25 + m.wave(1.6, i * 2.1).abs() * .75));
  }
}

void _ripples(_Map m, Color color) {
  for (var i = 0; i < 13; i++) {
    final x = (i * 38.2 + 7) % 100 + m.wave(.8, i * 1.3, 2);
    final y = (i * 27.3 + 10) % 172;
    m
      ..curve([x - 4, y, x - 2, y - 1.6, x, y], color: color)
      ..curve([x, y, x + 2, y - 1.6, x + 4, y], color: color);
  }
}

final Map<String, _Theme> _trendThemes = {
  'map_boba': _kit(
    const _Trail(road: Color(0xFFF1CFA0), marks: Color(0xFF7A4B33)),
    (m) {
      m.fill(const Color(0xFFFFE9D6));
      _blobs(m, const Color(0xFFFFD6BC));
      _specks(m, const [Color(0x557A4B33), Color(0x33FFFFFF)], 1.1);
    },
    still: const [
      ('cupcake', 62, 68, .8),
      ('plant', 9, 60, 1),
      ('plant', 92, 112, 1),
    ],
    alive: const [
      ('boba_shop', 18, 40, 1.9),
      ('buddy_boba', 86, 27, 1.4),
      ('buddy_boba', 91, 70, 1),
      ('buddy_boba', 9, 98, 1.1),
      ('buddy_toast', 42, 91, .8),
      ('buddy_strawberry', 60, 114, .8),
      ('buddy_egg', 12, 132, 1),
      ('cafe', 82, 167, 1.6),
      ('buddy_boba', 20, 164, 1.5),
    ],
    air: (m) => m.flakes('fx_hearts_mini', 7, .16, rise: true),
  ),
  'map_sakura': _kit(
    const _Trail(road: Color(0xFFFFF6E4), marks: Color(0xFFFF9EBC)),
    (m) {
      m.fill(const Color(0xFFD6EDC0));
      _blobs(m, const Color(0xFFFFD3E0));
      m.ink.path(
          Path()
            ..moveTo(-2, 118)
            ..quadraticBezierTo(10, 124, 14, 134)
            ..quadraticBezierTo(18, 150, 6, 176)
            ..lineTo(-2, 176)
            ..close(),
          const Color(0xFF8AD0EC));
    },
    still: const [
      ('blossom', 12, 40, 1.8),
      ('blossom', 90, 28, 1.3),
      ('blossom', 91, 70, 1.3),
      ('blossom', 8, 98, 1.2),
      ('blossom', 62, 68, .7),
      ('blossom', 92, 113, 1.2),
      ('blossom', 26, 166, 1.4),
    ],
    alive: const [
      ('red_lantern', 30, 34, .7),
      ('buddy_kitten', 42, 91, .8),
      ('buddy_onigiri', 60, 114, .8),
      ('picnic', 82, 166, 1.3),
      ('buddy_duck', 7, 140, .7),
    ],
    air: (m) => m.flakes('fx_petals', 16, .16),
  ),
  'map_neon': _kit(
    const _Trail(road: Color(0xFF52488F), marks: Color(0xFF7CF3FF)),
    (m) {
      m.fill(const Color(0xFF2D2852));
      _grid(m, const Color(0x44A58CFF), 12);
    },
    alive: const [
      ('tower_c', 8, 46, 1.1),
      ('tower_b', 20, 46, 1.2),
      ('tower_a', 92, 30, 1),
      ('neon_heart', 80, 27, .8),
      ('neon_star', 9, 66, .9),
      ('tower_b', 92, 72, 1.1),
      ('arcade', 62, 68, .7),
      ('neon_moon', 42, 91, .8),
      ('tower_a', 6, 104, .9),
      ('street_lamp', 60, 114, .8),
      ('tower_c', 93, 118, .8),
      ('neon_heart', 12, 136, 1),
      ('boba_shop', 22, 168, 1.4),
      ('tower_b', 90, 170, 1.4),
      ('neon_star', 74, 170, .9),
    ],
    air: (m) {
      m.flakes('fx_rain', 14, .1);
      // A flying car.
      m.at(m.across(9), 8 + m.wave(1.4), 1, () {
        m
          ..glow(-5, 0, 2.4, const Color(0xFF7CF3FF))
          ..box(-4.6, -2.6, 9.2, 3, 1.4, _pink)
          ..box(-1.6, -4.6, 4, 2.4, 1, _sky, .5);
      });
    },
  ),
  'map_lofi': _kit(
    const _Trail(road: Color(0xFFE8C9A8), marks: Color(0xFF8A6BB5)),
    (m) {
      m.fill(const Color(0xFFCBB9EC));
      for (var y = 0.0; y < 260; y += 12) {
        m.curve([0, y, 50, y, 100, y],
            width: .5, color: const Color(0x55735AA6));
      }
      m
        ..patch(20, 40, 24, 10, const Color(0xFFE7D8FA))
        ..patch(82, 166, 26, 10, const Color(0xFFE7D8FA))
        ..patch(18, 162, 22, 8, const Color(0xFFE7D8FA));
    },
    still: const [
      ('books', 91, 28, 1.1),
      ('books', 9, 134, 1),
      ('cafe', 82, 166, 1.4),
    ],
    alive: const [
      ('rain_window', 19, 40, 1.7),
      ('plant', 9, 62, 1),
      ('vinyl', 91, 71, 1.1),
      ('buddy_kitten', 62, 68, .8),
      ('cassette', 42, 91, .7),
      ('desk_lamp', 9, 100, 1.1),
      ('buddy_toast', 60, 114, .8),
      ('plant', 92, 114, 1.1),
      ('cassette', 20, 163, 1.4),
    ],
    air: (m) => m.flakes('fx_notes_mini', 8, .16, rise: true),
  ),
  'map_arcade': _kit(
    const _Trail(road: Color(0xFF3E3770), marks: Color(0xFFFFE14D)),
    (m) {
      m.fill(const Color(0xFFB9A8F5));
      _checker(m, const Color(0xFFA592EE), 10);
    },
    alive: const [
      ('arcade_hall', 18, 42, 1.8),
      ('arcade', 84, 28, 1.1),
      ('arcade', 94, 28, 1.1),
      ('pixel_pal', 9, 60, .9),
      ('gamepad', 91, 68, 1.1),
      ('pixel_pal', 62, 68, .7),
      ('neon_star', 42, 91, .7),
      ('arcade', 9, 102, 1.2),
      ('pixel_pal', 60, 113, .7),
      ('neon_heart', 92, 114, 1),
      ('gamepad', 12, 133, 1.1),
      ('arcade', 10, 168, 1.2),
      ('arcade', 21, 168, 1.2),
      ('pixel_pal', 84, 166, 1.6),
    ],
    air: (m) => m.flakes('fx_coins', 9, .16),
  ),
  'map_concert': _kit(
    const _Trail(road: Color(0xFFFFB8DE), marks: Colors.white),
    (m) {
      m.fill(const Color(0xFF54418F));
      _blobs(m, const Color(0xFF6A54AB));
      _specks(m, const [Color(0x66FFD23F), Color(0x66FF9EBC)], .7);
    },
    alive: const [
      ('stage', 18, 42, 1.4),
      ('speaker', 88, 28, 1.3),
      ('speaker', 9, 62, .9),
      ('lightsticks', 90, 70, 1),
      ('buddy_star', 62, 68, .8),
      ('lightsticks', 42, 91, .7),
      ('speaker', 8, 102, 1.1),
      ('buddy_kitten', 60, 114, .8),
      ('lightsticks', 91, 114, 1),
      ('buddy_ghost', 12, 134, 1),
      ('lightsticks', 20, 164, 1.4),
      ('stage', 82, 168, 1.1),
    ],
    air: (m) {
      _twinkle(m);
      m.flakes('fx_confetti', 14, .12);
    },
  ),
  'map_picnic': _kit(
    const _Trail(road: Color(0xFFFFF0C8), marks: Color(0xFFE8A24D)),
    (m) {
      m.fill(const Color(0xFFBFE58F));
      _blobs(m, const Color(0xFFA5D775));
      for (final (x, y, color) in const [
        (58.0, 34.0, Colors.white),
        (30.0, 82.0, _pink),
        (68.0, 104.0, Colors.white),
        (40.0, 134.0, _pink),
        (62.0, 164.0, _violet),
      ]) {
        m.flower(x, y, color);
      }
    },
    still: const [
      ('round_tree', 8, 34, 1.4),
      ('round_tree', 93, 70, 1.3),
      ('round_tree', 6, 100, 1.2),
      ('round_tree', 93, 172, 1.3),
      ('picnic', 22, 44, 1.2),
      ('picnic', 20, 162, 1.3),
      ('ice_cone', 62, 68, .8),
      ('cupcake', 92, 113, .9),
    ],
    alive: const [
      ('kite', 86, 22, 1),
      ('buddy_toast', 9, 60, .9),
      ('buddy_onigiri', 42, 91, .8),
      ('buddy_strawberry', 60, 114, .8),
      ('buddy_duck', 12, 134, 1),
      ('buddy_avocado', 76, 168, 1.1),
    ],
    air: (m) => m
      ..butterfly(40, 40, _pink)
      ..butterfly(66, 100, _sun)
      ..butterfly(30, 126, _sky)
      ..cloud(m.across(40), 6, 1),
  ),
  'map_tulip': _kit(
    const _Trail(road: Color(0xFFF3DDB2), marks: Color(0xFFC98F5B)),
    (m) {
      m.fill(const Color(0xFFBCE3A0));
      const rows = [_pink, _sun, _cherry, _violet, AppColors.coral];
      for (var i = 0; i < 15; i++) {
        final y = 6.0 + i * 12;
        m.canvas.drawRect(Rect.fromLTWH(0, y, 100, 4.4),
            Paint()..color = rows[i % 5].withValues(alpha: .55));
      }
    },
    alive: const [
      ('windmill', 17, 44, 2),
      ('tulips', 88, 28, 1.2),
      ('tulips', 9, 62, 1),
      ('windmill', 92, 72, 1),
      ('tulips', 62, 68, .7),
      ('tulips', 42, 91, .7),
      ('tulips', 8, 100, 1),
      ('buddy_snail', 60, 114, .8),
      ('tulips', 92, 113, 1),
      ('buddy_duck', 12, 134, 1),
      ('tulips', 18, 164, 1.6),
      ('windmill', 84, 170, 1.4),
    ],
    air: (m) => m
      ..butterfly(38, 34, _sun)
      ..butterfly(70, 106, _pink)
      ..cloud(m.across(44), 7, 1.1),
  ),
  'map_halong': _kit(
    const _Trail(marks: Colors.white),
    (m) {
      m.fill(const Color(0xFF6CC9D8));
      _blobs(m, const Color(0xFF5ABBCD));
    },
    still: const [
      ('karst', 10, 44, 1.7),
      ('karst', 27, 40, 1),
      ('karst', 90, 30, 1.2),
      ('karst', 92, 74, 1.1),
      ('karst', 8, 104, 1.2),
      ('karst', 93, 118, 1.1),
      ('karst', 10, 172, 1.4),
      ('karst', 92, 172, 1.3),
    ],
    alive: const [
      ('junk_boat', 9, 62, .8),
      ('junk_boat', 62, 69, .8),
      ('dolphin', 42, 90, .8),
      ('buddy_whale', 60, 114, .8),
      ('junk_boat', 13, 134, 1.1),
      ('junk_boat', 72, 170, 1),
      ('dolphin', 30, 160, 1),
    ],
    air: (m) {
      _ripples(m, Colors.white70);
      m
        ..bird(m.across(18), 9, 1)
        ..bird(m.across(18, .08), 13, .8);
    },
  ),
  'map_tet': _kit(
    const _Trail(road: Color(0xFFFFE7A8), marks: _cherry),
    (m) {
      m.fill(const Color(0xFFFFC9BD));
      _blobs(m, const Color(0xFFFFB3A6));
      _specks(m, const [Color(0x88FFD23F), Color(0x88FFFFFF)], .9);
    },
    still: const [
      ('peach_tree', 12, 42, 1.8),
      ('banh_chung', 90, 28, 1.1),
      ('peach_tree', 92, 72, 1.1),
      ('red_envelope', 62, 68, .8),
      ('banh_chung', 9, 100, 1),
      ('red_envelope', 92, 114, 1),
      ('banh_chung', 14, 166, 1.3),
      ('peach_tree', 90, 170, 1.4),
    ],
    alive: const [
      ('red_lantern', 32, 32, .9),
      ('firecracker', 74, 20, .9),
      ('lion_dance', 9, 60, .8),
      ('buddy_dragonling', 42, 91, .8),
      ('red_lantern', 60, 114, .7),
      ('firecracker', 9, 134, .9),
      ('lion_dance', 70, 170, 1.1),
      ('red_lantern', 32, 168, .8),
    ],
    air: (m) => m.flakes('fx_petals', 14, .15),
  ),
  'map_dalat': _kit(
    const _Trail(road: Color(0xFFEAD0A2), marks: Color(0xFF9A7148)),
    (m) {
      m.fill(const Color(0xFFB4DDB0));
      _blobs(m, const Color(0xFF98CDA0));
    },
    still: const [
      ('villa', 18, 42, 1.4),
      ('pine', 5, 38, 1.4),
      ('pine', 33, 38, 1.1),
      ('pine', 93, 28, 1.4),
      ('pine', 83, 26, 1),
      ('villa', 91, 70, .9),
      ('pine', 6, 102, 1.3),
      ('pine', 14, 104, 1),
      ('pine', 93, 116, 1.3),
      ('villa', 84, 170, 1.2),
      ('pine', 97, 172, 1.2),
    ],
    alive: const [
      ('lavender', 9, 60, 1),
      ('lavender', 62, 68, .8),
      ('lavender', 42, 91, .8),
      ('buddy_hedgehog', 60, 114, .8),
      ('lavender', 12, 134, 1.2),
      ('lavender', 20, 163, 1.6),
    ],
    air: (m) {
      m
        ..prop('train', m.across(26, .3, 30), 11, .9)
        ..cloud(m.across(50, .5), 52, 1.1, Colors.white70)
        ..cloud(m.across(60, .1), 100, 1.2, Colors.white70)
        ..cloud(m.across(55, .8), 146, 1.1, Colors.white70);
    },
  ),
  'map_mushroom': _kit(
    const _Trail(road: Color(0xFFD9BE94), marks: Color(0xFFFFF0B8)),
    (m) {
      m.fill(const Color(0xFF4F8F78));
      _blobs(m, const Color(0xFF3F7D6A));
    },
    still: const [
      ('mushroom_house', 18, 42, 1.9),
      ('mushroom_blue', 90, 28, 1.3),
      ('mushroom_pink', 9, 62, 1),
      ('mushroom_house', 91, 72, 1.1),
      ('mushroom_blue', 62, 68, .7),
      ('mushroom_house', 9, 102, 1.1),
      ('mushroom_pink', 92, 115, 1.1),
      ('mushroom_blue', 26, 166, 1),
      ('mushroom_pink', 11, 168, 1.5),
      ('mushroom_house', 84, 170, 1.7),
    ],
    alive: const [
      ('buddy_snail', 42, 91, .8),
      ('buddy_hedgehog', 60, 114, .8),
      ('buddy_dragonfly', 12, 134, 1),
    ],
    air: (m) {
      for (var i = 0; i < 16; i++) {
        final x = (i * 38.2 + 4) % 100 + m.wave(.7, i * 1.0, 4);
        final y = (i * 47.1 + 12) % 172 + m.wave(1, i * 2.0, 3);
        m
          ..glow(x, y, 1.9, const Color(0xFFFFF08A))
          ..dot(x, y, .6, const Color(0xFFFFF6B8));
      }
    },
  ),
  'map_bakery': _kit(
    const _Trail(road: Color(0xFFE9B878), marks: Colors.white),
    (m) {
      m.fill(const Color(0xFFFFF1D6));
      _checker(m, const Color(0xFFFFE4BD), 12.5);
    },
    still: const [
      ('bakery', 18, 42, 1.8),
      ('cupcake', 90, 28, 1.3),
      ('croissant', 9, 59, 1),
      ('cake_slice', 62, 68, .8),
      ('croissant', 42, 90, .8),
      ('cupcake', 9, 100, 1.1),
      ('croissant', 91, 112, 1.1),
      ('cake_slice', 13, 134, 1.1),
    ],
    alive: const [
      ('cake', 91, 71, 1),
      ('buddy_toast', 60, 114, .8),
      ('cake', 20, 166, 1.6),
      ('buddy_toast', 72, 168, 1),
      ('buddy_baozi', 90, 168, 1.2),
    ],
    air: (m) => m.flakes('fx_donuts', 8, .17),
  ),
  'map_foodie': _kit(
    const _Trail(road: Color(0xFFF7D79A), marks: Color(0xFFD9583A)),
    (m) {
      m.fill(const Color(0xFFFFD9A8));
      _blobs(m, const Color(0xFFFFC98C));
    },
    still: const [
      ('sushi', 9, 60, .9),
      ('pizza', 62, 68, .8),
      ('sushi', 91, 112, 1),
      ('pizza', 11, 134, 1.1),
    ],
    alive: const [
      ('food_cart', 18, 42, 1.8),
      ('pho', 88, 27, 1.2),
      ('buddy_baozi', 91, 70, 1),
      ('buddy_onigiri', 42, 91, .8),
      ('pho', 10, 99, 1),
      ('buddy_egg', 60, 114, .8),
      ('food_cart', 82, 170, 1.5),
      ('pho', 20, 165, 1.4),
    ],
    air: (m) {
      m
        ..prop('red_lantern', 42, 34, .6)
        ..prop('red_lantern', 97, 50, .6)
        ..prop('red_lantern', 28, 90, .6);
    },
  ),
  'map_halloween': _kit(
    const _Trail(road: Color(0xFF8C74B8), marks: Color(0xFFFFB13D)),
    (m) {
      m.fill(const Color(0xFF4A3F78));
      _blobs(m, const Color(0xFF3D3366));
      m.ink.oval(const Offset(84, 11), 7, 7, const Color(0xFFFFE9A0));
    },
    alive: const [
      ('haunted_house', 18, 44, 1.7),
      ('pumpkin', 88, 32, 1.1),
      ('pumpkin', 9, 61, 1),
      ('buddy_ghost', 90, 70, 1.1),
      ('pumpkin', 62, 68, .7),
      ('buddy_bat', 42, 90, .8),
      ('haunted_house', 8, 104, .9),
      ('buddy_ghost', 60, 114, .8),
      ('pumpkin', 92, 113, 1.1),
      ('buddy_bat', 12, 132, 1),
      ('pumpkin', 12, 167, 1.3),
      ('pumpkin', 27, 169, .8),
      ('haunted_house', 86, 171, 1.4),
    ],
    air: (m) {
      _twinkle(m, _sun);
      m.flakes('fx_candy', 7, .15);
    },
  ),
  'map_xmas': _kit(
    const _Trail(road: Color(0xFFF7E3D0), marks: _cherry),
    (m) {
      m.fill(const Color(0xFFCFE8F6));
      _blobs(m, Colors.white);
    },
    still: const [
      ('gifts', 27, 44, .9),
      ('gifts', 62, 68, .7),
      ('candy_cane', 7, 62, 1.1),
      ('gifts', 91, 112, 1.1),
      ('candy_cane', 92, 71, 1.1),
      ('gifts', 27, 168, .9),
    ],
    alive: const [
      ('xmas_tree', 12, 42, 1.7),
      ('snowman', 88, 29, 1.2),
      ('buddy_star', 42, 90, .7),
      ('xmas_tree', 9, 103, 1.1),
      ('buddy_kitten', 60, 114, .8),
      ('snowman', 12, 135, 1),
      ('xmas_tree', 12, 171, 1.3),
      ('snowman', 74, 170, 1),
      ('xmas_tree', 91, 172, 1.5),
    ],
    air: (m) {
      for (var i = 0; i < 26; i++) {
        final t = m.loop(9 + i % 4 * 2.0, i * .377);
        m.dot((i * 38.2 + 3) % 100 + m.wave(1, i * 1.0, 2), t * 176, .9,
            Colors.white);
      }
    },
  ),
  'map_pool': _kit(
    const _Trail(marks: Colors.white),
    (m) {
      m.fill(const Color(0xFF6FD9F0));
      _checker(m, const Color(0xFF63CFE8), 8);
      m.ink
        ..path(
            Path()
              ..moveTo(-2, -2)
              ..lineTo(40, -2)
              ..cubicTo(38, 22, 34, 46, -2, 48)
              ..close(),
            const Color(0xFFFFE3AE))
        ..path(
            Path()
              ..moveTo(102, 146)
              ..cubicTo(76, 148, 66, 158, 64, 262)
              ..lineTo(102, 262)
              ..close(),
            const Color(0xFFFFE3AE));
    },
    still: const [
      ('parasol', 11, 26, 1.2),
      ('ice_cone', 10, 42, .8),
      ('parasol', 88, 172, 1.3),
    ],
    alive: const [
      ('pool_slide', 26, 44, 1),
      ('palm', 97, 26, 1.2),
      ('flamingo', 86, 28, .9),
      ('ring_pink', 9, 64, 1),
      ('buddy_duck', 91, 69, 1),
      ('ring_sun', 62, 67, .7),
      ('buddy_duck', 42, 91, .8),
      ('flamingo', 10, 100, 1),
      ('ring_pink', 60, 112, .7),
      ('flamingo', 91, 114, -.9),
      ('buddy_whale', 12, 134, 1),
      ('ring_sun', 14, 164, 1.3),
      ('palm', 97, 160, 1.2),
    ],
    air: (m) => _ripples(m, Colors.white),
  ),
  'map_school': _kit(
    const _Trail(road: Color(0xFFFFE9B0), marks: Color(0xFF6C8FD6)),
    (m) {
      m.fill(const Color(0xFFFAFCFF));
      _grid(m, const Color(0x668CCBFF), 6);
      m.curve(const [13, 0, 13, 130, 13, 260],
          width: .7, color: const Color(0x88FF7F8E));
    },
    still: const [
      ('blackboard', 90, 28, 1),
      ('books', 9, 60, 1),
      ('books', 91, 112, 1),
      ('blackboard', 10, 134, 1),
    ],
    alive: const [
      ('school', 20, 42, 1.5),
      ('pencil', 91, 71, 1.1),
      ('buddy_onigiri', 62, 68, .8),
      ('buddy_duck', 42, 91, .8),
      ('pencil', 9, 101, 1.1),
      ('buddy_avocado', 60, 114, .8),
      ('school_bus', 20, 164, 1.5),
      ('school', 83, 169, 1.2),
    ],
    air: (m) => m.flakes('fx_letters', 8, .17, rise: true),
  ),
  'map_moon': _kit(
    const _Trail(road: Color(0xFFF1EFFF), marks: Color(0xFF8D86D6)),
    (m) {
      m.fill(const Color(0xFF9FA3CF));
      _blobs(m, const Color(0xFF8D91C2));
    },
    still: const [
      ('crater', 28, 40, 1),
      ('crater', 8, 60, 1),
      ('crater', 62, 68, .7),
      ('crater', 91, 114, 1),
      ('crater', 28, 134, .9),
      ('crater', 30, 168, 1),
      ('crater', 68, 172, .9),
    ],
    alive: const [
      ('rocket', 12, 42, 1.8),
      ('earth', 88, 22, 1.1),
      ('rover', 90, 71, 1),
      ('astronaut', 42, 91, .8),
      ('moon_flag', 7, 102, 1.1),
      ('buddy_ufo', 60, 112, .8),
      ('buddy_moon', 11, 132, 1),
      ('astronaut', 14, 166, 1.5),
      ('rocket', 88, 170, 1.4),
    ],
    air: (m) => _twinkle(m),
  ),
  'map_zodiac': _kit(
    const _Trail(road: Color(0xFFFFD98A), marks: Color(0xFFC0392F)),
    (m) {
      m.fill(const Color(0xFFF7E3BE));
      _blobs(m, const Color(0xFFF2D29C));
      m.ink.oval(const Offset(18, 26), 15, 15, const Color(0xFFFFB04D));
      m.ink.oval(const Offset(18, 26), 11, 11, const Color(0xFFFFD98A),
          width: .5);
    },
    // Twelve animals racing for their place, first at the finish line.
    alive: const [
      ('pet_rat', 18, 37, 1.5),
      ('pet_ox', 66, 21, .8),
      ('pet_tiger', 90, 28, 1.1),
      ('pet_cat', 9, 62, 1),
      ('pet_dragon', 91, 72, 1.1),
      ('pet_snake', 61, 69, .8),
      ('pet_horse', 42, 92, .8),
      ('pet_goat', 8, 102, 1),
      ('pet_monkey', 60, 115, .8),
      ('pet_rooster', 92, 115, 1),
      ('pet_dog', 14, 136, 1.1),
      ('pet_pig', 20, 168, 1.4),
      ('red_lantern', 34, 20, .6),
      ('lion_dance', 84, 170, 1.3),
    ],
    air: (m) => m.flakes('fx_coins', 6, .13),
  ),
  'map_vapor': _kit(
    const _Trail(road: Color(0xFF6B3FA8), marks: Color(0xFF7CF3FF)),
    (m) {
      m.canvas.drawRect(
          Offset.zero & const Size(100, 260),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFB2D9), Color(0xFFC79CF5), Color(0xFF8FC4FF)],
            ).createShader(const Rect.fromLTWH(0, 0, 100, 176)));
      _grid(m, const Color(0x55FFFFFF), 10);
    },
    still: const [
      ('column', 8, 62, 1),
      ('column', 92, 72, 1.1),
      ('column', 7, 102, 1.1),
      ('column', 93, 116, 1.1),
      ('column', 12, 168, 1.5),
      ('column', 28, 170, 1),
    ],
    alive: const [
      ('retro_sun', 18, 40, 1.5),
      ('palm', 90, 30, 1.5),
      ('dolphin', 62, 67, .7),
      ('cassette', 42, 91, .7),
      ('gamepad', 60, 113, .6),
      ('dolphin', 14, 132, 1),
      ('palm', 94, 170, 1.7),
      ('retro_sun', 78, 170, .9),
    ],
    air: (m) => m.flakes('fx_sparkles', 12, .17),
  ),
};
