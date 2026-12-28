import 'dart:math' as math;
import 'dart:ui';

/// The `box` of a scan is only the middle of the object, which arrows point
/// at: this share of its width and height.
const double objectCoreRatio = 0.25;

/// Before this day the middle was half of the width and height.
final DateTime _coreRatioChangedAt = DateTime.utc(2026, 8, 27);

/// Rounding to whole thousandths moves an edge by up to this much.
const double _roundingSlack = 0.008;

const Rect _photo = Rect.fromLTWH(0, 0, 1, 1);

/// The whole object around [core], for scans saved without their full box.
///
/// The server shrank every box around its own centre, so growing it back gives
/// the object to within rounding. A result that leaves the photo shows the box
/// was shrunk less than assumed, so the next smaller growth is tried.
Rect estimateObjectBox(Rect core, {DateTime? scannedAt}) {
  final isOld = scannedAt != null && scannedAt.isBefore(_coreRatioChangedAt);
  for (final growth in [if (!isOld) 1 / objectCoreRatio, 2.0]) {
    final box = Rect.fromCenter(
      center: core.center,
      width: core.width * growth,
      height: core.height * growth,
    );
    final allowed = _photo.inflate(_roundingSlack);
    if (box.left >= allowed.left &&
        box.top >= allowed.top &&
        box.right <= allowed.right &&
        box.bottom <= allowed.bottom) {
      return box.intersect(_photo);
    }
  }
  return core;
}

/// The middle of [box], in the form older apps and shared photos expect.
Rect objectCore(Rect box) => Rect.fromCenter(
      center: box.center,
      width: math.max(box.width * objectCoreRatio, 0.001),
      height: math.max(box.height * objectCoreRatio, 0.001),
    );

/// Reads a `{x, y, w, h}` map of the scan answer, 0-1000. Null when it is
/// missing or not a box inside the photo.
Rect? readScanBox(Object? value) {
  if (value is! Map) return null;
  final sides = [value['x'], value['y'], value['w'], value['h']];
  if (sides.any((side) => side is! num || !side.isFinite || side < 0)) {
    return null;
  }
  final [x, y, width, height] = sides.cast<num>();
  if (width == 0 || height == 0 || x + width > 1000 || y + height > 1000) {
    return null;
  }
  return Rect.fromLTWH(x / 1000, y / 1000, width / 1000, height / 1000);
}

/// Reads the `{x, y}` spot on the object, 0-1000. Null when it is missing or
/// lies outside [box].
Offset? readScanPoint(Object? value, Rect? box) {
  if (value is! Map || box == null) return null;
  final x = value['x'], y = value['y'];
  if (x is! num || y is! num || !x.isFinite || !y.isFinite) return null;
  final point = Offset(x / 1000, y / 1000);
  return point.dx >= box.left &&
          point.dx <= box.right &&
          point.dy >= box.top &&
          point.dy <= box.bottom
      ? point
      : null;
}
