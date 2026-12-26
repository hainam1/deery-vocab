part of 'companion_art.dart';

const _trendBuddies = <String?, void Function(InkCanvas ink, PetPose pose)>{
  'buddy_duck': _duckling,
  'buddy_kitten': _kitten,
  'buddy_turtle': _turtle,
  'buddy_hedgehog': _hedgehog,
  'buddy_snail': _snail,
  'buddy_cactus': _cactus,
  'buddy_strawberry': _strawberry,
  'buddy_avocado': _avocado,
  'buddy_toast': _toast,
  'buddy_onigiri': _onigiri,
  'buddy_boba': _bobaBuddy,
  'buddy_baozi': _baozi,
  'buddy_egg': _friedEgg,
  'buddy_cloud': _cloud,
  'buddy_moon': _moon,
  'buddy_jelly': _jelly,
  'buddy_planet': _planet,
  'buddy_ufo': _ufo,
  'buddy_whale': _whale,
  'buddy_bat': _bat,
  'buddy_dragonfly': _dragonfly,
  'buddy_dragonling': _dragonling,
};

/// These stand on the ground; every other friend hovers.
const _walkers = {
  'buddy_chick',
  'buddy_duck',
  'buddy_kitten',
  'buddy_turtle',
  'buddy_hedgehog',
  'buddy_snail',
  'buddy_cactus',
  'buddy_strawberry',
  'buddy_avocado',
  'buddy_toast',
  'buddy_onigiri',
  'buddy_boba',
  'buddy_baozi',
  'buddy_egg',
};

void _blush(InkCanvas ink, double gap, double y) {
  for (final side in _sides) {
    ink.oval(Offset(side * gap, y), 4, 2.6, const Color(0xCCFF9FA8),
        outline: false);
  }
}

void _face(InkCanvas ink, PetPose pose, double y, [double gap = 8]) {
  _eyes(ink, pose, y, gap);
  _smile(ink, y + 6, 3.4);
  _blush(ink, gap + 6, y + 6);
}

void _feet(InkCanvas ink, PetPose pose, Color color, [double y = 26]) {
  for (final side in _sides) {
    ink.oval(Offset(side * 8, y - math.max(0, side * pose.wave(4)) * 2), 6, 3.6,
        color,
        width: 2.4);
  }
}

void _duckling(InkCanvas ink, PetPose pose) {
  _feet(ink, pose, const Color(0xFFFF9A2E));
  ink
    ..path(
      Path()
        ..moveTo(-24, 6)
        ..quadraticBezierTo(-34, 2, -32, -8)
        ..quadraticBezierTo(-18, -4, 0, -2)
        ..cubicTo(26, -2, 26, 26, 2, 26)
        ..cubicTo(-14, 26, -24, 20, -24, 6)
        ..close(),
      AppColors.yellow,
    )
    ..oval(const Offset(6, -12), 18, 17, AppColors.yellow)
    ..path(
      Path()
        ..moveTo(16, -10)
        ..quadraticBezierTo(30, -14, 34, -6)
        ..quadraticBezierTo(26, 0, 16, -3)
        ..close(),
      const Color(0xFFFF9A2E),
      width: 2.6,
    )
    ..oval(const Offset(8, -15), 3, 3.6 * pose.eyeOpen, AppColors.ink,
        outline: false)
    ..oval(const Offset(2, -7), 4, 2.6, const Color(0xCCFF9FA8), outline: false)
    ..line(
      Path()
        ..moveTo(-12, 10)
        ..quadraticBezierTo(-4, 20, 8, 12),
      width: 2.8,
    )
    ..line(
      Path()
        ..moveTo(4, -28)
        ..quadraticBezierTo(2, -36, 8, -38),
      width: 2.8,
    );
}

void _kitten(InkCanvas ink, PetPose pose) {
  const fur = Color(0xFFFFF7EE);
  const patch = Color(0xFFFFB25B);
  ink
    ..limb(
      Path()
        ..moveTo(16, 22)
        ..quadraticBezierTo(34, 22, 30 + pose.wave(2) * 4, 4),
      5,
      patch,
    )
    ..box(const Rect.fromLTWH(-17, 2, 34, 27), 12, fur);
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(side * 23, -10)
        ..lineTo(side * 21, -34)
        ..lineTo(side * 5, -24)
        ..close(),
      side > 0 ? patch : const Color(0xFF4A4658),
      width: 2.8,
    );
  }
  ink.oval(const Offset(0, -8), 25, 19, fur);
  _face(ink, pose, -8, 9);
  ink
    ..oval(const Offset(0, -4), 2.2, 1.6, const Color(0xFFFF7F8E),
        outline: false)
    ..box(const Rect.fromLTWH(-12, 9, 24, 5), 2.5, AppColors.coral, width: 2)
    ..oval(const Offset(0, 15), 3.6, 3.6, AppColors.yellow, width: 1.8);
}

void _turtle(InkCanvas ink, PetPose pose) {
  const skin = Color(0xFFB5DB86);
  final step = pose.wave(3) * 2;
  for (final x in const [-16.0, 8.0]) {
    ink.oval(Offset(x + step * (x < 0 ? 1 : -1), 24), 7, 6, skin);
  }
  ink.oval(Offset(27 + pose.wave(1.4) * 1.5, 0), 14, 13, skin);
  final shell = Path()
    ..moveTo(-30, 18)
    ..cubicTo(-30, -26, 22, -26, 22, 18)
    ..close();
  ink
    ..path(shell, const Color(0xFF5DB36A))
    ..line(
      Path()
        ..moveTo(-14, -8)
        ..lineTo(-4, 2)
        ..lineTo(8, -8)
        ..moveTo(-4, 2)
        ..lineTo(-4, 16),
      width: 2.6,
      color: const Color(0xFF2E7D4A),
    )
    ..box(const Rect.fromLTWH(-32, 13, 56, 8), 4, const Color(0xFFFFE9A6),
        width: 2.6)
    ..oval(const Offset(31, -3), 2.8, 3.4, AppColors.ink, outline: false)
    ..line(
      Path()
        ..moveTo(30, 5)
        ..quadraticBezierTo(34, 8, 37, 4),
      width: 2.2,
    );
}

void _hedgehog(InkCanvas ink, PetPose pose) {
  _feet(ink, pose, const Color(0xFFE9B27C), 25);
  final spikes = Path()..moveTo(-24, 22);
  for (var i = 0; i <= 9; i++) {
    final angle = math.pi * (1.06 - i * .098) * -1;
    final at = Offset(math.cos(angle) * 30, 2 + math.sin(angle) * 32);
    final valley =
        Offset(math.cos(angle + .13) * 24, 4 + math.sin(angle + .13) * 25);
    spikes
      ..lineTo(at.dx, at.dy)
      ..lineTo(valley.dx, valley.dy);
  }
  spikes
    ..lineTo(24, 22)
    ..close();
  ink
    ..path(spikes, const Color(0xFF8A6048))
    ..path(
      Path()
        ..moveTo(-19, 8)
        ..cubicTo(-19, -14, 19, -14, 19, 8)
        ..cubicTo(19, 28, -19, 28, -19, 8)
        ..close(),
      const Color(0xFFFFE3C2),
      width: 2.8,
    );
  _face(ink, pose, 5, 8);
  ink.oval(const Offset(0, 9), 3, 2.4, AppColors.ink, outline: false);
}

void _snail(InkCanvas ink, PetPose pose) {
  const body = Color(0xFFFFE3A8);
  final stretch = pose.wave(2) * 2;
  ink
    ..path(
      Path()
        ..moveTo(-32 - stretch, 26)
        ..quadraticBezierTo(-10, 12, 14, 14)
        ..quadraticBezierTo(14, -12, 26, -12)
        ..quadraticBezierTo(40, -10, 36 + stretch, 26)
        ..close(),
      body,
    )
    ..oval(const Offset(-6, 0), 21, 20, const Color(0xFFFF9BB5));
  final swirl = Path()..moveTo(-6, 0);
  for (var i = 1; i <= 26; i++) {
    final a = i * .42;
    swirl.lineTo(-6 + math.cos(a) * i * .58, math.sin(a) * i * .56);
  }
  ink.line(swirl, width: 2.8, color: const Color(0xFFC04E72));
  for (final x in const [23.0, 33.0]) {
    ink
      ..line(
        Path()
          ..moveTo(x - 1, -10)
          ..lineTo(x + pose.wave(2, x) * 1.5, -25),
        width: 3,
      )
      ..oval(Offset(x + pose.wave(2, x) * 1.5, -27), 4.4, 4.4, Colors.white,
          width: 2.2)
      ..oval(
          Offset(x + 1 + pose.wave(2, x) * 1.5, -27), 1.8, 1.8, AppColors.ink,
          outline: false);
  }
  ink.line(
    Path()
      ..moveTo(26, 6)
      ..quadraticBezierTo(30, 10, 34, 5),
    width: 2.4,
  );
}

void _cactus(InkCanvas ink, PetPose pose) {
  const green = Color(0xFF6CC47A);
  ink.rotated(const Offset(0, 14), pose.wave(1.8) * .06, () {
    for (final side in _sides) {
      ink.limb(
        Path()
          ..moveTo(side * 12, 2)
          ..quadraticBezierTo(side * 27, 4, side * 25, -10 - side * 4),
        7,
        green,
      );
    }
    ink.box(const Rect.fromLTWH(-15, -28, 30, 46), 15, green);
    for (final (x, y) in const [(-9.0, -18.0), (9.0, -20.0), (0.0, -23.0)]) {
      ink.line(
        Path()
          ..moveTo(x, y)
          ..lineTo(x, y + 4),
        width: 1.8,
        color: Colors.white,
      );
    }
    _face(ink, pose, -8, 7);
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      ink.oval(Offset(6 + math.cos(a) * 5, -31 + math.sin(a) * 5), 4, 4,
          const Color(0xFFFF8FB1),
          width: 1.8);
    }
    ink.oval(const Offset(6, -31), 2.6, 2.6, AppColors.yellow, outline: false);
  });
  ink.path(
    Path()
      ..moveTo(-18, 10)
      ..lineTo(18, 10)
      ..lineTo(13, 29)
      ..lineTo(-13, 29)
      ..close(),
    const Color(0xFFF0915E),
  );
}

void _strawberry(InkCanvas ink, PetPose pose) {
  _feet(ink, pose, const Color(0xFFD8324A), 27);
  ink.path(
    Path()
      ..moveTo(0, -18)
      ..cubicTo(26, -28, 34, -4, 20, 12)
      ..quadraticBezierTo(10, 27, 0, 27)
      ..quadraticBezierTo(-10, 27, -20, 12)
      ..cubicTo(-34, -4, -26, -28, 0, -18)
      ..close(),
    const Color(0xFFFF5D73),
  );
  for (final (x, y) in const [
    (-15.0, -8.0),
    (0.0, -10.0),
    (15.0, -8.0),
    (-10.0, 16.0),
    (10.0, 16.0),
    (0.0, 21.0),
  ]) {
    ink.oval(Offset(x, y), 1.6, 2.4, const Color(0xFFFFE6A0), outline: false);
  }
  for (final turn in const [-1.15, -.5, .5, 1.15]) {
    ink.rotated(const Offset(0, -18), turn, () {
      ink.oval(const Offset(0, -26), 4.4, 9, const Color(0xFF6CC45B),
          width: 2.4);
    });
  }
  _face(ink, pose, 1, 8);
}

void _avocado(InkCanvas ink, PetPose pose) {
  _feet(ink, pose, const Color(0xFF5B8C3A), 28);
  Path pear(double k) => Path()
    ..moveTo(0, -32 * k)
    ..cubicTo(14 * k, -32 * k, 14 * k, -14 * k, 20 * k, -2 * k)
    ..cubicTo(32 * k, 18 * k, 16 * k, 29 * k, 0, 29 * k)
    ..cubicTo(-16 * k, 29 * k, -32 * k, 18 * k, -20 * k, -2 * k)
    ..cubicTo(-14 * k, -14 * k, -14 * k, -32 * k, 0, -32 * k)
    ..close();
  ink
    ..path(pear(1), const Color(0xFF5B8C3A))
    ..path(pear(.8), const Color(0xFFE6F2A8), outline: false)
    ..oval(const Offset(0, 13), 9.5, 9.5, const Color(0xFFA9683F), width: 2.4)
    ..oval(const Offset(-3, 10), 2.4, 2, const Color(0x99FFFFFF),
        outline: false);
  _face(ink, pose, -10, 6);
}

void _toast(InkCanvas ink, PetPose pose) {
  _feet(ink, pose, const Color(0xFFB9702C), 27);
  Path slice(double k) => Path()
    ..moveTo(-22 * k, 26 * k)
    ..lineTo(-22 * k, -2 * k)
    ..cubicTo(-36 * k, -26 * k, -10 * k, -28 * k, 0, -26 * k)
    ..cubicTo(10 * k, -28 * k, 36 * k, -26 * k, 22 * k, -2 * k)
    ..lineTo(22 * k, 26 * k)
    ..close();
  ink
    ..path(slice(1), const Color(0xFFD98A3D))
    ..path(slice(.8), const Color(0xFFFFE3AE), outline: false);
  _face(ink, pose, 2, 8);
  ink.rotated(const Offset(5, -13), .2, () {
    ink.box(const Rect.fromLTWH(-3, -19, 15, 12), 3, const Color(0xFFFFE05C),
        width: 2.4);
  });
}

void _onigiri(InkCanvas ink, PetPose pose) {
  ink
    ..path(
      Path()
        ..moveTo(0, -30)
        ..quadraticBezierTo(10, -30, 28, 10)
        ..quadraticBezierTo(34, 27, 20, 27)
        ..lineTo(-20, 27)
        ..quadraticBezierTo(-34, 27, -28, 10)
        ..quadraticBezierTo(-10, -30, 0, -30)
        ..close(),
      Colors.white,
    )
    ..box(const Rect.fromLTWH(-12, 11, 24, 18), 3, const Color(0xFF33403A));
  _face(ink, pose, -4, 8);
}

void _bobaBuddy(InkCanvas ink, PetPose pose) {
  final cup = Path()
    ..moveTo(-19, -16)
    ..lineTo(19, -16)
    ..lineTo(14, 28)
    ..lineTo(-14, 28)
    ..close();
  ink
    ..limb(
      Path()
        ..moveTo(4, -16)
        ..lineTo(10, -38),
      4.4,
      AppColors.lavender,
    )
    ..path(cup, const Color(0xFFF3CFA2));
  for (final (i, (x, y)) in const [
    (-9.0, 22.0),
    (0.0, 24.0),
    (9.0, 22.0),
    (-5.0, 16.0),
    (5.0, 16.0),
  ].indexed) {
    ink.oval(Offset(x, y - pose.wave(2, i * 1.0).abs()), 3.8, 3.8,
        const Color(0xFF5A3A2E),
        outline: false);
  }
  ink
    ..path(cup, Colors.transparent)
    ..path(
      Path()
        ..moveTo(-22, -15)
        ..cubicTo(-18, -32, 18, -32, 22, -15)
        ..close(),
      const Color(0xDDEAF7FF),
    );
  _face(ink, pose, -4, 7);
}

void _baozi(InkCanvas ink, PetPose pose) {
  final puff = 1 + pose.wave(2.4) * .03;
  for (var i = 0; i < 2; i++) {
    final t = (pose.time * .5 + i * .5) % 1;
    ink.line(
      Path()
        ..moveTo(-6.0 + i * 12, -26 - t * 12)
        ..quadraticBezierTo(
            -2.0 + i * 12, -31 - t * 12, -6.0 + i * 12, -36 - t * 12),
      width: 2.6,
      color: const Color(0xFF9FB2C4).withValues(alpha: (1 - t) * .8),
    );
  }
  ink
    ..path(
      Path()
        ..moveTo(0, -26 * puff)
        ..cubicTo(10, -18, 34 * puff, -10, 32 * puff, 12)
        ..cubicTo(30, 30, -30, 30, -32 * puff, 12)
        ..cubicTo(-34 * puff, -10, -10, -18, 0, -26 * puff)
        ..close(),
      const Color(0xFFFFF9EF),
    )
    ..line(
      Path()
        ..moveTo(0, -22)
        ..quadraticBezierTo(-4, -14, -13, -10)
        ..moveTo(0, -22)
        ..lineTo(0, -11)
        ..moveTo(0, -22)
        ..quadraticBezierTo(4, -14, 13, -10),
      width: 2.4,
    );
  _face(ink, pose, 4, 10);
}

void _friedEgg(InkCanvas ink, PetPose pose) {
  final wobble = pose.wave(2.6) * 2;
  ink
    ..path(
      Path()
        ..moveTo(-30, 4)
        ..cubicTo(-34, -18, -14, -26, -2, -22 - wobble)
        ..cubicTo(14, -32, 34, -18, 30, 0)
        ..cubicTo(40, 14, 22, 28, 8, 23 + wobble)
        ..cubicTo(-6, 32, -32, 26, -30, 4)
        ..close(),
      Colors.white,
    )
    ..oval(const Offset(0, 0), 17, 16, const Color(0xFFFFC23D), width: 2.8)
    ..oval(const Offset(-6, -9), 4, 2.4, const Color(0xAAFFFFFF),
        outline: false);
  _eyes(ink, pose, -1, 6);
  _smile(ink, 5, 3.2);
}

void _cloudShape(
    InkCanvas ink, Color color, List<(double, double, double)> of) {
  final path = Path();
  for (final (x, y, r) in of) {
    path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
  }
  ink
    ..line(path, width: ink.stroke * 2)
    ..path(path, color, outline: false);
}

void _cloud(InkCanvas ink, PetPose pose) {
  for (var i = 0; i < 3; i++) {
    final t = (pose.time * .7 + i / 3) % 1;
    ink.line(
      Path()
        ..moveTo(-12.0 + i * 12, 20 + t * 12)
        ..lineTo(-13.0 + i * 12, 25 + t * 12),
      width: 3.4,
      color: const Color(0xFF6CB9FF).withValues(alpha: 1 - t),
    );
  }
  _cloudShape(ink, Colors.white, const [
    (-18.0, 4.0, 13.0),
    (-6.0, -8.0, 15.0),
    (11.0, -6.0, 14.0),
    (20.0, 5.0, 12.0),
    (0.0, 6.0, 13.0),
  ]);
  _face(ink, pose, 0, 8);
}

void _moon(InkCanvas ink, PetPose pose) {
  ink.rotated(Offset.zero, -.2 + pose.wave(1.2) * .08, () {
    ink.path(
      Path()
        ..moveTo(8, -30)
        ..cubicTo(-36, -28, -36, 28, 8, 30)
        ..cubicTo(18, 30, 24, 26, 28, 20)
        ..cubicTo(2, 18, 0, -16, 26, -22)
        ..cubicTo(22, -27, 16, -30, 8, -30)
        ..close(),
      const Color(0xFFFFE27A),
    );
    ink
      ..line(
        Path()
          ..moveTo(-17, -4)
          ..quadraticBezierTo(-13, 0, -9, -4),
        width: 2.8,
      )
      ..line(
        Path()
          ..moveTo(-8, 8)
          ..quadraticBezierTo(-4, 11, -1, 7),
        width: 2.4,
      )
      ..oval(const Offset(-17, 5), 4, 2.6, const Color(0xCCFF9FA8),
          outline: false)
      ..path(starPath(Offset(20, pose.wave(2) * 2), 8), Colors.white,
          width: 2.2);
  });
}

void _jelly(InkCanvas ink, PetPose pose) {
  final pulse = pose.wave(2.4);
  for (final (i, x) in const [-15.0, -5.0, 5.0, 15.0].indexed) {
    ink.limb(
      Path()
        ..moveTo(x, 4)
        ..quadraticBezierTo(x + pose.wave(2.4, i * 1.0) * 6, 16,
            x - pose.wave(2.4, i * 1.0) * 4, 30 - pulse * 2),
      3.4,
      const Color(0xFFC7A2F5),
    );
  }
  ink
    ..path(
      Path()
        ..moveTo(-26 - pulse, 6)
        ..cubicTo(-28, -36, 28, -36, 26 + pulse, 6)
        ..quadraticBezierTo(17, 12, 13, 6)
        ..quadraticBezierTo(6, 13, 0, 6)
        ..quadraticBezierTo(-6, 13, -13, 6)
        ..quadraticBezierTo(-17, 12, -26 - pulse, 6)
        ..close(),
      const Color(0xFFDDBEFF),
    )
    ..oval(const Offset(-11, -18), 5, 3, const Color(0xAAFFFFFF),
        outline: false);
  _face(ink, pose, -7, 8);
}

void _planet(InkCanvas ink, PetPose pose) {
  Path ring(double from, double sweep) => Path()
    ..addArc(Rect.fromCenter(center: Offset.zero, width: 78, height: 22), from,
        sweep);
  ink.rotated(Offset.zero, -.3 + pose.wave(1) * .06, () {
    ink
      ..limb(ring(math.pi, math.pi), 4, const Color(0xFFFFE27A))
      ..oval(Offset.zero, 24, 24, const Color(0xFFFF9E80))
      ..oval(const Offset(-8, -14), 7, 3, const Color(0xFFFFC2AD),
          outline: false)
      ..limb(ring(0, math.pi), 4, const Color(0xFFFFE27A));
  });
  _eyes(ink, pose, -5, 7);
  _smile(ink, 1, 3.2);
}

void _ufo(InkCanvas ink, PetPose pose) {
  final glow = .35 + pose.wave(3).abs() * .35;
  ink
    ..path(
      Path()
        ..moveTo(-12, 12)
        ..lineTo(12, 12)
        ..lineTo(22, 36)
        ..lineTo(-22, 36)
        ..close(),
      const Color(0xFFFFF3A8).withValues(alpha: glow),
      outline: false,
    )
    ..path(
      Path()
        ..moveTo(-17, 2)
        ..cubicTo(-17, -32, 17, -32, 17, 2)
        ..close(),
      const Color(0xFFCDEEFF),
    )
    ..oval(const Offset(0, -8), 10, 10, const Color(0xFF9BE58A), width: 2.4);
  _eyes(ink, pose, -9, 4, 2.6);
  ink.oval(const Offset(0, 6), 34, 10, const Color(0xFFB9A5F5));
  for (final (i, x) in const [-21.0, -7.0, 7.0, 21.0].indexed) {
    final lit = (pose.time * 3).floor() % 4 == i;
    ink.oval(Offset(x, 7 + (x.abs() < 10 ? 1.5 : 0)), 3, 3,
        lit ? AppColors.yellow : Colors.white,
        width: 1.8);
  }
}

void _whale(InkCanvas ink, PetPose pose) {
  final spout = 1 + pose.wave(3) * .2;
  ink.line(
    Path()
      ..moveTo(-4, -18)
      ..lineTo(-4, -26 * spout)
      ..quadraticBezierTo(-6, -36 * spout, -14, -32 * spout)
      ..moveTo(-4, -26 * spout)
      ..quadraticBezierTo(-2, -36 * spout, 6, -32 * spout),
    width: 3,
    color: const Color(0xFF6CB9FF),
  );
  ink.rotated(const Offset(22, 8), pose.wave(2.4) * .14, () {
    ink.path(
      Path()
        ..moveTo(18, 12)
        ..quadraticBezierTo(32, 6, 28, -12)
        ..quadraticBezierTo(38, -14, 38, -2)
        ..quadraticBezierTo(46, -6, 48, 4)
        ..quadraticBezierTo(40, 20, 18, 22)
        ..close(),
      const Color(0xFF5D8FE0),
    );
  });
  final body = Path()
    ..moveTo(-34, 6)
    ..cubicTo(-34, -24, 20, -24, 26, 6)
    ..cubicTo(26, 28, -34, 30, -34, 6)
    ..close();
  ink.path(body, const Color(0xFF7DACF0));
  ink.canvas
    ..save()
    ..clipPath(body);
  ink.oval(const Offset(-6, 26), 32, 13, const Color(0xFFEAF5FF),
      outline: false);
  ink.canvas.restore();
  ink.path(body, Colors.transparent);
  _face(ink, pose, 2, 11);
}

void _bat(InkCanvas ink, PetPose pose) {
  final flap = pose.wave(8);
  for (final side in _sides) {
    double x(double v) => side * v;
    ink.path(
      Path()
        ..moveTo(x(10), -2)
        ..quadraticBezierTo(x(26), -22 - flap * 8, x(42), -14 - flap * 10)
        ..quadraticBezierTo(x(38), 0, x(42), 10 - flap * 6)
        ..quadraticBezierTo(x(32), 4, x(27), 13 - flap * 3)
        ..quadraticBezierTo(x(20), 6, x(10), 12)
        ..close(),
      const Color(0xFF6F5BA8),
    );
    ink.path(
      Path()
        ..moveTo(x(14), -10)
        ..lineTo(x(14), -28)
        ..lineTo(x(2), -17)
        ..close(),
      const Color(0xFF8D78CC),
      width: 2.8,
    );
  }
  ink.oval(const Offset(0, 2), 18, 18, const Color(0xFF8D78CC));
  _face(ink, pose, 0, 7);
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(side * 4.4, 8)
        ..lineTo(side * 3, 13)
        ..lineTo(side * 1.4, 9)
        ..close(),
      Colors.white,
      width: 1.2,
    );
  }
}

void _dragonfly(InkCanvas ink, PetPose pose) {
  for (final side in _sides) {
    for (final (turn, reach) in const [(-.35, 30.0), (.3, 25.0)]) {
      ink.rotated(const Offset(0, -6), side * (turn + pose.wave(24) * .08), () {
        ink.oval(Offset(side * (reach / 2 + 7), -6), reach / 2 + 2, 6.4,
            const Color(0xCCBDEBFF),
            width: 2.4);
      });
    }
  }
  ink
    ..limb(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(pose.wave(2) * 3, 18, pose.wave(2) * 5, 34),
      6,
      const Color(0xFFFF7A4F),
    )
    ..oval(const Offset(0, -4), 8, 11, const Color(0xFFFF7A4F))
    ..oval(const Offset(0, -20), 12, 10, const Color(0xFFFF9E80));
  _eyes(ink, pose, -21, 5.4, 3.2);
  _smile(ink, -15, 2.6);
}

void _dragonling(InkCanvas ink, PetPose pose) {
  final flap = pose.wave(7) * .3;
  for (final side in _sides) {
    ink.rotated(Offset(side * 10, 4), side * -flap, () {
      ink.path(
        Path()
          ..moveTo(side * 10, 8)
          ..quadraticBezierTo(side * 20, -18, side * 38, -14)
          ..quadraticBezierTo(side * 34, -4, side * 38, 6)
          ..quadraticBezierTo(side * 28, 4, side * 14, 16)
          ..close(),
        const Color(0xFFFFC23D),
      );
    });
  }
  ink
    ..limb(
      Path()
        ..moveTo(8, 24)
        ..quadraticBezierTo(24, 32, 28, 20 + pose.wave(3) * 3),
      5,
      const Color(0xFFFF8FA3),
    )
    ..oval(const Offset(0, 14), 14, 14, const Color(0xFFFF8FA3))
    ..oval(const Offset(0, 17), 8, 8, const Color(0xFFFFE3E8), outline: false);
  for (final side in _sides) {
    ink.path(
      Path()
        ..moveTo(side * 6, -24)
        ..lineTo(side * 12, -38)
        ..lineTo(side * 17, -20)
        ..close(),
      const Color(0xFFFFF0CF),
      width: 2.6,
    );
  }
  ink.oval(const Offset(0, -10), 21, 17, const Color(0xFFFF8FA3));
  _face(ink, pose, -10, 8);
}

// ── Effects ─────────────────────────────────────────────────────────────────
enum _Drift { rise, fall, orbit, float }

/// One particle about 24 units wide around the origin, and how it moves. The
/// index lets neighbours differ in colour or shape.
class _Sparkler {
  const _Sparkler(this.drift, this.count, this.draw,
      {this.size = 1, this.spin = 0});
  final _Drift drift;
  final int count;
  final void Function(InkCanvas ink, int index, double time) draw;
  final double size;
  final double spin;
}

const _candyColors = [
  Color(0xFFFF8FB1),
  Color(0xFFFFD23F),
  Color(0xFF7FD8C0),
  Color(0xFF8FC7FF),
  Color(0xFFC7A2F5),
];

final _trendEffects = <String?, _Sparkler>{
  'fx_stars': _Sparkler(
      _Drift.fall,
      10,
      (ink, i, t) =>
          ink.path(starPath(Offset.zero, 12), _candyColors[i % 5], width: 2.2),
      spin: .8),
  'fx_petals': _Sparkler(_Drift.fall, 13, (ink, i, t) {
    ink.path(
      Path()
        ..moveTo(0, 11)
        ..cubicTo(-13, 4, -9, -11, -2, -10)
        ..lineTo(0, -6)
        ..lineTo(2, -10)
        ..cubicTo(9, -11, 13, 4, 0, 11)
        ..close(),
      i.isEven ? const Color(0xFFFFB3CB) : const Color(0xFFFF8FB1),
      width: 2,
    );
  }, size: .8, spin: 1),
  'fx_leaves': _Sparkler(_Drift.fall, 11, (ink, i, t) {
    ink
      ..path(
        Path()
          ..moveTo(0, -13)
          ..cubicTo(12, -6, 10, 8, 0, 12)
          ..cubicTo(-10, 8, -12, -6, 0, -13)
          ..close(),
        const [Color(0xFFFF9A3D), Color(0xFFE8623A), Color(0xFFFFC94D)][i % 3],
        width: 2,
      )
      ..line(
        Path()
          ..moveTo(0, -7)
          ..lineTo(0, 16),
        width: 1.8,
      );
  }, size: .85, spin: 1.1),
  'fx_butterflies': _Sparkler(_Drift.float, 7, (ink, i, t) {
    final open = .3 + math.sin(t * 9 + i).abs() * .7;
    for (final side in _sides) {
      ink
        ..oval(Offset(side * 7 * open, -4), 7 * open, 8, _candyColors[i % 5],
            width: 2)
        ..oval(Offset(side * 5 * open, 6), 5 * open, 5, _candyColors[i % 5],
            width: 2);
    }
    ink.line(
        Path()
          ..moveTo(0, -8)
          ..lineTo(0, 9),
        width: 3);
  }),
  'fx_coins': _Sparkler(_Drift.fall, 10, (ink, i, t) {
    final turn = math.cos(t * 3 + i * 1.3).abs().clamp(.18, 1.0);
    ink
      ..oval(Offset.zero, 11 * turn, 11, const Color(0xFFFFC928), width: 2.4)
      ..oval(Offset.zero, 6.4 * turn, 6.4, const Color(0xFFFFE27A), width: 1.6);
  }, size: .9),
  'fx_paws': _Sparkler(_Drift.rise, 9, (ink, i, t) {
    final color = i.isEven ? const Color(0xFFFFA9C1) : const Color(0xFFD9A06B);
    ink.path(
      Path()
        ..moveTo(0, 0)
        ..cubicTo(10, 0, 13, 13, 5, 12)
        ..quadraticBezierTo(0, 10, -5, 12)
        ..cubicTo(-13, 13, -10, 0, 0, 0)
        ..close(),
      color,
      width: 2,
    );
    for (final (x, y) in const [
      (-10.0, -2.0),
      (-4.0, -9.0),
      (4.0, -9.0),
      (10.0, -2.0)
    ]) {
      ink.oval(Offset(x, y), 3.4, 4.2, color, width: 1.8);
    }
  }, size: .9),
  'fx_letters': _Sparkler(_Drift.rise, 9, (ink, i, t) {
    ink
      ..box(const Rect.fromLTWH(-11, -11, 22, 22), 5, _candyColors[i % 5],
          width: 2.2)
      ..line(_letters[i % _letters.length], width: 3.4, color: Colors.white);
  }, size: .85),
  'fx_bolts': _Sparkler(_Drift.float, 8, (ink, i, t) {
    if (math.sin(t * 5 + i * 2.1) < -.35) return;
    ink.path(
      Path()
        ..moveTo(3, -15)
        ..lineTo(-9, 2)
        ..lineTo(-1, 2)
        ..lineTo(-4, 15)
        ..lineTo(9, -4)
        ..lineTo(1, -4)
        ..close(),
      const Color(0xFFFFE14D),
      width: 2.4,
    );
  }),
  'fx_confetti': _Sparkler(_Drift.fall, 12, (ink, i, t) {
    // Three scraps per puff, each tumbling at its own pace.
    for (final (n, (x, y)) in const [
      (-9.0, -5.0),
      (8.0, -8.0),
      (2.0, 9.0),
    ].indexed) {
      final flip = math.sin(t * 5 + i + n * 1.9).abs().clamp(.3, 1.0);
      final color = _candyColors[(i + n * 2) % 5];
      ink.rotated(Offset(x, y), n * .8 - .6, () {
        n == 1
            ? ink.oval(Offset(x, y), 5, 5 * flip, color, width: 1.8)
            : ink.box(
                Rect.fromCenter(
                    center: Offset(x, y), width: 8, height: 13 * flip),
                2,
                color,
                width: 1.8);
      });
    }
  }, size: .75, spin: 1.2),
  'fx_feathers': _Sparkler(_Drift.fall, 9, (ink, i, t) {
    ink
      ..path(
        Path()
          ..moveTo(0, -15)
          ..cubicTo(11, -8, 8, 8, 0, 11)
          ..cubicTo(-8, 8, -11, -8, 0, -15)
          ..close(),
        i.isEven ? Colors.white : const Color(0xFFDDEBFA),
        width: 2,
      )
      ..line(
          Path()
            ..moveTo(0, -9)
            ..lineTo(0, 17),
          width: 1.8);
  }, size: .85, spin: .6),
  'fx_candy': _Sparkler(_Drift.fall, 10, (ink, i, t) {
    final color = _candyColors[i % 5];
    for (final side in _sides) {
      ink.path(
        Path()
          ..moveTo(side * 6, 0)
          ..lineTo(side * 16, -7)
          ..lineTo(side * 16, 7)
          ..close(),
        color,
        width: 2,
      );
    }
    ink
      ..oval(Offset.zero, 8.6, 8.6, color, width: 2.2)
      ..line(
        Path()
          ..moveTo(-4, -4)
          ..quadraticBezierTo(2, 0, -2, 6),
        width: 2.4,
        color: Colors.white,
      );
  }, size: .85, spin: .9),
  'fx_planets': _Sparkler(_Drift.orbit, 7, (ink, i, t) {
    final color = _candyColors[(i * 2) % 5];
    ink.oval(Offset.zero, 9, 9, color, width: 2.2);
    if (i.isEven) {
      ink.line(
        Path()
          ..addArc(Rect.fromCenter(center: Offset.zero, width: 32, height: 9),
              -.3, math.pi + .6),
        width: 2.8,
        color: const Color(0xFFFFE27A),
      );
    }
  }),
  'fx_clouds': _Sparkler(_Drift.float, 7, (ink, i, t) {
    final path = Path();
    for (final (x, y, r) in const [
      (-9.0, 2.0, 6.0),
      (0.0, -3.0, 8.0),
      (9.0, 2.0, 6.0)
    ]) {
      path.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    }
    ink
      ..line(path, width: 4)
      ..path(path, i.isEven ? Colors.white : const Color(0xFFFFDCE8),
          outline: false);
  }, size: 1.1),
  'fx_rain': _Sparkler(_Drift.fall, 18, (ink, i, t) {
    ink.path(
      Path()
        ..moveTo(0, -12)
        ..cubicTo(9, 0, 8, 10, 0, 10)
        ..cubicTo(-8, 10, -9, 0, 0, -12)
        ..close(),
      const Color(0xFF7CC4FF),
      width: 2,
    );
  }, size: .55),
  'fx_sparkles': _Sparkler(_Drift.float, 12, (ink, i, t) {
    final s = 13 * (.35 + .65 * math.sin(t * 2.4 + i * 1.7).abs());
    ink.path(
      Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * .12, -s * .12, s, 0)
        ..quadraticBezierTo(s * .12, s * .12, 0, s)
        ..quadraticBezierTo(-s * .12, s * .12, -s, 0)
        ..quadraticBezierTo(-s * .12, -s * .12, 0, -s)
        ..close(),
      i % 3 == 0 ? const Color(0xFFFFD6F0) : const Color(0xFFFFF0A0),
      width: 2,
    );
  }),
  'fx_pixels': _Sparkler(_Drift.rise, 8, (ink, i, t) {
    const rows = [
      '0110110',
      '1111111',
      '1111111',
      '0111110',
      '0011100',
      '0001000'
    ];
    void cells(double grow, Color color) {
      for (final (y, row) in rows.indexed) {
        for (var x = 0; x < 7; x++) {
          if (row[x] == '0') continue;
          ink.canvas.drawRect(
              Rect.fromLTWH(x * 3.4 - 11.9 - grow, y * 3.4 - 10.2 - grow,
                  3.5 + grow * 2, 3.5 + grow * 2),
              Paint()..color = color);
        }
      }
    }

    cells(2, AppColors.ink);
    cells(0, i.isEven ? const Color(0xFFFF5D8F) : const Color(0xFF8D78F0));
    ink.canvas.drawRect(const Rect.fromLTWH(-8.5, -6.8, 3.5, 3.5),
        Paint()..color = Colors.white);
  }),
  'fx_sky_lanterns': _Sparkler(_Drift.rise, 7, (ink, i, t) {
    final glow = .5 + math.sin(t * 4 + i).abs() * .5;
    ink
      ..oval(Offset.zero, 17, 17,
          const Color(0xFFFFC23D).withValues(alpha: glow * .35),
          outline: false)
      ..path(
        Path()
          ..moveTo(-7, 11)
          ..quadraticBezierTo(-14, -12, 0, -13)
          ..quadraticBezierTo(14, -12, 7, 11)
          ..close(),
        const Color(0xFFFF9A4D),
        width: 2.2,
      )
      ..oval(const Offset(0, 5), 3, 4.4, const Color(0xFFFFF0A0),
          outline: false);
  }),
  'fx_donuts': _Sparkler(_Drift.float, 7, (ink, i, t) {
    ink
      ..oval(Offset.zero, 12, 12, const Color(0xFFE9B06A), width: 2.4)
      ..oval(const Offset(0, -1), 10, 9.6, _candyColors[(i * 3) % 5],
          outline: false)
      ..oval(Offset.zero, 4, 4, const Color(0xFFFFFDF7), width: 2);
    for (var s = 0; s < 6; s++) {
      final a = s * math.pi / 3 + .4;
      ink.oval(Offset(math.cos(a) * 7.4, math.sin(a) * 7.2 - .6), 1.2, 1.2,
          Colors.white,
          outline: false);
    }
  }, spin: .5),
  'fx_flames': _Sparkler(_Drift.orbit, 9, (ink, i, t) {
    final lick = math.sin(t * 8 + i * 2) * 2;
    ink
      ..path(
        Path()
          ..moveTo(lick, -16)
          ..cubicTo(14, -4, 12, 12, 0, 12)
          ..cubicTo(-12, 12, -14, 0, lick, -16)
          ..close(),
        const Color(0xFFFF7A2E),
        width: 2.2,
      )
      ..path(
        Path()
          ..moveTo(lick * .6, -5)
          ..cubicTo(7, 2, 6, 9, 0, 9)
          ..cubicTo(-6, 9, -7, 3, lick * .6, -5)
          ..close(),
        AppColors.yellow,
        outline: false,
      );
  }),
  'fx_clovers': _Sparkler(_Drift.fall, 10, (ink, i, t) {
    ink.line(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(2, 9, 7, 14),
        width: 3);
    for (var leaf = 0; leaf < 4; leaf++) {
      ink.rotated(Offset.zero, leaf * math.pi / 2 + math.pi / 4, () {
        ink.path(heartPath(const Offset(0, -7), 6), const Color(0xFF6CC45B),
            width: 2);
      });
    }
  }, size: .9, spin: .7),
  'fx_fish': _Sparkler(_Drift.float, 7, (ink, i, t) {
    final tail = math.sin(t * 8 + i) * 2;
    ink
      ..path(
        Path()
          ..moveTo(-7, 0)
          ..lineTo(-16, -7 + tail)
          ..lineTo(-16, 7 + tail)
          ..close(),
        _candyColors[i % 5],
        width: 2,
      )
      ..oval(Offset.zero, 10.5, 7.4, _candyColors[i % 5], width: 2.2)
      ..oval(const Offset(5, -1.6), 1.7, 1.7, AppColors.ink, outline: false);
  }),
  'fx_roses': _Sparkler(_Drift.fall, 9, (ink, i, t) {
    ink
      ..path(heartPath(const Offset(9, 6), 5), const Color(0xFF6CC45B),
          width: 1.8)
      ..oval(Offset.zero, 11, 11, const Color(0xFFFF5D73), width: 2.2)
      ..line(
        Path()
          ..moveTo(-6, -2)
          ..quadraticBezierTo(0, -9, 6, -2)
          ..moveTo(-4, 2)
          ..quadraticBezierTo(1, -4, 5, 3)
          ..moveTo(-7, 3)
          ..quadraticBezierTo(0, 11, 7, 3),
        width: 2,
        color: const Color(0xFFB5283F),
      );
  }, size: .9, spin: .5),
};

/// A, B, C, D, E as strokes, so no font is needed on the canvas.
final _letters = [
  Path()
    ..moveTo(-5, 6)
    ..lineTo(0, -6)
    ..lineTo(5, 6)
    ..moveTo(-3, 2)
    ..lineTo(3, 2),
  Path()
    ..moveTo(-4, 6)
    ..lineTo(-4, -6)
    ..cubicTo(6, -6, 5, 0, -4, 0)
    ..cubicTo(7, 0, 6, 6, -4, 6),
  Path()
    ..moveTo(5, -4)
    ..cubicTo(-2, -10, -6, -4, -5, 0)
    ..cubicTo(-6, 5, -2, 9, 5, 4),
  Path()
    ..moveTo(-4, 6)
    ..lineTo(-4, -6)
    ..cubicTo(8, -6, 8, 6, -4, 6),
  Path()
    ..moveTo(5, -6)
    ..lineTo(-4, -6)
    ..lineTo(-4, 6)
    ..lineTo(5, 6)
    ..moveTo(-4, 0)
    ..lineTo(3, 0),
];

/// One petal, coin, letter… of an effect, about 24 units wide around the
/// origin, for scenes that let the same pieces drift by.
void paintEffectPiece(InkCanvas ink, String effect, int index, double time) =>
    (_trendEffects[effect] ?? _scenePieces[effect]!).draw(ink, index, time);

/// Only used by scenes: the shop sells fuller versions of these two.
final _scenePieces = {
  'fx_hearts_mini': _Sparkler(
      _Drift.rise,
      0,
      (ink, i, t) => ink.path(
          heartPath(Offset.zero, 11), _candyColors[i.isEven ? 0 : 4],
          width: 2.2)),
  'fx_notes_mini': _Sparkler(_Drift.rise, 0, (ink, i, t) {
    ink
      ..line(
          Path()
            ..moveTo(4, 8)
            ..lineTo(4, -11)
            ..quadraticBezierTo(12, -9, 11, -2),
          width: 3)
      ..oval(const Offset(0, 9), 5, 4, _candyColors[i % 5], width: 2.2);
  }),
};

void _paintSparkler(InkCanvas ink, _Sparkler fx, double time) {
  for (var i = 0; i < fx.count; i++) {
    final Offset at;
    var scale = (.62 + (i * .37) % 1 * .38) * fx.size;
    switch (fx.drift) {
      case _Drift.rise || _Drift.fall:
        final life = (time * (.10 + i % 3 * .018) + i * .377) % 1;
        final y = fx.drift == _Drift.rise ? 212 - life * 224 : life * 224 - 12;
        at = Offset(_column(i) + math.sin(time * 1.2 + i * 2) * 8, y);
        // Grow in and shrink out instead of popping at the edges.
        scale *= (math.min(life, 1 - life) * 9).clamp(0, 1);
      case _Drift.float:
        at = Offset(
          _column(i) + math.sin(time * .8 + i * 2.1) * 12,
          22 + (i * 53) % 160 + math.cos(time * .9 + i * 1.4) * 10,
        );
      case _Drift.orbit:
        final angle = time * .7 + i * math.pi * 2 / fx.count;
        final near = math.sin(angle);
        at = Offset(100 + math.cos(angle) * 106, 146 + near * 36);
        // The far half would pass behind the pet.
        if (near < 0 && (at.dx - 100).abs() < 62) continue;
        scale = (.8 + near * .25) * fx.size;
    }
    ink.canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(fx.spin == 0
          ? math.sin(time * 1.6 + i) * .16
          : math.sin(time * fx.spin + i * 1.9) * 1.1)
      ..scale(scale);
    fx.draw(ink, i, time);
    ink.canvas.restore();
  }
}
