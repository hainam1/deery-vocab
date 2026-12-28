import 'package:capy_vocab/features/library/application/object_area.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/word_card/word_card_screen.dart';
import 'package:flutter_test/flutter_test.dart';

String _id(int value) =>
    'a0000000-0000-0000-0000-${value.toString().padLeft(12, '0')}';

NormalizedBoundingBox _box(double x, double y, double w, double h) =>
    NormalizedBoundingBox(x: x, y: y, width: w, height: h);

/// A box as the scan answer has it, 0-1000.
Map<String, Object?> _json(double x, double y, double w, double h) => {
      for (final (key, value) in [('x', x), ('y', y), ('w', w), ('h', h)])
        key: (value * 1000).round(),
    };

VocabAnnotation _correction(
  int revision, {
  NormalizedBoundingBox? box,
  String? word,
  bool withdrawn = false,
}) {
  final time = DateTime.utc(2026, 12, 2);
  return VocabAnnotation(
    id: _id(100 + revision),
    userId: _id(1),
    detectionId: _id(10),
    source: AnnotationSource.userCorrected,
    qualityStatus: AnnotationQualityStatus.corrected,
    correctedBoundingBox: box,
    correctedWord: word,
    revision: revision,
    createdAt: time,
    updatedAt: time,
    deletedAt: withdrawn ? time : null,
  );
}

PhotoNoteSnapshot _snapshot({
  Object? words = const <Object?>[],
  DateTime? scannedAt,
  List<NormalizedBoundingBox?>? cores,
  List<VocabAnnotation> annotations = const [],
}) {
  final time = scannedAt ?? DateTime.utc(2026, 12, 1);
  final boxes = cores ?? [_box(.45, .45, .1, .1)];
  return PhotoNoteSnapshot(
    mediaAsset: MediaAsset(
      id: _id(2),
      userId: _id(1),
      contentHashSha256: 'd' * 64,
      displayRelativePath: 'photo.jpg',
      mimeType: 'image/jpeg',
      width: 100,
      height: 100,
      orientation: 0,
      byteSizeDisplay: 10,
      preprocessingVersion: 'v1',
      captureSource: CaptureSource.camera,
      createdAt: time,
      syncStatus: SyncStatus.localOnly,
    ),
    primaryScanRun: ScanRun(
      id: _id(3),
      userId: _id(1),
      mediaAssetId: _id(2),
      requestId: 'request',
      provider: 'p',
      modelName: 'm',
      promptVersion: 'v1',
      responseSchemaVersion: 'v1',
      preprocessingVersion: 'v1',
      rawResponseJson: {'words': words},
      responseHashSha256: 'd' * 64,
      status: ScanRunStatus.succeeded,
      startedAt: time,
      completedAt: time,
    ),
    photoNote: PhotoNote(
      id: _id(4),
      userId: _id(1),
      mediaAssetId: _id(2),
      primaryScanRunId: _id(3),
      title: 'Kitchen',
      templateId: 'default-v1',
      createdAt: time,
      updatedAt: time,
      syncStatus: SyncStatus.localOnly,
    ),
    detections: [
      for (final (index, box) in boxes.indexed)
        VocabDetection(
          id: _id(10 + index),
          scanRunId: _id(3),
          wordRaw: 'Cup',
          wordNormalized: 'cup',
          boundingBox: box,
          displayOrder: index,
          createdAt: time,
        ),
    ],
    annotations: annotations,
  );
}

void main() {
  void expectBox(NormalizedBoundingBox actual, NormalizedBoundingBox wanted) {
    expect(actual.x, closeTo(wanted.x, 1e-9));
    expect(actual.y, closeTo(wanted.y, 1e-9));
    expect(actual.width, closeTo(wanted.width, 1e-9));
    expect(actual.height, closeTo(wanted.height, 1e-9));
  }

  ObjectArea? area(PhotoNoteSnapshot snapshot, [int word = 0]) =>
      snapshot.objectArea(snapshot.detections[word]);

  final scanned = [
    {
      'word': ' Cup ',
      'box': _json(.45, .45, .1, .1),
      'full_box': _json(.2, .4, .5, .2),
      'point': {'x': 300, 'y': 500},
    },
  ];

  test('uses the full box and the point of the scan answer', () {
    final result = area(_snapshot(words: scanned))!;
    expectBox(result.box, _box(.2, .4, .5, .2));
    expect(result.point, const Offset(.3, .5));
  });

  test('the same word twice keeps each its own object', () {
    final snapshot = _snapshot(
      words: [
        ...scanned,
        {
          'word': 'Cup',
          'box': _json(.8, .8, .02, .02),
          'full_box': _json(.75, .75, .1, .1),
        },
      ],
      cores: [_box(.45, .45, .1, .1), _box(.8, .8, .02, .02)],
    );
    expectBox(area(snapshot)!.box, _box(.2, .4, .5, .2));
    expectBox(area(snapshot, 1)!.box, _box(.75, .75, .1, .1));
    expect(area(snapshot, 1)!.point, isNull);
  });

  test('a corrected box wins, a withdrawn one does not', () {
    final drawn = _box(0, 0, .3, .3);
    final corrected = _snapshot(
      words: scanned,
      annotations: [
        _correction(1, box: _box(.6, .6, .1, .1)),
        _correction(2, box: drawn),
      ],
    );
    expect(area(corrected), (box: drawn, point: null));
    // Cards crop to the same box.
    expect(cardWords(corrected).single.box, drawn);

    final withdrawn = _snapshot(
      words: scanned,
      annotations: [_correction(1, box: drawn, withdrawn: true)],
    );
    expectBox(area(withdrawn)!.box, _box(.2, .4, .5, .2));
  });

  test('correcting only the word keeps the scanned box', () {
    final snapshot =
        _snapshot(words: scanned, annotations: [_correction(1, word: 'Mug')]);
    expectBox(area(snapshot)!.box, _box(.2, .4, .5, .2));
    expect(cardWords(snapshot).single.word, 'Mug');
  });

  test('older answers are estimated from the time of the scan', () {
    expectBox(area(_snapshot())!.box, _box(.3, .3, .4, .4));
    expectBox(
      area(_snapshot(scannedAt: DateTime.utc(2026, 8, 1)))!.box,
      _box(.4, .4, .2, .2),
    );
  });

  test('a damaged answer falls back to the estimate', () {
    for (final words in <Object?>[
      null,
      'words',
      [null, 3, 'Cup'],
      [
        {'word': 'Cup'},
      ],
      [
        {'word': 'Cup', 'box': 'x', 'full_box': _json(0, 0, 1, 1)},
      ],
      [
        {
          'word': 'Cup',
          'box': _json(.45, .45, .1, .1),
          'full_box': _json(.9, .9, 5, -1),
        },
      ],
    ]) {
      final result = area(_snapshot(words: words))!;
      expect(result.box.width, closeTo(.4, 1e-9), reason: '$words');
      expect(result.point, isNull);
    }
  });

  test('no box at all gives no area unless the owner drew one', () {
    expect(area(_snapshot(cores: [null])), isNull);
    final drawn = _box(0, 0, .3, .3);
    expect(
      area(_snapshot(
        cores: [null],
        annotations: [_correction(1, box: drawn)],
      )),
      (box: drawn, point: null),
    );
  });
}
