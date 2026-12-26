import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// Something that can read a word aloud.
abstract interface class WordSpeaker {
  Future<void> speak(String text, {String languageCode});
  Future<void> stop();
}

class TtsService implements WordSpeaker {
  TtsService({
    FlutterTts? flutterTts,
    this.voiceRetryDelay = const Duration(milliseconds: 250),
    this.startLimit = const Duration(seconds: 3),
  }) : _flutterTts = flutterTts ?? FlutterTts();

  final Duration voiceRetryDelay;

  /// How long the device may take to begin reading.
  final Duration startLimit;

  final FlutterTts _flutterTts;

  /// Counts requests, so that a replaced or stopped one is not a failure.
  int _request = 0;

  /// Reads [text] aloud. Throws when the device cannot read it.
  @override
  Future<void> speak(
    String text, {
    String languageCode = 'en',
  }) async {
    final normalizedText = text.trim();
    if (normalizedText.isEmpty) return;

    final locale = ttsLocaleForLanguageCode(languageCode);
    final request = ++_request;
    final voice = await _voiceFor(locale);
    // Most devices read English and Vietnamese. For the others, a missing voice
    // must be an error: some platforms would use the last voice instead.
    if (voice == null && locale != 'en-US' && locale != 'vi-VN') {
      throw StateError('No voice for $locale.');
    }
    if (request != _request) return;
    await _flutterTts.setLanguage(voice ?? locale);
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.awaitSpeakCompletion(true);
    await _flutterTts.stop();
    if (request != _request) return;

    // In a browser a failed reading never finishes and may not report why.
    final started = Completer<void>();
    _flutterTts.setStartHandler(() {
      if (!started.isCompleted) started.complete();
    });
    final finished = Future<dynamic>.value(_flutterTts.speak(normalizedText));
    await Future.any<dynamic>([started.future, finished]).timeout(
      startLimit,
      onTimeout: () {
        if (request == _request) throw StateError('Reading did not start.');
      },
    );
    if (request == _request) await finished;
  }

  /// The device's own name for the voice, such as de_DE on some phones, or
  /// another country's voice of the same language.
  Future<String?> _voiceFor(String locale) async {
    final wanted = locale.toLowerCase();
    for (var attempt = 0; attempt < 4; attempt++) {
      // Browsers load their voices a moment after the first question for them.
      if (attempt > 0) await Future<void>.delayed(voiceRetryDelay);
      if (await _flutterTts.isLanguageAvailable(locale) == true) return locale;
      final listed = await _flutterTts.getLanguages;
      final tags = listed is List ? listed.whereType<String>().toList() : [];
      if (tags.isEmpty) continue;
      String plain(String tag) => tag.toLowerCase().replaceAll('_', '-');
      for (final tag in tags) {
        if (plain(tag) == wanted) return tag;
      }
      for (final tag in tags) {
        if (plain(tag).split('-').first == wanted.split('-').first) return tag;
      }
      return null;
    }
    return null;
  }

  @override
  Future<void> stop() {
    _request++;
    return _flutterTts.stop();
  }
}

String ttsLocaleForLanguageCode(String languageCode) {
  return switch (languageCode.trim().toLowerCase()) {
    'en' || 'en-us' => 'en-US',
    'vi' || 'vi-vn' => 'vi-VN',
    'zh' => 'zh-CN',
    'ja' => 'ja-JP',
    'ko' => 'ko-KR',
    'fr' => 'fr-FR',
    'de' => 'de-DE',
    'es' => 'es-ES',
    'it' => 'it-IT',
    'pt' => 'pt-BR',
    'ru' => 'ru-RU',
    'th' => 'th-TH',
    'id' => 'id-ID',
    _ => throw ArgumentError.value(
        languageCode,
        'languageCode',
        'No speech for this language.',
      ),
  };
}
