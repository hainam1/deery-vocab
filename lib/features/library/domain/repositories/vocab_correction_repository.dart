import '../entities/normalized_bounding_box.dart';

abstract interface class VocabCorrectionRepository {
  /// Keeps [box] as where the object of [detectionId] really is; null goes
  /// back to the box the scan gave.
  ///
  /// Other corrections of the same word are left as they are.
  Future<void> saveCorrectedObjectBox({
    required String userId,
    required String detectionId,
    required NormalizedBoundingBox? box,
    required DateTime correctedAt,
  });
}
