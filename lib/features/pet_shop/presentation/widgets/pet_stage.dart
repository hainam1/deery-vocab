import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/i18n/tr.dart';
import '../../../../shared/motion/ambient_motion.dart';
import '../../../../shared/motion/scroll_picture.dart';
import '../../../../shared/motion/still_picture.dart';
import '../../domain/shop_models.dart';
import '../art/accessory_art.dart';
import '../art/background_art.dart';
import '../art/companion_art.dart';
import '../art/ink_canvas.dart';
import '../art/map_art.dart';
import '../art/pet_art.dart';
import '../art/skill_art.dart';

/// An animated pet in its scene. Tap it to see a trick.
///
/// Motion stops completely when the platform asks for reduced animations, and
/// while the widget is out of view, see [AmbientMotion].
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

class _PetStageState extends State<PetStage>
    with SingleTickerProviderStateMixin, AmbientMotion {
  late final AnimationController _action;
  final _time = ValueNotifier<double>(.6);

  @override
  void initState() {
    super.initState();
    _action = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
  }

  bool get _canMove =>
      widget.animate &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  bool get wantsAmbientMotion => widget.animate;

  @override
  void onAmbientTick(double seconds) => _time.value += seconds;

  @override
  void didUpdateWidget(PetStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadout.toString() != widget.loadout.toString() ||
        (oldWidget.mood != widget.mood && widget.mood == PetMood.happy)) {
      _trick();
    }
  }

  void _trick() {
    if (_canMove) _action.forward(from: 0);
  }

  @override
  void dispose() {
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
        child: ScrollPicture(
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

/// One still scene without a pet, for headers and banners.
class SceneArt extends StatelessWidget {
  const SceneArt({super.key, required this.backgroundId});

  final String backgroundId;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: StillPicture(
          subject: backgroundId,
          child: CustomPaint(
            painter: _ScenePainter(backgroundId),
            size: Size.infinite,
          ),
        ),
      );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.backgroundId);
  final String backgroundId;

  @override
  void paint(Canvas canvas, Size size) {
    if (!size.isEmpty) paintBackground(canvas, size, backgroundId, 5.4);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.backgroundId != backgroundId;
}

/// A still thumbnail for grids, so a full shelf costs no per-frame work.
class ShopItemArt extends StatelessWidget {
  const ShopItemArt({super.key, required this.item});

  final ShopItem item;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: StillPicture(
          subject: item.id,
          child: CustomPaint(
            painter: _ItemPainter(item),
            size: Size.infinite,
          ),
        ),
      );
}

class _ItemPainter extends CustomPainter {
  const _ItemPainter(this.item);

  final ShopItem item;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ink = InkCanvas(canvas);
    // Only the item itself: the pet on stage is where it gets worn.
    switch (item.category) {
      case ShopCategory.background:
        paintBackground(canvas, size, item.id, 5.4);
      case ShopCategory.map:
        // The upper bend shows the theme's landmark and the trail.
        paintInMapUnits(canvas, size, 6, () {
          paintMapGround(canvas, item.id);
          paintMapLife(canvas, item.id, stillMapTime);
          paintMapStops(canvas);
        });
      case ShopCategory.skill:
        _framed(canvas, size, const Rect.fromLTWH(-11, -11, 122, 122),
            () => paintSkill(canvas, item.effect));
      case ShopCategory.companion:
        _framed(canvas, size, const Rect.fromLTWH(-50, -50, 100, 100),
            () => paintBuddy(ink, item.id, const PetPose(time: .6)));
      case ShopCategory.effect:
        _framed(canvas, size, const Rect.fromLTWH(-4, -4, 108, 108),
            () => paintEffectIcon(ink, item.id));
      case ShopCategory.accessory:
        final frame = accessoryFrames[item.id];
        if (frame == null) return;
        // The minimum keeps a bow tie smaller than a hat.
        final view = Rect.fromCenter(
          center: frame.center,
          width: math.max(frame.width * 1.25, 90),
          height: math.max(frame.height * 1.3, 90),
        );
        _framed(canvas, size, view, () => paintAccessoryIcon(ink, item.id));
      case ShopCategory.pet:
        _framed(
          canvas,
          size,
          const Rect.fromLTWH(0, -22, 200, 242),
          () => paintPet(canvas, petId: item.id, pose: const PetPose(time: .6)),
        );
    }
  }

  /// Fits [view] into the tile, centred.
  static void _framed(Canvas canvas, Size size, Rect view, VoidCallback paint) {
    final scale = math.min(size.width / view.width, size.height / view.height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-view.center.dx, -view.center.dy);
    paint();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ItemPainter old) => old.item.id != item.id;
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
