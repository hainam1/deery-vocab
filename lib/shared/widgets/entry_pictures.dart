import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../features/pet_shop/presentation/art/ink_canvas.dart';
import '../../features/pet_shop/presentation/art/pet_art.dart';
import '../motion/still_picture.dart';

/// The little scene on an entry tile.
enum EntryPicture {
  flashcards,
  link,
  hunt,
  egg,
  wordCard,
  zodiac,
  recap,
  meaning,
  trueFalse,
  pairs,
  letters,
  missing,
  listen,
  classCup,
  matches;

  Widget get widget => StillPicture(
        subject: this,
        child: CustomPaint(painter: _ScenePainter(this), size: Size.infinite),
      );
}

/// Draws in a space of 120 by 84 that stands on the lower edge of its box, so
/// that the animals look over the edge. All scenes use the same few colours:
/// the ground says which card a tile belongs to, not which game it is.
class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);

  final EntryPicture scene;

  static const _white = Colors.white;
  static const _yellow = AppColors.yellow;
  static const _coral = AppColors.coral;
  static const _mint = AppColors.mint;
  static const _sky = Color(0xFF8FD0F5);

  @override
  void paint(Canvas canvas, Size size) {
    final unit = (size.width / 120).clamp(0.0, size.height / 84);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      // A soft light behind whatever stands there.
      ..drawCircle(
        Offset(size.width / 2, size.height),
        size.height * .86,
        Paint()..color = _white.withValues(alpha: .6),
      )
      ..translate(size.width / 2 - 60 * unit, size.height - 84 * unit)
      ..scale(unit);
    final ink = InkCanvas(canvas, stroke: 2.4);
    switch (scene) {
      case EntryPicture.flashcards:
        // Wider than the other scenes, for a tile that fills a row.
        ink
          ..rotated(const Offset(-26, 52), -.3,
              () => _card(ink, const Offset(-26, 52), 40, 52, _coral))
          ..rotated(const Offset(4, 47), -.1, () {
            _card(ink, const Offset(4, 47), 44, 56, _white);
            _text(ink, 'Aa', const Offset(4, 39), 21);
            ink
              ..line(_straight(-10, 57, 18, 57), width: 3, color: _sky)
              ..line(_straight(-6, 65, 14, 65), width: 3, color: _sky);
          })
          ..rotated(const Offset(146, 52), .3,
              () => _card(ink, const Offset(146, 52), 40, 52, _yellow))
          ..rotated(const Offset(116, 47), .1, () {
            _card(ink, const Offset(116, 47), 44, 56, _mint);
            ink.line(
              Path()
                ..moveTo(106, 48)
                ..lineTo(114, 56)
                ..lineTo(128, 37),
              width: 6,
            );
          });
        _pet(ink, 'pet_deery', const Rect.fromLTWH(28, 22, 64, 65));
        _spark(ink, const Offset(-58, 22), 8);
        _spark(ink, const Offset(178, 22), 8);
      case EntryPicture.link:
        _pet(ink, 'pet_deery', const Rect.fromLTWH(6, 30, 54, 56));
        _pet(ink, 'pet_capy', const Rect.fromLTWH(64, 30, 54, 56), flip: true);
        _bolt(ink, const Offset(61, 24), .9);
      case EntryPicture.hunt:
        _camera(ink);
      case EntryPicture.egg:
        _egg(ink);
      case EntryPicture.wordCard:
        ink
          ..rotated(const Offset(44, 48), -.22,
              () => _card(ink, const Offset(44, 48), 40, 52, _coral))
          ..rotated(const Offset(72, 46), .12, () {
            _card(ink, const Offset(72, 46), 44, 56, _white);
            _text(ink, 'Aa', const Offset(72, 38), 21);
            ink
              ..line(_straight(58, 56, 86, 56), width: 3, color: _sky)
              ..line(_straight(62, 64, 82, 64), width: 3, color: _sky);
          });
        _spark(ink, const Offset(104, 18), 8);
        _spark(ink, const Offset(17, 18), 5);
      case EntryPicture.zodiac:
        _pet(ink, 'pet_dragon', const Rect.fromLTWH(22, 10, 76, 78));
        _text(ink, '?', const Offset(103, 24), 27);
        _spark(ink, const Offset(14, 28), 7);
      case EntryPicture.recap:
        _calendar(ink);
      case EntryPicture.meaning:
        _pet(ink, 'pet_deery', const Rect.fromLTWH(7, 26, 58, 60));
        _bubble(ink, const Rect.fromLTWH(60, 8, 54, 38));
        _text(ink, '?', const Offset(87, 27), 26);
      case EntryPicture.trueFalse:
        ink
          ..rotated(const Offset(38, 46), -.12, () {
            _card(ink, const Offset(38, 46), 44, 54, _mint);
            ink.line(
              Path()
                ..moveTo(28, 47)
                ..lineTo(36, 55)
                ..lineTo(50, 36),
              width: 6,
            );
          })
          ..rotated(const Offset(84, 46), .12, () {
            _card(ink, const Offset(84, 46), 44, 54, _coral);
            ink
              ..line(_straight(75, 37, 93, 55), width: 6)
              ..line(_straight(93, 37, 75, 55), width: 6);
          });
      case EntryPicture.pairs:
        _puzzle(ink);
      case EntryPicture.letters:
        ink
          ..rotated(const Offset(24, 56), -.2,
              () => _tile(ink, 'B', const Offset(24, 56), _yellow))
          ..rotated(const Offset(60, 34), .1,
              () => _tile(ink, 'A', const Offset(60, 34), _white))
          ..rotated(const Offset(95, 57), .2,
              () => _tile(ink, 'C', const Offset(95, 57), _coral))
          ..line(_arc(const Offset(28, 32), const Offset(36, 18)), width: 2.6)
          ..line(_arc(const Offset(92, 33), const Offset(84, 19)), width: 2.6);
      case EntryPicture.missing:
        _tile(ink, 'C', const Offset(24, 54), _white, size: 31);
        ink.box(
          Rect.fromCenter(center: const Offset(60, 54), width: 31, height: 31),
          7,
          _yellow,
        );
        ink.line(_straight(52, 62, 68, 62), width: 3.4);
        _tile(ink, 'T', const Offset(96, 54), _white, size: 31);
        _pencil(ink);
      case EntryPicture.listen:
        _pet(ink, 'pet_deery', const Rect.fromLTWH(28, 20, 64, 67),
            head: 'acc_headphones');
        _note(ink, const Offset(101, 28));
        _note(ink, const Offset(14, 32));
      case EntryPicture.classCup:
        _cup(ink);
      case EntryPicture.matches:
        _pet(ink, 'pet_capy', const Rect.fromLTWH(-4, 32, 54, 56));
        _pet(ink, 'pet_deery', const Rect.fromLTWH(70, 32, 54, 56), flip: true);
        ink.box(const Rect.fromLTWH(33, 6, 54, 27), 8, _yellow);
        _text(ink, '2 : 1', const Offset(60, 19.5), 17);
    }
    canvas.restore();
  }

  void _pet(InkCanvas ink, String id, Rect box,
      {bool flip = false, String? head}) {
    // Ears, face and shoulders, as on a profile picture.
    const portrait = Rect.fromLTWH(30, 6, 140, 145);
    final canvas = ink.canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(box.width / portrait.width, box.height / portrait.height);
    if (flip) {
      canvas
        ..translate(portrait.width, 0)
        ..scale(-1, 1);
    }
    canvas.translate(-portrait.left, -portrait.top);
    paintPet(
      canvas,
      petId: id,
      pose: const PetPose(time: .6, mood: PetMood.happy),
      loadout: {if (head != null) 'head': head},
    );
    canvas.restore();
  }

  static Path _straight(double x1, double y1, double x2, double y2) => Path()
    ..moveTo(x1, y1)
    ..lineTo(x2, y2);

  static Path _arc(Offset from, Offset to) => Path()
    ..moveTo(from.dx, from.dy)
    ..quadraticBezierTo(from.dx, to.dy, to.dx, to.dy);

  void _text(InkCanvas ink, String text, Offset center, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: size,
          height: 1,
          fontWeight: FontWeight.w900,
          color: AppColors.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(
          ink.canvas, center - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  void _card(
      InkCanvas ink, Offset at, double width, double height, Color fill) {
    final rect = Rect.fromCenter(center: at, width: width, height: height);
    ink
      ..box(rect.shift(const Offset(2, 3)), 8, AppColors.ink)
      ..box(rect, 8, fill);
  }

  void _tile(InkCanvas ink, String letter, Offset at, Color fill,
      {double size = 34}) {
    _card(ink, at, size, size, fill);
    _text(ink, letter, at, size * .68);
  }

  void _spark(InkCanvas ink, Offset at, double r) {
    final path = Path()..moveTo(at.dx, at.dy - r);
    for (final (x, y) in const [(1, 0), (0, 1), (-1, 0), (0, -1)]) {
      path.quadraticBezierTo(at.dx, at.dy, at.dx + x * r, at.dy + y * r);
    }
    ink.path(path..close(), _yellow, width: 1.8);
  }

  void _bolt(InkCanvas ink, Offset at, double scale) => ink.path(
        Path()
          ..addPolygon([
            for (final (x, y) in const [
              (4.0, -22.0),
              (-12.0, 4.0),
              (-1.0, 4.0),
              (-5.0, 22.0),
              (12.0, -5.0),
              (1.0, -5.0),
            ])
              at + Offset(x, y) * scale,
          ], true),
        _yellow,
      );

  void _bubble(InkCanvas ink, Rect rect) => ink.path(
        Path.combine(
          PathOperation.union,
          Path()
            ..addRRect(
                RRect.fromRectAndRadius(rect, const Radius.circular(14))),
          Path()
            ..addPolygon([
              rect.bottomLeft + const Offset(10, -6),
              rect.bottomLeft + const Offset(4, 10),
              rect.bottomLeft + const Offset(24, -4),
            ], true),
        ),
        _yellow,
      );

  void _camera(InkCanvas ink) {
    // What it found: an apple on a photo.
    ink.rotated(const Offset(86, 34), .16, () {
      _card(ink, const Offset(86, 34), 42, 48, _white);
      ink
        ..box(const Rect.fromLTWH(70, 15, 32, 29), 4, _sky, width: 1.8)
        ..oval(const Offset(86, 31.5), 8.5, 8, _coral, width: 2)
        ..line(_straight(86, 24, 88, 19.5), width: 2.2);
    });
    ink
      ..box(const Rect.fromLTWH(24, 34, 20, 12), 4, _yellow)
      ..box(const Rect.fromLTWH(10, 40, 62, 40), 9, _yellow)
      ..oval(const Offset(41, 60), 14.5, 14.5, _white)
      ..oval(const Offset(41, 60), 8, 8, AppColors.ink)
      ..oval(const Offset(44, 57), 2.4, 2.4, _white, outline: false)
      ..oval(const Offset(63, 48), 2.4, 2.4, _coral, width: 1.6);
  }

  void _egg(InkCanvas ink) {
    final shell = Path()
      ..moveTo(60, 14)
      ..cubicTo(76, 14, 86, 38, 86, 53)
      ..cubicTo(86, 69, 75, 78, 60, 78)
      ..cubicTo(45, 78, 34, 69, 34, 53)
      ..cubicTo(34, 38, 44, 14, 60, 14)
      ..close();
    ink.path(shell, _white);
    ink.canvas
      ..save()
      ..clipPath(shell);
    for (final (x, y, r, color) in const [
      (45.0, 35.0, 6.0, _mint),
      (75.0, 33.0, 5.0, _coral),
      (83.0, 60.0, 8.0, _yellow),
      (38.0, 62.0, 6.0, _yellow),
    ]) {
      ink.oval(Offset(x, y), r, r, color, outline: false);
    }
    ink.canvas.restore();
    ink
      ..path(shell, Colors.transparent)
      ..line(
          Path()
            ..moveTo(60, 15)
            ..lineTo(56, 23)
            ..lineTo(63, 28)
            ..lineTo(59, 35),
          width: 2.2)
      ..oval(const Offset(52, 51), 2.6, 3.6, AppColors.ink, outline: false)
      ..oval(const Offset(68, 51), 2.6, 3.6, AppColors.ink, outline: false)
      ..line(
          Path()
            ..moveTo(56, 57)
            ..quadraticBezierTo(60, 61, 64, 57),
          width: 2.4);
    // Two friends keep it warm.
    _heart(ink, const Offset(18, 34), 8);
    _heart(ink, const Offset(103, 34), 8);
    ink.box(const Rect.fromLTWH(24, 72, 72, 16), 8, const Color(0xFFD9A868));
  }

  void _heart(InkCanvas ink, Offset at, double r) => ink.path(
        Path()
          ..moveTo(at.dx, at.dy + r)
          ..cubicTo(at.dx - r * 1.8, at.dy - r * .1, at.dx - r * .8,
              at.dy - r * 1.4, at.dx, at.dy - r * .4)
          ..cubicTo(at.dx + r * .8, at.dy - r * 1.4, at.dx + r * 1.8,
              at.dy - r * .1, at.dx, at.dy + r)
          ..close(),
        _coral,
        width: 2,
      );

  void _calendar(InkCanvas ink) {
    const page = Rect.fromLTWH(26, 18, 68, 58);
    ink
      ..box(page.shift(const Offset(2, 3)), 9, AppColors.ink)
      ..box(page, 9, _white)
      ..path(
          Path()
            ..addRRect(RRect.fromRectAndCorners(
                const Rect.fromLTWH(26, 18, 68, 17),
                topLeft: const Radius.circular(9),
                topRight: const Radius.circular(9))),
          _coral)
      ..line(_straight(42, 12, 42, 23), width: 4.4)
      ..line(_straight(78, 12, 78, 23), width: 4.4);
    // The month grew.
    for (final (x, height, color) in const [
      (36.0, 12.0, _sky),
      (53.0, 20.0, _mint),
      (70.0, 29.0, _yellow),
    ]) {
      ink.box(Rect.fromLTWH(x, 71 - height, 13, height), 3, color, width: 2);
    }
    _spark(ink, const Offset(103, 22), 8);
  }

  void _puzzle(InkCanvas ink) {
    // One edge for both pieces: the bump of one is the gap of the other.
    Path edge(double x) => Path()
      ..moveTo(x, 24)
      ..lineTo(x, 41)
      ..cubicTo(x + 16, 32, x + 16, 62, x, 53)
      ..lineTo(x, 70);
    final left = edge(52)
      ..lineTo(18, 70)
      ..lineTo(18, 24)
      ..close();
    final right = edge(66)
      ..lineTo(102, 70)
      ..lineTo(102, 24)
      ..close();
    ink
      ..path(left, _yellow)
      ..path(right, _mint);
    for (final (x, y) in const [(28.0, 42.0), (42.0, 42.0)]) {
      ink.oval(Offset(x, y), 2.2, 3, AppColors.ink, outline: false);
    }
    for (final (x, y) in const [(84.0, 42.0), (96.0, 42.0)]) {
      ink.oval(Offset(x, y), 2.2, 3, AppColors.ink, outline: false);
    }
    ink
      ..line(
          Path()
            ..moveTo(31, 49)
            ..quadraticBezierTo(35, 53, 39, 49),
          width: 2.2)
      ..line(
          Path()
            ..moveTo(86, 49)
            ..quadraticBezierTo(90, 53, 94, 49),
          width: 2.2);
    _heart(ink, const Offset(60, 14), 6);
  }

  void _pencil(InkCanvas ink) => ink.rotated(const Offset(70, 34), .7, () {
        ink
          ..box(const Rect.fromLTWH(64, 4, 12, 7), 2.5, _coral)
          ..box(const Rect.fromLTWH(64, 10, 12, 28), 0, _sky)
          ..path(
              Path()
                ..addPolygon(
                    const [Offset(64, 38), Offset(76, 38), Offset(70, 50)],
                    true),
              const Color(0xFFFFE3C2))
          ..path(
              Path()
                ..addPolygon(
                    const [Offset(67.6, 45), Offset(72.4, 45), Offset(70, 50)],
                    true),
              AppColors.ink,
              outline: false);
      });

  void _note(InkCanvas ink, Offset at) => ink
    ..line(
        Path()
          ..moveTo(at.dx + 4, at.dy)
          ..lineTo(at.dx + 4, at.dy - 17)
          ..quadraticBezierTo(at.dx + 6, at.dy - 11, at.dx + 11, at.dy - 9),
        width: 2.8)
    ..oval(at, 5, 4, _coral, width: 2);

  void _cup(InkCanvas ink) {
    Path handle(double side) => Path()
      ..moveTo(60 + side * 18, 22)
      ..cubicTo(60 + side * 36, 20, 60 + side * 32, 44, 60 + side * 13, 43);
    ink
      ..line(_straight(16, 30, 16, 84), width: 3.4)
      ..path(
          Path()
            ..addPolygon(
                const [Offset(16, 28), Offset(38, 37), Offset(16, 47)], true),
          _coral)
      ..line(_straight(104, 30, 104, 84), width: 3.4)
      ..path(
          Path()
            ..addPolygon(
                const [Offset(104, 28), Offset(82, 37), Offset(104, 47)], true),
          _sky)
      ..limb(handle(-1), 3.4, _yellow)
      ..limb(handle(1), 3.4, _yellow)
      ..box(const Rect.fromLTWH(54, 52, 12, 16), 0, _yellow)
      ..path(
          Path()
            ..moveTo(40, 14)
            ..lineTo(80, 14)
            ..cubicTo(80, 42, 72, 56, 60, 56)
            ..cubicTo(48, 56, 40, 42, 40, 14)
            ..close(),
          _yellow)
      ..box(const Rect.fromLTWH(42, 67, 36, 13), 4, _white);
    _text(ink, '1', const Offset(60, 34), 23);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.scene != scene;
}
