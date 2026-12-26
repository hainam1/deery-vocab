import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../library/application/library_media_loader.dart';
import '../../domain/lesson_game.dart';
import '../../../../core/i18n/tr.dart';

final class LessonPhotoMarker {
  const LessonPhotoMarker({
    required this.box,
    required this.semanticLabel,
    this.number,
  });

  final LessonNormalizedBoundingBox box;
  final String semanticLabel;
  final int? number;
}

class LessonPhotoView extends StatefulWidget {
  const LessonPhotoView({
    required this.mediaLoader,
    required this.relativePath,
    required this.imageWidth,
    required this.imageHeight,
    required this.markers,
    super.key,
  });

  final LibraryMediaLoader mediaLoader;
  final String relativePath;
  final int imageWidth;
  final int imageHeight;
  final List<LessonPhotoMarker> markers;

  @override
  State<LessonPhotoView> createState() => _LessonPhotoViewState();
}

class _LessonPhotoViewState extends State<LessonPhotoView> {
  late Future<Uint8List> _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = widget.mediaLoader.readBytes(widget.relativePath);
  }

  @override
  void didUpdateWidget(covariant LessonPhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.relativePath != widget.relativePath ||
        oldWidget.mediaLoader != widget.mediaLoader) {
      _bytes = widget.mediaLoader.readBytes(widget.relativePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const AspectRatio(
            aspectRatio: 4 / 3,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (!snapshot.hasData) {
          return const _MissingLessonPhoto();
        }
        return RepaintBoundary(
          child: Semantics(
            image: true,
            label: tr('Ảnh Photo Note có đánh dấu đồ vật cần học'),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: AppColors.ink,
                    offset: Offset(0, 4),
                    blurRadius: 0,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(2, 2, 2, 5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: AspectRatio(
                  aspectRatio: widget.imageWidth / widget.imageHeight,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final frames = [
                        for (final marker in widget.markers)
                          lessonMarkerFrame(marker.box, constraints.biggest),
                      ];
                      final badges =
                          lessonMarkerBadges(frames, constraints.biggest);
                      final pixelRatio = MediaQuery.devicePixelRatioOf(context);
                      final cacheWidth = (constraints.maxWidth * pixelRatio)
                          .ceil()
                          .clamp(1, widget.imageWidth)
                          .toInt();
                      final cacheHeight = (constraints.maxHeight * pixelRatio)
                          .ceil()
                          .clamp(1, widget.imageHeight)
                          .toInt();
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            snapshot.data!,
                            fit: BoxFit.fill,
                            cacheWidth: cacheWidth,
                            cacheHeight: cacheHeight,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) =>
                                const _MissingLessonPhoto(),
                          ),
                          for (final (index, marker) in widget.markers.indexed)
                            _frame(marker, frames[index]),
                          for (final (index, marker) in widget.markers.indexed)
                            if (marker.number case final number?)
                              _badge(number, badges[index]),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _frame(LessonPhotoMarker marker, Rect frame) {
    return Positioned.fromRect(
      rect: frame,
      child: IgnorePointer(
        child: Semantics(
          label: marker.semanticLabel,
          child: CustomPaint(
            key: marker.number == null
                ? const Key('lesson-photo-highlight-frame')
                : Key('lesson-photo-marker-frame-${marker.number}'),
            painter: const _OutlinePainter(),
          ),
        ),
      ),
    );
  }

  Widget _badge(int number, Rect badge) {
    return Positioned.fromRect(
      rect: badge,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Container(
            key: Key('lesson-photo-marker-badge-$number'),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.yellow,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 2.5),
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                height: 1,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const double _outlineWidth = 5;
const double _badgeSize = 30;

/// The outline of [box] on a photo of size [photo]. It goes around the object,
/// not over it, except where the object touches the edge of the photo.
@visibleForTesting
Rect lessonMarkerFrame(LessonNormalizedBoundingBox box, Size photo) =>
    Rect.fromLTWH(
      box.x * photo.width,
      box.y * photo.height,
      box.width * photo.width,
      box.height * photo.height,
    ).inflate(_outlineWidth).intersect(Offset.zero & photo);

/// One badge for each frame, next to it where that covers the least of any
/// object. Covering part of a small object counts more than of a large one.
@visibleForTesting
List<Rect> lessonMarkerBadges(List<Rect> frames, Size photo) {
  double overlap(Rect a, Rect b) {
    final shared = a.intersect(b);
    return shared.width <= 0 || shared.height <= 0
        ? 0
        : shared.width * shared.height;
  }

  final badges = <Rect>[];
  double covered(Rect badge) => [
        for (final frame in frames)
          overlap(badge, frame) / (frame.width * frame.height),
        for (final other in badges)
          2 * overlap(badge, other) / (_badgeSize * _badgeSize),
      ].fold(0, (sum, part) => sum + part);

  for (final frame in frames) {
    var best = Rect.zero;
    var least = double.infinity;
    for (final corner in [
      Offset(frame.left, frame.top - _badgeSize),
      Offset(frame.right - _badgeSize, frame.top - _badgeSize),
      Offset(frame.left - _badgeSize, frame.top),
      Offset(frame.right, frame.top),
      Offset(frame.left, frame.bottom),
      Offset(frame.right - _badgeSize, frame.bottom),
    ]) {
      final badge = Rect.fromLTWH(
        corner.dx.clamp(0, math.max(0, photo.width - _badgeSize)),
        corner.dy.clamp(0, math.max(0, photo.height - _badgeSize)),
        _badgeSize,
        _badgeSize,
      );
      final cost = covered(badge);
      if (cost < least) {
        best = badge;
        least = cost;
      }
    }
    badges.add(best);
  }
  return badges;
}

/// Yellow between two dark lines, readable on light and dark photos. Strokes
/// only: a [BoxShadow] fills its whole rectangle and would hide the object.
class _OutlinePainter extends CustomPainter {
  const _OutlinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_outlineWidth / 2),
      const Radius.circular(8),
    );
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
        line,
        paint
          ..color = AppColors.ink
          ..strokeWidth = _outlineWidth,
      )
      ..drawRRect(
        line,
        paint
          ..color = AppColors.yellow
          ..strokeWidth = _outlineWidth - 2,
      );
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) => false;
}

class _MissingLessonPhoto extends StatelessWidget {
  const _MissingLessonPhoto();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('lesson-photo-missing'),
      constraints: const BoxConstraints(minHeight: 180),
      alignment: Alignment.center,
      color: AppColors.softWhite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, size: 42),
          const SizedBox(height: 8),
          Text(
            tr('Ảnh trên máy không còn khả dụng.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
