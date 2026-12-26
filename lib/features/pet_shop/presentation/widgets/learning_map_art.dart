import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../shared/motion/ambient_motion.dart';
import '../../../../shared/motion/still_picture.dart';
import '../art/map_art.dart';
import 'pet_stage.dart';

/// One learning map, as wide as its box. The ground is painted once; only the
/// moving layer repaints, with the [AmbientClock]. [top] skips that many units.
class LearningMapArt extends StatefulWidget {
  const LearningMapArt({
    super.key,
    required this.mapId,
    this.top = 0,
    this.showStops = false,
  });

  final String mapId;
  final double top;

  /// Draws plain stops, for previews without real days.
  final bool showStops;

  @override
  State<LearningMapArt> createState() => _LearningMapArtState();
}

class _LearningMapArtState extends State<LearningMapArt> with AmbientMotion {
  final _time = ValueNotifier<double>(stillMapTime);

  @override
  void onAmbientTick(double seconds) => _time.value += seconds;

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget layer(CustomPainter painter) => RepaintBoundary(
          child: CustomPaint(painter: painter, size: Size.infinite),
        );
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          StillPicture(
            subject: (widget.mapId, widget.top),
            mayBeLarge: true,
            child: CustomPaint(
              painter: _GroundPainter(widget.mapId, widget.top),
              size: Size.infinite,
            ),
          ),
          layer(_LifePainter(widget.mapId, widget.top, _time)),
          if (widget.showStops) layer(_StopsPainter(widget.top)),
        ],
      ),
    );
  }
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.id, this.top);
  final String id;
  final double top;

  @override
  void paint(Canvas canvas, Size size) =>
      paintInMapUnits(canvas, size, top, () => paintMapGround(canvas, id));

  @override
  bool shouldRepaint(_GroundPainter old) => old.id != id || old.top != top;
}

class _LifePainter extends CustomPainter {
  _LifePainter(this.id, this.top, this.time) : super(repaint: time);
  final String id;
  final double top;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) => paintInMapUnits(
      canvas, size, top, () => paintMapLife(canvas, id, time.value));

  @override
  bool shouldRepaint(_LifePainter old) => old.id != id || old.top != top;
}

class _StopsPainter extends CustomPainter {
  const _StopsPainter(this.top);
  final double top;

  @override
  void paint(Canvas canvas, Size size) =>
      paintInMapUnits(canvas, size, top, () => paintMapStops(canvas));

  @override
  bool shouldRepaint(_StopsPainter old) => old.top != top;
}

/// The shop preview: the camera travels slowly along the map while the pet
/// waits in front.
class LearningMapStage extends StatefulWidget {
  const LearningMapStage({super.key, required this.loadout, required this.pet});

  final Map<String, String> loadout;
  final PetStage pet;

  @override
  State<LearningMapStage> createState() => _LearningMapStageState();
}

class _LearningMapStageState extends State<LearningMapStage>
    with AmbientMotion {
  static const _secondsAlongTheMap = 14;

  /// There and back again: 0..1 on the way down, 1..2 on the way up.
  final _camera = ValueNotifier<double>(0);

  @override
  void onAmbientTick(double seconds) =>
      _camera.value = (_camera.value + seconds / _secondsAlongTheMap) % 2;

  @override
  void didUpdateWidget(LearningMapStage old) {
    super.didUpdateWidget(old);
    // A new map is shown from its first stop.
    if (old.loadout['map'] != widget.loadout['map']) _camera.value = 0;
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final height = math.max(box.maxHeight,
              box.maxWidth * mapArtSize.height / mapArtSize.width);
          return Stack(
            fit: StackFit.expand,
            children: [
              ClipRect(
                child: AnimatedBuilder(
                  animation: _camera,
                  builder: (_, child) => OverflowBox(
                    minHeight: height,
                    maxHeight: height,
                    alignment: Alignment(
                        0,
                        -1 +
                            2 *
                                Curves.easeInOut
                                    .transform(1 - (1 - _camera.value).abs())),
                    child: child,
                  ),
                  child: LearningMapArt(
                    mapId: widget.loadout['map'] ?? '',
                    showStops: true,
                  ),
                ),
              ),
              Positioned(
                left: 8,
                bottom: 4,
                width: box.maxHeight * .46,
                height: box.maxHeight * .52,
                child: widget.pet,
              ),
            ],
          );
        },
      );
}
