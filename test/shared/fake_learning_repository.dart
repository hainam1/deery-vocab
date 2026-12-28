import 'dart:async';

import 'package:capy_vocab/features/library/domain/entities/learning_models.dart';
import 'package:capy_vocab/features/library/domain/repositories/learning_repository.dart';

/// Keeps the progress of words in memory.
class FakeLearningRepository implements LearningRepository {
  FakeLearningRepository([Iterable<SrsProgress> saved = const []]) {
    for (final progress in saved) {
      words[progress.vocabKey] = progress;
    }
  }

  final words = <String, SrsProgress>{};
  final _changes = StreamController<void>.broadcast();
  Object? error;

  /// The step of each word, as `reviseWordMemory` counts it.
  Map<String, int> get steps =>
      words.map((key, value) => MapEntry(key, value.masteryLevel.round()));

  @override
  Stream<List<SrsProgress>> watchSrsProgress({required String userId}) async* {
    yield words.values.toList();
    yield* _changes.stream.map((_) => words.values.toList());
  }

  @override
  Future<void> reviseSrsProgress({
    required String userId,
    required Iterable<String> vocabKeys,
    required SrsProgress Function(String vocabKey, SrsProgress? before) revise,
  }) async {
    if (error case final error?) throw error;
    for (final key in vocabKeys) {
      words[key] = revise(key, words[key]);
    }
    _changes.add(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
