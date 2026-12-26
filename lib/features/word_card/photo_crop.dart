import 'dart:math' as math;
import 'dart:ui';

import '../library/domain/entities/normalized_bounding_box.dart';

/// The part of a photo to show so that [box] fills a frame of [aspect]
/// (width / height) with some room around it. Without a box, the middle.
///
/// The result always lies inside the photo and always has the frame's shape,
/// so the picture is never stretched.
Rect photoCrop(Size image, double aspect, NormalizedBoundingBox? box) {
  // The largest frame-shaped rectangle the photo can hold.
  final fullWidth = math.min(image.width, image.height * aspect);
  var width = fullWidth;
  var center = image.center(Offset.zero);
  if (box != null) {
    final object = Rect.fromLTWH(
      box.x * image.width,
      box.y * image.height,
      box.width * image.width,
      box.height * image.height,
    );
    center = object.center;
    // A fifth of room on every side, and never closer than a third of the
    // photo, where a small object would turn into a blur.
    width = math
        .max(object.width * 1.4, object.height * 1.4 * aspect)
        .clamp(fullWidth / 3, fullWidth)
        .toDouble();
  }
  final height = width / aspect;
  return Rect.fromLTWH(
    (center.dx - width / 2).clamp(0.0, image.width - width),
    (center.dy - height / 2).clamp(0.0, image.height - height),
    width,
    height,
  );
}
