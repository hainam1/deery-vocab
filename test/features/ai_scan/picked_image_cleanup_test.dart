import 'dart:io';

import 'package:capy_vocab/features/ai_scan/data/services/picked_image_cleanup_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('removes picker copies and leaves other cached files alone', () async {
    final cache = await Directory.systemTemp.createTemp('picker_cache_');
    addTearDown(() => cache.delete(recursive: true));
    Future<File> put(String path) =>
        File('${cache.path}/$path').create(recursive: true);
    final leftovers = [
      await put('scaled_100.jpg'),
      await put('02d874dd/100.jpg'), // gallery: full size, in its own folder
      await put('scaled_cam.jpg'),
      await put('cam.jpg'), // camera: full size, beside the scaled one
    ];
    final others = [await put('voice.m4a'), await put('other/200.jpg')];

    await deletePickedImageCopies(temporaryDirectory: () async => cache);

    for (final file in leftovers) {
      expect(file.existsSync(), isFalse, reason: file.path);
    }
    expect(Directory('${cache.path}/02d874dd').existsSync(), isFalse);
    for (final file in others) {
      expect(file.existsSync(), isTrue, reason: file.path);
    }
  });
}
