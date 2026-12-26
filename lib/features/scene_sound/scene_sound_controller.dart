import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'player/scene_sound_player.dart';
import 'scene_sounds.dart';

/// A picture somebody can see now. One that [anyChoice] is heard whenever the
/// sound is on; the others only when their [kind] was chosen.
typedef SceneSpot = ({
  SceneSoundChoice kind,
  String? sceneryId,
  bool anyChoice,
});

/// Read only when there is something to play.
final sceneSoundPlayerProvider = Provider<SceneSoundPlayer>((ref) {
  final player = SceneSoundPlayer();
  ref.onDispose(player.dispose);
  return player;
});

final sceneSoundProvider =
    NotifierProvider<SceneSoundController, SceneSoundChoice>(
        SceneSoundController.new);

/// Decides which clip is heard: the choice remembered on this device, the
/// pictures in view (see [show]), and whether the app itself is in view.
class SceneSoundController extends Notifier<SceneSoundChoice> {
  static const key = 'scene_sound_choice';

  /// Somebody who looks through the shop does not need every clip.
  static const settle = Duration(milliseconds: 400);

  final _spots = <Object, SceneSpot>{};
  SceneClip? _clip;
  Timer? _wait;
  bool _inFront = true;
  bool _playing = false;
  bool _chosen = false;
  bool _disposed = false;

  /// Counts the clips asked for, so that a late one stays quiet.
  int _turn = 0;

  @override
  SceneSoundChoice build() {
    final lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    ref.onDispose(() {
      _disposed = true;
      _wait?.cancel();
      lifecycle.dispose();
    });
    if (WidgetsBinding.instance.lifecycleState case final now?) {
      _onLifecycle(now);
    }
    unawaited(_restore());
    return SceneSoundChoice.off;
  }

  Future<void> _restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved =
          SceneSoundChoice.values.asNameMap()[preferences.getString(key)];
      if (_disposed || _chosen || saved == null) return;
      state = saved;
      _sync();
    } catch (error) {
      debugPrint('Scene sound choice not loaded: ${error.runtimeType}');
    }
  }

  Future<void> choose(SceneSoundChoice choice) async {
    _chosen = true;
    state = choice;
    // At once, as browsers allow the first sound only during a tap.
    _sync(now: true);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, choice.name);
    } catch (error) {
      // The choice still applies to this session.
      debugPrint('Scene sound choice not saved: ${error.runtimeType}');
    }
  }

  /// Tells what [owner] shows now, or null when nobody can see it. May be
  /// called while widgets are built.
  void show(Object owner, SceneSpot? spot) {
    if (_spots[owner] == spot) return;
    spot == null ? _spots.remove(owner) : _spots[owner] = spot;
    // One page may leave and the next one come in the same frame.
    scheduleMicrotask(_sync);
  }

  /// `inactive` changes nothing: a browser reports it for a window that only
  /// lost the keyboard, and some report it after `hidden`.
  void _onLifecycle(AppLifecycleState app) {
    if (app == AppLifecycleState.inactive) return;
    _inFront = app == AppLifecycleState.resumed;
    scheduleMicrotask(_sync);
  }

  SceneClip? get _wanted {
    if (!_inFront || state == SceneSoundChoice.off) return null;
    for (final spot in _spots.values) {
      if (spot.anyChoice || spot.kind == state) {
        return sceneClipFor(spot.kind, spot.sceneryId);
      }
    }
    return null;
  }

  void _sync({bool now = false}) {
    if (_disposed) return;
    final clip = _wanted;
    if (clip == _clip) return;
    _clip = clip;
    _turn++;
    _wait?.cancel();
    if (_playing) {
      _playing = false;
      ref.read(sceneSoundPlayerProvider).stop();
    }
    if (clip == null) return;
    if (now) {
      unawaited(_play(clip));
    } else {
      _wait = Timer(settle, () => _play(clip));
    }
  }

  Future<void> _play(SceneClip clip) async {
    final turn = _turn;
    _playing = true;
    final player = ref.read(sceneSoundPlayerProvider);
    try {
      await player.play(clip, wanted: () => turn == _turn && !_disposed);
    } catch (error) {
      // Only decoration, so nobody is told. The next page tries again.
      debugPrint('Scene sound unavailable: ${error.runtimeType}');
      if (turn == _turn && !_disposed) player.stop();
    }
  }
}
