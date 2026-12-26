import 'dart:async';

import 'package:capy_vocab/core/services/tts_service.dart';
import 'package:capy_vocab/features/onboarding/domain/entities/language_country_option.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';

class _FakeEngine implements FlutterTts {
  _FakeEngine({
    this.voices = const {},
    this.missesBefore = 0,
    this.listed = const [],
    this.broken = false,
  });

  /// What the device answers when asked for all its languages.
  final List<String> listed;

  /// A browser that accepts a text, then never begins and never finishes.
  final bool broken;

  final Set<String> voices;

  /// How many times the browser says no before its voices are loaded.
  int missesBefore;
  int questions = 0;
  final locales = <String>[];
  final spoken = <String>[];

  @override
  Future<dynamic> isLanguageAvailable(String language) async {
    questions++;
    return missesBefore-- <= 0 && voices.contains(language);
  }

  @override
  Future<dynamic> setLanguage(String language) async => locales.add(language);

  @override
  Future<dynamic> get getLanguages async => listed;

  @override
  Future<dynamic> speak(String text, {bool focus = false}) {
    spoken.add(text);
    return broken ? Completer<dynamic>().future : Future<dynamic>.value(1);
  }

  @override
  void setStartHandler(void Function() callback) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value();
}

TtsService _service(_FakeEngine engine) => TtsService(
      flutterTts: engine,
      voiceRetryDelay: Duration.zero,
      startLimit: const Duration(milliseconds: 20),
    );

void main() {
  test('maps every app language to its device locale', () {
    const locales = {
      'en': 'en-US',
      'en-US': 'en-US',
      'vi': 'vi-VN',
      'vi-VN': 'vi-VN',
      'zh': 'zh-CN',
      'ja': 'ja-JP',
      'ko': 'ko-KR',
      'fr': 'fr-FR',
      'de': 'de-DE',
      'es': 'es-ES',
      'it': 'it-IT',
      'pt': 'pt-BR',
      'ru': 'ru-RU',
      'th': 'th-TH',
      'id': 'id-ID',
    };
    for (final MapEntry(:key, :value) in locales.entries) {
      expect(ttsLocaleForLanguageCode(key), value);
    }
    for (final option in kLanguageCountries) {
      expect(locales, contains(option.languageCode));
    }
  });

  test('rejects an unsupported speech language', () {
    expect(() => ttsLocaleForLanguageCode('xx'), throwsArgumentError);
  });

  test('a missing voice is an error, not the wrong voice', () async {
    final engine = _FakeEngine(voices: {'fr-FR'});
    await expectLater(
      _service(engine).speak('der Tisch', languageCode: 'de'),
      throwsStateError,
    );
    expect(engine.spoken, isEmpty);
    expect(engine.locales, isEmpty);
  });

  test('waits for voices that load late', () async {
    final engine = _FakeEngine(voices: {'de-DE'}, missesBefore: 2);
    await _service(engine).speak(' der Tisch ', languageCode: 'de');
    expect(engine.questions, 3);
    expect(engine.locales, ['de-DE']);
    expect(engine.spoken, ['der Tisch']);
  });

  test('English and Vietnamese are read even without a listed voice', () async {
    final engine = _FakeEngine();
    await _service(engine).speak('hello');
    await _service(engine).speak('xin chào', languageCode: 'vi');
    expect(engine.locales, ['en-US', 'vi-VN']);
    expect(engine.spoken, ['hello', 'xin chào']);
  });

  test('uses the name the device gives a voice', () async {
    final phone = _FakeEngine(listed: ['vi_VN', 'de_DE']);
    await _service(phone).speak('der Tisch', languageCode: 'de');
    expect(phone.locales, ['de_DE']);

    final mexico = _FakeEngine(listed: ['en-US', 'es-MX']);
    await _service(mexico).speak('la mesa', languageCode: 'es');
    expect(mexico.locales, ['es-MX']);
  });

  test('a reading that never begins is an error', () async {
    final service = _service(_FakeEngine(voices: {'en-US'}, broken: true));
    await expectLater(service.speak('hello'), throwsStateError);
  });

  test('a stopped or replaced reading is not an error', () async {
    final service = _service(_FakeEngine(voices: {'en-US'}, broken: true));
    final first = service.speak('hello');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await service.stop();
    await first;
  });
}
