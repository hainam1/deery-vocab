import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:capy_vocab/features/scene_sound/player/scene_sound_player_io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Player extends Fake implements AudioPlayer {
  final calls = <String>[];
  final contexts = <AudioContext>[];
  double level = 1;
  Completer<void>? slowSource;
  Completer<void>? slowVolume;

  @override
  set positionUpdater(PositionUpdater? value) =>
      calls.add('position ${value == null ? 'off' : 'on'}');
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async => calls.add(mode.name);
  @override
  Future<void> setAudioContext(AudioContext ctx) async => contexts.add(ctx);
  @override
  Future<void> setSource(Source source) async {
    calls.add((source as AssetSource).path);
    await slowSource?.future;
  }

  @override
  Future<void> setVolume(double volume) async {
    level = volume;
    await slowVolume?.future;
  }

  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> dispose() async => calls.add('dispose');
}

void main() {
  const waves = (name: 'waves', period: 20.0);

  testWidgets('loops with a fade, and steps back for other sounds',
      (tester) async {
    var made = 0;
    final phone = _Player();
    final sounds = SceneSoundPlayer(create: () {
      made++;
      return phone;
    });
    sounds.stop();
    await tester.pump();
    expect(made, 0);

    unawaited(sounds.play(waves, wanted: () => true));
    await tester.pump();
    expect(phone.calls, ['position off', 'loop', 'sounds/waves.mp3', 'resume']);
    expect(phone.level, 0);
    expect(phone.contexts.single.android.audioFocus, AndroidAudioFocus.none);
    expect(phone.contexts.single.iOS.category, AVAudioSessionCategory.ambient);
    await tester.pump(const Duration(milliseconds: 300));
    expect(phone.level, closeTo(.125, .01));
    await tester.pump(const Duration(milliseconds: 300));
    expect(phone.level, .25);

    sounds.stop();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(phone.level, 0);
    expect(phone.calls.last, 'pause');

    // The same clip again needs no loading.
    unawaited(sounds.play(waves, wanted: () => true));
    await tester.pump();
    expect(
        phone.calls.where((call) => call == 'sounds/waves.mp3'), hasLength(1));
    expect(phone.calls.last, 'resume');
    await sounds.dispose();
    expect(made, 1);
  });

  testWidgets('a clip nobody waits for any more is not started',
      (tester) async {
    final phone = _Player()..slowSource = Completer();
    final sounds = SceneSoundPlayer(create: () => phone);
    var wanted = true;
    unawaited(sounds.play(waves, wanted: () => wanted));
    await tester.pump();
    wanted = false;
    sounds.stop();
    phone.slowSource!.complete();
    await tester.pump();
    expect(phone.calls, isNot(contains('resume')));
    await sounds.dispose();
  });

  testWidgets('an iPhone reads words with its usual setting afterwards',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final phone = _Player();
    final sounds = SceneSoundPlayer(create: () => phone);
    unawaited(sounds.play(waves, wanted: () => true));
    await tester.pump();
    sounds.stop();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    debugDefaultTargetPlatformOverride = null;
    expect(phone.contexts.map((context) => context.iOS.category), [
      AVAudioSessionCategory.ambient,
      AVAudioSessionCategory.playback,
    ]);
    await sounds.dispose();
  });

  testWidgets('leaving during volume setup cancels playback', (tester) async {
    final phone = _Player()..slowVolume = Completer();
    final sounds = SceneSoundPlayer(create: () => phone);
    var wanted = true;
    unawaited(sounds.play(waves, wanted: () => wanted));
    await tester.pump();
    expect(phone.level, 0);
    wanted = false;
    phone.slowVolume!.complete();
    await tester.pump();
    expect(phone.calls, isNot(contains('resume')));
    await sounds.dispose();
  });
}
