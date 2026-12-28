import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../../core/utils/search_text.dart';
import '../../core/utils/word_reading.dart';
import '../solo_arena/domain/arena_models.dart';
import 'my_words.dart';

/// Questions of one round. Pairs ask for four words at once.
const wordGameQuestions = 10;
const _pairQuestions = 5;

/// Where a word is spelled letter by letter. As in the arena, and Indonesian.
const _spellingLanguages = {...arenaSpellingLanguages, 'id'};

/// One question about own words. It is made and graded on the device: this is
/// practice, without coins, opponent or clock.
class WordQuestion {
  const WordQuestion({
    required this.turn,
    required this.words,
    this.correctIndex,
    this.answer,
  });

  final ArenaTurn turn;

  /// What it asks about; pairs have four, in the order of the turn.
  final List<MyWord> words;

  /// One of these two is set, as in [ArenaVerdict].
  final int? correctIndex;
  final String? answer;

  ArenaVerdict grade({int? choice, String? text}) => ArenaVerdict(
        isCorrect: answer == null ? choice == correctIndex : text == answer,
        choice: choice,
        correctIndex: correctIndex,
        answer: answer,
      );

  /// The words to see again after this answer.
  List<MyWord> missed({int? choice, String? text}) {
    if (grade(choice: choice, text: text).isCorrect) return const [];
    if (turn.game != ArenaGame.pairs) return words;
    return [
      for (final (index, word) in words.indexed)
        if (text?[index] != answer![index]) word,
    ];
  }
}

/// The letters to spell, without the article, or null when a word is no good
/// for it: phrases, very short and very long words.
String? spellingOf(MyWord word) {
  if (!_spellingLanguages.contains(word.language)) return null;
  final spelling =
      withoutArticle(unorm.nfc(word.word.trim()), word.language).toLowerCase();
  return RegExp(r'^\p{L}{3,12}$', unicode: true).hasMatch(spelling) &&
          spelling.split('').toSet().length > 1
      ? spelling
      : null;
}

/// Whether two meanings could both be right: "cốc" and "cái cốc".
bool _alike(String a, String b) {
  Set<String> parts(String text) => unorm
      .nfc(text)
      .toLowerCase()
      .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
      .where((part) => part.isNotEmpty)
      .toSet();
  final (left, right) = (parts(a), parts(b));
  return left.containsAll(right) || right.containsAll(left);
}

/// Builds a round from [words], which share one language. Words of [first] are
/// asked before the others. Empty when the game needs more words.
List<WordQuestion> buildWordRound(
  ArenaGame game,
  List<MyWord> words, {
  Iterable<MyWord> first = const [],
  int? limit,
  Random? random,
}) {
  final dice = random ?? Random();
  final known = [
    for (final word in words)
      // A word that is its own meaning gives the answer away.
      if (word.meaning case final meaning?
          when !meaning.contains('|') &&
              !word.word.contains('|') &&
              normalizeMyWord(meaning) != normalizeMyWord(word.word))
        word,
  ];
  final again = {for (final word in first) normalizeMyWord(word.word)};
  bool isFirst(MyWord word) => again.contains(normalizeMyWord(word.word));
  final pool = [...known]..shuffle(dice);
  final order = [
    ...pool.where(isFirst),
    ...pool.where((word) => !isFirst(word)),
  ];
  final builder = _Builder(game, pool, dice);
  final wanted =
      limit ?? (game == ArenaGame.pairs ? _pairQuestions : wordGameQuestions);
  final drafts = <_Draft>[];
  final used = <MyWord>{};
  for (final word in order) {
    if (drafts.length >= wanted) break;
    if (used.contains(word)) continue;
    final draft = builder.draft(word, used);
    if (draft == null) continue;
    drafts.add(draft);
    used.addAll(draft.words);
  }
  return [
    for (final (index, draft) in drafts.indexed)
      WordQuestion(
        words: draft.words,
        correctIndex: draft.correctIndex,
        answer: draft.answer,
        turn: ArenaTurn(
          game: game,
          language: draft.words.first.language,
          position: index + 1,
          total: drafts.length,
          toMeaning: draft.toMeaning,
          prompt: draft.prompt,
          note: draft.note,
          options: List.unmodifiable(draft.options),
          removed: const {},
          shieldReady: false,
          doubled: false,
          remaining: Duration.zero,
          score: 0,
          usedSkills: const {},
          skills: const {},
        ),
      ),
  ];
}

/// Whether [words] are enough for at least one question.
bool canPlayWordGame(ArenaGame game, List<MyWord> words) =>
    buildWordRound(game, words, limit: 1).isNotEmpty;

typedef _Draft = ({
  List<MyWord> words,
  String prompt,
  String? note,
  List<String> options,
  int? correctIndex,
  String? answer,
  bool toMeaning,
});

class _Builder {
  _Builder(this.game, this.pool, this.dice);

  final ArenaGame game;
  final List<MyWord> pool;
  final Random dice;

  late final _spellings = {
    for (final word in pool)
      if (spellingOf(word) case final spelling?) spelling,
  };

  _Draft? draft(MyWord word, Set<MyWord> used) => switch (game) {
        ArenaGame.quiz => _options(word, toMeaning: dice.nextBool()),
        ArenaGame.listen => _options(word, toMeaning: true),
        ArenaGame.truefalse => _trueFalse(word),
        ArenaGame.pairs => _pairs(word, used),
        ArenaGame.scramble => _scramble(word),
        ArenaGame.missing => _missing(word),
        ArenaGame.chain => null,
      };

  /// [count] words whose meanings cannot be taken for that of [word] or for
  /// one another. Null when there are not enough.
  List<MyWord>? _others(
    MyWord word,
    int count, {
    Set<MyWord> except = const {},
  }) {
    final chosen = [word];
    // From a new place each time, so the same words do not come every time.
    final start = dice.nextInt(pool.length);
    for (var step = 0; step < pool.length; step++) {
      final other = pool[(start + step) % pool.length];
      if (except.contains(other) ||
          chosen.any((item) => _alike(item.meaning!, other.meaning!))) {
        continue;
      }
      chosen.add(other);
      if (chosen.length > count) return chosen.sublist(1);
    }
    return null;
  }

  _Draft? _options(MyWord word, {required bool toMeaning}) {
    final others = _others(word, 3);
    if (others == null) return null;
    final choices = [word, ...others]..shuffle(dice);
    return (
      words: [word],
      prompt: toMeaning ? word.word : word.meaning!,
      // Heard, not read, in the listening game.
      note: toMeaning && game == ArenaGame.quiz
          ? splitReading(word.phonetic, word: word.word).reading
          : null,
      options: [
        for (final choice in choices) toMeaning ? choice.meaning! : choice.word,
      ],
      correctIndex: choices.indexOf(word),
      answer: null,
      toMeaning: toMeaning,
    );
  }

  _Draft? _trueFalse(MyWord word) {
    final other = _others(word, 1);
    if (other == null) return null;
    final fits = dice.nextBool();
    return (
      words: [word],
      prompt: word.word,
      note: fits ? word.meaning : other.single.meaning,
      options: const ['true', 'false'],
      correctIndex: fits ? 0 : 1,
      answer: null,
      toMeaning: true,
    );
  }

  _Draft? _pairs(MyWord word, Set<MyWord> used) {
    final others = _others(word, 3, except: used);
    if (others == null) return null;
    final words = [word, ...others];
    final meanings = [0, 1, 2, 3]..shuffle(dice);
    return (
      words: words,
      prompt: words.map((item) => item.word).join('|'),
      note: null,
      options: [for (final index in meanings) words[index].meaning!],
      correctIndex: null,
      answer: [for (var i = 0; i < 4; i++) meanings.indexOf(i)].join(),
      toMeaning: true,
    );
  }

  _Draft? _scramble(MyWord word) {
    final spelling = spellingOf(word);
    if (spelling == null) return null;
    final letters = spelling.split('');
    do {
      letters.shuffle(dice);
    } while (letters.join() == spelling);
    return (
      words: [word],
      prompt: word.meaning!,
      note: null,
      options: letters,
      correctIndex: null,
      answer: spelling,
      toMeaning: false,
    );
  }

  _Draft? _missing(MyWord word) {
    final spelling = spellingOf(word);
    if (spelling == null) return null;
    // Inside the word: the last letter often only marks gender or number.
    final at = 1 + dice.nextInt(spelling.length - 2);
    final answer = spelling[at];
    final letters = {
      for (final other in _spellings) ...other.split(''),
      ...(word.language == 'ru'
              ? 'абвгдежзиклмнопрстуя'
              : 'abcdefghilmnoprstuvz')
          .split(''),
    }.toList()
      ..shuffle(dice);
    final options = [answer];
    for (final letter in letters) {
      if (options.length == 4) break;
      // Neither "é" next to "e" nor a letter that makes another own word.
      if (options.any((o) => foldSearchText(o) == foldSearchText(letter)) ||
          _spellings.contains(spelling.replaceRange(at, at + 1, letter))) {
        continue;
      }
      options.add(letter);
    }
    if (options.length < 4) return null;
    options.shuffle(dice);
    final shown = unorm.nfc(word.word.trim());
    final place = shown.length - spelling.length + at;
    return (
      words: [word],
      prompt: shown.characters.length == shown.length
          ? shown.replaceRange(place, place + 1, '_')
          : spelling.replaceRange(at, at + 1, '_'),
      note: word.meaning,
      options: options,
      correctIndex: options.indexOf(answer),
      answer: null,
      toMeaning: false,
    );
  }
}
