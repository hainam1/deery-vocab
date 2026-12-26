import 'dart:async';
import 'dart:typed_data';

import 'package:capy_vocab/core/services/tts_service.dart';
import 'package:capy_vocab/core/services/word_audio/word_audio_service.dart';
import 'package:capy_vocab/core/services/word_audio/word_language.dart';
import 'package:capy_vocab/core/services/word_audio/word_player.dart';
import 'package:capy_vocab/features/solo_arena/presentation/providers/arena_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePlayer implements WordPlayer {
  _FakePlayer({this.broken = false, this.keepsFiles = true});

  final bool broken;
  @override
  final bool keepsFiles;
  final played = <int>[];
  final saved = <String, Uint8List>{};

  @override
  void prepare() {}

  @override
  Future<void> play(Uint8List bytes) async {
    if (broken) throw StateError('No sound.');
    played.add(bytes.single);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<bool> has(String path) async => saved.containsKey(path);

  @override
  Future<Uint8List?> read(String path) async => saved[path];

  @override
  Future<void> save(String path, Uint8List bytes) async {
    if (keepsFiles) saved[path] = bytes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVoice implements WordSpeaker {
  final spoken = <String>[];

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async =>
      spoken.add('$languageCode:$text');

  @override
  Future<void> stop() async {}
}

Uint8List _sound(int value) => Uint8List.fromList([value]);

void main() {
  late _FakePlayer player;
  late _FakeVoice voice;
  final asked = <String>[];

  WordAudioService service({
    WordAudioLoader? download,
    WordAudioMaker? make,
    WordAudioChecker? isRecorded,
    WordAudioMaker? makeAhead,
  }) =>
      WordAudioService(
        player: player,
        deviceVoice: voice,
        download: (path) async {
          asked.add('download');
          return download?.call(path);
        },
        make: (language, text) async {
          asked.add('make $language:$text');
          return make?.call(language, text);
        },
        isRecorded: (path) async {
          asked.add('check');
          return await isRecorded?.call(path) ?? false;
        },
        makeAhead: (language, text) async {
          asked.add('ahead $language:$text');
          return makeAhead?.call(language, text);
        },
      );

  setUp(() {
    player = _FakePlayer();
    voice = _FakeVoice();
    asked.clear();
  });

  test('a word has the same file name as on the server', () {
    // The server's test expects the same two names.
    expect(wordAudioPath('de', '  der  Hund '),
        'de/076e496f2e2ac3db11917b9cd4b3055d.mp3');
    expect(wordAudioPath('vi', 'ba\u0301c si\u0303'),
        'vi/c9b9717686cc3c61e2eec84976fd1d49.mp3');
  });

  test('plays the recording and downloads it only once', () async {
    final audio = service(download: (_) async => _sound(1));
    await audio.speak('der Hund', languageCode: 'de');
    await audio.speak('der Hund', languageCode: 'de');
    expect(player.played, [1, 1]);
    expect(asked, ['download']);
    expect(voice.spoken, isEmpty);
  });

  test('a word kept on the device needs no connection', () async {
    player.saved[wordAudioPath('de', 'der Hund')] = _sound(7);
    await service(download: (_) => throw StateError('offline'))
        .speak('der Hund', languageCode: 'de');
    expect(player.played, [7]);
    expect(asked, isEmpty);
  });

  test('a word without a recording is made once by the server', () async {
    await service(make: (_, __) async => _sound(2))
        .speak('die Giraffe', languageCode: 'de');
    expect(player.played, [2]);
    expect(asked, ['download', 'make de:die Giraffe']);
    expect(player.saved.keys, [wordAudioPath('de', 'die Giraffe')]);
  });

  test("the device's voice reads when there is no recording", () async {
    await service(download: (_) => throw StateError('offline'))
        .speak('der Hund', languageCode: 'de');
    await service().speak('die Katze', languageCode: 'de');
    expect(voice.spoken, ['de:der Hund', 'de:die Katze']);
  });

  test("the device's voice reads when the recording cannot be played",
      () async {
    player = _FakePlayer(broken: true);
    await service(download: (_) async => _sound(1))
        .speak('der Hund', languageCode: 'de');
    expect(voice.spoken, ['de:der Hund']);
  });

  test('the arena hears a word that takes a moment to arrive', () async {
    final slow = Completer<Uint8List?>();
    final container = ProviderContainer(overrides: [
      wordAudioProvider
          .overrideWithValue(service(download: (_) => slow.future)),
    ]);
    addTearDown(container.dispose);
    final spoken =
        container.read(arenaTtsProvider).speak('der Hund', languageCode: 'de');
    // Long enough for a provider nobody watches to be disposed.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    slow.complete(_sound(1));
    await spoken;
    expect(player.played, [1]);
  });

  test('a replaced or stopped word is not played late', () async {
    final slow = Completer<Uint8List?>();
    final audio = service(
      download: (path) => path == wordAudioPath('de', 'eins')
          ? slow.future
          : Future.value(_sound(2)),
    );
    final first = audio.speak('eins', languageCode: 'de');
    await audio.speak('zwei', languageCode: 'de');
    slow.complete(_sound(1));
    await first;
    expect(player.played, [2]);
    expect(voice.spoken, isEmpty);
  });

  test('hearing a word again and again asks the server for it once', () async {
    // The server as it is: it counts a word only while it has no recording.
    final bucket = <String, Uint8List>{};
    var counted = 0;
    WordAudioService start() => service(
          download: (path) async => bucket[path],
          make: (language, text) async {
            counted++;
            return bucket[wordAudioPath(language, text)] = _sound(4);
          },
        );
    for (final keepsFiles in [true, false]) {
      // Three starts of the app on a phone, then three in a browser.
      player = _FakePlayer(keepsFiles: keepsFiles);
      for (var starts = 0; starts < 3; starts++) {
        final audio = start();
        for (var time = 0; time < 20; time++) {
          await audio.speak('der Hund', languageCode: 'de');
        }
      }
      expect(player.played, hasLength(60));
    }
    expect(counted, 1);
  });

  group('preparing a word', () {
    Future<bool> prepare(WordAudioService audio,
            {bool Function()? wanted, String word = 'der Hund'}) =>
        audio.prepareWord(word,
            languageCode: 'de', wanted: wanted ?? () => true);

    test('on a phone keeps the recording, and asks nothing the next time',
        () async {
      final audio = service(download: (_) async => _sound(1));
      expect(await prepare(audio), isTrue);
      expect(await prepare(audio), isTrue);
      expect(asked, ['download']);
      expect(player.played, isEmpty);
      await service(download: (_) => throw StateError('offline'))
          .speak(' der  Hund', languageCode: 'de');
      expect(player.played, [1]);
    });

    test('in a browser only checks that there is a recording', () async {
      player = _FakePlayer(keepsFiles: false);
      expect(await prepare(service(isRecorded: (_) async => true)), isTrue);
      expect(asked, ['check']);
    });

    test('makes a missing recording', () async {
      for (final keepsFiles in [true, false]) {
        asked.clear();
        player = _FakePlayer(keepsFiles: keepsFiles);
        expect(await prepare(service(makeAhead: (_, __) async => _sound(1))),
            isTrue);
        expect(asked, [keepsFiles ? 'download' : 'check', 'ahead de:der Hund']);
      }
    });

    test('fails when the server sends nothing', () async {
      await expectLater(prepare(service()), throwsStateError);
    });

    test('and tapping it at the same time share one request', () async {
      final slow = Completer<Uint8List?>();
      final audio = service(makeAhead: (_, __) => slow.future);
      final prepared = prepare(audio);
      await pumpEventQueue();
      final spoken = audio.speak('der Hund', languageCode: 'de');
      await pumpEventQueue();
      slow.complete(_sound(3));
      await Future.wait([prepared, spoken]);
      expect(player.played, [3]);
      expect(asked.where((call) => call.contains(':')), ['ahead de:der Hund']);
    });

    test('shares the request of a tap that came first', () async {
      player = _FakePlayer(keepsFiles: false);
      final check = Completer<bool>(), slow = Completer<Uint8List?>();
      final audio = service(
        isRecorded: (_) => check.future,
        make: (_, __) => slow.future,
      );
      final prepared = prepare(audio);
      await pumpEventQueue();
      final spoken = audio.speak('der Hund', languageCode: 'de');
      await pumpEventQueue();
      check.complete(false);
      await pumpEventQueue();
      slow.complete(_sound(3));
      await Future.wait([prepared, spoken]);
      expect(asked, ['check', 'download', 'make de:der Hund']);
    });

    test('leaves a tapped word its own chance when it is refused', () async {
      final slow = Completer<Uint8List?>();
      final audio = service(
        makeAhead: (_, __) => slow.future,
        make: (_, __) async => _sound(5),
      );
      final prepared = expectLater(prepare(audio), throwsStateError);
      await pumpEventQueue();
      final spoken = audio.speak('der Hund', languageCode: 'de');
      await pumpEventQueue();
      slow.completeError(StateError('limit'));
      await Future.wait([prepared, spoken]);
      expect(player.played, [5]);
    });

    test('waits for a tapped word', () async {
      final slow = Completer<Uint8List?>();
      final audio = service(
        download: (path) => path == wordAudioPath('de', 'die Katze')
            ? slow.future
            : Future.value(_sound(1)),
      );
      final spoken = audio.speak('die Katze', languageCode: 'de');
      final prepared = prepare(audio);
      await pumpEventQueue();
      expect(asked, ['download']);
      slow.complete(_sound(2));
      await Future.wait([spoken, prepared]);
      expect(asked, ['download', 'download']);
      expect(player.played, [2]);
    });

    test('makes nothing once the word is no longer wanted', () async {
      var wanted = true;
      final audio = service(download: (_) async {
        wanted = false;
        return null;
      });
      expect(await prepare(audio, wanted: () => wanted), isFalse);
      expect(asked, ['download']);
    });
  });

  test('tells the language of a photo from its words', () {
    const photos = {
      'ja': ['犬', 'この犬はかわいいです。'],
      'ko': ['개'],
      'zh': ['狗', '那只狗很可爱。'],
      'ru': ['собака'],
      'th': ['หมา'],
      'vi': ['con chó', 'Con chó đang ngủ trên giường.'],
      'de': ['der Hund', 'die Lampe'],
      'fr': ['la lampe', 'le chien', 'Le chien est sur le lit.'],
      'es': ['la lámpara', 'el perro', 'El perro está en la cama.'],
      'it': ['la lampada', 'il cane', 'Il cane è sul letto.'],
      'pt': ['a lâmpada', 'o cachorro', 'O cachorro está na cama.'],
      'id': ['anjing', 'Anjing itu ada di atas kasur.'],
      'en': ['dog', 'The dog is on the bed.'],
    };
    for (final MapEntry(key: language, value: words) in photos.entries) {
      for (final learning in [null, 'fr', 'ko', 'es']) {
        expect(wordLanguage(words, learning: learning), language,
            reason: '$words while learning $learning');
      }
    }
    expect(wordLanguage(['lampe'], learning: 'de'), 'de');
    expect(wordLanguage(['lampe'], learning: 'ja'), 'en');
    expect(wordLanguage(['水'], learning: 'ja'), 'ja');
  });
}
