import 'dart:math';

import 'package:flutter/material.dart' show DateUtils, debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai_scan/presentation/providers/scan_provider.dart';
import '../language_profile/presentation/language_profile_provider.dart';
import '../library/domain/entities/learning_models.dart';
import '../library/domain/repositories/learning_repository.dart';
import '../library/presentation/providers/library_provider.dart';
import 'my_words.dart';

const wordSchedulerVersion = 'leitner-v1';

/// How many days a word rests after each right answer in a row.
const _restDays = [0, 1, 3, 7, 14, 30, 60];

/// Words to practise in one day when few of the practised ones are due.
const wordsPerDay = 10;

/// What this device remembers about each word, by [normalizeMyWord].
typedef WordMemory = Map<String, SrsProgress>;

/// The memory of a word after one more answer. A right answer moves a word that
/// was due one step up; more right answers on the same day change nothing. A
/// wrong one starts again. Words come back at midnight where the learner is.
SrsProgress reviseWordMemory(
  SrsProgress? before, {
  required String userId,
  required String vocabKey,
  required bool known,
  required DateTime now,
}) {
  final utc = now.toUtc();
  final step = _stepOf(before);
  final due = before == null || !before.nextReviewAt.isAfter(utc);
  final (next, nextReviewAt) = switch ((known, due)) {
    (false, _) => (0, utc),
    (true, false) => (step, before!.nextReviewAt),
    (true, true) => _rested(min(step + 1, _restDays.length - 1), now),
  };
  return SrsProgress(
    userId: userId,
    vocabKey: vocabKey,
    masteryLevel: next.toDouble(),
    reviewCount: (before?.reviewCount ?? 0) + 1,
    lastReviewedAt: utc,
    nextReviewAt: nextReviewAt,
    schedulerVersion: wordSchedulerVersion,
    updatedAt: utc,
  );
}

int _stepOf(SrsProgress? progress) =>
    progress?.schedulerVersion == wordSchedulerVersion
        ? progress!.masteryLevel.round().clamp(0, _restDays.length - 1)
        : 0;

(int, DateTime) _rested(int step, DateTime now) {
  final day = now.toLocal();
  return (
    step,
    DateTime(day.year, day.month, day.day + _restDays[step]).toUtc(),
  );
}

/// [words] by how much they need practice: those that are due, the weakest
/// first; those never practised, in their own order; the others, those that are
/// due soonest first.
({List<MyWord> due, List<MyWord> fresh, List<MyWord> resting}) sortByNeed(
  Iterable<MyWord> words,
  WordMemory memory,
  DateTime now,
) {
  final due = <(MyWord, SrsProgress)>[];
  final resting = <(MyWord, SrsProgress)>[];
  final fresh = <MyWord>[];
  for (final word in words) {
    final progress = memory[normalizeMyWord(word.word)];
    if (progress == null) {
      fresh.add(word);
    } else {
      (progress.nextReviewAt.isAfter(now) ? resting : due)
          .add((word, progress));
    }
  }
  int soonest((MyWord, SrsProgress) a, (MyWord, SrsProgress) b) =>
      a.$2.nextReviewAt.compareTo(b.$2.nextReviewAt);
  due.sort((a, b) {
    final byStep = _stepOf(a.$2).compareTo(_stepOf(b.$2));
    return byStep != 0 ? byStep : soonest(a, b);
  });
  resting.sort(soonest);
  return (
    due: [for (final (word, _) in due) word],
    fresh: fresh,
    resting: [for (final (word, _) in resting) word],
  );
}

/// What to practise today: every word that is due. When those and the words
/// already practised today are fewer than [wordsPerDay], words that were never
/// practised fill it up.
List<MyWord> wordsForToday(
  Iterable<MyWord> words,
  WordMemory memory,
  DateTime now,
) {
  final (:due, :fresh, resting: _) = sortByNeed(words, memory, now);
  final today = now.toLocal();
  final done = memory.values.where((progress) {
    final last = progress.lastReviewedAt?.toLocal();
    return progress.nextReviewAt.isAfter(now) &&
        last != null &&
        DateUtils.isSameDay(last, today);
  }).length;
  return [
    ...due,
    ...fresh.take(max(0, wordsPerDay - due.length - done)),
  ];
}

final learningRepositoryProvider = FutureProvider<LearningRepository>(
    (ref) => ref.watch(libraryStoreProvider.future));

/// Follows every answer.
final wordMemoryProvider = StreamProvider.autoDispose<WordMemory>((ref) async* {
  final userId = ref.watch(currentLibraryUserIdProvider);
  if (userId == null) {
    yield const {};
    return;
  }
  final repository = await ref.watch(learningRepositoryProvider.future);
  yield* repository.watchSrsProgress(userId: userId).map((all) => {
        for (final progress in all) progress.vocabKey: progress,
      });
});

/// Keeps for each word whether it was known just now. Never throws: practice
/// goes on when the device cannot store it.
typedef WordMemoryRecorder = Future<void> Function(Map<String, bool> known);

final wordMemoryRecorderProvider =
    Provider<WordMemoryRecorder>((ref) => (known) async {
          final userId = ref.read(currentLibraryUserIdProvider);
          final answers = {
            for (final MapEntry(key: word, value: known) in known.entries)
              if (normalizeMyWord(word) case final key when key.isNotEmpty)
                key: known,
          };
          if (userId == null || answers.isEmpty) return;
          try {
            final repository =
                await ref.read(learningRepositoryProvider.future);
            final now = DateTime.now();
            await repository.reviseSrsProgress(
              userId: userId,
              vocabKeys: answers.keys,
              revise: (key, before) => reviseWordMemory(
                before,
                userId: userId,
                vocabKey: key,
                known: answers[key]!,
                now: now,
              ),
            );
          } catch (error) {
            debugPrint('Word memory not kept: ${error.runtimeType}');
          }
        });

/// The own words in the language being practised.
final practiceWordsProvider =
    FutureProvider.autoDispose<List<MyWord>>((ref) async {
  final learning = ref.watch(languageProfileProvider
      .select((state) => state.profile?.learningLanguageCode));
  final words = await ref.watch(myWordsProvider.future);
  return findMyWords(
    words,
    language: practiceLanguage(words, learning: learning),
  );
});

/// The same words by need.
final wordsByNeedProvider = FutureProvider.autoDispose<
    ({
      List<MyWord> today,
      List<MyWord> due,
      List<MyWord> fresh,
      List<MyWord> resting,
    })>((ref) async {
  // Both are watched before waiting, so neither is thrown away meanwhile.
  final (own, memory) = await (
    ref.watch(practiceWordsProvider.future),
    ref.watch(wordMemoryProvider.future),
  ).wait;
  final now = DateTime.now();
  final (:due, :fresh, :resting) = sortByNeed(own, memory, now);
  return (
    today: wordsForToday(own, memory, now),
    due: due,
    fresh: fresh,
    resting: resting,
  );
});
