import 'dart:async';
import 'dart:ui' as ui;

import 'package:capy_vocab/core/services/word_audio/word_audio_service.dart';
import 'package:capy_vocab/features/flashcards/flashcard.dart';
import 'package:capy_vocab/features/flashcards/flashcard_card.dart';
import 'package:capy_vocab/features/flashcards/flashcard_provider.dart';
import 'package:capy_vocab/features/flashcards/flashcards_screen.dart';
import 'package:capy_vocab/features/language_profile/data/language_profile_repository.dart';
import 'package:capy_vocab/features/language_profile/domain/entities/language_profile.dart';
import 'package:capy_vocab/features/language_profile/presentation/language_profile_provider.dart';
import 'package:capy_vocab/features/library/domain/library_domain.dart';
import 'package:capy_vocab/features/library/presentation/providers/library_provider.dart';
import 'package:capy_vocab/features/my_words/word_memory.dart';
import 'package:capy_vocab/features/solo_arena/domain/arena_models.dart';
import 'package:capy_vocab/features/word_card/word_card_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/fake_learning_repository.dart';

String _id(int number) =>
    '00000000-0000-4000-8000-${number.toString().padLeft(12, '0')}';
final _userId = _id(1);
final _time = DateTime.utc(2026, 12, 25);

Map<String, Object?> _exampleJson({
  String text = 'He looks after this dog.',
  String before = 'He looks after this ',
  String word = 'dog',
}) =>
    {
      'id': 77,
      'text': text,
      'author': 'CK',
      'before': before,
      'word': word,
      'translation': {
        'id': 88,
        'text': 'Anh ấy chăm con chó này.',
        'author': 'trang',
        'language': 'vi',
      },
    };

PhotoNoteSnapshot _photo(int number, List<String> words, {String? corrected}) {
  final note = _id(number * 100);
  final media = _id(number * 100 + 1);
  final scan = _id(number * 100 + 2);
  return PhotoNoteSnapshot(
    photoNote: PhotoNote(
      id: note,
      userId: _userId,
      mediaAssetId: media,
      primaryScanRunId: scan,
      title: 'Ảnh',
      templateId: 'default',
      createdAt: _time,
      updatedAt: _time,
      syncStatus: SyncStatus.localOnly,
    ),
    mediaAsset: MediaAsset(
      id: media,
      userId: _userId,
      contentHashSha256: 'a' * 64,
      displayRelativePath: 'photos/$number.jpg',
      mimeType: 'image/jpeg',
      width: 100,
      height: 80,
      orientation: 0,
      byteSizeDisplay: 10,
      preprocessingVersion: '1',
      captureSource: CaptureSource.camera,
      createdAt: _time,
      syncStatus: SyncStatus.localOnly,
    ),
    primaryScanRun: ScanRun(
      id: scan,
      userId: _userId,
      mediaAssetId: media,
      requestId: 'request',
      provider: 'test',
      modelName: 'test',
      promptVersion: '1',
      responseSchemaVersion: '1',
      preprocessingVersion: '1',
      status: ScanRunStatus.pending,
      startedAt: _time,
    ),
    detections: [
      for (final (index, word) in words.indexed)
        VocabDetection(
          id: _id(number * 100 + 10 + index),
          scanRunId: scan,
          wordRaw: word,
          wordNormalized: word.toLowerCase(),
          meaningVi: 'nghĩa $word',
          displayOrder: index,
          createdAt: _time,
        ),
    ],
    annotations: [
      if (corrected != null)
        VocabAnnotation(
          id: _id(number * 100 + 50),
          userId: _userId,
          detectionId: _id(number * 100 + 10),
          source: AnnotationSource.userCorrected,
          qualityStatus: AnnotationQualityStatus.corrected,
          correctedWord: corrected,
          revision: 1,
          createdAt: _time,
          updatedAt: _time,
        ),
    ],
  );
}

class _Library implements LibraryRepository {
  _Library(this.photos);
  final List<PhotoNoteSnapshot> photos;
  final asked = <(String, String)>[];

  @override
  Stream<List<PhotoNote>> watchPhotoNotes(PhotoNoteQuery query) =>
      Stream.value([
        for (final photo in photos)
          if (photo.photoNote.userId == query.userId) photo.photoNote,
      ]);

  @override
  Future<List<PhotoWord>> getPhotoWords({required String userId}) async => [
        for (final photo in photos)
          if (photo.photoNote.userId == userId)
            for (final word in photo.detections)
              (
                photoNoteId: photo.photoNote.id,
                wordRaw: word.wordRaw,
                exampleEn: word.exampleEn,
                phonetic: word.phonetic,
                meaningVi: word.meaningVi,
                partOfSpeech: word.partOfSpeech,
                correctedWord: photo.annotationsByDetectionId[word.id]
                    ?.lastOrNull?.correctedWord,
                correctedPhonetic: null,
                correctedMeaningVi: null,
                inLesson: word.boundingBox != null,
              ),
      ];

  @override
  Future<Map<String, Map<String, String>>> getScannedTopics({
    required String userId,
  }) async =>
      const {};

  @override
  Future<PhotoNoteSnapshot?> getPhotoNoteSnapshot({
    required String userId,
    required String photoNoteId,
  }) async {
    asked.add((userId, photoNoteId));
    return photos
        .where((photo) =>
            photo.photoNote.id == photoNoteId &&
            photo.photoNote.userId == userId)
        .firstOrNull;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Gateway implements FlashcardGateway {
  Object? error;
  final asked = <String>[];
  Completer<void>? gate;

  @override
  Future<List<Flashcard>> dictionaryCards(
      String language, ArenaLevel level) async {
    asked.add('$language ${level.name}');
    if (error != null) throw error!;
    return [
      for (final word in ['dog', 'cat'])
        Flashcard.fromDictionary({
          'id': 1,
          'word': word,
          'reading': null,
          if (word == 'dog') 'plural': 'dogs',
          'meaning': 'nghĩa $word',
          'pos': 'noun',
          'examples': [if (word == 'dog') _exampleJson()],
        }, language),
    ];
  }

  @override
  Future<Map<String, WordInfo>> wordInfo(
      String language, List<String> words) async {
    asked.add('$language ${words.join('+')}');
    await gate?.future;
    if (error != null) throw error!;
    return {
      if (words.contains('dog'))
        'dog': WordInfo.fromJson({
          'reading': null,
          'meaning': 'con chó',
          'pos': 'noun',
          'examples': [_exampleJson()],
        }),
    };
  }

  /// What the server answers when a review was done.
  bool counts = true;

  @override
  Future<List<Flashcard>> reviewCards(String taskId) =>
      dictionaryCards('review', ArenaLevel.easy);

  @override
  Future<bool> finishReview(String taskId) async {
    asked.add('done $taskId');
    if (error != null) throw error!;
    return counts;
  }
}

class _Audio implements WordAudioService {
  final spoken = <String>[];
  Object? error;

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    spoken.add('$languageCode $text');
    if (error != null) throw error!;
  }

  @override
  Future<void> stop() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profiles implements LanguageProfileRepository {
  _Profiles(this.learning);
  final String learning;

  @override
  Future<LanguageProfile?> load(String userId) async => LanguageProfile(
        userId: userId,
        nativeLanguageCode: 'vi',
        learningLanguageCode: learning,
        proficiencyLevel: 'intermediate',
      );

  @override
  Future<void> save(LanguageProfile profile) async {}
}

class _World {
  _World({List<PhotoNoteSnapshot> photos = const [], this.learning = 'en'})
      : library = _Library(photos);
  final _Library library;
  final String learning;
  final gateway = _Gateway();
  final audio = _Audio();

  List<Override> get overrides => [
        currentLibraryUserIdProvider.overrideWithValue(_userId),
        currentLanguageProfileUserIdProvider.overrideWithValue(_userId),
        languageProfileRepositoryProvider
            .overrideWithValue(_Profiles(learning)),
        libraryRepositoryProvider.overrideWith((_) async => library),
        flashcardGatewayProvider.overrideWithValue(gateway),
        wordAudioProvider.overrideWithValue(audio),
        cardPhotoProvider.overrideWith((_, __) async => null),
        learningRepositoryProvider.overrideWith((_) async => memory),
      ];
  final memory = FakeLearningRepository();

  ProviderContainer container() {
    final container = ProviderContainer(overrides: overrides);
    addTearDown(container.dispose);
    return container;
  }

  Future<void> open(
    WidgetTester tester, {
    String? photo,
    String? review,
    bool today = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (_, __) => const Text('HOME')),
        GoRoute(path: '/scan', builder: (_, __) => const Text('SCAN')),
        GoRoute(
          path: '/flashcards',
          builder: (_, state) => FlashcardsScreen(
            photoNoteId: state.uri.queryParameters['photo'],
            reviewTaskId: state.uri.queryParameters['review'],
            today: state.uri.queryParameters.containsKey('today'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(routerConfig: router),
    ));
    unawaited(
      router.push(switch ((photo, review)) {
        (final photo?, _) => '/flashcards?photo=$photo',
        (_, final review?) => '/flashcards?review=$review',
        _ => today ? '/flashcards?today' : '/flashcards',
      }),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pump();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// The word of the card on the screen.
String _word(WidgetTester tester) =>
    tester.widget<FlashcardFace>(find.byType(FlashcardFace)).card.word;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('bài ôn của lớp', () {
    Future<void> finish(WidgetTester tester) async {
      for (var card = 0; card < 2; card++) {
        await _tap(tester, 'flashcards-flip');
        await _tap(tester, 'flashcards-known');
      }
    }

    testWidgets('mở thẳng bộ thẻ, xong thì báo cho lớp', (tester) async {
      final world = _World();
      await world.open(tester, review: _id(9));
      expect(find.byKey(const Key('flashcards-dictionary')), findsNothing);
      expect(world.gateway.asked, ['review easy']);
      await finish(tester);
      expect(world.gateway.asked.last, 'done ${_id(9)}');
      expect(find.text('Lớp đã ghi nhận bài ôn của bạn.'), findsOneWidget);
      await _tap(tester, 'flashcards-other');
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('mất mạng lúc xong thì báo lại được', (tester) async {
      final world = _World();
      await world.open(tester, review: _id(9));
      world.gateway.error = Exception('offline');
      await finish(tester);
      expect(find.textContaining('ghi nhận'), findsNothing);
      world.gateway.error = null;
      await _tap(tester, 'flashcards-review-retry');
      expect(find.text('Lớp đã ghi nhận bài ôn của bạn.'), findsOneWidget);
    });

    testWidgets('hết hạn thì nói rõ', (tester) async {
      final world = _World()..gateway.counts = false;
      await world.open(tester, review: _id(9));
      await finish(tester);
      expect(
          find.text('Bài ôn đã hết hạn nên không tính nữa.'), findsOneWidget);
    });

    testWidgets('địa chỉ sai không hỏi máy chủ', (tester) async {
      final world = _World();
      await world.open(tester, review: 'abc');
      expect(find.text('Không tìm thấy bài ôn này.'), findsOneWidget);
      expect(world.gateway.asked, isEmpty);
    });

    testWidgets('bộ thẻ thường không báo cho lớp nào', (tester) async {
      final world = _World();
      await world.open(tester);
      await _tap(tester, 'flashcards-dictionary');
      await finish(tester);
      expect(world.gateway.asked.where((call) => call.startsWith('done')),
          isEmpty);
      expect(find.byKey(const Key('flashcards-review-report')), findsNothing);
    });
  });

  group('một lượt học', () {
    List<Flashcard> cards(int count) => [
          for (var i = 0; i < count; i++) Flashcard(word: '$i', language: 'en'),
        ];

    test('thẻ chưa nhớ quay lại sau ba thẻ khác cho tới khi nhớ', () {
      var round = FlashcardRound(cards(6)).answer(known: false);
      final order = <String>[];
      while (!round.isFinished) {
        order.add(round.current.word);
        round = round.answer(known: true);
      }
      expect(order, ['1', '2', '3', '0', '4', '5']);
      expect(round.remembered, 6);
      expect(round.missed.map((card) => card.word), ['0']);
    });

    test('thẻ cuối cùng cũng quay lại, mỗi lần là một lượt mới', () {
      final first = FlashcardRound(cards(1));
      final again = first.answer(known: false).answer(known: false);
      expect(again.isFinished, isFalse);
      expect(again.turn, isNot(first.turn));
      expect(again.missed, hasLength(1));
      expect(again.answer(known: true).isFinished, isTrue);
    });
  });

  group('dữ liệu', () {
    test('câu ví dụ tách đúng chỗ của từ', () {
      final example = FlashcardExample.fromJson(_exampleJson(
        text: '彼女は女だ。',
        before: '彼女は',
        word: '女',
      ));
      expect(example.after, 'だ。');
      expect(example.translation!.author, 'trang');
      expect(
        () => FlashcardExample.fromJson(_exampleJson(before: 'She ')),
        throwsFormatException,
      );
    });

    test('từ của ảnh dùng chữ đã sửa và không lặp', () {
      final cards = photoFlashcards(
        _photo(1, ['der Hund', 'die Katze', 'Die Katze'], corrected: 'das Reh'),
        learning: 'de',
      );
      expect(cards.map((card) => card.word), ['das Reh', 'die Katze']);
      expect(cards.map((card) => card.language), everyElement('de'));
      expect(cards.first.photoNoteId, _id(100));
    });

    test('hỏi mỗi ngôn ngữ một lần, bỏ ngôn ngữ không có trong kho', () {
      const cards = [
        Flashcard(word: 'dog', language: 'en'),
        Flashcard(word: 'แมว', language: 'th'),
        Flashcard(word: '猫', language: 'ja'),
        Flashcard(word: 'cat', language: 'en'),
        Flashcard(word: 'known', language: 'en', info: WordInfo()),
      ];
      expect(wordQueries(cards), [
        (language: 'en', words: 'dog\ncat'),
        (language: 'ja', words: '猫'),
      ]);
    });

    test('ảnh chỉ được đọc qua kho của chủ ảnh, mã lạ bị bỏ qua', () async {
      final world = _World(photos: [
        _photo(1, ['dog']),
      ]);
      final container = world.container();
      Future<List<Flashcard>?> deck(String id) =>
          container.read(flashcardDeckProvider(PhotoFlashcards(id)).future);
      for (final id in ['', '../1', "' OR 1=1 --", '${_id(100)}\n']) {
        expect(await deck(id), isNull, reason: id);
      }
      expect(world.library.asked, isEmpty);
      expect(await deck(_id(999)), isNull);
      expect(await deck(_id(100)), hasLength(1));
      expect(world.library.asked.map((ask) => ask.$1), everyElement(_userId));
    });

    test('từ của tôi: tối đa mười từ khác nhau', () async {
      final world = _World(photos: [
        for (var i = 1; i <= 9; i++) _photo(i, ['dog', 'word $i', 'thing $i']),
      ]);
      final deck = await world
          .container()
          .read(flashcardDeckProvider(const MyFlashcards()).future);
      expect(deck, hasLength(flashcardsPerRound));
      expect(deck!.map((card) => card.word).toSet(), hasLength(10));
    });

    test('từ của tôi: từ đến hạn được chọn trước, từ đang nghỉ sau cùng',
        () async {
      final world = _World(photos: [
        for (var i = 1; i <= 15; i++) _photo(i, ['word $i']),
      ]);
      final container = world.container();
      final record = container.read(wordMemoryRecorderProvider);
      await record({'word 14': false, 'word 15': false});
      await record({for (var i = 1; i <= 5; i++) 'word $i': true});
      final deck = await container
          .read(flashcardDeckProvider(const MyFlashcards()).future);
      expect(deck!.map((card) => card.word).toSet(),
          {for (var i = 6; i <= 15; i++) 'word $i'});
    });

    test('từ của tôi theo một ngôn ngữ: chỉ đọc ảnh của các từ đã chọn',
        () async {
      final world = _World(photos: [
        _photo(1, ['der Hund', 'die Katze', 'das Haus']),
        for (var i = 2; i <= 30; i++) _photo(i, ['the thing $i']),
      ]);
      Future<List<Flashcard>?> deck(String language) => world
          .container()
          .read(flashcardDeckProvider(MyFlashcards(language)).future);
      expect((await deck('de'))!.map((card) => card.word).toSet(),
          {'der Hund', 'die Katze', 'das Haus'});
      world.library.asked.clear();
      expect(await deck('en'), hasLength(flashcardsPerRound));
      expect(world.library.asked, hasLength(flashcardsPerRound));
      expect(await deck('fr'), isEmpty);
    });
  });

  testWidgets('mặt sau hiện số nhiều, trừ tiếng Anh', (tester) async {
    Future<void> show(Flashcard card, WordInfo info) => tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  height: 600,
                  child: FlashcardFace(
                    card: card,
                    info: info,
                    flipped: true,
                    onFlip: () {},
                  ),
                ),
              ),
            ),
          ),
        );
    // From the word bank, then from the photo itself.
    await show(const Flashcard(word: 'der Hund', language: 'de'),
        const WordInfo(plural: 'die Hunde'));
    expect(find.text('Số nhiều: die Hunde'), findsOneWidget);
    await show(
        const Flashcard(
            word: 'la silla', language: 'es', phonetic: '/x/ · Pl. sillas'),
        const WordInfo());
    expect(find.text('Số nhiều: sillas'), findsOneWidget);

    await show(const Flashcard(word: 'dog', language: 'en'),
        const WordInfo(plural: 'dogs'));
    expect(find.textContaining('Số nhiều'), findsNothing);
    await show(
        const Flashcard(
            word: 'chair', language: 'en', phonetic: '/x/ · Pl. chairs'),
        const WordInfo());
    expect(find.text('/x/'), findsOneWidget);
    expect(find.textContaining('Số nhiều'), findsNothing);
  });

  testWidgets('kho từ điển: chọn mức, lật, trả lời, ôn lại từ chưa nhớ',
      (tester) async {
    final world = _World();
    await world.open(tester);
    await _tap(tester, 'flashcards-level-hard');
    await _tap(tester, 'flashcards-dictionary');
    expect(world.gateway.asked, ['en hard']);
    expect(world.audio.spoken, ['en dog']);
    expect(find.byKey(const Key('flashcard-front')), findsOneWidget);
    expect(find.byKey(const Key('flashcards-known')), findsNothing);

    await tester.tap(find.text('dog'));
    await tester.pumpAndSettle();
    expect(find.text('nghĩa dog'), findsOneWidget);
    // English shows no plural, though the word bank knows it.
    expect(find.textContaining('Số nhiều'), findsNothing);
    expect(find.text('Danh từ'), findsOneWidget);
    expect(find.text('Anh ấy chăm con chó này.'), findsOneWidget);
    expect(find.text('#77 CK · #88 trang'), findsOneWidget);
    expect(find.textContaining('CC BY 2.0 FR'), findsOneWidget);
    final sentence = tester
        .widgetList<RichText>(find.byType(RichText))
        .firstWhere(
            (text) => text.text.toPlainText() == 'He looks after this dog.');
    final marked = <String>[];
    sentence.text.visitChildren((span) {
      if (span is TextSpan && span.style?.backgroundColor != null) {
        marked.add(span.text!);
      }
      return true;
    });
    expect(marked, ['dog']);

    await _tap(tester, 'flashcards-missed');
    expect(_word(tester), 'cat');
    expect(find.byKey(const Key('flashcard-front')), findsOneWidget);
    await _tap(tester, 'flashcards-flip');
    expect(find.text('Ví dụ'), findsNothing);
    expect(find.textContaining('Số nhiều'), findsNothing);
    await _tap(tester, 'flashcards-known');
    expect(find.text('1/2'), findsOneWidget);
    expect(_word(tester), 'dog');
    await _tap(tester, 'flashcards-flip');
    await _tap(tester, 'flashcards-known');
    expect(find.text('Bạn nhớ ngay 1 trên 2 từ.'), findsOneWidget);

    await _tap(tester, 'flashcards-repeat-missed');
    expect(find.text('0/1'), findsOneWidget);
    await _tap(tester, 'flashcards-flip');
    await _tap(tester, 'flashcards-known');
    expect(find.text('Bạn nhớ hết cả 1 từ!'), findsOneWidget);
    await _tap(tester, 'flashcards-again');
    expect(world.gateway.asked, ['en hard', 'en hard']);
    expect(find.text('0/2'), findsOneWidget);
  });

  testWidgets('bàn phím: cách lật, mũi tên trả lời và nghe', (tester) async {
    final world = _World();
    await world.open(tester, size: const Size(1280, 800));
    await _tap(tester, 'flashcards-dictionary');
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.arrowRight);
    expect(find.text('0/2'), findsOneWidget, reason: 'chưa xem nghĩa');
    await press(LogicalKeyboardKey.arrowUp);
    expect(world.audio.spoken, ['en dog', 'en dog']);
    await press(LogicalKeyboardKey.space);
    expect(find.byKey(const Key('flashcard-back')), findsOneWidget);
    await press(LogicalKeyboardKey.arrowRight);
    expect(find.text('1/2'), findsOneWidget);
    await press(LogicalKeyboardKey.space);
    await press(LogicalKeyboardKey.arrowLeft);
    expect(_word(tester), 'cat');
    expect(find.text('1/2'), findsOneWidget);
    await press(LogicalKeyboardKey.space);
    await press(LogicalKeyboardKey.arrowRight);
    expect(find.byKey(const Key('flashcards-result')), findsOneWidget);
  });

  testWidgets('ôn hôm nay: từ chưa nhớ đến lại, ôn xong thì báo xong',
      (tester) async {
    final world = _World(photos: [
      _photo(1, ['dog', 'teapot']),
    ]);
    await world.open(tester);
    expect(find.text('Ôn hôm nay · 2 từ'), findsOneWidget);
    await _tap(tester, 'flashcards-today');
    final first = _word(tester);
    await _tap(tester, 'flashcards-flip');
    await _tap(tester, 'flashcards-missed');
    expect(world.memory.steps, {first: 0});
    for (var i = 0; i < 2; i++) {
      await _tap(tester, 'flashcards-flip');
      await _tap(tester, 'flashcards-known');
    }
    expect(world.memory.steps, {'dog': 1, 'teapot': 1});
    await _tap(tester, 'flashcards-again');
    expect(find.text('Hôm nay bạn đã ôn xong.'), findsOneWidget);
    await _tap(tester, 'flashcards-back');
    expect(find.byKey(const Key('flashcards-today')), findsNothing);
    expect(find.byKey(const Key('flashcards-mine')), findsOneWidget);
  });

  testWidgets('mở thẳng phần ôn hôm nay; từ của kho từ điển không ghi lại',
      (tester) async {
    final world = _World(photos: [
      _photo(1, ['dog']),
    ]);
    await world.open(tester, today: true);
    expect(_word(tester), 'dog');
    await tester.pumpWidget(const SizedBox());

    final dictionary = _World();
    await dictionary.open(tester);
    await _tap(tester, 'flashcards-dictionary');
    await _tap(tester, 'flashcards-flip');
    await _tap(tester, 'flashcards-known');
    expect(dictionary.memory.steps, isEmpty);
  });

  testWidgets('từ của ảnh học được khi mất mạng, ví dụ tải lại được',
      (tester) async {
    final world = _World(photos: [
      _photo(1, ['dog', 'teapot']),
    ]);
    world.gateway.error = TimeoutException('offline');
    world.audio.error = TimeoutException('offline');
    await world.open(tester, photo: _id(100));
    expect(tester.takeException(), isNull);
    expect(world.gateway.asked, ['en dog+teapot']);
    await _tap(tester, 'flashcards-flip');
    expect(find.text('nghĩa dog'), findsOneWidget);
    expect(find.text('Cần có mạng để xem câu ví dụ.'), findsOneWidget);

    world.gateway.error = null;
    await _tap(tester, 'flashcard-examples-retry');
    expect(find.text('Anh ấy chăm con chó này.'), findsOneWidget);
    expect(find.text('nghĩa dog'), findsOneWidget, reason: 'nghĩa của ảnh');
    await _tap(tester, 'flashcards-known');
    await _tap(tester, 'flashcards-flip');
    expect(find.text('Ví dụ'), findsNothing);
    expect(find.text('Cần có mạng để xem câu ví dụ.'), findsNothing);
    expect(world.gateway.asked, hasLength(2));
    await _tap(tester, 'flashcards-known');
    expect(find.text('Học lại từ đầu'), findsOneWidget);
    await _tap(tester, 'flashcards-back');
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('ví dụ đến chậm không chặn thẻ', (tester) async {
    final world = _World(photos: [
      _photo(1, ['dog']),
    ]);
    world.gateway.gate = Completer<void>();
    await world.open(tester, photo: _id(100));
    await _tap(tester, 'flashcards-flip');
    expect(find.text('Đang tìm câu ví dụ…'), findsOneWidget);
    world.gateway.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Anh ấy chăm con chó này.'), findsOneWidget);
  });

  testWidgets('chưa có ảnh, ảnh lạ và lỗi máy chủ đều có lối ra',
      (tester) async {
    final world = _World();
    await world.open(tester);
    await _tap(tester, 'flashcards-mine');
    expect(find.text('Bạn chưa có từ nào trong album.'), findsOneWidget);
    await _tap(tester, 'flashcards-back');
    expect(find.byKey(const Key('flashcards-mine')), findsOneWidget);

    world.gateway.error = TimeoutException('offline');
    await _tap(tester, 'flashcards-dictionary');
    expect(find.text('Chưa kết nối được. Kiểm tra mạng rồi thử lại.'),
        findsOneWidget);
    world.gateway.error = null;
    await _tap(tester, 'flashcards-retry');
    expect(_word(tester), 'dog');

    // The system's back gesture leads to the choice first, then out.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flashcards-mine')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('ảnh không phải của mình: báo rồi cho chọn bộ khác',
      (tester) async {
    await _World().open(tester, photo: _id(999));
    expect(find.text('Không tìm thấy ảnh này trong album của bạn.'),
        findsOneWidget);
    await _tap(tester, 'flashcards-other');
    expect(find.byKey(const Key('flashcards-mine')), findsOneWidget);
  });

  testWidgets('tắt tự đọc được nhớ lại; loa trên thẻ vẫn đọc', (tester) async {
    final world = _World();
    await world.open(tester);
    await _tap(tester, 'flashcards-auto-play');
    await _tap(tester, 'flashcards-dictionary');
    expect(world.audio.spoken, isEmpty);
    await tester.tap(find.byTooltip('Nghe từ dog'));
    await tester.pumpAndSettle();
    expect(world.audio.spoken, ['en dog']);
    expect(find.byKey(const Key('flashcard-front')), findsOneWidget,
        reason: 'bấm loa không lật thẻ');
    final saved = await SharedPreferences.getInstance();
    expect(saved.getBool('flashcard_auto_play_v1'), isFalse);
  });

  testWidgets('tiếng Thái chưa có trong kho thì học tiếng Anh', (tester) async {
    final world = _World(learning: 'th');
    await world.open(tester);
    expect(find.textContaining('nên thẻ bằng tiếng Anh'), findsOneWidget);
    await _tap(tester, 'flashcards-dictionary');
    expect(world.gateway.asked, ['en medium']);
  });

  testWidgets('giảm chuyển động: thẻ lật ngay', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _World().open(tester);
    await _tap(tester, 'flashcards-dictionary');
    await tester.tap(find.byKey(const Key('flashcards-flip')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('flashcard-back')), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(360, 800), 2.0),
    (Size(740, 360), 1.3),
    (Size(1440, 900), 1.0),
  ]) {
    testWidgets('không tràn ở ${size.width}×${size.height}, chữ ×$scale',
        (tester) async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.teal, BlendMode.src);
      final image = recorder.endRecording().toImageSync(80, 60);
      addTearDown(image.dispose);
      final semantics = tester.ensureSemantics();
      final world = _World(photos: [
        _photo(1, ['dog', 'an extraordinarily long word on a photo']),
      ]);
      await world.open(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      await _tap(tester, 'flashcards-mine');
      for (var turn = 0; turn < 3; turn++) {
        expect(tester.takeException(), isNull);
        await _tap(tester, 'flashcards-flip');
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await _tap(
            tester, turn == 0 ? 'flashcards-missed' : 'flashcards-known');
      }
      expect(find.byKey(const Key('flashcards-result')), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
