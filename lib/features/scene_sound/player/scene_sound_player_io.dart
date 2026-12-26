import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../scene_sounds.dart';

/// Repeats one clip at a time. Nothing is created before the first [play].
class SceneSoundPlayer {
  SceneSoundPlayer({AudioPlayer Function()? create})
      : _create = create ?? AudioPlayer.new;

  static const _fadeIn = Duration(milliseconds: 600);
  static const _fadeOut = Duration(milliseconds: 250);
  static const _fadeStep = Duration(milliseconds: 50);

  /// Mixes with the music of other apps, takes nothing away from them, and
  /// obeys the silent switch of an iPhone.
  static final _background = AudioContext(
    android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  final AudioPlayer Function() _create;
  AudioPlayer? _player;
  String? _loaded;
  bool _playing = false;
  double _level = 0;
  Timer? _fade;

  /// One order after the other: they share one player.
  Future<void> _orders = Future.value();

  Future<void> _then(Future<void> Function() order) {
    final done = _orders.then((_) => order());
    _orders = done.catchError((Object _) {});
    return done;
  }

  /// Loads [clip] and starts it, unless it is no longer [wanted] by then.
  Future<void> play(
    SceneClip clip, {
    required bool Function() wanted,
  }) =>
      _then(() async {
        if (!wanted()) return;
        var player = _player;
        if (player == null) {
          player = _player = _create();
          // It would ask for the position in every frame.
          player.positionUpdater = null;
          await player.setReleaseMode(ReleaseMode.loop);
          if (!wanted()) return;
        }
        if (_loaded != clip.name) {
          _loaded = null;
          await player.setSource(
              AssetSource('sounds/${clip.name}.mp3', mimeType: 'audio/mpeg'));
          _loaded = clip.name;
          if (!wanted()) return;
        }
        await player.setAudioContext(_background);
        await player.setVolume(_level = 0);
        if (!wanted()) {
          if (defaultTargetPlatform == TargetPlatform.iOS) {
            await player.setAudioContext(AudioContext());
          }
          return;
        }
        await player.resume();
        _playing = true;
        unawaited(_fadeTo(player, sceneSoundVolume, _fadeIn));
      });

  void stop() => unawaited(_then(() async {
        final player = _player;
        if (player == null || !_playing) return;
        _playing = false;
        await _fadeTo(player, 0, _fadeOut);
        await player.pause();
        // An iPhone has one setting for the whole app, and words are read
        // aloud with the usual one.
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          await player.setAudioContext(AudioContext());
        }
      }).catchError((Object error) {
        debugPrint('Scene sound did not stop: ${error.runtimeType}');
      }));

  Future<void> _fadeTo(AudioPlayer player, double level, Duration time) {
    _fade?.cancel();
    final done = Completer<void>();
    final from = _level;
    final steps = time.inMilliseconds ~/ _fadeStep.inMilliseconds;
    var step = 0;
    _fade = Timer.periodic(_fadeStep, (timer) {
      _level = from + (level - from) * ++step / steps;
      player.setVolume(_level).ignore();
      if (step < steps) return;
      timer.cancel();
      done.complete();
    });
    return done.future;
  }

  Future<void> dispose() async {
    _fade?.cancel();
    await _player?.dispose();
  }
}
