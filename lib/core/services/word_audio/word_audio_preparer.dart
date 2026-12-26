import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import 'word_audio_service.dart';

typedef SpokenWord = ({String language, String text});

/// Gives every word of one person's library a recording, a few at a time and
/// behind whatever that person taps. A word is asked about once per device.
class WordAudioPreparer {
  WordAudioPreparer(this._audio, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  static const _together = 2;
  static const _mostFailures = 3;
  static const _networkRest = Duration(minutes: 1);
  static const _serverRest = Duration(minutes: 30);

  final WordAudioService _audio;
  final DateTime Function() _now;
  final _memory = _WordAudioMemory();

  String? _userId;
  int _run = 0;
  bool _working = false;
  bool _trimmed = false;
  DateTime? _restUntil;
  Map<String, SpokenWord> _waiting = {};
  Set<String> _busy = {};
  final _failed = <String>{};

  /// Replaces the words still waiting by those of [words] that are not ready
  /// yet, the first ones first. Never throws.
  Future<void> prepare(String userId, Iterable<SpokenWord> words) async {
    if (userId != _userId) stop();
    _userId = userId;
    _waiting = {
      for (final word in words)
        if (cleanWord(word.text).isNotEmpty)
          wordAudioPath(word.language, word.text): word,
    };
    if (_working || _isResting) return;
    _working = true;
    final run = ++_run;
    try {
      await _memory.load();
      if (run != _run) return;
      _restUntil = _memory.restUntil(userId);
      var prepared = 0;
      while (run == _run && !_isResting && _waiting.isNotEmpty) {
        final counts = await Future.wait(
            [for (var i = 0; i < _together; i++) _work(run, userId)]);
        prepared += counts.reduce((a, b) => a + b);
      }
      if (run == _run) _working = false;
      if (prepared > 0) await _memory.saveReady();
      // Once per start for tapped words, then only after new files.
      if (prepared > 0 || !_trimmed) await _audio.trimFiles();
      _trimmed = true;
    } catch (error) {
      debugPrint('Preparing word audio failed: ${error.runtimeType}');
    } finally {
      if (run == _run) _working = false;
    }
  }

  /// Also when the account changes: its words must not be asked for by another.
  void stop() {
    _run++;
    _userId = null;
    _working = false;
    _restUntil = null;
    _waiting = {};
    _busy = {};
    _failed.clear();
  }

  bool get _isResting => _restUntil?.isAfter(_now()) ?? false;

  /// Returns how many words became ready.
  Future<int> _work(int run, String userId) async {
    bool wanted() => run == _run && !_isResting;
    final busy = _busy;
    var prepared = 0;
    while (wanted() && _waiting.isNotEmpty) {
      final path = _waiting.keys.first;
      final word = _waiting.remove(path)!;
      if (_memory.isReady(path) || _failed.contains(path)) continue;
      if (!busy.add(path)) continue;
      try {
        final ready = await _audio.prepareWord(word.text,
            languageCode: word.language, wanted: wanted);
        if (!ready) continue;
        _memory.addReady(path);
        // Not after each word: the whole list is written every time.
        if (++prepared % 25 == 0) await _memory.saveReady();
      } catch (error) {
        if (run != _run) return prepared;
        if (_answer(error) == 'invalid_word') {
          _memory.addReady(path);
          prepared++;
        } else {
          if (_answer(error) == 'word_audio_unavailable') {
            // One word may fail alone; the next ones show whether it was that.
            _failed.add(path);
            if (_failed.length < _mostFailures) continue;
          }
          await _restAfter(error, userId);
        }
      } finally {
        busy.remove(path);
      }
    }
    return prepared;
  }

  Future<void> _restAfter(Object error, String userId) async {
    final now = _now();
    if (error is FunctionException && error.status == 429) {
      // Both limits are counted in days and months of UTC.
      final today = now.toUtc();
      final tomorrow = DateTime.utc(today.year, today.month, today.day + 1);
      _restUntil = tomorrow;
      await _memory.saveRest(userId, tomorrow);
    } else {
      // Status 0 is a request that never reached the server.
      final answered = error is FunctionException && error.status != 0;
      _restUntil = now.add(answered ? _serverRest : _networkRest);
    }
    debugPrint('Preparing word audio rests until $_restUntil');
  }
}

String? _answer(Object error) => switch (error) {
      FunctionException(details: {'error': final String code}) => code,
      _ => null,
    };

/// What this device knows between two starts. Recordings are the same for
/// everybody, so the finished words do not belong to one account.
class _WordAudioMemory {
  static const _readyKey = 'word_audio_ready_v1';
  static const _mostReady = 5000;

  SharedPreferences? _preferences;
  Set<String> _ready = {};

  Future<void> load() async {
    if (_preferences != null) return;
    final preferences = await SharedPreferences.getInstance();
    _ready = {...?preferences.getStringList(_readyKey)};
    _preferences = preferences;
  }

  /// The language and 12 of the 32 letters are enough to tell words apart.
  String _short(String path) => path.substring(0, 15);

  bool isReady(String path) => _ready.contains(_short(path));

  void addReady(String path) => _ready.add(_short(path));

  Future<void> saveReady() async {
    final ready = _ready.toList();
    await _preferences!.setStringList(
      _readyKey,
      ready.length > _mostReady
          ? ready.sublist(ready.length - _mostReady)
          : ready,
    );
  }

  String _restKey(String userId) => 'word_audio_rest_v1.$userId';

  DateTime? restUntil(String userId) =>
      DateTime.tryParse(_preferences!.getString(_restKey(userId)) ?? '');

  Future<void> saveRest(String userId, DateTime until) =>
      _preferences!.setString(_restKey(userId), until.toIso8601String());
}

final wordAudioPreparerProvider = Provider<WordAudioPreparer>((ref) {
  final preparer = WordAudioPreparer(ref.watch(wordAudioProvider));
  ref.onDispose(preparer.stop);
  return preparer;
});
