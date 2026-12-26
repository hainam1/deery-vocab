import 'dart:async';

import 'package:capy_vocab/features/scene_sound/player/scene_sound_player.dart';
import 'package:capy_vocab/features/scene_sound/scene_sounds.dart';

/// Loads nothing and writes down what would be heard.
class FakeSceneSoundPlayer implements SceneSoundPlayer {
  /// Every file that would have been loaded.
  final asked = <String>[];

  /// What is heard now.
  String? playing;
  int stops = 0;

  /// Clips that answer only when their completer does.
  final slow = <String, Completer<void>>{};

  @override
  Future<void> play(
    SceneClip clip, {
    required bool Function() wanted,
  }) async {
    asked.add(clip.name);
    await slow[clip.name]?.future;
    if (wanted()) playing = clip.name;
  }

  @override
  void stop() {
    stops++;
    playing = null;
  }

  @override
  Future<void> dispose() async {}
}
