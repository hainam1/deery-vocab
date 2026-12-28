import 'dart:math' as math;
import 'dart:ui';

import '../../../core/utils/object_area.dart';
import '../domain/entities/normalized_bounding_box.dart';
import '../domain/entities/photo_note_snapshot.dart';
import '../domain/entities/scan_models.dart';

/// Where a word's object is in its photo: the whole of it, and a spot on it
/// when the scan gave one.
typedef ObjectArea = ({NormalizedBoundingBox box, Offset? point});

extension PhotoNoteObjectAreas on PhotoNoteSnapshot {
  /// The owner's newest correction of [detectionId], or null.
  VocabAnnotation? latestAnnotation(String detectionId) {
    VocabAnnotation? latest;
    for (final item in annotations) {
      if (item.detectionId == detectionId &&
          item.deletedAt == null &&
          (latest == null || item.revision > latest.revision)) {
        latest = item;
      }
    }
    return latest;
  }

  /// Null when the scan gave no box for [detection].
  ///
  /// The box the owner drew comes first, then the full box kept in the scan
  /// answer, then an estimate for scans made before there was one.
  ObjectArea? objectArea(VocabDetection detection) {
    final corrected = latestAnnotation(detection.id)?.correctedBoundingBox;
    if (corrected != null) return (box: corrected, point: null);
    final core = detection.boundingBox;
    if (core == null) return null;
    final (box, point) = _scannedArea(detection.wordRaw, core) ??
        (
          estimateObjectBox(
            Rect.fromLTWH(core.x, core.y, core.width, core.height),
            scannedAt: primaryScanRun?.startedAt,
          ),
          null,
        );
    return (box: normalizedBoxFromRect(box), point: point);
  }

  (Rect, Offset?)? _scannedArea(String word, NormalizedBoundingBox core) {
    final words = primaryScanRun?.rawResponseJson?['words'];
    if (words is! List) return null;
    for (final item in words) {
      if (item is! Map || '${item['word']}'.trim() != word) continue;
      // The same word may have been found twice; the box tells which was kept.
      final itemCore = readScanBox(item['box']);
      final box = readScanBox(item['full_box']);
      if (itemCore == null || box == null) continue;
      final distance = (itemCore.topLeft - Offset(core.x, core.y)).distance;
      if (distance > 0.001) continue;
      return (box, readScanPoint(item['point'], box));
    }
    return null;
  }
}

/// Keeps rounding from pushing a box that touches an edge out of the photo.
NormalizedBoundingBox normalizedBoxFromRect(Rect rect) {
  final x = rect.left.clamp(0.0, 0.999);
  final y = rect.top.clamp(0.0, 0.999);
  return NormalizedBoundingBox(
    x: x,
    y: y,
    width: math.min(math.max(rect.right - x, 0.001), 1 - x),
    height: math.min(math.max(rect.bottom - y, 0.001), 1 - y),
  );
}

extension NormalizedBoundingBoxRect on NormalizedBoundingBox {
  Rect get rect => Rect.fromLTWH(x, y, width, height);
}
