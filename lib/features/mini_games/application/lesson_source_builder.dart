import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../library/application/library_media_loader.dart';
import '../../library/application/object_area.dart';
import '../../library/domain/entities/library_enums.dart';
import '../../library/domain/entities/photo_note_snapshot.dart';
import '../../library/domain/entities/scan_models.dart';
import '../../library/domain/repositories/library_repository.dart';
import '../domain/lesson_game.dart';
import '../domain/lesson_session.dart';

enum LessonSourceExclusionReason {
  ownerMismatch,
  deletedSource,
  missingMedia,
  scanUnavailable,
  rejectedTarget,
  missingBoundingBox,
  invalidAnswer,
  duplicateAnswer,
}

final class LessonSourceBuildResult {
  const LessonSourceBuildResult({
    required this.items,
    required this.sourceRevisionHash,
    required this.exclusionCounts,
  });

  final List<LessonMasteryItem> items;
  final String sourceRevisionHash;
  final Map<LessonSourceExclusionReason, int> exclusionCounts;
}

/// An older word that may fill up a lesson, with the photos that show it.
typedef LessonReviewWord = ({String word, Iterable<String> photoNoteIds});

final class LessonSourceLoader {
  const LessonSourceLoader({
    required LibraryRepository repository,
    required LibraryMediaLoader mediaLoader,
  })  : _repository = repository,
        _mediaLoader = mediaLoader;

  final LibraryRepository _repository;
  final LibraryMediaLoader _mediaLoader;

  /// The words of the photos and, when they are fewer than [maxItems], the
  /// first of [reviewWords] that can be asked.
  Future<LessonSourceBuildResult> load({
    required String userId,
    required Iterable<String> photoNoteIds,
    required int maxItems,
    Iterable<LessonReviewWord> reviewWords = const [],
  }) async {
    final own = await _loadPhotos(
      userId: userId,
      photoNoteIds: photoNoteIds,
      maxItems: maxItems,
    );
    final items = [...own.items];
    final answers = {for (final item in items) item.answerNormalized};
    final older = <LessonMasteryItem>[];
    final waiting = [
      for (final word in reviewWords)
        if (answers.add(normalizeLessonAnswer(word.word))) word,
    ];
    // Only as many photos at a time as are still needed: some have to be
    // fetched from the cloud first.
    for (var next = 0;
        items.length + older.length < maxItems &&
            next < waiting.length &&
            next < _maxReviewWords;) {
      final batch = waiting
          .skip(next)
          .take(maxItems - items.length - older.length)
          .toList();
      next += batch.length;
      final found = await Future.wait([
        for (final word in batch) _findWord(userId, word),
      ]);
      older.addAll(found.whereType<LessonMasteryItem>());
    }
    if (older.isEmpty) return own;
    // Words of one photo are asked together.
    final photos = {for (final item in older) item.photoNoteId};
    items.addAll([
      for (final photo in photos)
        ...older.where((item) => item.photoNoteId == photo),
    ]);
    return LessonSourceBuildResult(
      items: List.unmodifiable(items),
      sourceRevisionHash: _hashItems(items),
      exclusionCounts: own.exclusionCounts,
    );
  }

  /// Enough to replace pictures that cannot be fetched right now, without
  /// trying the whole album.
  static const _maxReviewWords = 60;

  Future<LessonMasteryItem?> _findWord(
    String userId,
    LessonReviewWord word,
  ) async {
    final answer = normalizeLessonAnswer(word.word);
    for (final photo in word.photoNoteIds.take(3)) {
      final source = await _loadPhotos(
        userId: userId,
        photoNoteIds: [photo],
        maxItems: 500,
      );
      for (final item in source.items) {
        if (item.answerNormalized == answer) return item;
      }
    }
    return null;
  }

  Future<LessonSourceBuildResult> _loadPhotos({
    required String userId,
    required Iterable<String> photoNoteIds,
    required int maxItems,
  }) async {
    final uniqueIds = photoNoteIds.toSet().toList()..sort();
    final snapshots = <PhotoNoteSnapshot>[];
    final localPaths = <String>{};
    await Future.wait([
      for (final photoNoteId in uniqueIds)
        () async {
          final snapshot = await _repository.getPhotoNoteSnapshot(
            userId: userId,
            photoNoteId: photoNoteId,
          );
          if (snapshot == null) return;
          snapshots.add(snapshot);
          final path = snapshot.mediaAsset.displayRelativePath;
          // Missing media is represented in the build result, not as a crash.
          if (await _hasPicture(path)) localPaths.add(path);
        }(),
    ]);
    return buildLessonSource(
      userId: userId,
      snapshots: snapshots,
      locallyAvailablePaths: localPaths,
      maxItems: maxItems,
    );
  }

  Future<bool> isSessionSourceAvailable(LessonSession session) async {
    final itemsByPhotoNote = <String, List<LessonMasteryItem>>{};
    for (final item in session.items) {
      itemsByPhotoNote.putIfAbsent(item.photoNoteId, () => []).add(item);
    }
    for (final entry in itemsByPhotoNote.entries) {
      final snapshot = await _repository.getPhotoNoteSnapshot(
        userId: session.userId,
        photoNoteId: entry.key,
      );
      if (snapshot == null ||
          snapshot.photoNote.userId != session.userId ||
          snapshot.photoNote.isDeleted ||
          snapshot.mediaAsset.deletedAt != null ||
          entry.value.any(
            (item) =>
                item.mediaAssetId != snapshot.mediaAsset.id ||
                item.imageRelativePath !=
                    snapshot.mediaAsset.displayRelativePath,
          )) {
        return false;
      }
      if (!await _hasPicture(snapshot.mediaAsset.displayRelativePath)) {
        return false;
      }
    }
    return true;
  }

  /// Whether the picture can be shown. One taken on another device, or removed
  /// from this one to save space, is fetched here.
  Future<bool> _hasPicture(String path) async {
    try {
      if (await _mediaLoader.sizeBytes(path) > 0) return true;
    } on LibraryMediaLoadException {
      // Not on this device yet.
    }
    try {
      return (await _mediaLoader.readBytes(path)).isNotEmpty;
    } on LibraryMediaLoadException {
      return false;
    }
  }
}

LessonSourceBuildResult buildLessonSource({
  required String userId,
  required Iterable<PhotoNoteSnapshot> snapshots,
  required Set<String> locallyAvailablePaths,
  required int maxItems,
}) {
  if (maxItems <= 0) {
    throw ArgumentError.value(maxItems, 'maxItems', 'must be positive');
  }
  final orderedSnapshots = snapshots.toList()
    ..sort((left, right) {
      final leftAt = left.mediaAsset.capturedAt ?? left.mediaAsset.createdAt;
      final rightAt = right.mediaAsset.capturedAt ?? right.mediaAsset.createdAt;
      final byTime = leftAt.compareTo(rightAt);
      return byTime != 0
          ? byTime
          : left.photoNote.id.compareTo(right.photoNote.id);
    });
  final exclusionCounts = <LessonSourceExclusionReason, int>{};
  final candidates = <LessonMasteryItem>[];
  final normalizedAnswers = <String>{};

  void exclude(LessonSourceExclusionReason reason, [int count = 1]) {
    exclusionCounts.update(
      reason,
      (current) => current + count,
      ifAbsent: () => count,
    );
  }

  for (final snapshot in orderedSnapshots) {
    if (snapshot.photoNote.userId != userId ||
        snapshot.mediaAsset.userId != userId) {
      exclude(LessonSourceExclusionReason.ownerMismatch);
      continue;
    }
    if (snapshot.photoNote.isDeleted || snapshot.mediaAsset.deletedAt != null) {
      exclude(LessonSourceExclusionReason.deletedSource);
      continue;
    }
    if (!locallyAvailablePaths.contains(
      snapshot.mediaAsset.displayRelativePath,
    )) {
      exclude(LessonSourceExclusionReason.missingMedia);
      continue;
    }
    final scanRun = snapshot.primaryScanRun;
    if (scanRun == null || scanRun.status != ScanRunStatus.succeeded) {
      exclude(LessonSourceExclusionReason.scanUnavailable);
      continue;
    }

    final annotations = snapshot.annotationsByDetectionId;
    final detections = snapshot.detections.toList()
      ..sort((left, right) {
        final byOrder = left.displayOrder.compareTo(right.displayOrder);
        return byOrder != 0 ? byOrder : left.id.compareTo(right.id);
      });
    for (final detection in detections) {
      final latest = _latestActiveAnnotation(
        annotations[detection.id] ?? const [],
      );
      if (latest?.qualityStatus == AnnotationQualityStatus.rejected) {
        exclude(LessonSourceExclusionReason.rejectedTarget);
        continue;
      }
      final sourceBox = latest?.correctedBoundingBox ?? detection.boundingBox;
      if (sourceBox == null) {
        exclude(LessonSourceExclusionReason.missingBoundingBox);
        continue;
      }
      // As scanned: "der Stuhl" is misspelled without its capital letter.
      final answer = (latest?.correctedWord ?? detection.wordRaw).trim();
      final normalizedAnswer = normalizeLessonAnswer(answer);
      if (!isLessonAnswer(normalizedAnswer)) {
        exclude(LessonSourceExclusionReason.invalidAnswer);
        continue;
      }
      if (!normalizedAnswers.add(normalizedAnswer)) {
        exclude(LessonSourceExclusionReason.duplicateAnswer);
        continue;
      }

      final revisionPayload = <Object?>[
        snapshot.photoNote.id,
        snapshot.photoNote.updatedAt.toIso8601String(),
        snapshot.mediaAsset.id,
        snapshot.mediaAsset.contentHashSha256,
        scanRun.id,
        scanRun.responseHashSha256,
        detection.id,
        latest?.id,
        latest?.revision,
        latest?.updatedAt.toIso8601String(),
        normalizedAnswer,
        sourceBox.x,
        sourceBox.y,
        sourceBox.width,
        sourceBox.height,
      ];
      // The frame of a lesson goes around the whole object. The revision above
      // stays on the stored box, so it does not change for saved lessons.
      final objectBox = snapshot.objectArea(detection)?.box ?? sourceBox;
      candidates.add(
        LessonMasteryItem(
          id: detection.id,
          photoNoteId: snapshot.photoNote.id,
          mediaAssetId: snapshot.mediaAsset.id,
          imageRelativePath: snapshot.mediaAsset.displayRelativePath,
          imageWidth: snapshot.mediaAsset.width,
          imageHeight: snapshot.mediaAsset.height,
          targetId: detection.id,
          boundingBox: LessonNormalizedBoundingBox(
            x: objectBox.x,
            y: objectBox.y,
            width: objectBox.width,
            height: objectBox.height,
          ),
          answer: answer,
          sourceRevision: _hashJson(revisionPayload),
        ),
      );
    }
  }

  final selected = List<LessonMasteryItem>.unmodifiable(
    candidates.take(maxItems),
  );
  return LessonSourceBuildResult(
    items: selected,
    sourceRevisionHash: _hashItems(selected),
    exclusionCounts: Map.unmodifiable(exclusionCounts),
  );
}

LessonWordHints buildLessonWordHints(
    LessonMasteryItem item, PhotoNoteSnapshot? snapshot) {
  if (snapshot == null ||
      snapshot.photoNote.id != item.photoNoteId ||
      snapshot.photoNote.isDeleted) {
    return const LessonWordHints();
  }
  final detections =
      snapshot.detections.where((value) => value.id == item.targetId);
  if (detections.isEmpty) return const LessonWordHints();
  final detection = detections.first;
  final latest = _latestActiveAnnotation(
      snapshot.annotationsByDetectionId[detection.id] ?? const []);
  if (latest?.qualityStatus == AnnotationQualityStatus.rejected ||
      normalizeLessonAnswer(
              latest?.correctedWord ?? detection.wordNormalized) !=
          item.answerNormalized) {
    return const LessonWordHints();
  }
  // Do not show scan metadata for a different word after a user correction.
  final sameScanWord =
      normalizeLessonAnswer(detection.wordNormalized) == item.answerNormalized;
  return LessonWordHints(
      meaningVi: latest?.correctedMeaningVi ??
          (sameScanWord ? detection.meaningVi : null),
      phonetic: latest?.correctedPhonetic ??
          (sameScanWord ? detection.phonetic : null));
}

VocabAnnotation? _latestActiveAnnotation(
  Iterable<VocabAnnotation> annotations,
) {
  VocabAnnotation? latest;
  for (final annotation in annotations) {
    if (annotation.deletedAt != null) {
      continue;
    }
    if (latest == null ||
        annotation.revision > latest.revision ||
        (annotation.revision == latest.revision &&
            annotation.updatedAt.isAfter(latest.updatedAt)) ||
        (annotation.revision == latest.revision &&
            annotation.updatedAt == latest.updatedAt &&
            annotation.id.compareTo(latest.id) > 0)) {
      latest = annotation;
    }
  }
  return latest;
}

String _hashItems(Iterable<LessonMasteryItem> items) => _hashJson([
      for (final item in items) [item.id, item.sourceRevision],
    ]);

String _hashJson(Object? value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();
