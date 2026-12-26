import 'dart:io';
import 'dart:typed_data';

import 'package:capy_vocab/core/services/word_audio/word_player_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kept words stay within their space, the oldest go first', () async {
    final cache = await Directory.systemTemp.createTemp('word_player_');
    addTearDown(() => cache.delete(recursive: true));
    final player = WordPlayer(cacheFolder: () async => cache, mostBytes: 1000);
    await player.trim();
    for (var i = 0; i < 12; i++) {
      await player.save('de/$i.mp3', Uint8List(100));
      await File('${cache.path}/word_audio/de/$i.mp3')
          .setLastModified(DateTime(2026, 1, 20 - i));
    }
    // The newest is number 0.
    await player.trim();
    final kept = [
      for (var i = 0; i < 12; i++)
        if (await player.has('de/$i.mp3')) i,
    ];
    expect(kept, [0, 1, 2, 3, 4, 5, 6, 7, 8]);
    expect(await player.read('de/11.mp3'), isNull);
    expect(await player.read('de/0.mp3'), hasLength(100));
  });
}
