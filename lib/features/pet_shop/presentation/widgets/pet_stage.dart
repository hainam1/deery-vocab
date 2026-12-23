import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/i18n/tr.dart';
import '../../domain/shop_models.dart';
import '../art/background_art.dart';
import '../art/pet_art.dart';
import '../art/skill_art.dart';

/// An animated pet in its scene. Tap it to see a trick.
///
/// Motion stops completely when the platform asks for reduced animations, and
/// while the widget is offstage because the ticker follows [TickerMode].
class PetStage extends StatefulWidget {
  const PetStage({
    super.key,
    required this.loadout,
    this.mood = PetMood.calm,
    this.showBackground = true,
    this.animate = true,
    this.semanticLabel,
  });

  final Map<String, String> loadout;
  final PetMood mood;
  final bool showBackground;
  final bool animate;
  final String? semanticLabel;

  @override
  State<PetStage> createState() => _PetStageState();
}

class _PetStageState extends State<PetStage> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _action;
  final _time = ValueNotifier<double>(.6);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(
      (elapsed) => _time.value =
          .6 + elapsed.inMicroseconds / Duration.microsecondsPerSecond,
    );
    _action = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  bool get _canMove =>
      widget.animate &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(PetStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
    if (oldWidget.loadout.toString() != widget.loadout.toString() ||
        (oldWidget.mood != widget.mood && widget.mood == PetMood.happy)) {
      _trick();
    }
  }

  void _syncTicker() {
    if (_canMove && !_ticker.isActive) {
      _ticker.start();
    } else if (!_canMove && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _trick() {
    if (_canMove) _action.forward(from: 0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _action.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.semanticLabel ?? tr('Thú cưng của bạn'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.animate ? _trick : null,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _PetStagePainter(
              loadout: widget.loadout,
              mood: widget.mood,
              showBackground: widget.showBackground,
              time: _time,
              action: _action,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _PetStagePainter extends CustomPainter {
  _PetStagePainter({
    required this.loadout,
    required this.mood,
    required this.showBackground,
    required this.time,
    required this.action,
  }) : super(repaint: Listenable.merge([time, action]));

  final Map<String, String> loadout;
  final PetMood mood;
  final bool showBackground;
  final ValueNotifier<double> time;
  final Animation<double> action;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (showBackground) {
      paintBackground(canvas, size, loadout['background'], time.value);
    }
    // Leave headroom so a jump and tall hats stay inside the frame.
    final fill = showBackground ? .80 : .92;
    final scale = (size.height * fill / petArtSize.height)
        .clamp(0.0, size.width * .94 / petArtSize.width);
    canvas
      ..save()
      ..translate(
        (size.width - petArtSize.width * scale) / 2,
        size.height * .97 - petArtSize.height * scale,
      )
      ..scale(scale);
    paintPet(
      canvas,
      petId: loadout['pet'] ?? 'pet_capy',
      loadout: loadout,
      pose: PetPose(time: time.value, action: action.value, mood: mood),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PetStagePainter old) =>
      old.loadout != loadout ||
      old.mood != mood ||
      old.showBackground != showBackground;
}

/// A still thumbnail for grids, so a full shelf costs no per-frame work.
class ShopItemArt extends StatelessWidget {
  const ShopItemArt({super.key, required this.item, required this.petId});

  final ShopItem item;

  /// Accessories are modelled by the pet currently on stage.
  final String petId;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _ItemPainter(item, petId),
            size: Size.infinite,
          ),
        ),
      );
}

class _ItemPainter extends CustomPainter {
  const _ItemPainter(this.item, this.petId);

  final ShopItem item;
  final String petId;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (item.category == ShopCategory.background) {
      paintBackground(canvas, size, item.id, 5.4);
      return;
    }
    if (item.category == ShopCategory.skill) {
      final scale = size.shortestSide * .82 / 100;
      canvas
        ..save()
        ..translate(
            (size.width - 100 * scale) / 2, (size.height - 100 * scale) / 2)
        ..scale(scale);
      paintSkill(canvas, item.effect);
      canvas.restore();
      return;
    }
    final isPet = item.category == ShopCategory.pet;
    // Accessories zoom in on the head and neck.
    final view = isPet
        ? const Rect.fromLTWH(0, -6, 200, 226)
        : const Rect.fromLTWH(26, -12, 148, 180);
    final scale =
        (size.height / view.height).clamp(0.0, size.width / view.width);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(
        (size.width - view.width * scale) / 2 - view.left * scale,
        size.height - view.bottom * scale,
      )
      ..scale(scale);
    paintPet(
      canvas,
      petId: isPet ? item.id : petId,
      pose: const PetPose(time: .6),
      loadout: isPet ? const {} : {item.slot!: item.id},
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ItemPainter old) =>
      old.item.id != item.id || old.petId != petId;
}

/// A skill icon for the arena's quick bar.
class SkillIcon extends StatelessWidget {
  const SkillIcon({super.key, required this.effect, this.size = 32});

  final String effect;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: _SkillPainter(effect),
        ),
      );
}

class _SkillPainter extends CustomPainter {
  const _SkillPainter(this.effect);
  final String effect;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100);
    paintSkill(canvas, effect);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkillPainter old) => old.effect != effect;
}
