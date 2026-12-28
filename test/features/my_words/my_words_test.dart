import 'dart:math';

import 'package:capy_vocab/core/services/word_audio/word_audio_service.dart';
import 'package:capy_vocab/core/theme/app_theme.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/features/library/domain/repositories/library_repository.dart';
import 'package:capy_vocab/features/my_words/my_words.dart';
import 'package:capy_vocab/features/groups/domain/photo_homework.dart';
import 'package:capy_vocab/features/my_words/my_words_screen.dart';
import 'package:capy_vocab/features/my_words/topic_words.dart';
import 'package:capy_vocab/features/my_words/word_topics.dart';
import 'package:capy_vocab/features/my_words/word_game.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/my_words/word_game_screen.dart';
import 'package:capy_vocab/features/my_words/word_memory.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../shared/fake_learning_repository.dart';

const _userId = '00000000-0000-4000-8000-000000000001';

PhotoWord _row(
  String photo,
  String word,
  String? meaning, {
  String? corrected,
  String? correctedMeaning,
  String? phonetic,
  bool inLesson = true,
}) =>
    (
      photoNoteId: photo,
      wordRaw: word,
      exampleEn: null,
      phonetic: phonetic,
      meaningVi: meaning,
      partOfSpeech: 'noun',
      correctedWord: corrected,
      correctedPhonetic: null,
      correctedMeaningVi: correctedMeaning,
      inLesson: inLesson,
    );

MyWord _word(String word, String? meaning, [String language = 'en']) => MyWord(
      word: word,
      meaning: meaning,
      language: language,
      photoNoteIds: const ['p1'],
    );

final _english = [
  for (final (word, meaning) in const [
    ('chair', 'cái ghế'),
    ('table', 'cái bàn'),
    ('lamp', 'đèn'),
    ('window', 'cửa sổ'),
    ('flower', 'hoa'),
    ('computer', 'máy tính'),
    ('keyboard', 'bàn phím'),
    ('bottle', 'chai nước'),
    ('mirror', 'gương'),
    ('pillow', 'gối'),
    ('blanket', 'chăn'),
    ('book', 'quyển sách'),
  ])
    _word(word, meaning),
];

class _Audio extends Fake implements WordAudioService {
  final spoken = <String>[];

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async =>
      spoken.add('$languageCode $text');

  @override
  Future<void> stop() async {}
}

class _Profiles implements LanguageProfileRepository {
  @override
  Future<LanguageProfile?> load(String userId) async => null;
  @override
  Future<void> save(LanguageProfile profile) async {}
}

void main() {
  group('collecting', () {
    test('lists a word once, with the corrections and all its photos',
        () async {
      final words = await collectMyWords([
        _row('new', 'Chair', null),
        _row('new', 'tabel', 'bàn', corrected: 'table'),
        _row('old', 'chair ', 'cái ghế', phonetic: '/tʃeə/'),
        _row('old', 'lamp', 'đèn', correctedMeaning: 'đèn bàn'),
        _row('old', '  ', 'gì đó'),
      ], learning: 'en');
      expect([for (final word in words) word.word], ['Chair', 'table', 'lamp']);
      expect(words[0].meaning, 'cái ghế');
      expect(words[0].phonetic, '/tʃeə/');
      expect(words[0].photoNoteIds, ['new', 'old']);
      expect(words[2].meaning, 'đèn bàn');
    });

    test('keeps the same spelling of two languages apart', () async {
      final words = await collectMyWords([
        _row('a', 'der Hund', 'con chó'),
        _row('a', 'die Hand', 'bàn tay'),
        _row('b', 'the hand', 'bàn tay'),
        _row('b', 'a dog', 'con chó'),
        _row('b', 'the cat', 'con mèo'),
      ], learning: 'en');
      expect(myWordLanguages(words), ['en', 'de']);
      expect(practiceLanguage(words, learning: 'de'), 'de');
      expect(practiceLanguage(words, learning: 'fr'), 'en');
      expect(practiceLanguage(const []), isNull);
    });

    test('finds words and meanings without accents, and sorts past the article',
        () {
      final words = [
        _word('der Stuhl', 'cái ghế', 'de'),
        _word('die Ähre', 'bông lúa', 'de'),
        _word('chair', 'cái ghế'),
      ];
      expect(findMyWords(words, search: 'cai ghe'), [words[0], words[2]]);
      expect(findMyWords(words, search: 'STUHL'), [words[0]]);
      expect(findMyWords(words, language: 'en'), [words[2]]);
      expect(findMyWords(words, language: 'de', alphabetical: true),
          [words[1], words[0]]);
      expect(findMyWords(words, search: 'xyz'), isEmpty);
    });
  });

  group('topics', () {
    test('are those of photo homework, and every listed thing has some', () {
      expect(topicWords.keys, photoTopics.where((topic) => topic != 'free'));
      for (final MapEntry(key: topic, value: words) in topicWords.entries) {
        for (final thing in words.split(',')) {
          final [name, meaning] = thing.split('=');
          expect(listedWordTopics(name, 'en', meaning), contains(topic),
              reason: thing);
        }
      }
    });

    test('come from the lists for photos whose scan did not tell', () {
      expect(listedWordTopics('Chairs', 'en', 'những cái ghế'),
          containsAll(['living', 'kitchen']));
      expect(listedWordTopics('the wooden chair', 'en', 'ghế gỗ'),
          contains('living'));
      // The same name, told apart by the meaning.
      expect(listedWordTopics('nut', 'en', 'đai ốc'), {'tools'});
      expect(listedWordTopics('sink', 'en', 'bồn rửa mặt'), {'bathroom'});
      // Other languages go by the meaning.
      expect(
          listedWordTopics('der Stuhl', 'de', 'cái ghế'), contains('living'));
      expect(listedWordTopics('die Freiheit', 'de', 'tự do'), isEmpty);
      expect(listedWordTopics('', 'en', null), isEmpty);
    });

    test('of the scan win, but not for a corrected or unknown one', () async {
      final words = await collectMyWords(
        [
          _row('a', 'mouse', 'con chuột'),
          _row('a', 'bowl', 'cái bát',
              corrected: 'cat', correctedMeaning: 'con mèo'),
          _row('a', 'chair', 'cái ghế'),
          _row('b', 'broth', 'nước dùng'),
          _row('b', 'zeal', 'lòng nhiệt thành'),
          _row('b', 'Mouse', 'con chuột'),
        ],
        learning: 'en',
        scanned: {
          'a': {'mouse': 'animals', 'bowl': 'kitchen', 'chair': 'newer-topic'},
          'b': {'broth': 'food'},
        },
      );
      final topics = {for (final word in words) word.word: word.topics};
      expect(topics['mouse'], {'animals'});
      expect(topics['cat'], {'animals'});
      expect(topics['chair'], contains('living'));
      expect(topics['broth'], {'food'});
      expect(topics['zeal'], isEmpty);

      final counts = myWordTopics(words);
      expect(counts['animals'], 2);
      expect(counts['food'], 1);
      expect(counts.keys.last, otherWordTopic);
      expect(counts.containsKey('sport'), isFalse);
      expect(
        [for (final word in findMyWords(words, topic: 'animals')) word.word],
        ['mouse', 'cat'],
      );
      expect(findMyWords(words, topic: otherWordTopic).single.word, 'zeal');
    });
  });

  group('questions', () {
    test('every question of every game has exactly one right answer', () {
      final meanings = {for (final word in _english) word.word: word.meaning};
      for (final game in ArenaGame.playable) {
        for (var seed = 0; seed < 60; seed++) {
          final round = buildWordRound(game, _english, random: Random(seed));
          expect(round, hasLength(game == ArenaGame.pairs ? 3 : 10));
          final asked = <MyWord>{};
          for (final question in round) {
            for (final word in question.words) {
              expect(asked.add(word), isTrue, reason: 'asked twice');
            }
            final turn = question.turn;
            final word = question.words.first;
            if (game != ArenaGame.scramble) {
              expect(turn.options.toSet(), hasLength(turn.options.length));
            }
            switch (game) {
              case ArenaGame.quiz || ArenaGame.listen:
                expect(turn.options, hasLength(4));
                final right = turn.options[question.correctIndex!];
                expect(right, turn.toMeaning ? word.meaning : word.word);
                expect(turn.prompt, turn.toMeaning ? word.word : word.meaning);
                expect(question.grade(choice: question.correctIndex).isCorrect,
                    isTrue);
                expect(
                    question
                        .missed(choice: (question.correctIndex! + 1) % 4)
                        .single,
                    word);
              case ArenaGame.truefalse:
                expect(turn.note == meanings[turn.prompt],
                    question.correctIndex == 0);
              case ArenaGame.pairs:
                for (final (index, item) in turn.words.indexed) {
                  expect(turn.options[int.parse(question.answer![index])],
                      meanings[item]);
                }
              case ArenaGame.scramble:
                expect(turn.options.join(), isNot(word.word));
                expect([...turn.options]..sort(), word.word.split('')..sort());
                expect(question.grade(text: word.word).isCorrect, isTrue);
              case ArenaGame.missing:
                expect(turn.options, hasLength(4));
                String fill(int index) =>
                    turn.prompt.replaceFirst('_', turn.options[index]);
                expect(fill(question.correctIndex!), word.word);
                for (var index = 0; index < 4; index++) {
                  if (index != question.correctIndex) {
                    expect(meanings.containsKey(fill(index)), isFalse);
                  }
                }
              case ArenaGame.chain:
                fail('not played');
            }
          }
        }
      }
    });

    test('meanings that both fit are never offered together', () {
      final words = [
        _word('cup', 'cái cốc'),
        _word('mug', 'cốc'),
        _word('pen', 'bút'),
        _word('dog', 'chó'),
      ];
      expect(canPlayWordGame(ArenaGame.quiz, words), isFalse);
      words.add(_word('cat', 'mèo'));
      for (var seed = 0; seed < 40; seed++) {
        for (final question
            in buildWordRound(ArenaGame.listen, words, random: Random(seed))) {
          expect(question.turn.options.toSet().containsAll(['cái cốc', 'cốc']),
              isFalse);
        }
      }
    });

    test('spells without the article and shows the word as it is written', () {
      final chair = _word('der Stuhl', 'ghế', 'de');
      final spelled = buildWordRound(ArenaGame.scramble, [chair]).single;
      expect(spelled.answer, 'stuhl');
      final gap = buildWordRound(ArenaGame.missing, [chair]).single;
      expect(gap.turn.prompt, startsWith('der S'));
      expect(gap.turn.prompt, contains('_'));
      expect(spellingOf(_word("l'arbre", 'cây', 'fr')), 'arbre');
      expect(spellingOf(_word('ride a bike', 'đạp xe')), isNull);
      expect(spellingOf(_word('椅子', 'ghế', 'zh')), isNull);
      expect(spellingOf(_word('an ox', 'bò')), isNull);
    });

    test('asks missed words first', () {
      final missed = [_english[7], _english[10]];
      for (var seed = 0; seed < 20; seed++) {
        final round = buildWordRound(ArenaGame.quiz, _english,
            first: missed, random: Random(seed));
        expect({round[0].words.single, round[1].words.single}, {...missed});
      }
    });

    test('needs enough words with a meaning', () {
      final bare = [for (final word in _english) _word(word.word, null)];
      for (final game in ArenaGame.playable) {
        expect(canPlayWordGame(game, bare), isFalse);
        expect(canPlayWordGame(game, const []), isFalse);
      }
      final two = _english.take(2).toList();
      expect([
        for (final game in ArenaGame.playable)
          if (canPlayWordGame(game, two)) game
      ], [
        ArenaGame.truefalse,
        ArenaGame.scramble,
        ArenaGame.missing
      ]);
    });

    test('a wrong pair names only the words that were mixed up', () {
      final question =
          buildWordRound(ArenaGame.pairs, _english, random: Random(1)).first;
      final answer = question.answer!;
      final swapped = answer[1] + answer[0] + answer.substring(2);
      expect(question.missed(text: swapped), question.words.take(2));
    });

    test('thousands of words are ready at once', () {
      final many = [
        for (var i = 0; i < 4000; i++) _word('word$i', 'nghĩa số $i'),
      ];
      final clock = Stopwatch()..start();
      for (final game in ArenaGame.playable) {
        canPlayWordGame(game, many);
        buildWordRound(game, many);
      }
      expect(clock.elapsedMilliseconds, lessThan(1500));
    });
  });

  group('screens', () {
    late _Audio audio;
    late FakeLearningRepository memory;
    setUp(() {
      audio = _Audio();
      memory = FakeLearningRepository();
    });

    Future<GoRouter> open(
      WidgetTester tester,
      String location, {
      List<MyWord>? words,
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = GoRouter(initialLocation: location, routes: [
        GoRoute(
          path: '/storage/words',
          builder: (_, __) => const MyWordsScreen(),
        ),
        GoRoute(
          path: '/storage/:id',
          builder: (_, state) => Text('PHOTO ${state.pathParameters['id']}'),
        ),
        GoRoute(path: '/scan', builder: (_, __) => const Text('SCAN')),
        GoRoute(
          path: '/flashcards',
          builder: (_, state) => Text('CARDS ${state.uri.query}'),
        ),
        GoRoute(
          path: '/word-game/:game',
          builder: (_, state) => WordGameScreen(
            game: ArenaGame.values.byName(state.pathParameters['game']!),
            language: state.uri.queryParameters['lang'],
          ),
        ),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          myWordsProvider.overrideWith((_) async => words ?? _english),
          currentLibraryUserIdProvider.overrideWithValue(_userId),
          learningRepositoryProvider.overrideWith((_) async => memory),
          wordAudioProvider.overrideWithValue(audio),
          currentLanguageProfileUserIdProvider.overrideWithValue(null),
          languageProfileRepositoryProvider.overrideWithValue(_Profiles()),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      return router;
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    for (final (size, scale) in const [
      (Size(320, 640), 1.0),
      (Size(360, 800), 2.0),
      (Size(1200, 900), 1.0),
    ]) {
      testWidgets('the list and the games fit $size at $scale', (tester) async {
        await open(tester, '/storage/words',
            size: size,
            textScale: scale,
            words: [
              ..._english,
              _word('das Schmetterlingsnetz', 'vợt bắt bướm', 'de'),
            ]);
        expect(find.byKey(const Key('my-words-count')), findsOneWidget);
        await tap(tester, 'my-words-play');
        expect(tester.takeException(), isNull);
        await tap(tester, 'my-words-game-quiz');
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('arena-option-3')), findsOneWidget);
      });
    }

    testWidgets('searches, filters by language and opens the photo',
        (tester) async {
      await open(tester, '/storage/words', words: [
        ..._english.take(3),
        _word('der Hund', 'con chó', 'de'),
      ]);
      expect(find.text('4 từ'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('my-words-search')), 'cho');
      await tester.pumpAndSettle();
      expect(find.textContaining('der Hund'), findsOneWidget);
      expect(find.textContaining('chair'), findsNothing);
      await tester.enterText(find.byKey(const Key('my-words-search')), 'qqq');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('my-words-nothing')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('my-words-search')), '');
      await tester.pumpAndSettle();

      await tap(tester, 'my-words-language');
      await tester.tap(find.text('Tiếng Đức').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('chair'), findsNothing);
      await tester.tap(find.byTooltip('Nghe từ der Hund'));
      await tester.pumpAndSettle();
      expect(audio.spoken, ['de der Hund']);

      // Only the games one word is enough for.
      await tap(tester, 'my-words-play');
      expect(find.byKey(const Key('my-words-more-needed')), findsOneWidget);
      await tap(tester, 'my-words-game-quiz');
      expect(find.byKey(const Key('my-words-game-quiz')), findsOneWidget);
      await tap(tester, 'my-words-flashcards');
      expect(find.text('CARDS mine=de'), findsOneWidget);
    });

    testWidgets('shows the words of one topic', (tester) async {
      MyWord word(String word, String meaning, Set<String> topics,
              [String language = 'en']) =>
          MyWord(
            word: word,
            meaning: meaning,
            language: language,
            topics: topics,
            photoNoteIds: const ['p1'],
          );
      await open(tester, '/storage/words', words: [
        word('beef', 'thịt bò', {'food'}),
        word('lime', 'chanh', {'food', 'fruit'}),
        word('zeal', 'nhiệt thành', {}),
        word('der Hund', 'con chó', {'animals'}, 'de'),
      ]);
      await tap(tester, 'my-words-topic');
      expect(find.byKey(const Key('my-words-topic-sport')), findsNothing);
      expect(find.byKey(const Key('my-words-topic-other')), findsOneWidget);
      await tap(tester, 'my-words-topic-food');
      expect(find.textContaining('beef'), findsOneWidget);
      expect(find.textContaining('lime'), findsOneWidget);
      expect(find.textContaining('zeal'), findsNothing);

      // A language without this topic shows all of its words.
      await tap(tester, 'my-words-language');
      await tester.tap(find.text('Tiếng Đức').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('der Hund'), findsOneWidget);
      expect(find.textContaining('beef'), findsNothing);
    });

    testWidgets('a tap on a word opens its newest photo', (tester) async {
      await open(tester, '/storage/words', words: [_english.first]);
      await tester.tap(find.text('cái ghế'));
      await tester.pumpAndSettle();
      expect(find.text('PHOTO p1'), findsOneWidget);
    });

    testWidgets('an empty album offers the camera', (tester) async {
      await open(tester, '/storage/words', words: const []);
      await tap(tester, 'my-words-scan');
      expect(find.text('SCAN'), findsOneWidget);
    });

    testWidgets('a round: right goes on by itself, wrong waits, then results',
        (tester) async {
      await open(tester, '/word-game/quiz?lang=en',
          words: _english.take(4).toList());
      MyWord asked() {
        final prompt =
            tester.widget<Text>(find.byKey(const Key('arena-prompt'))).data;
        return _english.firstWhere(
            (word) => word.word == prompt || word.meaning == prompt);
      }

      Finder option(MyWord word) => find.descendant(
            of: find.byWidgetPredicate(
                (widget) => widget.key.toString().contains('arena-option-')),
            matching: find.byWidgetPredicate((widget) =>
                widget is Text &&
                (widget.data == word.word || widget.data == word.meaning)),
          );

      expect(find.text('1/4'), findsOneWidget);
      await tester.tap(option(asked()));
      await tester.pump();
      expect(find.text('Chính xác!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(find.text('2/4'), findsOneWidget);

      final missed = asked();
      await tester
          .tap(option(_english.take(4).firstWhere((word) => word != missed)));
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('Chưa đúng'), findsOneWidget);
      expect(find.text('${missed.word} = ${missed.meaning}'), findsOneWidget);
      expect(find.text('2/4'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('3/4'), findsOneWidget);

      for (var left = 0; left < 2; left++) {
        await tester.tap(option(asked()));
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pumpAndSettle();
      }
      expect(find.text('Bạn đúng 3 trên 4 câu.'), findsOneWidget);
      expect(memory.steps, {
        for (final word in _english.take(4)) word.word: word == missed ? 0 : 1,
      });
      expect(find.byTooltip('Nghe từ ${missed.word}'), findsOneWidget);

      await tap(tester, 'word-game-again');
      expect(find.text('1/4'), findsOneWidget);
      expect(asked(), missed);
    });

    testWidgets('words to practise today open as flashcards', (tester) async {
      await open(tester, '/storage/words', words: _english.take(3).toList());
      expect(find.text('Ôn hôm nay · 3 từ'), findsOneWidget);
      await tap(tester, 'my-words-today');
      expect(find.text('CARDS today'), findsOneWidget);
    });

    testWidgets('listening reads the word and hides it', (tester) async {
      await open(tester, '/word-game/listen?lang=en');
      expect(audio.spoken, hasLength(1));
      expect(find.byKey(const Key('arena-prompt')), findsNothing);
    });

    testWidgets('leaving while a right answer is shown is fine',
        (tester) async {
      final router = await open(tester, '/storage/words');
      router.push('/word-game/truefalse?lang=en');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tap(tester, 'word-game-back');
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('my-words-list')), findsOneWidget);
    });

    testWidgets('too few words: says so and offers the camera', (tester) async {
      await open(tester, '/word-game/pairs', words: _english.take(3).toList());
      await tap(tester, 'word-game-action');
      expect(find.text('SCAN'), findsOneWidget);
    });
  });
}
