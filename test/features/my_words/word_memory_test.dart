import 'package:capy_vocab/features/library/domain/entities/learning_models.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/my_words/my_words.dart';
import 'package:capy_vocab/features/my_words/word_memory.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shared/fake_learning_repository.dart';

const _userId = '00000000-0000-4000-8000-000000000001';
final _evening = DateTime(2026, 12, 28, 21, 30);

SrsProgress _answer(SrsProgress? before, bool known, DateTime now) =>
    reviseWordMemory(before,
        userId: _userId, vocabKey: 'cup', known: known, now: now);

MyWord _word(String word) =>
    MyWord(word: word, language: 'en', photoNoteIds: const ['p']);

SrsProgress _saved(String key, int step, DateTime next, {DateTime? last}) =>
    SrsProgress(
      userId: _userId,
      vocabKey: key,
      masteryLevel: step.toDouble(),
      reviewCount: 1,
      lastReviewedAt: (last ?? DateTime(2026, 12, 1)).toUtc(),
      nextReviewAt: next.toUtc(),
      schedulerVersion: wordSchedulerVersion,
      updatedAt: DateTime.utc(2026, 12),
    );

void main() {
  test('a known word rests longer each time, from midnight', () {
    SrsProgress? word;
    final rests = <int>[];
    var now = _evening;
    for (var i = 0; i < 7; i++) {
      word = _answer(word, true, now);
      final next = word.nextReviewAt.toLocal();
      expect((next.hour, next.minute), (0, 0));
      rests.add(DateTime.utc(next.year, next.month, next.day)
          .difference(DateTime.utc(now.year, now.month, now.day))
          .inDays);
      now = next.add(const Duration(hours: 8));
    }
    expect(rests, [1, 3, 7, 14, 30, 60, 60]);
    expect(word!.reviewCount, 7);
  });

  test('knowing it again on the same day changes nothing', () {
    final once = _answer(null, true, _evening);
    final twice = _answer(once, true, _evening.add(const Duration(minutes: 5)));
    expect(twice.nextReviewAt, once.nextReviewAt);
    expect(twice.masteryLevel, once.masteryLevel);
    expect(twice.reviewCount, 2);
  });

  test('a wrong answer starts again and is due at once', () {
    final strong = _saved('cup', 5, DateTime(2027, 2));
    final wrong = _answer(strong, false, _evening);
    expect(wrong.masteryLevel, 0);
    expect(wrong.nextReviewAt, _evening.toUtc());
    final right = _answer(wrong, true, _evening);
    expect(right.masteryLevel, 1);
    expect(right.nextReviewAt.toLocal(), DateTime(2026, 12, 29));
  });

  test('progress of another scheduler starts at the first step', () {
    final old = SrsProgress(
      userId: _userId,
      vocabKey: 'cup',
      masteryLevel: 5,
      reviewCount: 3,
      nextReviewAt: DateTime.utc(2026),
      schedulerVersion: 'srs-v1',
      updatedAt: DateTime.utc(2026),
    );
    expect(_answer(old, true, _evening).masteryLevel, 1);
  });

  test('weak words first, then new ones; resting words wait', () {
    final memory = {
      'strong': _saved('strong', 4, DateTime(2026, 12, 20)),
      'weak': _saved('weak', 0, DateTime(2026, 12, 28)),
      'later': _saved('later', 2, DateTime(2027, 1, 9)),
      'soon': _saved('soon', 2, DateTime(2027)),
    };
    final words = [
      for (final word in ['Later', 'New', 'Strong', 'Soon', 'Weak']) _word(word)
    ];
    List<String> names(List<MyWord> list) => [for (final w in list) w.word];
    final (:due, :fresh, :resting) = sortByNeed(words, memory, _evening);
    expect(names(due), ['Weak', 'Strong']);
    expect(names(fresh), ['New']);
    expect(names(resting), ['Soon', 'Later']);
    expect(names(wordsForToday(words, memory, _evening)),
        ['Weak', 'Strong', 'New']);
  });

  test('a day has all due words, and new ones only up to ten', () {
    final fresh = [for (var i = 0; i < 40; i++) _word('new $i')];
    expect(wordsForToday(fresh, const {}, _evening), hasLength(wordsPerDay));

    final due = {
      for (var i = 0; i < 25; i++)
        'new $i': _saved('new $i', 1, DateTime(2026, 12, 28)),
    };
    expect(wordsForToday(fresh, due, _evening), hasLength(25));

    // Ten words done today: that is enough.
    final done = {
      for (var i = 0; i < 10; i++) 'new $i': _answer(null, true, _evening),
    };
    expect(wordsForToday(fresh, done, _evening), isEmpty);
    expect(wordsForToday(fresh, done, DateTime(2026, 12, 29, 7)),
        hasLength(wordsPerDay));
  });

  test('the recorder keeps answers and never throws', () async {
    final repository = FakeLearningRepository();
    final container = ProviderContainer(overrides: [
      currentLibraryUserIdProvider.overrideWithValue(_userId),
      learningRepositoryProvider.overrideWith((_) async => repository),
    ]);
    addTearDown(container.dispose);
    final record = container.read(wordMemoryRecorderProvider);
    await record({' Cup ': true, 'der Stuhl': false, ' ': true});
    expect(repository.steps, {'cup': 1, 'der stuhl': 0});
    repository.error = StateError('full');
    await record({'cup': false});
    expect(repository.steps['cup'], 1);
  });
}
