import 'dart:io';

import 'package:capy_vocab/features/scene_sound/scene_sounds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final clips = sceneSounds.values.toSet();

  test('every scenery that is drawn has a sound, and no other', () {
    final id = RegExp(r"'((?:bg|map)_[a-z0-9]+)'");
    final drawn = {
      for (final file in Directory('lib/features/pet_shop/presentation/art')
          .listSync()
          .whereType<File>())
        for (final match in id.allMatches(file.readAsStringSync())) match[1]!,
      // The scene for every id without a drawing of its own.
      'bg_meadow',
    };
    expect(drawn.length, greaterThan(60));
    expect(sceneSounds.keys.toSet(), drawn);
  });

  test('every clip is in the app and small enough', () {
    for (final clip in clips) {
      final file = File('assets/sounds/$clip.mp3');
      expect(file.existsSync(), isTrue, reason: file.path);
      expect(file.lengthSync(), lessThanOrEqualTo(260 * 1024),
          reason: file.path);
    }
  });

  test('every clip has an exact loop length', () {
    expect(sceneClipPeriods.keys.toSet(), clips);
    for (final MapEntry(key: clip, value: period) in sceneClipPeriods.entries) {
      expect(period, inInclusiveRange(16, 32), reason: clip);
    }
  });

  test('nothing equipped or an unknown id sounds like its picture', () {
    String clip(SceneSoundChoice kind, String? id) =>
        sceneClipFor(kind, id).name;
    expect(clip(SceneSoundChoice.background, null), 'meadow');
    expect(clip(SceneSoundChoice.map, null), 'forest');
    expect(clip(SceneSoundChoice.map, 'map_from_the_future'), 'forest');
    expect(clip(SceneSoundChoice.map, 'map_tet'), 'tet');
  });
}
