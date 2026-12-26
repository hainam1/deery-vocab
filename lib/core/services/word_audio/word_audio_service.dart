import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../supabase_service.dart';
import '../tts_service.dart';
import 'word_player.dart';

/// The stored file of a word, the same on every device. Keep in step with
/// wordAudioPath in supabase/functions/word-audio.
String wordAudioPath(String language, String text) {
  final digest = sha256.convert(utf8.encode('$language\n${cleanWord(text)}'));
  return '$language/${digest.toString().substring(0, 32)}.mp3';
}

/// The word as it is read and named.
String cleanWord(String text) =>
    unorm.nfc(text).replaceAll(RegExp(r'\s+', unicode: true), ' ').trim();

typedef WordAudioLoader = Future<Uint8List?> Function(String path);
typedef WordAudioChecker = Future<bool> Function(String path);
typedef WordAudioMaker = Future<Uint8List?> Function(
    String language, String text);

/// Reads words aloud from recordings that sound the same on every device. The
/// device's own voice is used only when there is no recording.
class WordAudioService implements WordSpeaker {
  WordAudioService({
    WordPlayer? player,
    WordAudioLoader? download,
    WordAudioChecker? isRecorded,
    WordAudioMaker? make,
    WordAudioMaker? makeAhead,
    WordSpeaker? deviceVoice,
  })  : _player = player ?? WordPlayer(),
        _download = download ?? _downloadWord,
        _isRecorded = isRecorded ?? _isWordRecorded,
        _make = make ?? _makeWord,
        _makeAhead = makeAhead ?? _makeWordAhead,
        _givenVoice = deviceVoice;

  static const _kept = 100;

  final WordPlayer _player;
  final WordAudioLoader _download;
  final WordAudioChecker _isRecorded;
  final WordAudioMaker _make;
  final WordAudioMaker _makeAhead;
  final WordSpeaker? _givenVoice;
  late final WordSpeaker _deviceVoice = _givenVoice ?? TtsService();
  final _recent = <String, Uint8List>{};

  /// Requests on their way, so that two callers for one word share them.
  final _running = <String, Future<Uint8List?>>{};
  int _request = 0;

  /// Words somebody is waiting to hear. Preparing other words waits for them.
  int _tapped = 0;
  Completer<void>? _calm;

  /// Call once at the start of the app.
  void prepare() => _player.prepare();

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    final word = cleanWord(text);
    if (word.isEmpty) return;
    final request = ++_request;
    try {
      final bytes = await _tappedBytes(languageCode, word);
      if (request != _request) return;
      if (bytes != null) return await _player.play(bytes);
    } catch (error) {
      debugPrint('Word audio unavailable: $error');
    }
    if (request != _request) return;
    await _deviceVoice.speak(word, languageCode: languageCode);
  }

  @override
  Future<void> stop() {
    _request++;
    return _silence();
  }

  Future<void> _silence() async {
    // A player that cannot stop must not keep the next word from being read.
    for (final stop in [_player.stop, _deviceVoice.stop]) {
      try {
        await stop();
      } catch (error) {
        debugPrint('Word audio did not stop: ${error.runtimeType}');
      }
    }
  }

  /// Makes sure that [text] has a recording before anybody taps it: on a phone
  /// the file is kept, in a browser it only has to exist. Returns false when
  /// the word was no longer [wanted], and throws when it could not be prepared.
  Future<bool> prepareWord(
    String text, {
    required String languageCode,
    required bool Function() wanted,
  }) async {
    final word = cleanWord(text);
    final path = wordAudioPath(languageCode, word);
    await _noTaps();
    if (!wanted()) return false;
    if (_recent.containsKey(path)) return true;
    if (_player.keepsFiles) {
      if (await _player.has(path) || await _stored(path) != null) return true;
    } else if (await _isRecorded(path)) {
      return true;
    }
    await _noTaps();
    if (!wanted()) return false;
    if (_recent.containsKey(path)) return true;
    final bytes = await (_running['make $path'] ??
        _once('ahead $path', path, () => _makeAhead(languageCode, word)));
    if (bytes == null) throw StateError('The server sent no recording.');
    return true;
  }

  /// Keeps the words on the device within their share of its storage.
  Future<void> trimFiles() => _player.trim();

  Future<void> _noTaps() async {
    while (_tapped > 0) {
      await (_calm ??= Completer<void>()).future;
    }
  }

  Future<Uint8List?> _tappedBytes(String language, String word) async {
    _tapped++;
    try {
      await _silence();
      return await _wordBytes(language, word);
    } finally {
      if (--_tapped == 0) {
        _calm?.complete();
        _calm = null;
      }
    }
  }

  Future<Uint8List?> _wordBytes(String language, String word) async {
    final path = wordAudioPath(language, word);
    final recent = _recent.remove(path);
    if (recent != null) return _recent[path] = recent;
    final bytes = await _player.read(path) ??
        await _stored(path) ??
        await _made(language, word, path);
    if (bytes == null) return null;
    _recent[path] = bytes;
    if (_recent.length > _kept) _recent.remove(_recent.keys.first);
    return bytes;
  }

  Future<Uint8List?> _stored(String path) =>
      _once('get $path', path, () => _download(path));

  Future<Uint8List?> _made(String language, String word, String path) async {
    final ahead = _running['ahead $path'];
    if (ahead != null) {
      try {
        final bytes = await ahead;
        if (bytes != null) return bytes;
      } catch (_) {
        // Preparing is refused earlier than a tap, so the tap asks for itself.
      }
    }
    return _once('make $path', path, () => _make(language, word));
  }

  Future<Uint8List?> _once(
    String key,
    String path,
    Future<Uint8List?> Function() ask,
  ) =>
      _running[key] ??= _askAndKeep(path, ask).whenComplete(() {
        unawaited(_running.remove(key));
      });

  Future<Uint8List?> _askAndKeep(
    String path,
    Future<Uint8List?> Function() ask,
  ) async {
    final bytes = await ask();
    if (bytes != null) {
      unawaited(_player.save(path, bytes).catchError((Object error) {
        debugPrint('Word audio not kept: ${error.runtimeType}');
      }));
    }
    return bytes;
  }
}

Uri _publicUrl(String path) =>
    Uri.parse(SupabaseService.storage.from('word-audio').getPublicUrl(path));

Future<Uint8List?> _downloadWord(String path) async {
  final response =
      await http.get(_publicUrl(path)).timeout(const Duration(seconds: 5));
  return _exists(response) ? response.bodyBytes : null;
}

/// Asks for the headers only, so nothing is downloaded.
Future<bool> _isWordRecorded(String path) async => _exists(
    await http.head(_publicUrl(path)).timeout(const Duration(seconds: 5)));

bool _exists(http.Response response) => switch (response.statusCode) {
      200 => true,
      // The storage service answers 400 for a file that does not exist.
      400 || 404 => false,
      final status => throw http.ClientException('Status $status'),
    };

/// Asks the server to record a word nobody has asked for yet.
Future<Uint8List?> _makeWord(String language, String text) =>
    _askServer({'language': language, 'text': text});

/// The same for a word that nobody has tapped yet. The server refuses these
/// earlier, so that a part of the daily limit is left for tapped words.
Future<Uint8List?> _makeWordAhead(String language, String text) =>
    _askServer({'language': language, 'text': text, 'ahead': true});

Future<Uint8List?> _askServer(Map<String, Object> body) async {
  final response = await SupabaseService.client.functions
      .invoke('word-audio', body: body)
      .timeout(const Duration(seconds: 12));
  final data = response.data;
  return data is Uint8List && data.isNotEmpty ? data : null;
}

final wordAudioProvider = Provider<WordAudioService>((ref) {
  final service = WordAudioService();
  ref.onDispose(service.stop);
  return service;
});
