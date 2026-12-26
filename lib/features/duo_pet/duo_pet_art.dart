import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/i18n/tr.dart';
import '../pet_shop/presentation/art/ink_canvas.dart';
import '../pet_shop/presentation/art/pet_art.dart';
import '../pet_shop/presentation/widgets/pet_stage.dart';
import 'duo_pet_models.dart';

/// The shared pet at its current size, on its own background.
class DuoPetArt extends StatelessWidget {
  const DuoPetArt({
    super.key,
    required this.petId,
    required this.days,
    this.sulking = false,
    this.happy = false,
    this.animate = true,
    this.full = false,
    this.semanticLabel,
  });

  /// Null draws the egg.
  final String? petId;
  final int days;
  final bool sulking;
  final bool happy;
  final bool animate;

  /// Fills the stage whatever the size of the pet.
  final bool full;
  final String? semanticLabel;

  /// How much of the stage the pet fills.
  static double scaleOf(DuoStage stage) => switch (stage) {
        DuoStage.egg => .62,
        DuoStage.baby => .6,
        DuoStage.kid => .74,
        DuoStage.teen => .87,
        DuoStage.grown => 1,
      };

  Map<String, String> _outfit(String petId, DuoStage stage) => {
        'pet': petId,
        if (stage == DuoStage.baby) 'head': 'acc_ribbon',
        if (stage == DuoStage.teen || stage == DuoStage.grown)
          'neck': 'acc_scarf',
        if (stage == DuoStage.grown) ...{
          'head': 'acc_crown',
          'effect': 'fx_sparkles',
        },
      };

  @override
  Widget build(BuildContext context) {
    final petId = this.petId;
    final stage = petId == null ? DuoStage.egg : DuoStage.at(days);
    final scale = full ? .96 : scaleOf(stage);
    return Semantics(
      image: true,
      label: semanticLabel,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _ScenePainter(sulking)),
          Align(
            alignment: const Alignment(0, .82),
            child: FractionallySizedBox(
              widthFactor: scale,
              heightFactor: scale * .92,
              child: petId == null
                  ? CustomPaint(painter: _EggPainter(days))
                  : ExcludeSemantics(
                      child: PetStage(
                        loadout: _outfit(petId, stage),
                        mood: sulking
                            ? PetMood.sad
                            : happy
                                ? PetMood.happy
                                : PetMood.calm,
                        showBackground: false,
                        animate: animate,
                      ),
                    ),
            ),
          ),
          if (sulking)
            Positioned(
              right: 14,
              top: 14,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.ink, width: 2.4),
                ),
                child: Text(
                  tr('Hứ, dỗi rồi!'),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontFamily: 'Nunito',
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.grey);

  final bool grey;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = grey ? const Color(0xFFCBD5DF) : const Color(0xFFFFE3C2),
    );
    final sun = Offset(w * .16, h * .22);
    canvas
      ..drawCircle(
        sun,
        h * .1,
        Paint()
          ..color = grey ? const Color(0xFFE9EDF1) : const Color(0xFFFFC857),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(w / 2, h * 1.12),
          width: w * 1.35,
          height: h * .86,
        ),
        Paint()
          ..color = grey ? const Color(0xFFA9BBAE) : const Color(0xFFA9DB8B),
      );
    // A round nest under the pet.
    final nest = Rect.fromCenter(
      center: Offset(w / 2, h * .9),
      width: h * .82,
      height: h * .17,
    );
    canvas
      ..drawOval(nest, Paint()..color = const Color(0xFFD9A868))
      ..drawOval(
        nest,
        Paint()
          ..color = AppColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.grey != grey;
}

/// One more crack for every shared day until it hatches.
class _EggPainter extends CustomPainter {
  const _EggPainter(this.days);

  final int days;

  @override
  void paint(Canvas canvas, Size size) {
    const art = Size(200, 220);
    final scale = (size.width / art.width).clamp(0.0, size.height / art.height);
    canvas
      ..save()
      ..translate((size.width - art.width * scale) / 2,
          size.height - art.height * scale)
      ..scale(scale);
    final ink = InkCanvas(canvas, stroke: 5);
    final shell = Path()
      ..moveTo(100, 14)
      ..cubicTo(150, 14, 178, 92, 178, 136)
      ..cubicTo(178, 184, 144, 210, 100, 210)
      ..cubicTo(56, 210, 22, 184, 22, 136)
      ..cubicTo(22, 92, 50, 14, 100, 14)
      ..close();
    ink.path(shell, const Color(0xFFFFF6E3));
    canvas
      ..save()
      ..clipPath(shell);
    for (final (x, y, r, color) in const [
      (62.0, 82.0, 15.0, AppColors.mint),
      (138.0, 66.0, 11.0, AppColors.pink),
      (148.0, 142.0, 18.0, AppColors.yellow),
      (52.0, 158.0, 13.0, AppColors.lavender),
      (98.0, 184.0, 12.0, AppColors.coral),
    ]) {
      canvas.drawCircle(Offset(x, y), r, Paint()..color = color);
    }
    canvas.restore();
    ink.path(shell, const Color(0x00000000));
    // Eyes from inside, so it is already someone.
    ink
      ..oval(const Offset(80, 124), 5, 7, AppColors.ink)
      ..oval(const Offset(120, 124), 5, 7, AppColors.ink)
      ..line(
        Path()
          ..moveTo(92, 138)
          ..quadraticBezierTo(100, 146, 108, 138),
        width: 4,
      );
    if (days >= 1) {
      ink.line(
        Path()
          ..moveTo(100, 16)
          ..lineTo(92, 34)
          ..lineTo(106, 44)
          ..lineTo(97, 60),
        width: 4,
      );
    }
    if (days >= 2) {
      ink.line(
        Path()
          ..moveTo(174, 104)
          ..lineTo(156, 100)
          ..lineTo(150, 114)
          ..lineTo(134, 104),
        width: 4,
      );
    }
    if (days >= 3) {
      ink.line(
        Path()
          ..moveTo(26, 116)
          ..lineTo(44, 126)
          ..lineTo(50, 110)
          ..lineTo(66, 118),
        width: 4,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EggPainter old) => old.days != days;
}
