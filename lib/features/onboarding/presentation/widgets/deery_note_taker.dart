import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/motion/ambient_motion.dart';
import '../../../pet_shop/presentation/art/background_art.dart';
import '../../../pet_shop/presentation/art/ink_canvas.dart';
import '../../../pet_shop/presentation/art/pet_art.dart';

/// Deery with a notebook. It writes while [answers] keeps changing, then looks
/// up and smiles. Each step has its own scene and outfit.
///
/// With reduced motion the picture stands still, but notes still appear.
class DeeryNoteTaker extends StatefulWidget {
  const DeeryNoteTaker({super.key, required this.step, this.answers});

  final int step;
  final Object? answers;

  @override
  State<DeeryNoteTaker> createState() => DeeryNoteTakerState();
}

@visibleForTesting
class DeeryNoteTakerState extends State<DeeryNoteTaker> with AmbientMotion {
  final _motion = _NoteMotion();

  double get linesWritten => _motion.written;
  bool get isWriting => _motion.isWriting;

  @override
  void onAmbientTick(double seconds) => _motion.advance(seconds);

  @override
  void didUpdateWidget(DeeryNoteTaker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.answers == widget.answers) return;
    if (isAmbientMoving) {
      _motion.startWriting();
    } else {
      _motion.addStillNote();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: _NotePainter(widget.step, _motion),
          size: Size.infinite,
        ),
      );
}

class _NoteMotion extends ChangeNotifier {
  static const _writeFor = 1.1;
  static const _smileFor = 1.4;

  double time = .6;

  /// Lines written so far; the whole part of `written / 4` is the page.
  double written = 1.6;

  /// 0..1, eased, so Deery bends down and looks up smoothly.
  double focus = 0;
  double _writeUntil = 0;

  bool get isWriting => time < _writeUntil;

  /// 0..1 through the smile after a note; null at any other moment.
  double? get smile {
    final since = time - _writeUntil;
    return _writeUntil > 0 && since >= 0 && since < _smileFor
        ? since / _smileFor
        : null;
  }

  void startWriting() => _writeUntil = time + _writeFor;

  void addStillNote() {
    written += .35;
    notifyListeners();
  }

  void advance(double seconds) {
    time += seconds;
    if (isWriting) written += seconds * 1.5;
    final target = isWriting ? 1.0 : 0.0;
    focus += (target - focus) * math.min(1, seconds * 9);
    notifyListeners();
  }
}

class _NotePainter extends CustomPainter {
  _NotePainter(int step, this.motion)
      : step = step.clamp(0, _steps.length - 1),
        super(repaint: motion);

  // Name, language, age, account type, study time, daily goal.
  static const _steps = <(String?, Map<String, String>)>[
    (null, {'head': 'acc_flower'}),
    ('bg_beach', {'head': 'acc_straw_hat', 'back': 'acc_backpack'}),
    ('bg_candy', {'head': 'acc_party_hat'}),
    ('bg_sakura', {'face': 'acc_round_glasses', 'neck': 'acc_bow_tie'}),
    ('bg_aurora', {'head': 'acc_beanie'}),
    ('bg_library', {'head': 'acc_grad_cap'}),
  ];

  static const _paw = Color(0xFF8A5530);

  final int step;
  final _NoteMotion motion;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final (background, loadout) = _steps[step];
    paintBackground(canvas, size, background, motion.time);
    final scale = math.min(size.width / 200, size.height / 250);
    canvas
      ..save()
      ..translate(size.width / 2, size.height - 4 * scale)
      ..scale(scale)
      ..translate(-petArtSize.width / 2, -petArtSize.height);
    final smile = motion.smile;
    paintPet(
      canvas,
      petId: 'pet_deery',
      pose: PetPose(
        time: motion.time,
        mood: smile == null ? PetMood.calm : PetMood.happy,
        focus: motion.focus,
        freePaws: false,
      ),
      loadout: loadout,
    );
    final ink = InkCanvas(canvas);
    _notebook(ink);
    if (smile != null) _heart(ink, smile);
    canvas.restore();
  }

  void _notebook(InkCanvas ink) {
    const page = Rect.fromLTRB(63, 154, 133, 202);
    const lineLengths = [50.0, 38.0, 46.0, 28.0];
    final onPage = motion.written % 4;
    final line = onPage.floor();
    Offset tip = Offset.zero;

    ink.rotated(page.center, -.06, () {
      ink
        ..box(page.inflate(3.5), 6, AppColors.coral)
        ..box(page, 3, Colors.white, width: 2);
      for (var i = 0; i <= line; i++) {
        final part = i < line ? 1.0 : onPage - line;
        final y = page.top + 13 + i * 9.5;
        final end = page.left + 9 + lineLengths[i] * part;
        if (i == line) tip = Offset(end, y);
        if (part < .04) continue;
        // A gentle wave reads as handwriting even at a small size.
        final stroke = Path()..moveTo(page.left + 9, y);
        for (var x = page.left + 9; x < end; x += 2) {
          stroke.lineTo(x, y + math.sin(x * .9 + i) * 1.3);
        }
        ink.line(stroke, width: 2.8, color: AppColors.blue);
      }
      if (motion.written >= 4 && onPage < .3) {
        // The full page folds up over the rings.
        ink.box(
          Rect.fromLTRB(page.left, page.top, page.right,
              page.bottom - page.height * onPage / .3),
          3,
          AppColors.softWhite,
          width: 2,
        );
      }
      for (var i = 0; i < 6; i++) {
        final x = page.left + 8 + i * 10.8;
        ink.line(
          Path()
            ..moveTo(x, page.top - 7)
            ..lineTo(x, page.top + 3),
          width: 3,
        );
      }
    });

    // Left paw holds the book.
    ink
      ..limb(
        Path()
          ..moveTo(67, 146)
          ..quadraticBezierTo(50, 160, 61, 178),
        12,
        _paw,
      )
      ..oval(const Offset(64, 181), 8.5, 7.5, _paw);

    // The pencil hurries while writing and rests above the page otherwise.
    final focus = motion.focus;
    final point = tip +
        Offset((1 - focus) * 9, (1 - focus) * -7) +
        Offset(math.sin(motion.time * 21), math.sin(motion.time * 34)) *
            (1.9 * focus);
    const way = Offset(.6, -.8);
    const side = Offset(.8, .6);
    Path bar(double from, double to, double half) => Path()
      ..addPolygon([
        point + way * from - side * half,
        point + way * to - side * half,
        point + way * to + side * half,
        point + way * from + side * half,
      ], true);
    ink
      ..path(
        Path()
          ..addPolygon([
            point,
            point + way * 10 - side * 4.5,
            point + way * 10 + side * 4.5,
          ], true),
        const Color(0xFFFFE3B8),
        width: 2.4,
      )
      ..path(bar(10, 38, 4.5), AppColors.yellow, width: 2.4)
      ..path(bar(38, 45, 4.5), AppColors.pink, width: 2.4);
    final hand = point + way * 20;
    ink
      ..limb(
        Path()
          ..moveTo(134, 146)
          ..quadraticBezierTo(152, 164, hand.dx + 5, hand.dy + 2),
        12,
        _paw,
      )
      ..oval(hand, 8.5, 7.5, _paw);
  }

  void _heart(InkCanvas ink, double progress) {
    final grow = math.min(1.0, progress * 5) * math.min(1, (1 - progress) * 5);
    ink.canvas
      ..save()
      ..translate(166 + math.sin(progress * 9) * 3, 40 - progress * 22)
      ..scale(grow);
    ink.path(
      Path()
        ..moveTo(0, 13)
        ..cubicTo(-24, -3, -11, -19, 0, -7)
        ..cubicTo(11, -19, 24, -3, 0, 13)
        ..close(),
      AppColors.coral,
    );
    ink.canvas.restore();
  }

  @override
  bool shouldRepaint(_NotePainter oldDelegate) =>
      oldDelegate.step != step || oldDelegate.motion != motion;
}
