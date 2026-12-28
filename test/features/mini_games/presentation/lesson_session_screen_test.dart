import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:capy_vocab/features/library/application/library_media_loader.dart';
import 'package:capy_vocab/features/library/data/local/library_database.dart';
import 'package:capy_vocab/features/library/domain/entities/library_enums.dart';
import 'package:capy_vocab/features/library/domain/entities/media_asset.dart';
import 'package:capy_vocab/features/library/domain/entities/normalized_bounding_box.dart';
import 'package:capy_vocab/features/library/domain/entities/photo_note.dart';
import 'package:capy_vocab/features/library/domain/entities/photo_note_snapshot.dart';
import 'package:capy_vocab/features/library/domain/entities/scan_models.dart';
import 'package:capy_vocab/features/library/domain/repositories/library_repository.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_completion_sync_gateway.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_session_controller.dart';
import 'package:capy_vocab/features/mini_games/data/local/sqlite_lesson_session_store.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_session.dart';
import 'package:capy_vocab/features/mini_games/presentation/providers/lesson_completion_sync_provider.dart';
import 'package:capy_vocab/features/mini_games/presentation/providers/lesson_session_provider.dart';
import 'package:capy_vocab/features/mini_games/presentation/screens/lesson_session_screen.dart';
import 'package:capy_vocab/features/my_words/word_memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:capy_vocab/shared/widgets/sticker_button.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../shared/fake_learning_repository.dart';

const _userId = '00000000-0000-4000-8000-000000000001';
const _hash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
final _day = DateTime.utc(2026, 9, 29);
final _startsAt = DateTime.utc(2026, 9, 28, 17);
final _endsAt = DateTime.utc(2026, 9, 29, 17);
final _nextDayEndsAt = DateTime.utc(2026, 9, 30, 17);
final _now = DateTime.utc(2026, 9, 29, 2);

void main() {
  setUpAll(sqfliteFfiInit);

  for (final returnHome in [false, true]) {
    testWidgets('daily lesson is the fill game only; returnHome=$returnHome',
        (tester) async {
      late Directory tempDirectory;
      late String databasePath;
      late LibraryDatabase libraryDatabase;
      late Database database;
      late SqliteLessonSessionStore store;
      await tester.runAsync(() async {
        tempDirectory =
            await Directory.systemTemp.createTemp('capy_h3d_screen_');
        databasePath =
            '${tempDirectory.path}${Platform.pathSeparator}library_test.db';
        libraryDatabase = LibraryDatabase(
          factory: databaseFactoryFfi,
          path: databasePath,
        );
        database = await libraryDatabase.open();
        await _insertAccount(database);
        await _insertMission(database);
        store = SqliteLessonSessionStore(database);
      });
      addTearDown(() async {
        await libraryDatabase.close();
        await databaseFactoryFfi.deleteDatabase(databasePath);
        await tempDirectory.delete(recursive: true);
      });
      final snapshot = _snapshot();
      final memory = FakeLearningRepository();
      final request = DailyLessonStartRequest(
        userId: _userId,
        missionDate: _day,
        photoNoteIds: [snapshot.photoNote.id],
        targetWords: 2,
        ruleVersion: 'h3-rules-v1',
        startsAt: _startsAt,
        endsAt: _endsAt,
        nextDayEndsAt: _nextDayEndsAt,
        now: _now,
      );
      final router = GoRouter(initialLocation: '/lesson', routes: [
        GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('Home test'))),
        GoRoute(
            path: '/lesson',
            builder: (_, __) => LessonSessionScreen(request: request)),
      ]);
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            lessonCompletionSyncCoordinatorProvider
                .overrideWith((ref) async => null),
            currentLibraryUserIdProvider.overrideWith((ref) => _userId),
            libraryRepositoryProvider.overrideWith(
              (ref) async => _FakeRepository(snapshot),
            ),
            libraryMediaLoaderProvider.overrideWithValue(
              const _MemoryMediaLoader(),
            ),
            lessonSessionStoreProvider.overrideWith((ref) async => store),
            learningRepositoryProvider.overrideWith((ref) async => memory),
          ],
          child: MaterialApp.router(
            theme: ThemeData.dark(),
            routerConfig: router,
          ),
        ),
      );
      final fillSubmit = find.byKey(const Key('photo-multi-fill-submit'));
      await _pumpUntilFound(tester, fillSubmit);

      expect(find.textContaining('Game '), findsNothing);
      expect(find.text('0/2 từ'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.byKey(const Key('lesson-abandon')), findsNothing);
      final heading = tester.renderObject<RenderParagraph>(
        find.text('Điền từ cho đồ vật'),
      );
      expect(heading.text.style!.color!.computeLuminance(), lessThan(0.5));
      if (returnHome) {
        await tester.enterText(
            find.byKey(Key('photo-multi-fill-input-${_uuid(4)}')), 'app');
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson-home')));
        await _pumpUntilFound(tester, find.text('Home test'));
        final saved = await tester
            .runAsync(() => store.getDaily(userId: _userId, missionDate: _day));
        expect(saved!.status, LessonSessionStatus.paused);
        expect(saved.currentQuestionJson, contains('photo_multi_fill'));
        expect(saved.draftJson, contains('"a","p","p"'));
        expect(saved.mastery.completedCount, 0);
        expect(
            await tester.runAsync(() =>
                store.getCompletion(userId: _userId, sessionId: saved.id)),
            isNull);
        router.go('/lesson');
        await _pumpUntilFound(tester, fillSubmit);
        expect(
            tester
                .widget<TextField>(
                    find.byKey(Key('photo-multi-fill-input-${_uuid(4)}')))
                .controller!
                .text,
            'app');
      }
      final answers = {_uuid(4): 'apple', _uuid(5): 'cup'};
      for (final answer in answers.entries) {
        final field = find.byKey(Key('photo-multi-fill-input-${answer.key}'));
        await tester.ensureVisible(field);
        await tester.enterText(field, answer.value);
        await tester.pump();
      }
      await tester.ensureVisible(fillSubmit);
      expect(tester.widget<StickerButton>(fillSubmit).onPressed, isNotNull);
      await tester.tap(fillSubmit);
      final continueButton = find.byKey(const Key('lesson-feedback-continue'));
      await _pumpUntilFound(tester, continueButton);
      expect(find.text('2/2 từ đúng'), findsOneWidget);
      expect(find.byKey(const Key('lesson-feedback-again')), findsNothing);
      expect(memory.steps, {'apple': 1, 'cup': 1});
      expect(find.text('Tiếp tục'), findsOneWidget);
      final feedbackRect =
          tester.getRect(find.byKey(const Key('lesson-feedback')));
      final bodyRect = tester.getRect(find.byType(BlockSemantics).last);
      expect(feedbackRect.center.dx, closeTo(bodyRect.center.dx, 1));
      expect(feedbackRect.center.dy, closeTo(bodyRect.center.dy, 1));
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('lesson-completion-pending')),
      );

      expect(find.text('Đã hoàn thành — chờ đồng bộ'), findsOneWidget);
      expect(find.textContaining('chưa thể chi tiêu'), findsOneWidget);
      final completion = await tester.runAsync(() async {
        final rows = await database.query(
          'lesson_completion_results',
          columns: ['session_id'],
          limit: 1,
        );
        return store.getCompletion(
          userId: _userId,
          sessionId: rows.single['session_id']! as String,
        );
      });
      final resultId = completion!.id;
      await tester.runAsync(() async {
        await store.markSyncing(
          userId: _userId,
          resultId: resultId,
          now: DateTime.utc(2026, 9, 29, 3),
        );
        await store.markSyncFailed(
          userId: _userId,
          resultId: resultId,
          errorCode: 'temporary_network',
          retryAt: null,
          now: DateTime.utc(2026, 9, 29, 3),
        );
      });
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('lesson-completion-sync-failed')),
      );
      expect(find.text('Đồng bộ lỗi'), findsOneWidget);
      await tester.tap(find.text('Thử đồng bộ lại'));
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('lesson-completion-pending')),
      );

      await tester.runAsync(() async {
        await store.markSyncing(
          userId: _userId,
          resultId: resultId,
          now: DateTime.utc(2026, 9, 29, 3, 1),
        );
        await store.markSynced(
          userId: _userId,
          resultId: resultId,
          receipt: LessonCompletionReceipt(
            resultId: resultId,
            userId: _userId,
            acceptedAt: DateTime.utc(2026, 9, 29, 3, 1),
            rewardStatus: LessonRewardStatus.awarded,
            rewardYuzu: 100,
            weeklyYuzu: 100,
            completionOrdinal: 1,
            rewardTiming: LessonRewardTiming.onTime,
            rewardedAt: DateTime.utc(2026, 9, 29, 3, 1),
          ),
          now: DateTime.utc(2026, 9, 29, 3, 1),
        );
      });
      await _pumpUntilFound(
        tester,
        find.byKey(const Key('lesson-completion-synced')),
      );
      expect(find.text('Đã đồng bộ'), findsOneWidget);
      final completionCount = await tester.runAsync(
        () async => Sqflite.firstIntValue(
          await database.rawQuery(
            'SELECT COUNT(*) FROM lesson_completion_results',
          ),
        ),
      );
      expect(completionCount, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final broken in ['photo', 'storage']) {
    testWidgets('a lesson with a broken $broken explains itself and can close',
        (tester) async {
      late Directory tempDirectory;
      late LibraryDatabase libraryDatabase;
      late SqliteLessonSessionStore store;
      await tester.runAsync(() async {
        tempDirectory =
            await Directory.systemTemp.createTemp('capy_lesson_error_');
        libraryDatabase = LibraryDatabase(
          factory: databaseFactoryFfi,
          path: '${tempDirectory.path}${Platform.pathSeparator}library.db',
        );
        store = SqliteLessonSessionStore(await libraryDatabase.open());
      });
      addTearDown(() async {
        await libraryDatabase.close();
        await tempDirectory.delete(recursive: true);
      });
      final router = GoRouter(initialLocation: '/home', routes: [
        GoRoute(
            path: '/home',
            builder: (_, __) => const Scaffold(body: Text('Home test'))),
        GoRoute(
            path: '/lesson',
            builder: (_, __) => LessonSessionScreen(
                  request: ReviewLessonStartRequest(
                    userId: _userId,
                    photoNoteIds: [_uuid(1)],
                    now: _now,
                  ),
                )),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          lessonCompletionSyncCoordinatorProvider
              .overrideWith((ref) async => null),
          currentLibraryUserIdProvider.overrideWith((ref) => _userId),
          libraryRepositoryProvider
              .overrideWith((ref) async => _BrokenRepository()),
          libraryMediaLoaderProvider
              .overrideWithValue(const _MemoryMediaLoader()),
          lessonSessionStoreProvider.overrideWith((ref) async =>
              broken == 'storage' ? throw StateError('secret') : store),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      router.push('/lesson');
      await _pumpUntilFound(
          tester,
          find.text(broken == 'photo'
              ? 'Chưa mở được bài học'
              : 'Không thể mở bài học'));
      expect(find.textContaining('secret'), findsNothing);
      expect(find.textContaining('StateError'), findsNothing);
      expect(find.textContaining('Bad state'), findsNothing);
      await tester.tap(find.byKey(const Key('lesson-close')));
      await _pumpUntilFound(tester, find.text('Home test'));
      expect(tester.takeException(), isNull);
    });
  }
}

final class _BrokenRepository implements LibraryRepository {
  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async =>
      throw StateError('secret');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  final deadline = Stopwatch()..start();
  while (deadline.elapsed < const Duration(seconds: 30)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Timed out waiting for $finder');
}

PhotoNoteSnapshot _snapshot() {
  final noteId = _uuid(1);
  final mediaId = _uuid(2);
  final scanId = _uuid(3);
  return PhotoNoteSnapshot(
    photoNote: PhotoNote(
      id: noteId,
      userId: _userId,
      mediaAssetId: mediaId,
      primaryScanRunId: scanId,
      title: 'Daily objects',
      templateId: 'default-v1',
      createdAt: _now,
      updatedAt: _now,
      syncStatus: SyncStatus.localOnly,
    ),
    mediaAsset: MediaAsset(
      id: mediaId,
      userId: _userId,
      contentHashSha256: _hash,
      displayRelativePath: 'capy_scans/daily.jpg',
      mimeType: 'image/png',
      width: 1,
      height: 1,
      orientation: 0,
      byteSizeDisplay: 100,
      preprocessingVersion: 'v1',
      captureSource: CaptureSource.camera,
      capturedAt: _now,
      createdAt: _now,
      syncStatus: SyncStatus.localOnly,
    ),
    primaryScanRun: ScanRun(
      id: scanId,
      userId: _userId,
      mediaAssetId: mediaId,
      requestId: 'request-1',
      provider: 'test',
      modelName: 'test-model',
      promptVersion: 'v1',
      responseSchemaVersion: 'v1',
      preprocessingVersion: 'v1',
      status: ScanRunStatus.succeeded,
      rawResponseJson: const {
        'words': ['apple', 'cup']
      },
      responseHashSha256: _hash,
      startedAt: _now,
      completedAt: _now,
    ),
    detections: [
      VocabDetection(
        id: _uuid(4),
        scanRunId: scanId,
        wordRaw: 'Apple',
        wordNormalized: 'apple',
        boundingBox: NormalizedBoundingBox(
          x: 0.1,
          y: 0.1,
          width: 0.2,
          height: 0.2,
        ),
        displayOrder: 0,
        createdAt: _now,
      ),
      VocabDetection(
        id: _uuid(5),
        scanRunId: scanId,
        wordRaw: 'Cup',
        wordNormalized: 'cup',
        boundingBox: NormalizedBoundingBox(
          x: 0.5,
          y: 0.5,
          width: 0.2,
          height: 0.2,
        ),
        displayOrder: 1,
        createdAt: _now,
      ),
    ],
    annotations: const [],
  );
}

String _uuid(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

Future<void> _insertAccount(Database database) {
  return database.insert('local_accounts', {
    'user_id': _userId,
    'account_state': 'active',
    'cloud_backup_enabled': 0,
    'local_personalization_enabled': 0,
    'federated_contribution_enabled': 0,
    'created_at': _now.toIso8601String(),
    'updated_at': _now.toIso8601String(),
  });
}

Future<void> _insertMission(Database database) {
  return database.insert('daily_missions', {
    'user_id': _userId,
    'mission_date': '2026-09-29',
    'time_zone': 'Asia/Bangkok',
    'target_words': 2,
    'created_at': _now.toIso8601String(),
    'starts_at': _startsAt.toIso8601String(),
    'ends_at': _endsAt.toIso8601String(),
    'next_day_ends_at': _nextDayEndsAt.toIso8601String(),
    'sync_status': 'local_only',
  });
}

final class _FakeRepository implements LibraryRepository {
  const _FakeRepository(this.snapshot);

  final PhotoNoteSnapshot snapshot;

  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async =>
      userId == _userId && photoNoteId == snapshot.photoNote.id
          ? snapshot
          : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _MemoryMediaLoader implements LibraryMediaLoader {
  const _MemoryMediaLoader();

  static final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  Future<Uint8List> readBytes(String relativePath) async => _png;

  @override
  Future<int> sizeBytes(String relativePath) async => _png.length;
}
