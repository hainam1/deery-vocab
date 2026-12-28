import 'dart:typed_data';

import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/library/domain/entities/library_enums.dart';
import 'package:capy_vocab/features/library/domain/entities/media_asset.dart';
import 'package:capy_vocab/features/library/domain/entities/normalized_bounding_box.dart';
import 'package:capy_vocab/features/library/domain/entities/photo_note.dart';
import 'package:capy_vocab/features/library/domain/entities/photo_note_snapshot.dart';
import 'package:capy_vocab/features/library/domain/entities/scan_models.dart';
import 'package:capy_vocab/features/library/domain/repositories/library_repository.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_source_builder.dart';
import 'package:flutter_test/flutter_test.dart';

const _userId = '00000000-0000-4000-8000-000000000001';
const _otherUserId = '00000000-0000-4000-8000-000000000002';
const _hash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

void main() {
  test('hints use corrected metadata and reject a different frozen answer', () {
    final snapshot = _snapshot(seed: 1, detections: [
      _DetectionSeed(
          word: 'apple', box: _box(.1), meaningVi: 'Táo', phonetic: '/apple/')
    ], annotations: [
      const _AnnotationSeed(
          detectionIndex: 0,
          revision: 1,
          quality: AnnotationQualityStatus.corrected,
          correctedMeaningVi: 'Quả táo',
          correctedPhonetic: '/ˈæp.əl/')
    ]);
    final item = buildLessonSource(
            userId: _userId,
            snapshots: [snapshot],
            locallyAvailablePaths: {'capy_scans/1.jpg'},
            maxItems: 1)
        .items
        .single;
    final hints = buildLessonWordHints(item, snapshot);
    expect(hints.meaningVi, 'Quả táo');
    expect(hints.phonetic, '/ˈæp.əl/');
    final changed = _snapshot(seed: 1, detections: [
      _DetectionSeed(
          word: 'cup', box: _box(.1), meaningVi: 'Cốc', phonetic: '/kʌp/')
    ]);
    expect(buildLessonWordHints(item, changed).meaningVi, isNull);
    expect(buildLessonWordHints(item, null).phonetic, isNull);
  });

  test('a German noun keeps its article and capital letter', () {
    final source = buildLessonSource(
      userId: _userId,
      snapshots: [
        _snapshot(
          seed: 1,
          detections: [_DetectionSeed(word: 'der Stuhl', box: _box(.1))],
        ),
      ],
      locallyAvailablePaths: {'capy_scans/1.jpg'},
      maxItems: 1,
    );
    expect(source.items.single.answer, 'der Stuhl');
  });

  test('freezes latest accepted corrections, bbox and deterministic revision',
      () {
    final snapshot = _snapshot(
      seed: 1,
      detections: [
        _DetectionSeed(word: 'Apple', box: _box(0.1)),
        _DetectionSeed(word: ' apple ', box: _box(0.2)),
        const _DetectionSeed(word: 'cup'),
        _DetectionSeed(word: 'book', box: _box(0.4)),
      ],
      annotations: [
        _AnnotationSeed(
          detectionIndex: 2,
          revision: 2,
          quality: AnnotationQualityStatus.corrected,
          correctedWord: 'Mug',
          correctedBox: _box(0.6),
        ),
        const _AnnotationSeed(
          detectionIndex: 3,
          revision: 1,
          quality: AnnotationQualityStatus.rejected,
        ),
      ],
    );

    final first = buildLessonSource(
      userId: _userId,
      snapshots: [snapshot],
      locallyAvailablePaths: {'capy_scans/1.jpg'},
      maxItems: 10,
    );
    final second = buildLessonSource(
      userId: _userId,
      snapshots: [snapshot],
      locallyAvailablePaths: {'capy_scans/1.jpg'},
      maxItems: 10,
    );

    expect(first.items.map((item) => item.answer), ['Apple', 'Mug']);
    expect(first.items.last.boundingBox.x, 0.6);
    // The stored box is only the middle of the object; a lesson frames it all.
    expect(first.items.first.boundingBox.width, closeTo(0.2, 1e-9));
    expect(first.items.first.boundingBox.x, closeTo(0.05, 1e-9));
    expect(first.items.last.imageRelativePath, 'capy_scans/1.jpg');
    expect(
      first.exclusionCounts[LessonSourceExclusionReason.duplicateAnswer],
      1,
    );
    expect(
      first.exclusionCounts[LessonSourceExclusionReason.rejectedTarget],
      1,
    );
    expect(second.sourceRevisionHash, first.sourceRevisionHash);
    expect(second.items.last.sourceRevision, first.items.last.sourceRevision);
  });

  test('filters owner, deleted, missing-media and bbox-invalid sources', () {
    final valid = _snapshot(
      seed: 10,
      detections: [_DetectionSeed(word: 'apple', box: _box(0.1))],
    );
    final missingBox = _snapshot(
      seed: 20,
      detections: [const _DetectionSeed(word: 'cup')],
    );
    final wrongOwner = _snapshot(
      seed: 30,
      userId: _otherUserId,
      detections: [_DetectionSeed(word: 'book', box: _box(0.3))],
    );

    final result = buildLessonSource(
      userId: _userId,
      snapshots: [valid, missingBox, wrongOwner],
      locallyAvailablePaths: {
        'capy_scans/20.jpg',
        'capy_scans/30.jpg',
      },
      maxItems: 10,
    );

    expect(result.items, isEmpty);
    expect(
      result.exclusionCounts[LessonSourceExclusionReason.missingMedia],
      1,
    );
    expect(
      result.exclusionCounts[LessonSourceExclusionReason.missingBoundingBox],
      1,
    );
    expect(
      result.exclusionCounts[LessonSourceExclusionReason.ownerMismatch],
      1,
    );
  });

  test('loader reads owner-scoped snapshots and verifies local media',
      () async {
    final available = _snapshot(
      seed: 1,
      detections: [_DetectionSeed(word: 'apple', box: _box(0.1))],
    );
    final missing = _snapshot(
      seed: 2,
      detections: [_DetectionSeed(word: 'cup', box: _box(0.2))],
    );
    final onOtherDevice = _snapshot(
      seed: 3,
      detections: [_DetectionSeed(word: 'pen', box: _box(0.3))],
    );
    final repository = _FakeRepository({
      available.photoNote.id: available,
      missing.photoNote.id: missing,
      onOtherDevice.photoNote.id: onOtherDevice,
    });
    final loader = LessonSourceLoader(
      repository: repository,
      mediaLoader: const _FakeMediaLoader(
        {'capy_scans/1.jpg'},
        elsewhere: {'capy_scans/3.jpg'},
      ),
    );

    final result = await loader.load(
      userId: _userId,
      photoNoteIds: [
        missing.photoNote.id,
        available.photoNote.id,
        available.photoNote.id,
        onOtherDevice.photoNote.id,
      ],
      maxItems: 10,
    );

    expect(result.items.map((item) => item.answer), ['apple', 'pen']);
    expect(repository.requestedUserIds, {_userId});
    expect(repository.requestedPhotoNoteIds, hasLength(3));
    expect(
      result.exclusionCounts[LessonSourceExclusionReason.missingMedia],
      1,
    );
  });

  test('older words fill up the lesson, photo by photo', () async {
    final today = _snapshot(seed: 1, detections: [
      _DetectionSeed(word: 'apple', box: _box(.1)),
    ]);
    final old = _snapshot(seed: 2, detections: [
      _DetectionSeed(word: 'Cup', box: _box(.1)),
      _DetectionSeed(word: 'pen', box: _box(.3)),
      _DetectionSeed(word: 'unplaced'),
    ]);
    final offline = _snapshot(seed: 3, detections: [
      _DetectionSeed(word: 'lamp', box: _box(.1)),
    ]);
    final other = _snapshot(seed: 4, detections: [
      _DetectionSeed(word: 'door', box: _box(.1)),
      _DetectionSeed(word: 'key', box: _box(.3)),
    ]);
    final loader = LessonSourceLoader(
      repository: _FakeRepository({
        for (final photo in [today, old, offline, other])
          photo.photoNote.id: photo,
      }),
      mediaLoader: const _FakeMediaLoader({'capy_scans/1.jpg'},
          elsewhere: {'capy_scans/2.jpg', 'capy_scans/4.jpg'}),
    );
    Future<List<String>> load(int words) async {
      final source = await loader.load(
        userId: _userId,
        photoNoteIds: [today.photoNote.id],
        maxItems: words,
        reviewWords: [
          (word: 'Apple', photoNoteIds: [old.photoNote.id]),
          (word: 'cup', photoNoteIds: [offline.photoNote.id, old.photoNote.id]),
          (word: 'lamp', photoNoteIds: [offline.photoNote.id]),
          (word: 'unplaced', photoNoteIds: [old.photoNote.id]),
          (word: 'door', photoNoteIds: [other.photoNote.id]),
          (word: 'pen', photoNoteIds: [old.photoNote.id]),
          (word: 'key', photoNoteIds: [other.photoNote.id]),
        ],
      );
      return [for (final item in source.items) item.answer];
    }

    expect(await load(1), ['apple']);
    expect(await load(2), ['apple', 'Cup']);
    expect(await load(4), ['apple', 'Cup', 'pen', 'door']);
    expect(await load(9), ['apple', 'Cup', 'pen', 'door', 'key']);
  });
}

final class _DetectionSeed {
  const _DetectionSeed(
      {required this.word, this.box, this.meaningVi, this.phonetic});

  final String word;
  final String? meaningVi;
  final String? phonetic;
  final NormalizedBoundingBox? box;
}

final class _AnnotationSeed {
  const _AnnotationSeed({
    required this.detectionIndex,
    required this.revision,
    required this.quality,
    this.correctedWord,
    this.correctedBox,
    this.correctedMeaningVi,
    this.correctedPhonetic,
  });

  final int detectionIndex;
  final int revision;
  final AnnotationQualityStatus quality;
  final String? correctedWord;
  final String? correctedMeaningVi;
  final String? correctedPhonetic;
  final NormalizedBoundingBox? correctedBox;
}

PhotoNoteSnapshot _snapshot({
  required int seed,
  required List<_DetectionSeed> detections,
  String userId = _userId,
  List<_AnnotationSeed> annotations = const [],
}) {
  final noteId = _uuid(seed * 100 + 1);
  final mediaId = _uuid(seed * 100 + 2);
  final scanId = _uuid(seed * 100 + 3);
  final createdAt = DateTime.utc(2026, 9, 2, 2, seed % 60);
  final detectionModels = <VocabDetection>[
    for (var index = 0; index < detections.length; index++)
      VocabDetection(
        id: _uuid(seed * 1000 + index + 1),
        scanRunId: scanId,
        wordRaw: detections[index].word,
        wordNormalized: detections[index].word.toLowerCase(),
        meaningVi: detections[index].meaningVi,
        phonetic: detections[index].phonetic,
        boundingBox: detections[index].box,
        displayOrder: index,
        createdAt: createdAt,
      ),
  ];
  return PhotoNoteSnapshot(
    photoNote: PhotoNote(
      id: noteId,
      userId: userId,
      mediaAssetId: mediaId,
      primaryScanRunId: scanId,
      title: 'Note $seed',
      templateId: 'default-v1',
      createdAt: createdAt,
      updatedAt: createdAt,
      syncStatus: SyncStatus.localOnly,
    ),
    mediaAsset: MediaAsset(
      id: mediaId,
      userId: userId,
      contentHashSha256: _hash,
      displayRelativePath: 'capy_scans/$seed.jpg',
      mimeType: 'image/jpeg',
      width: 100,
      height: 100,
      orientation: 0,
      byteSizeDisplay: 100,
      preprocessingVersion: 'v1',
      captureSource: CaptureSource.camera,
      capturedAt: createdAt,
      createdAt: createdAt,
      syncStatus: SyncStatus.localOnly,
    ),
    primaryScanRun: ScanRun(
      id: scanId,
      userId: userId,
      mediaAssetId: mediaId,
      requestId: 'request-$seed',
      provider: 'test',
      modelName: 'test-model',
      promptVersion: 'v1',
      responseSchemaVersion: 'v1',
      preprocessingVersion: 'v1',
      status: ScanRunStatus.succeeded,
      rawResponseJson: const {'words': []},
      responseHashSha256: _hash,
      startedAt: createdAt,
      completedAt: createdAt,
    ),
    detections: detectionModels,
    annotations: [
      for (var index = 0; index < annotations.length; index++)
        VocabAnnotation(
          id: _uuid(seed * 10000 + index + 1),
          userId: userId,
          detectionId: detectionModels[annotations[index].detectionIndex].id,
          source: annotations[index].correctedWord != null ||
                  annotations[index].correctedBox != null
              ? AnnotationSource.userCorrected
              : AnnotationSource.userConfirmed,
          qualityStatus: annotations[index].quality,
          revision: annotations[index].revision,
          correctedWord: annotations[index].correctedWord,
          correctedMeaningVi: annotations[index].correctedMeaningVi,
          correctedPhonetic: annotations[index].correctedPhonetic,
          correctedBoundingBox: annotations[index].correctedBox,
          createdAt: createdAt,
          updatedAt: createdAt.add(Duration(seconds: index)),
        ),
    ],
  );
}

NormalizedBoundingBox _box(double x) => NormalizedBoundingBox(
      x: x,
      y: 0.1,
      width: 0.1,
      height: 0.1,
    );

String _uuid(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

final class _FakeRepository implements LibraryRepository {
  _FakeRepository(this.snapshots);

  final Map<String, PhotoNoteSnapshot> snapshots;
  final Set<String> requestedUserIds = {};
  final Set<String> requestedPhotoNoteIds = {};

  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async {
    requestedUserIds.add(userId);
    requestedPhotoNoteIds.add(photoNoteId);
    return snapshots[photoNoteId];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _FakeMediaLoader implements LibraryMediaLoader {
  const _FakeMediaLoader(this.availablePaths, {this.elsewhere = const {}});

  final Set<String> availablePaths;

  /// Pictures of another device, which reading fetches.
  final Set<String> elsewhere;

  @override
  Future<Uint8List> readBytes(String relativePath) async =>
      elsewhere.contains(relativePath)
          ? Uint8List(1)
          : throw const LibraryMediaLoadException('missing');

  @override
  Future<int> sizeBytes(String relativePath) async {
    if (!availablePaths.contains(relativePath)) {
      throw const LibraryMediaLoadException('missing');
    }
    return 1;
  }
}
