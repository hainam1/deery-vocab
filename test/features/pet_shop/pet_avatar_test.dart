import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:capy_vocab/features/pet_shop/presentation/art/pet_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/pet_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final everyId = [...drawablePetIds, ...specialAvatarIds];

  test('the twelve journey avatars are listed once, in order of difficulty',
      () {
    expect(specialAvatarIds, hasLength(12));
    expect(everyId.toSet(), hasLength(everyId.length));
    expect(specialAvatarIds.first, 'avt_sprout');
    expect(specialAvatarIds.last, 'avt_rainbow');
  });

  test('pets stay pets: no journey avatar can be drawn as a pet', () {
    expect(drawablePetIds, everyElement(startsWith('pet_')));
    expect(specialAvatarIds, everyElement(startsWith('avt_')));
  });

  test('a stored value leads back to the avatar it names', () {
    for (final id in everyId) {
      expect(petIdOfAvatar(petAvatarUrl(id)), id);
    }
  });

  test('anything else is not a drawn avatar', () {
    for (final url in [
      null,
      '',
      'pet:',
      'pet:avt_unknown',
      'pet:pet_unknown',
      'avt_sprout',
      'https://example.com/avt_sprout.png',
    ]) {
      expect(petIdOfAvatar(url), isNull, reason: '$url');
    }
  });

  testWidgets('every avatar fills its square, small and large', (tester) async {
    await tester.runAsync(() async {
      for (final id in everyId) {
        for (final side in [24, 200]) {
          final pixels = await _paint(id, side);
          final reason = '$id at $side px';
          // Opaque up to the corners, so rounded boxes show no gap.
          for (final (x, y) in [
            (0, 0),
            (side - 1, 0),
            (0, side - 1),
            (side - 1, side - 1),
          ]) {
            expect(pixels.getUint8((y * side + x) * 4 + 3), 255,
                reason: reason);
          }
          final colors = {
            for (var i = 0; i < side * side; i++) pixels.getUint32(i * 4),
          };
          expect(colors.length, greaterThan(20), reason: reason);
        }
      }
    });
  });

  testWidgets('a journey avatar does not look like the plain pet',
      (tester) async {
    await tester.runAsync(() async {
      final looks = <String>{};
      for (final id in everyId) {
        looks.add((await _paint(id, 48)).buffer.asUint8List().join(','));
      }
      expect(looks, hasLength(everyId.length));
    });
  });
}

Future<ByteData> _paint(String id, int side) async {
  final recorder = ui.PictureRecorder();
  PetAvatarPainter(id).paint(Canvas(recorder), Size.square(side.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(side, side);
  final data = await image.toByteData();
  image.dispose();
  picture.dispose();
  return data!;
}
