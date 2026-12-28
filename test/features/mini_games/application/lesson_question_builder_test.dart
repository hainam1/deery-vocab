import 'package:capy_vocab/features/mini_games/application/lesson_question_builder.dart';
import 'package:capy_vocab/features/mini_games/domain/lesson_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = LessonQuestionBuilder();

  test('a game sequence fills up to four numbered objects of one photo', () {
    final items = [
      for (final id in ['one', 'two', 'three', 'four', 'five'])
        _item(id, photoNoteId: 'photo-a'),
      _item('other', photoNoteId: 'photo-b'),
    ];
    final asked = <List<String>>[];
    var mastery = LessonMasteryState.initial(items.map((item) => item.id));
    while (!mastery.isComplete) {
      final question = builder.next(
        mastery: mastery,
        items: items,
        questionId: 'question-${asked.length}',
        gameSequence: true,
      )! as BuiltPhotoMultiFillQuestion;
      asked.add(question.itemIds);
      expect(
        question.question.targets.map((target) => target.marker),
        [for (var i = 1; i <= question.itemIds.length; i++) i],
      );
      mastery = applyLessonAttempt(
        mastery,
        _correct('attempt-${asked.length}', question.itemIds),
      ).state;
    }
    expect(asked, [
      ['one', 'two', 'three', 'four'],
      ['five'],
      ['other'],
    ]);
  });

  test('words to repeat come after the other photos', () {
    final items = [
      _item('one', photoNoteId: 'photo-a'),
      _item('two', photoNoteId: 'photo-a'),
      _item('other', photoNoteId: 'photo-b'),
    ];
    List<String> asked(List<String> queue) => builder
        .next(
          mastery: LessonMasteryState(
            itemIds: ['one', 'two', 'other'],
            pendingQueue: queue,
            masteredItemIds: {'one', 'two', 'other'}.difference(queue.toSet()),
          ),
          items: items,
          questionId: 'question',
          gameSequence: true,
        )!
        .itemIds;
    expect(asked(['one', 'two', 'other']), ['one', 'two']);
    expect(asked(['other', 'one']), ['other']);
    expect(asked(['one']), ['one']);
  });

  test('a game sequence leaves out words that are already mastered', () {
    final items = [
      for (final id in ['one', 'two', 'three'])
        _item(id, photoNoteId: 'photo-a'),
    ];
    final question = builder.next(
      mastery: LessonMasteryState(
        itemIds: ['one', 'two', 'three'],
        pendingQueue: ['three', 'one'],
        masteredItemIds: ['two'],
      ),
      items: items,
      questionId: 'question-1',
      gameSequence: true,
    );
    expect(question!.itemIds, ['three', 'one']);
  });

  test('without a sequence words are filled in one at a time', () {
    final items = [
      _item('apple', photoNoteId: 'photo-a', answer: 'Apple'),
      _item('cup', photoNoteId: 'photo-a'),
    ];
    final question = builder.next(
      mastery: LessonMasteryState.initial(['apple', 'cup']),
      items: items,
      questionId: 'question-2',
    )! as BuiltPhotoLetterFillQuestion;

    expect(question.itemIds, ['apple']);
    expect(question.question.expectedAnswer, 'Apple');
  });

  test('round trips both frozen question formats', () {
    final items = [
      _item('one', photoNoteId: 'photo-a'),
      _item('two', photoNoteId: 'photo-a'),
    ];
    for (final gameSequence in [true, false]) {
      final question = builder.next(
        mastery: LessonMasteryState.initial(['one', 'two']),
        items: items,
        questionId: 'question',
        gameSequence: gameSequence,
      )!;
      final decoded = builder.decode(question.encode())!;
      expect(decoded.runtimeType, question.runtimeType);
      expect(decoded.id, 'question');
      expect(decoded.gameType, LessonGameType.photoLetterFill);
      expect(decoded.encode(), question.encode());
    }
  });

  test('a saved matching question is known but no longer played', () {
    expect(
      builder.decode('{"type":"photo_order_quiz","id":"old","targets":['
          '{"marker":1,"item_id":"one"},{"marker":2,"item_id":"two"}]}'),
      isNull,
    );
    expect(
      () => builder.decode('{"type":"unknown"}'),
      throwsFormatException,
    );
  });

  test('returns no question after full mastery', () {
    final item = _item('apple', photoNoteId: 'photo-a');
    var mastery = LessonMasteryState.initial(['apple']);
    mastery = applyLessonAttempt(
      mastery,
      LessonGradedAttempt(
        attemptId: 'attempt-1',
        questionId: 'question-1',
        gameType: LessonGameType.photoLetterFill,
        payloadFingerprint: 'correct',
        verdicts: const [
          LessonItemVerdict(itemId: 'apple', isCorrect: true),
        ],
      ),
    ).state;

    expect(
      builder.next(
        mastery: mastery,
        items: [item],
        questionId: 'question-2',
      ),
      isNull,
    );
  });
}

LessonGradedAttempt _correct(String id, List<String> itemIds) =>
    LessonGradedAttempt(
      attemptId: id,
      questionId: 'question-$id',
      gameType: LessonGameType.photoLetterFill,
      payloadFingerprint: id,
      verdicts: [
        for (final itemId in itemIds)
          LessonItemVerdict(itemId: itemId, isCorrect: true),
      ],
    );

LessonMasteryItem _item(
  String id, {
  required String photoNoteId,
  String? answer,
}) =>
    LessonMasteryItem(
      id: id,
      photoNoteId: photoNoteId,
      mediaAssetId: 'media-$photoNoteId',
      imageRelativePath: 'capy_scans/$photoNoteId.jpg',
      imageWidth: 100,
      imageHeight: 100,
      targetId: 'target-$id',
      boundingBox: LessonNormalizedBoundingBox(
        x: 0.1,
        y: 0.1,
        width: 0.2,
        height: 0.2,
      ),
      answer: answer ?? id,
      sourceRevision: 'revision-$id',
    );
