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
import 'package:capy_vocab/features/mini_games/application/lesson_question_builder.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_session_controller.dart';
import 'package:capy_vocab/features/mini_games/application/lesson_source_builder.dart';
import 'package:capy_vocab/features/mini_games/data/local/sqlite_lesson_session_store.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_game.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _userId = '00000000-0000-4000-8000-000000000001';
const _hash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
final _day = DateTime.utc(2026, 9, 2);
final _startsAt = DateTime.utc(2026, 9, 1, 17);
final _endsAt = DateTime.utc(2026, 9, 2, 17);
final _nextDayEndsAt = DateTime.utc(2026, 9, 3, 17);
final _now = DateTime.utc(2026, 9, 2, 2);

/// Answers every remaining question correctly.
Future<void> _finishFilling(LessonSessionController controller) async {
  while (controller.state.phase == LessonFlowPhase.answering) {
    final answers = {
      for (final item in controller.state.session!.items)
        if (controller.state.question!.itemIds.contains(item.id))
          item.id: item.answer,
    };
    if (controller.state.question is BuiltPhotoMultiFillQuestion) {
      await controller.submitMultiFill(answers);
    } else {
      await controller.submitLetterFill(answers.values.single);
    }
    controller.continueAfterFeedback();
  }
}

void main() {
  late Directory tempDirectory;
  late String databasePath;
  late LibraryDatabase libraryDatabase;
  late Database database;
  late SqliteLessonSessionStore store;
  late _FakeRepository repository;
  late _MutableMediaLoader mediaLoader;
  late PhotoNoteSnapshot snapshot;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('capy_h3c_');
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
    snapshot = _snapshot();
    repository = _FakeRepository({snapshot.photoNote.id: snapshot});
    mediaLoader = _MutableMediaLoader({
      snapshot.mediaAsset.displayRelativePath,
    });
  });

  tearDown(() async {
    await libraryDatabase.close();
    await databaseFactoryFfi.deleteDatabase(databasePath);
    await tempDirectory.delete(recursive: true);
  });

  test('the daily lesson is the fill game only', () async {
    final controller = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(controller.dispose);

    await controller.openDaily(_request(targetWords: 2));

    expect(controller.state.phase, LessonFlowPhase.answering);
    final fill = controller.state.question! as BuiltPhotoMultiFillQuestion;
    expect(fill.question.targets.map((target) => target.marker), [1, 2]);
    expect(controller.state.session!.mastery.completedCount, 0);
    expect(
      await store.getCompletion(
        userId: _userId,
        sessionId: controller.state.session!.id,
      ),
      isNull,
    );

    await controller.submitMultiFill({
      for (final item in controller.state.session!.items) item.id: item.answer,
    });
    expect(controller.state.phase, LessonFlowPhase.feedback);
    expect(controller.state.feedbackAttempt!.verdicts, hasLength(2));
    expect(controller.state.session!.status, LessonSessionStatus.completed);
    expect(
        await store.getCompletion(
            userId: _userId, sessionId: controller.state.session!.id),
        isNotNull);
    controller.continueAfterFeedback();
    expect(controller.state.phase, LessonFlowPhase.completed);

    // The reward claim proves every word with fill attempts alone.
    final claim =
        (await store.readySyncPayloads(userId: _userId, now: _now)).single;
    expect((claim.evidence['attempts']! as List).cast<Map>(), [
      containsPair('game_type', 'photo_letter_fill'),
    ]);
  });

  test('only a wrong word is asked again; filling persists across reopen',
      () async {
    final first = _controller(
        store: store,
        repository: repository,
        mediaLoader: mediaLoader,
        idPrefix: 'initial-');
    await first.openDaily(_request(targetWords: 2));
    final fillId = first.state.question!.id;
    await first.pause(draftJson: '{"letters":{"saved":[]}}', now: _now);
    first.dispose();
    await libraryDatabase.close();
    database = await libraryDatabase.open();
    store = SqliteLessonSessionStore(database);
    final reopened = _controller(
        store: store, repository: repository, mediaLoader: mediaLoader);
    addTearDown(reopened.dispose);
    await reopened.openDaily(_request(targetWords: 2));
    expect(reopened.state.question, isA<BuiltPhotoMultiFillQuestion>());
    expect(reopened.state.question!.id, fillId);
    expect(reopened.state.session!.draftJson, contains('saved'));
    final items = reopened.state.session!.items;
    await reopened.submitMultiFill(
        {items.first.id: items.first.answer, items.last.id: 'wrong'});
    expect(reopened.state.session!.mastery.completedCount, 1);
    reopened.continueAfterFeedback();
    expect(reopened.state.question!.id, isNot(fillId));
    expect(reopened.state.question!.itemIds, [items.last.id]);
    await reopened.submitMultiFill({items.last.id: items.last.answer});
    expect(reopened.state.session!.status, LessonSessionStatus.completed);
  });

  test('a word whose answer was shown is typed again without the hint',
      () async {
    final controller = _controller(
        store: store, repository: repository, mediaLoader: mediaLoader);
    addTearDown(controller.dispose);
    await controller.openDaily(_request(targetWords: 2));
    final items = controller.state.session!.items;
    await controller.submitMultiFill(
        {for (final item in items) item.id: item.answer},
        answersShown: {items.first.id});
    final sessionId = controller.state.session!.id;
    expect(controller.state.session!.status, LessonSessionStatus.active);
    expect(controller.state.session!.mastery.masteredItemIds, {items.last.id});
    // The stored attempt remembers it as well.
    final stored = await store.get(userId: _userId, sessionId: sessionId);
    expect(
        stored!.mastery.attempts.values.single.verdicts
            .map((verdict) => verdict.answerShown),
        [true, false]);
    controller.continueAfterFeedback();
    expect(controller.state.question!.itemIds, [items.first.id]);
    await controller.submitMultiFill({items.first.id: items.first.answer});
    expect(controller.state.session!.status, LessonSessionStatus.completed);
    expect(await store.readySyncPayloads(userId: _userId, now: _now),
        hasLength(1));
  });

  group('a lesson saved while matching was still played', () {
    // Five words of one photo: the old flow matched and filled [0-3], then [4].
    late List<LessonMasteryItem> items;
    late String sessionId;

    setUp(() async {
      snapshot = _snapshot(detectionCount: 5);
      repository = _FakeRepository({snapshot.photoNote.id: snapshot});
      final seed = _controller(
          store: store, repository: repository, mediaLoader: mediaLoader);
      await seed.openDaily(_request(targetWords: 5));
      items = seed.state.session!.items;
      sessionId = seed.state.session!.id;
      seed.dispose();
    });

    String targets(String type, List<int> indexes) => jsonEncode({
          'type': type,
          'id': 'old-question',
          'targets': [
            for (final (marker, index) in indexes.indexed)
              {'marker': marker + 1, 'item_id': items[index].id},
          ],
        });

    Future<void> save({
      required int version,
      required String status,
      required String question,
      String? draft,
      List<int> mastered = const [],
      List<(String, List<int>, bool)> history = const [],
    }) async {
      for (final (index, (game, words, correct)) in history.indexed) {
        await database.insert('lesson_attempts', {
          'id': 'old-attempt-$index',
          'session_id': sessionId,
          'user_id': _userId,
          'question_id': 'old-question-$index',
          'game_type': game,
          'payload_fingerprint': 'old-$index',
          'verdict_json': jsonEncode([
            for (final word in words)
              {'item_id': items[word].id, 'is_correct': correct},
          ]),
          'occurred_at': _now.toIso8601String(),
        });
      }
      await database.update(
          'lesson_sessions',
          {
            'game_sequence_version': version,
            'status': status,
            'current_question_json': question,
            'draft_json': draft,
            'completed_items': mastered.length,
            'mastered_item_ids_json':
                jsonEncode([for (final index in mastered) items[index].id]),
            'pending_queue_json': jsonEncode([
              for (var index = 0; index < items.length; index++)
                if (!mastered.contains(index)) items[index].id,
            ]),
          },
          where: 'id = ?',
          whereArgs: [sessionId]);
    }

    /// Opens it, checks where it continues, and plays it to the end.
    Future<void> expectContinues({
      required List<int> asks,
      required int completed,
      required int history,
      bool sameQuestion = false,
      String? draft,
    }) async {
      final controller = _controller(
          store: store,
          repository: repository,
          mediaLoader: mediaLoader,
          idPrefix: 'new-');
      addTearDown(controller.dispose);
      await controller.openDaily(_request(targetWords: 5));
      final state = controller.state;
      expect(state.phase, LessonFlowPhase.answering, reason: '${state.error}');
      expect(state.session!.id, sessionId);
      expect(state.question!.gameType, LessonGameType.photoLetterFill);
      expect(state.question!.itemIds, [for (final i in asks) items[i].id]);
      expect(state.question!.id == 'old-question', sameQuestion);
      expect(state.session!.draftJson, draft);
      expect(state.session!.mastery.completedCount, completed);
      expect(state.session!.mastery.attempts, hasLength(history));

      await _finishFilling(controller);
      final session = (await store.get(userId: _userId, sessionId: sessionId))!;
      expect(session.status, LessonSessionStatus.completed);
      expect(session.mastery.attempts.keys,
          containsAll([for (var i = 0; i < history; i++) 'old-attempt-$i']));
      final result =
          await store.getCompletion(userId: _userId, sessionId: sessionId);
      expect(result!.completedItems, 5);
      expect(result.syncStatus, LessonCompletionSyncStatus.pending);
      expect(await store.readySyncPayloads(userId: _userId, now: _now),
          hasLength(1));
    }

    test('at the first matching question, with cards placed', () async {
      await save(
        version: 2,
        status: 'active',
        question: targets('photo_order_quiz', [0, 1, 2, 3]),
        draft: '{"question_id":"old-question","placements":{"1":"x"}}',
      );
      await expectContinues(asks: [0, 1, 2, 3], completed: 0, history: 0);
    });

    test('at a later matching question, with right and wrong matches',
        () async {
      await save(
        version: 2,
        status: 'paused',
        question: targets('photo_order_quiz', [4]),
        history: [
          ('photo_order_quiz', [0, 1, 2, 3], false),
          ('photo_order_quiz', [0, 1, 2, 3], true),
        ],
      );
      await expectContinues(asks: [0, 1, 2, 3], completed: 0, history: 2);
    });

    test('paused between the two games', () async {
      await save(
        version: 2,
        status: 'paused',
        question: targets('photo_multi_fill', [0, 1, 2, 3]),
        history: [
          ('photo_order_quiz', [0, 1, 2, 3], true),
          ('photo_order_quiz', [4], true),
        ],
      );
      await expectContinues(
          asks: [0, 1, 2, 3], completed: 0, history: 2, sameQuestion: true);
    });

    test('in the middle of filling, with a draft', () async {
      const draft = '{"question_id":"old-question","letters":{}}';
      await save(
        version: 2,
        status: 'paused',
        question: targets('photo_multi_fill', [4]),
        draft: draft,
        mastered: [0, 1, 2, 3],
        history: [
          ('photo_order_quiz', [0, 1, 2, 3], true),
          ('photo_order_quiz', [4], true),
          ('photo_letter_fill', [0, 1, 2, 3], true),
        ],
      );
      await expectContinues(
          asks: [4],
          completed: 4,
          history: 3,
          sameQuestion: true,
          draft: draft);
    });

    test('from the mixed flow, at a matching question', () async {
      await save(
        version: 1,
        status: 'paused',
        question: targets('photo_order_quiz', [2, 3, 4]),
        mastered: [0, 1],
        history: [
          ('photo_order_quiz', [0], true),
          ('photo_letter_fill', [1], true),
        ],
      );
      // Only the filled word counts; the matched one is asked again.
      await expectContinues(asks: [0, 2, 3, 4], completed: 1, history: 2);
    });

    test('from the mixed flow, while typing one word', () async {
      const draft = '{"question_id":"old-question","answer":"wo"}';
      await save(
        version: 1,
        status: 'active',
        question: jsonEncode({
          'type': 'photo_letter_fill',
          'id': 'old-question',
          'item_id': items[2].id,
          'expected_answer': items[2].answer,
        }),
        draft: draft,
        mastered: [0, 1],
        history: [
          ('photo_order_quiz', [0], true),
          ('photo_letter_fill', [1], true),
        ],
      );
      await expectContinues(
          asks: [2],
          completed: 1,
          history: 2,
          sameQuestion: true,
          draft: draft);
    });

    for (final version in [1, 2]) {
      test('finished under version $version keeps its result', () async {
        await save(
          version: version,
          status: 'active',
          question: targets('photo_multi_fill', [4]),
          mastered: [0, 1, 2, 3],
          history: [
            ('photo_order_quiz', [0, 1, 2, 3], true),
          ],
        );
        final last = await store.applyAttempt(
            userId: _userId,
            sessionId: sessionId,
            attempt: LessonGradedAttempt(
                attemptId: 'last',
                questionId: 'old-question',
                gameType: LessonGameType.photoLetterFill,
                payloadFingerprint: 'last',
                verdicts: [
                  LessonItemVerdict(itemId: items[4].id, isCorrect: true),
                ]),
            now: _now);
        expect(last.completion, isNotNull);
        final before = await database.query('lesson_sessions');

        final controller = _controller(
            store: store, repository: repository, mediaLoader: mediaLoader);
        addTearDown(controller.dispose);
        await controller.openDaily(_request(targetWords: 5));

        expect(controller.state.phase, LessonFlowPhase.completed);
        expect(controller.state.session!.mastery.attempts, hasLength(2));
        expect(await database.query('lesson_sessions'), before);
        expect(
            Sqflite.firstIntValue(await database
                .rawQuery('SELECT COUNT(*) FROM lesson_completion_results')),
            1);
      });
    }
  });

  test('reopens a paused session with the same question, draft and queue',
      () async {
    final first = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    await first.openDaily(_request(targetWords: 2));
    final questionId = first.state.question!.id;
    await first.pause(
      draftJson: '{"selected":"item"}',
      now: _now.add(const Duration(minutes: 1)),
    );
    first.dispose();

    await libraryDatabase.close();
    database = await libraryDatabase.open();
    store = SqliteLessonSessionStore(database);
    final reopened = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(reopened.dispose);
    await reopened.openDaily(
      _request(
        targetWords: 2,
        now: _now.add(const Duration(minutes: 2)),
      ),
    );

    expect(reopened.state.phase, LessonFlowPhase.answering);
    expect(reopened.state.question!.id, questionId);
    expect(reopened.state.session!.draftJson, '{"selected":"item"}');
    expect(reopened.state.session!.mastery.pendingQueue, hasLength(2));
  });

  test('pausing on feedback resumes the next question without the old draft',
      () async {
    final controller = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(controller.dispose);
    await controller.openDaily(_request(targetWords: 2));
    final submitted = controller.state.question!;
    await controller.submitMultiFill({
      for (final itemId in submitted.itemIds) itemId: 'wrong',
    });
    expect(controller.state.phase, LessonFlowPhase.feedback);

    await controller.pause(
      draftJson: '{"submitted":"old-question"}',
      now: _now.add(const Duration(minutes: 1)),
    );

    expect(controller.state.phase, LessonFlowPhase.paused);
    expect(controller.state.question!.id, isNot(submitted.id));
    expect(controller.state.session!.draftJson, isNull);

    await controller.resume(now: _now.add(const Duration(minutes: 2)));

    expect(controller.state.phase, LessonFlowPhase.answering);
    expect(controller.state.question!.id, isNot(submitted.id));
    expect(controller.state.session!.draftJson, isNull);
  });

  test('blocks a resumable session when its local image disappears', () async {
    final first = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    await first.openDaily(_request(targetWords: 2));
    await first.pause(now: _now.add(const Duration(minutes: 1)));
    first.dispose();
    mediaLoader.availablePaths.clear();

    final reopened = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(reopened.dispose);
    await reopened.openDaily(
      _request(
        targetWords: 2,
        now: _now.add(const Duration(minutes: 2)),
      ),
    );

    expect(reopened.state.phase, LessonFlowPhase.blocked);
    expect(reopened.state.session!.status, LessonSessionStatus.blocked);
    expect(reopened.state.session!.mastery.pendingQueue, hasLength(2));

    // The picture is back, for example downloaded again.
    mediaLoader.availablePaths.add(snapshot.mediaAsset.displayRelativePath);
    await reopened.openDaily(
      _request(
        targetWords: 2,
        now: _now.add(const Duration(minutes: 3)),
      ),
    );
    expect(reopened.state.phase, LessonFlowPhase.answering);
    expect(reopened.state.session!.status, LessonSessionStatus.active);
  });

  test('does not create a session before enough valid words exist', () async {
    final controller = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(controller.dispose);

    await controller.openDaily(_request(targetWords: 3));

    expect(controller.state.phase, LessonFlowPhase.empty);
    expect(controller.state.source!.items, hasLength(2));
    expect(
      await store.getDaily(userId: _userId, missionDate: _day),
      isNull,
    );
  });

  test('an unfinished replay saved at a matching question continues', () async {
    final daily = _controller(
        store: store, repository: repository, mediaLoader: mediaLoader);
    addTearDown(daily.dispose);
    await daily.openDaily(_request(targetWords: 2));
    await _finishFilling(daily);
    final original = daily.state.session!;
    await database.update('lesson_sessions', {'game_sequence_version': 1},
        where: 'id = ?', whereArgs: [original.id]);
    final legacyReplay = LessonSession.review(
        id: '${original.id}:rewarded-replay',
        userId: _userId,
        items: original.items,
        sourceRevisionHash: original.sourceRevisionHash,
        ruleVersion: original.ruleVersion,
        startedAt: _now);
    await store.createOrLoadRewardedReplay(
        session: legacyReplay, missionDate: _day);
    await store.pause(
        userId: _userId,
        sessionId: legacyReplay.id,
        currentQuestionJson: jsonEncode({
          'type': 'photo_order_quiz',
          'id': 'old-question',
          'targets': [
            for (final (index, item) in original.items.indexed)
              {'marker': index + 1, 'item_id': item.id},
          ],
        }),
        draftJson: '{"question_id":"old-question","placements":{}}',
        now: _now);
    final replay = _controller(
        store: store,
        repository: repository,
        mediaLoader: mediaLoader,
        idPrefix: 'legacy-replay-');
    addTearDown(replay.dispose);
    await replay.openRewardedReplay(RewardedReplayLessonStartRequest(
        userId: _userId, missionDate: _day, targetWords: 2, now: _now));
    expect(replay.state.session!.id, legacyReplay.id);
    expect(replay.state.question, isA<BuiltPhotoMultiFillQuestion>());
    expect(replay.state.session!.draftJson, isNull);
    await _finishFilling(replay);
    expect(replay.state.phase, LessonFlowPhase.completed);
    expect(
        (await store.getCompletion(
                userId: _userId, sessionId: legacyReplay.id))!
            .rewardStatus,
        LessonRewardStatus.pending);
  });

  test('Library review creates a reward-free fill session and result',
      () async {
    final controller = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(controller.dispose);

    await controller.openReview(
      ReviewLessonStartRequest(
        userId: _userId,
        photoNoteIds: [snapshot.photoNote.id],
        now: _now,
      ),
    );

    expect(controller.state.phase, LessonFlowPhase.answering);
    expect(controller.state.question, isA<BuiltPhotoLetterFillQuestion>());
    expect(controller.state.session!.mode, LessonSessionMode.review);
    expect(controller.state.session!.missionDate, isNull);
    expect(controller.state.session!.rewardEligible, isFalse);

    while (controller.state.phase != LessonFlowPhase.completed) {
      final question =
          controller.state.question! as BuiltPhotoLetterFillQuestion;
      await controller.submitLetterFill(question.question.expectedAnswer);
      controller.continueAfterFeedback();
    }

    final result = await store.getCompletion(
      userId: _userId,
      sessionId: controller.state.session!.id,
    );
    expect(result, isNotNull);
    expect(result!.missionDate, isNull);
    expect(result.completedItems, 2);
  });

  test('rewarded replay freezes the daily snapshot and queues one-third coin',
      () async {
    final daily = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    await daily.openDaily(_request(targetWords: 2));
    await _finishFilling(daily);
    expect(daily.state.phase, LessonFlowPhase.completed);
    final frozenItemIds = daily.state.session!.items
        .map((item) => item.id)
        .toList(growable: false);
    daily.dispose();

    final replay = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
      idPrefix: 'replay-',
    );
    addTearDown(replay.dispose);
    await replay.openRewardedReplay(
      RewardedReplayLessonStartRequest(
        userId: _userId,
        missionDate: _day,
        targetWords: 2,
        now: _now.add(const Duration(minutes: 1)),
      ),
    );

    expect(replay.state.phase, LessonFlowPhase.answering);
    expect(replay.state.session!.id, 'session-1:rewarded-replay');
    expect(replay.state.session!.items.map((item) => item.id), frozenItemIds);

    expect(replay.state.question, isA<BuiltPhotoMultiFillQuestion>());
    await _finishFilling(replay);
    expect(replay.state.phase, LessonFlowPhase.completed);

    final completion = await store.getCompletion(
      userId: _userId,
      sessionId: replay.state.session!.id,
    );
    expect(completion!.missionDate, _day);
    expect(completion.syncStatus, LessonCompletionSyncStatus.pending);
    expect(completion.rewardStatus, LessonRewardStatus.pending);
    expect(await store.pendingYuzuEstimate(_userId), 133);
  });

  test('third and expired replays remain available without reward', () async {
    final daily = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    await daily.openDaily(_request(targetWords: 2));
    await _finishFilling(daily);
    daily.dispose();

    final review = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
      idPrefix: 'expired-',
    );
    addTearDown(review.dispose);
    await review.openRewardedReplay(
      RewardedReplayLessonStartRequest(
        userId: _userId,
        missionDate: _day,
        targetWords: 2,
        now: _nextDayEndsAt.add(const Duration(minutes: 1)),
      ),
    );

    expect(review.state.phase, LessonFlowPhase.answering);
    expect(review.state.session!.id, 'expired-session-1');
    expect(review.state.session!.mode, LessonSessionMode.review);
    expect(
      await store.getRewardedReplay(userId: _userId, missionDate: _day),
      isNull,
    );
  });

  test('rejects a stale submission for the wrong game without an attempt',
      () async {
    final controller = _controller(
      store: store,
      repository: repository,
      mediaLoader: mediaLoader,
    );
    addTearDown(controller.dispose);
    await controller.openDaily(_request(targetWords: 2));

    await expectLater(
      controller.submitLetterFill('apple'),
      throwsStateError,
    );
    expect(
      Sqflite.firstIntValue(
        await database.rawQuery('SELECT COUNT(*) FROM lesson_attempts'),
      ),
      0,
    );
  });
}

LessonSessionController _controller({
  required SqliteLessonSessionStore store,
  required LibraryRepository repository,
  required LibraryMediaLoader mediaLoader,
  String idPrefix = '',
}) {
  var question = 0;
  var attempt = 0;
  return LessonSessionController(
    store: store,
    sourceLoader: LessonSourceLoader(
      repository: repository,
      mediaLoader: mediaLoader,
    ),
    sessionIdFactory: () => '${idPrefix}session-1',
    questionIdFactory: () => '${idPrefix}question-${++question}',
    attemptIdFactory: () => '${idPrefix}attempt-${++attempt}',
    now: () => _now.add(const Duration(minutes: 5)),
  );
}

DailyLessonStartRequest _request({
  required int targetWords,
  DateTime? now,
}) =>
    DailyLessonStartRequest(
      userId: _userId,
      missionDate: _day,
      photoNoteIds: [_uuid(1)],
      targetWords: targetWords,
      ruleVersion: 'h3-rules-v1',
      startsAt: _startsAt,
      endsAt: _endsAt,
      nextDayEndsAt: _nextDayEndsAt,
      now: now ?? _now,
    );

PhotoNoteSnapshot _snapshot({int detectionCount = 2}) {
  final createdAt = _now;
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
      createdAt: createdAt,
      updatedAt: createdAt,
      syncStatus: SyncStatus.localOnly,
    ),
    mediaAsset: MediaAsset(
      id: mediaId,
      userId: _userId,
      contentHashSha256: _hash,
      displayRelativePath: 'capy_scans/daily.jpg',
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
      startedAt: createdAt,
      completedAt: createdAt,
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
        createdAt: createdAt,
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
        createdAt: createdAt,
      ),
      for (var index = 2; index < detectionCount; index++)
        VocabDetection(
          id: _uuid(4 + index),
          scanRunId: scanId,
          wordRaw: 'Word$index',
          wordNormalized: 'word$index',
          boundingBox: NormalizedBoundingBox(
            x: 0.1 * index,
            y: 0.8,
            width: 0.1,
            height: 0.1,
          ),
          displayOrder: index,
          createdAt: createdAt,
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
    'mission_date': '2026-09-02',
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
  _FakeRepository(this.snapshots);

  final Map<String, PhotoNoteSnapshot> snapshots;

  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async =>
      userId == _userId ? snapshots[photoNoteId] : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _MutableMediaLoader implements LibraryMediaLoader {
  _MutableMediaLoader(this.availablePaths);

  final Set<String> availablePaths;

  @override
  Future<Uint8List> readBytes(String relativePath) async =>
      Uint8List(await sizeBytes(relativePath));

  @override
  Future<int> sizeBytes(String relativePath) async {
    if (!availablePaths.contains(relativePath)) {
      throw const LibraryMediaLoadException('missing');
    }
    return 1;
  }
}
