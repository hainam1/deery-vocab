import 'dart:convert';

import '../domain/lesson_game.dart';

sealed class BuiltLessonQuestion {
  const BuiltLessonQuestion();

  String get id;
  LessonGameType get gameType;
  List<String> get itemIds;

  Map<String, Object?> toJson();

  String encode() => jsonEncode(toJson());
}

final class BuiltPhotoLetterFillQuestion extends BuiltLessonQuestion {
  BuiltPhotoLetterFillQuestion(this.question);

  final PhotoLetterFillQuestion question;

  @override
  String get id => question.id;

  @override
  LessonGameType get gameType => LessonGameType.photoLetterFill;

  @override
  List<String> get itemIds => [question.itemId];

  @override
  Map<String, Object?> toJson() => {
        'type': 'photo_letter_fill',
        'id': id,
        'item_id': question.itemId,
        'expected_answer': question.expectedAnswer,
      };
}

final class BuiltPhotoMultiFillQuestion extends BuiltLessonQuestion {
  const BuiltPhotoMultiFillQuestion(this.question);

  final PhotoMarkerQuestion question;

  @override
  String get id => question.id;
  @override
  LessonGameType get gameType => LessonGameType.photoLetterFill;
  @override
  List<String> get itemIds =>
      List.unmodifiable(question.targets.map((target) => target.itemId));
  @override
  Map<String, Object?> toJson() => {
        'type': 'photo_multi_fill',
        'id': id,
        'targets': [
          for (final target in question.targets)
            {'marker': target.marker, 'item_id': target.itemId},
        ],
      };
}

final class LessonQuestionBuilder {
  const LessonQuestionBuilder();

  /// The next question for the words that are still pending, or null when all
  /// are mastered. A [gameSequence] asks up to four numbered objects of one
  /// photo at once, in the order of the queue, so words to repeat come last;
  /// otherwise words are asked one at a time.
  BuiltLessonQuestion? next({
    required LessonMasteryState mastery,
    required Iterable<LessonMasteryItem> items,
    required String questionId,
    bool gameSequence = false,
  }) {
    if (questionId.trim().isEmpty) {
      throw ArgumentError.value(questionId, 'questionId', 'must not be blank');
    }
    if (mastery.isComplete) {
      return null;
    }
    final itemById = {for (final item in items) item.id: item};
    if (!itemById.keys.toSet().containsAll(mastery.itemIds) ||
        itemById.length != mastery.itemIds.length) {
      throw ArgumentError('items must match the mastery snapshot');
    }

    if (gameSequence) {
      final queue = mastery.pendingQueue.map((id) => itemById[id]!);
      final group = queue
          .takeWhile((item) => item.photoNoteId == queue.first.photoNoteId)
          .take(4)
          .toList(growable: false);
      // A second game for the same photo goes here: ask it before or after the
      // filling, and decide in applyLessonAttempt which game masters a word.
      return BuiltPhotoMultiFillQuestion(
        PhotoMarkerQuestion(
          id: questionId,
          targets: [
            for (final (index, item) in group.indexed)
              PhotoMarkerTarget(marker: index + 1, itemId: item.id),
          ],
        ),
      );
    }

    final item = itemById[mastery.pendingQueue.first]!;
    return BuiltPhotoLetterFillQuestion(
      PhotoLetterFillQuestion(
        id: questionId,
        itemId: item.id,
        expectedAnswer: item.answer,
      ),
    );
  }

  /// Reads a saved question. Null means that its game is no longer played
  /// (matching words to objects), so the lesson continues with [next].
  BuiltLessonQuestion? decode(String encoded) {
    final json = (jsonDecode(encoded) as Map).cast<String, Object?>();
    return switch (json['type']) {
      'photo_multi_fill' => BuiltPhotoMultiFillQuestion(
          PhotoMarkerQuestion(
            id: json['id']! as String,
            targets: [
              for (final target in (json['targets']! as List))
                PhotoMarkerTarget(
                  marker: (target as Map)['marker']! as int,
                  itemId: target['item_id']! as String,
                ),
            ],
          ),
        ),
      'photo_order_quiz' => null,
      'photo_letter_fill' => BuiltPhotoLetterFillQuestion(
          PhotoLetterFillQuestion(
            id: json['id']! as String,
            itemId: json['item_id']! as String,
            expectedAnswer: json['expected_answer']! as String,
          ),
        ),
      final value => throw FormatException(
          'Unsupported lesson question type: $value',
        ),
    };
  }
}
