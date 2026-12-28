import 'dart:convert';
import 'dart:typed_data';

import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/library/presentation/screens/object_box_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _user = 'a0000000-0000-0000-0000-000000000001';
const _media = 'a0000000-0000-0000-0000-000000000002';
const _scan = 'a0000000-0000-0000-0000-000000000003';
const _note = 'a0000000-0000-0000-0000-000000000004';
const _cup = 'a0000000-0000-0000-0000-000000000005';
final _time = DateTime.utc(2026, 12, 1);
final _photo = Uint8List.fromList(base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhf'
  'DwAChwGA60e6kgAAAABJRU5ErkJggg==',
));

PhotoNoteSnapshot _snapshot({NormalizedBoundingBox? corrected}) =>
    PhotoNoteSnapshot(
      mediaAsset: MediaAsset(
        id: _media,
        userId: _user,
        contentHashSha256: 'd' * 64,
        displayRelativePath: 'photo.jpg',
        mimeType: 'image/jpeg',
        width: 1000,
        height: 1000,
        orientation: 0,
        byteSizeDisplay: 10,
        preprocessingVersion: 'v1',
        captureSource: CaptureSource.camera,
        createdAt: _time,
        syncStatus: SyncStatus.localOnly,
      ),
      primaryScanRun: ScanRun(
        id: _scan,
        userId: _user,
        mediaAssetId: _media,
        requestId: 'request',
        provider: 'p',
        modelName: 'm',
        promptVersion: 'v1',
        responseSchemaVersion: 'v1',
        preprocessingVersion: 'v1',
        responseHashSha256: 'd' * 64,
        rawResponseJson: const {
          'words': [
            {
              'word': 'Cup',
              'box': {'x': 350, 'y': 350, 'w': 100, 'h': 100},
              'full_box': {'x': 200, 'y': 200, 'w': 400, 'h': 300},
            },
          ],
        },
        status: ScanRunStatus.succeeded,
        startedAt: _time,
        completedAt: _time,
      ),
      photoNote: PhotoNote(
        id: _note,
        userId: _user,
        mediaAssetId: _media,
        primaryScanRunId: _scan,
        title: 'Kitchen',
        templateId: 'default-v1',
        createdAt: _time,
        updatedAt: _time,
        syncStatus: SyncStatus.localOnly,
      ),
      detections: [
        VocabDetection(
          id: _cup,
          scanRunId: _scan,
          wordRaw: 'Cup',
          wordNormalized: 'cup',
          boundingBox:
              NormalizedBoundingBox(x: .35, y: .35, width: .1, height: .1),
          displayOrder: 0,
          createdAt: _time,
        ),
      ],
      annotations: [
        if (corrected != null)
          VocabAnnotation(
            id: 'a0000000-0000-0000-0000-000000000006',
            userId: _user,
            detectionId: _cup,
            source: AnnotationSource.userCorrected,
            qualityStatus: AnnotationQualityStatus.corrected,
            correctedBoundingBox: corrected,
            revision: 1,
            createdAt: _time,
            updatedAt: _time,
          ),
      ],
    );

final class _Corrections implements VocabCorrectionRepository {
  final boxes = <NormalizedBoundingBox?>[];
  bool fails = false;

  @override
  Future<void> saveCorrectedObjectBox({
    required String userId,
    required String detectionId,
    required NormalizedBoundingBox? box,
    required DateTime correctedAt,
  }) async {
    if (fails) throw StateError('disk full');
    expect((userId, detectionId), (_user, _cup));
    boxes.add(box);
  }
}

void main() {
  group('dragObjectBox', () {
    const box = Rect.fromLTWH(.2, .2, .4, .4);
    const size = Size(400, 400);
    void near(Rect actual, Rect expected) {
      expect(actual.left, closeTo(expected.left, 1e-9));
      expect(actual.top, closeTo(expected.top, 1e-9));
      expect(actual.right, closeTo(expected.right, 1e-9));
      expect(actual.bottom, closeTo(expected.bottom, 1e-9));
    }

    test('kéo bên trong thì dời khung, không ra ngoài ảnh', () {
      final drag = dragObjectBox(box, const Offset(160, 160), size);
      near(drag(const Offset(.5, .3)), const Rect.fromLTWH(.3, .1, .4, .4));
      near(drag(const Offset(1, 0)), const Rect.fromLTWH(.6, 0, .4, .4));
    });

    test('kéo góc thì đổi cỡ, kéo qua góc kia vẫn đúng', () {
      final drag = dragObjectBox(box, const Offset(240, 240), size);
      near(drag(const Offset(.9, .7)), const Rect.fromLTRB(.2, .2, .9, .7));
      near(drag(const Offset(.1, .1)), const Rect.fromLTRB(.1, .1, .2, .2));
    });

    test('kéo ngoài khung thì vẽ khung mới', () {
      final drag = dragObjectBox(box, const Offset(320, 320), size);
      near(drag(const Offset(1, .9)), const Rect.fromLTRB(.8, .8, 1, .9));
    });

    test('khung nhỏ vẫn dời được từ giữa', () {
      const small = Rect.fromLTWH(.5, .5, .03, .03);
      final drag = dragObjectBox(small, const Offset(206, 206), size);
      near(drag(const Offset(.615, .515)),
          const Rect.fromLTWH(.6, .5, .03, .03));
    });

    test('khung không bao giờ mỏng quá hay ra ngoài ảnh', () {
      for (final start in const [
        Offset(80, 80),
        Offset(240, 80),
        Offset(80, 240),
        Offset(240, 240),
        Offset(399, 399),
        Offset(1, 1),
        Offset(160, 160),
      ]) {
        final drag = dragObjectBox(box, start, size);
        for (final to in const [
          Offset.zero,
          Offset(1, 1),
          Offset(1, 0),
          Offset(.2, .2),
          Offset(.6, .6),
        ]) {
          final result = drag(to);
          expect(result.width, greaterThan(.0199), reason: '$start $to');
          expect(result.height, greaterThan(.0199), reason: '$start $to');
          expect(result.left, greaterThanOrEqualTo(0));
          expect(result.top, greaterThanOrEqualTo(0));
          expect(result.right, lessThan(1 + 1e-9));
          expect(result.bottom, lessThan(1 + 1e-9));
        }
      }
    });
  });

  late _Corrections corrections;
  setUp(() => corrections = _Corrections());

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    NormalizedBoundingBox? corrected,
    String detection = _cup,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/album/edit',
      routes: [
        GoRoute(
          path: '/album',
          builder: (_, __) => const Scaffold(body: Text('album')),
          routes: [
            GoRoute(
              path: 'edit',
              builder: (_, __) => ObjectBoxEditorScreen(
                photoNoteId: _note,
                detectionId: detection,
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        libraryPhotoNoteSnapshotProvider(_note)
            .overrideWith((_) async => _snapshot(corrected: corrected)),
        libraryMediaBytesProvider('photo.jpg')
            .overrideWith((_) async => _photo),
        vocabCorrectionRepositoryProvider
            .overrideWith((_) async => corrections),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  final photo = find.byKey(const Key('object-box-photo'));
  final save = find.byKey(const Key('object-box-save'));
  final reset = find.byKey(const Key('object-box-reset'));

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final area = tester.getRect(photo);
    Offset at(Offset point) =>
        area.topLeft + Offset(point.dx * area.width, point.dy * area.height);
    final gesture = await tester.startGesture(at(from));
    await gesture.moveTo(at(Offset.lerp(from, to, .5)!));
    await gesture.moveTo(at(to));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(390, 844), Size(320, 568), Size(560, 720)]) {
    testWidgets('dời khung rồi lưu ở ${size.width}', (tester) async {
      await open(tester, size: size);
      expect(tester.takeException(), isNull);
      expect(reset, findsNothing);
      await tester.tap(save);
      expect(corrections.boxes, isEmpty, reason: 'chưa đổi gì');

      // Starts on the full box of the scan, not on its small core.
      await drag(tester, const Offset(.4, .4), const Offset(.6, .5));
      await tester.tap(save);
      await tester.pumpAndSettle();
      final box = corrections.boxes.single!;
      expect(box.x, closeTo(.4, .005));
      expect(box.y, closeTo(.3, .005));
      expect(box.width, closeTo(.4, 1e-6));
      expect(box.height, closeTo(.3, 1e-6));
      expect(find.text('album'), findsOneWidget);
    });
  }

  testWidgets('trả về vị trí máy tìm được', (tester) async {
    await open(
      tester,
      corrected: NormalizedBoundingBox(x: 0, y: 0, width: .1, height: .1),
    );
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(corrections.boxes, [null]);
    expect(find.text('album'), findsOneWidget);
  });

  testWidgets('lưu hỏng thì ở lại và giữ khung vừa kéo', (tester) async {
    corrections.fails = true;
    await open(tester);
    await drag(tester, const Offset(.4, .4), const Offset(.6, .5));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(photo, findsOneWidget);
    corrections.fails = false;
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(corrections.boxes.single!.x, closeTo(.4, .005));
  });

  testWidgets('từ không còn trong ảnh thì báo, không treo', (tester) async {
    await open(tester, detection: 'missing');
    expect(find.byKey(const Key('object-box-unavailable')), findsOneWidget);
  });
}
