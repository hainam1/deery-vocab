import 'dart:async';
import 'dart:typed_data';

import 'package:capy_vocab/core/services/tts_service.dart';
import 'package:capy_vocab/core/services/word_audio/word_audio_preparer.dart';
import 'package:capy_vocab/core/services/word_audio/word_audio_service.dart';
import 'package:capy_vocab/core/services/word_audio/word_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, FunctionsFetchException;

class _Browser implements WordPlayer {
  @override
  bool get keepsFiles => false;

  @override
  Future<void> save(String path, Uint8List bytes) async {}

  @override
  Future<void> trim() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Silent implements WordSpeaker {
  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {}

  @override
  Future<void> stop() async {}
}

FunctionException _refused(int status, String code) =>
    FunctionException(status: status, details: {'error': code});

const _me = 'user-1';
List<SpokenWord> _words(Iterable<String> texts) =>
    [for (final text in texts) (language: 'de', text: text)];

void main() {
  late DateTime now;
  late List<String> checked, made;
  late Set<String> recorded;
  late Future<void> Function(String text) onMake;
  late Object? checkError;

  WordAudioPreparer start() => WordAudioPreparer(
        WordAudioService(
          player: _Browser(),
          deviceVoice: _Silent(),
          isRecorded: (path) async {
            checked.add(path);
            if (checkError != null) throw checkError!;
            return recorded.contains(path);
          },
          makeAhead: (language, text) async {
            made.add(text);
            await onMake(text);
            recorded.add(wordAudioPath(language, text));
            return Uint8List(1);
          },
        ),
        now: () => now,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime.utc(2026, 12, 25, 22);
    checked = [];
    made = [];
    recorded = {};
    onMake = (_) async {};
    checkError = null;
  });

  test('makes only the missing words, and asks once per device', () async {
    recorded.add(wordAudioPath('de', 'zwei'));
    final words = _words(['eins', 'zwei', ' eins ', '', 'drei']);
    await start().prepare(_me, words);
    expect(made, ['eins', 'drei']);
    expect(checked, hasLength(3));

    await start().prepare(_me, words);
    await start().prepare('user-2', words);
    expect(checked, hasLength(3), reason: 'nothing is asked at a later start');
    await start().prepare(_me, [
      ..._words(['vier']),
      ...words
    ]);
    expect(made, ['eins', 'drei', 'vier']);
  });

  test('works on two words at a time', () async {
    var running = 0, most = 0;
    onMake = (_) async {
      most = ++running > most ? running : most;
      await Future<void>.delayed(const Duration(milliseconds: 1));
      running--;
    };
    await start().prepare(_me, _words([for (var i = 0; i < 12; i++) 'w$i']));
    expect(made, hasLength(12));
    expect(most, 2);
  });

  for (final limit in ['word_audio_daily_limit', 'word_audio_monthly_limit']) {
    test('stops at $limit and goes on the next day', () async {
      onMake = (text) async {
        if (made.length > 2) throw _refused(429, limit);
      };
      final words = _words([for (var i = 0; i < 20; i++) 'w$i']);
      final preparer = start();
      await preparer.prepare(_me, words);
      final (makes, checks) = (made.length, checked.length);
      expect(makes, lessThanOrEqualTo(4));
      onMake = (_) async {};

      now = DateTime.utc(2026, 12, 25, 23, 59);
      await preparer.prepare(_me, words);
      await start().prepare(_me, words);
      expect((made.length, checked.length), (makes, checks));

      now = DateTime.utc(2026, 12, 26, 0, 1);
      await start().prepare(_me, words);
      expect(recorded, hasLength(20));
    });
  }

  for (final (name, error, rest) in [
    ('a server without its key', _refused(503, 'server_misconfigured'), 30),
    ('an ended session', _refused(401, 'invalid_session'), 30),
    ('a missing function', _refused(404, 'NOT_FOUND'), 30),
    ('a lost connection', http.ClientException('offline'), 1),
    ('an unreachable function', const FunctionsFetchException(), 1),
    ('no answer', TimeoutException('slow'), 1),
  ]) {
    test('$name ends the work without another try', () async {
      onMake = (_) async => throw error;
      final words = _words([for (var i = 0; i < 20; i++) 'w$i']);
      final preparer = start();
      await preparer.prepare(_me, words);
      final makes = made.length;
      expect(makes, lessThanOrEqualTo(2));
      now = now.add(Duration(seconds: rest * 60 - 1));
      await preparer.prepare(_me, words);
      expect(made, hasLength(makes));
      onMake = (_) async {};
      now = now.add(const Duration(seconds: 2));
      await preparer.prepare(_me, words);
      expect(recorded, hasLength(20));
    });
  }

  test('without a connection it does not even ask for all words', () async {
    checkError = http.ClientException('offline');
    await start().prepare(_me, _words([for (var i = 0; i < 20; i++) 'w$i']));
    expect(checked, hasLength(2));
    expect(made, isEmpty);
  });

  test('a word that cannot be read does not hold up the others', () async {
    onMake = (text) async {
      if (text == '123') throw _refused(400, 'invalid_word');
      if (text == 'schlecht') throw _refused(503, 'word_audio_unavailable');
    };
    final words = _words(['123', 'schlecht', 'eins', 'zwei', 'drei']);
    final preparer = start();
    await preparer.prepare(_me, words);
    expect(recorded, hasLength(3));
    made.clear();
    await preparer.prepare(_me, words);
    expect(made, isEmpty);
    await start().prepare(_me, words);
    expect(made, ['schlecht'], reason: 'one more try at the next start');
  });

  test('three words that fail are a server that fails', () async {
    onMake = (_) async => throw _refused(503, 'word_audio_unavailable');
    await start().prepare(_me, _words([for (var i = 0; i < 20; i++) 'w$i']));
    expect(made.length, inInclusiveRange(3, 4));
  });

  test('another account ends the work of the first one', () async {
    final slow = Completer<void>();
    onMake = (_) => slow.future;
    final preparer = start();
    final first =
        preparer.prepare(_me, _words([for (var i = 0; i < 9; i++) 'w$i']));
    await pumpEventQueue();
    expect(made, ['w0', 'w1']);
    onMake = (_) async {};
    await preparer.prepare('user-2', _words(['x', 'y']));
    slow.complete();
    await first;
    expect(made, ['w0', 'w1', 'x', 'y']);
  });

  test('signing out ends the work', () async {
    final slow = Completer<void>();
    onMake = (_) => slow.future;
    final preparer = start();
    final work =
        preparer.prepare(_me, _words([for (var i = 0; i < 9; i++) 'w$i']));
    await pumpEventQueue();
    preparer.stop();
    slow.complete();
    await work;
    expect(made, ['w0', 'w1']);
  });

  test('a new photo goes first while older words are prepared', () async {
    final slow = Completer<void>();
    onMake = (_) => slow.future;
    final preparer = start();
    final old = _words([for (var i = 0; i < 4; i++) 'w$i']);
    final work = preparer.prepare(_me, old);
    await pumpEventQueue();
    unawaited(preparer.prepare(_me, [
      ..._words(['neu']),
      ...old
    ]));
    slow.complete();
    await work;
    expect(made, ['w0', 'w1', 'neu', 'w2', 'w3']);
  });
}
