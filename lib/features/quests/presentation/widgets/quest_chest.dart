import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../shared/motion/ambient_motion.dart';
import '../../../pet_shop/presentation/art/accessory_art.dart';
import '../../../pet_shop/presentation/art/ink_canvas.dart';

/// A treasure chest that shakes when it can be opened and stays open after.
class QuestChest extends StatefulWidget {
  const QuestChest({
    super.key,
    required this.ready,
    required this.opened,
    this.size = 84,
  });

  final bool ready;
  final bool opened;
  final double size;

  @override
  State<QuestChest> createState() => _QuestChestState();
}

class _QuestChestState extends State<QuestChest> with AmbientMotion {
  static const _secondsPerBeat = 1.6;
  final _beat = ValueNotifier<double>(0);

  @override
  bool get wantsAmbientMotion => widget.ready;

  @override
  void onAmbientTick(double seconds) =>
      _beat.value = (_beat.value + seconds / _secondsPerBeat) % 1;

  @override
  void onAmbientStop() => _beat.value = 0;

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.opened ? 1 : 0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 620),
            curve: Curves.easeOutBack,
            builder: (_, open, __) => CustomPaint(
              size: Size.square(widget.size),
              painter: _ChestPainter(_beat, open, widget.ready),
            ),
          ),
        ),
      );
}

class _ChestPainter extends CustomPainter {
  _ChestPainter(this.beat, this.open, this.ready) : super(repaint: beat);

  final ValueNotifier<double> beat;
  final double open;
  final bool ready;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100);
    final ink = InkCanvas(canvas, stroke: 3.2);
    const wood = Color(0xFFC9803F);
    const gold = Color(0xFFFFC928);
    // The first third of each beat is a shake; the rest is a pause.
    final shake =
        beat.value < .34 ? math.sin(beat.value / .34 * math.pi * 5) * .07 : 0.0;
    if (ready || open > 0) {
      ink.oval(const Offset(50, 52), 46, 40, const Color(0x55FFE27A),
          outline: false);
    }
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(50, 90), width: 78, height: 10),
        Paint()..color = const Color(0x33000000));
    ink.rotated(const Offset(50, 88), shake, () {
      if (open > .1) {
        ink
          ..box(const Rect.fromLTWH(17, 36, 66, 26), 4, const Color(0xFF6B3F22))
          ..oval(Offset(36, 52 - open * 6), 8, 8, gold, width: 2.2)
          ..oval(Offset(64, 52 - open * 6), 8, 8, gold, width: 2.2)
          ..path(starPath(Offset(50, 46 - open * 14), 12), AppColors.yellow,
              width: 2.4);
      }
      canvas
        ..save()
        ..translate(0, -open * 13)
        ..translate(50, 48)
        ..scale(1, 1 - open.clamp(0, 1) * .35)
        ..translate(-50, -48);
      ink
        ..path(
          Path()
            ..moveTo(14, 50)
            ..lineTo(14, 38)
            ..quadraticBezierTo(16, 18, 34, 18)
            ..lineTo(66, 18)
            ..quadraticBezierTo(84, 18, 86, 38)
            ..lineTo(86, 50)
            ..close(),
          const Color(0xFFDE9650),
        )
        ..box(const Rect.fromLTWH(26, 18, 9, 32), 1, gold, width: 2.2)
        ..box(const Rect.fromLTWH(65, 18, 9, 32), 1, gold, width: 2.2);
      canvas.restore();
      ink
        ..box(const Rect.fromLTWH(14, 50, 72, 36), 6, wood)
        ..box(const Rect.fromLTWH(26, 50, 9, 36), 1, gold, width: 2.2)
        ..box(const Rect.fromLTWH(65, 50, 9, 36), 1, gold, width: 2.2)
        ..box(const Rect.fromLTWH(41, 44, 18, 20), 5, gold, width: 2.6)
        ..oval(const Offset(50, 53), 2.6, 3.4, AppColors.ink, outline: false);
    });
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ChestPainter old) =>
      old.open != open || old.ready != ready;
}
