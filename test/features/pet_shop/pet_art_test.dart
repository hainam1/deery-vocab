import 'dart:io';
import 'dart:ui' as ui;

import 'package:capy_vocab/features/pet_shop/presentation/art/accessory_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/background_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/companion_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/ink_canvas.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/map_art.dart';
import 'package:capy_vocab/features/pet_shop/presentation/art/pet_art.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Item id to slot, read from the migrations that fill the live catalog.
Map<String, String> _catalog() {
  final row = RegExp(
      r"\('([a-z_]+)', '[^']+', \d+, '(?:common|rare|epic|legendary)', '\w+', '(\w+)'");
  return {
    for (final file in Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.sql')))
      for (final match in row.allMatches(file.readAsStringSync()))
        match[1]!: match[2]!,
  };
}

void _paintMap(Canvas canvas, String id) =>
    paintInMapUnits(canvas, const Size(200, 230), 0, () {
      paintMapGround(canvas, id);
      paintMapLife(canvas, id, stillMapTime);
    });

Future<int> _pixels(void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder)..translate(30, 40));
  final image = await recorder.endRecording().toImage(280, 280);
  final data = await image.toByteData();
  image.dispose();
  return Object.hashAll(data!.buffer.asUint32List());
}

void main() {
  test('mỗi vật phẩm trong danh mục có hình riêng', () async {
    final catalog = _catalog();
    // Guards the pattern itself: 242 items minus the four skills.
    expect(catalog.length, 238);

    final seen = <int, String>{
      await _pixels((canvas) => paintPet(
            canvas,
            petId: 'an_item_this_version_does_not_know',
            pose: const PetPose(time: .6),
            loadout: const {},
          )): 'hình thay thế',
      await _pixels((canvas) =>
              paintBackground(canvas, const Size(240, 200), 'unknown', .6)):
          'nền thay thế',
      await _pixels((canvas) => _paintMap(canvas, 'unknown')):
          'bản đồ thay thế',
    };
    // Capy, the meadow and the forest are themselves the fallbacks.
    for (final MapEntry(key: id, value: slot) in catalog.entries) {
      if (const {'pet_capy', 'bg_meadow', 'map_forest'}.contains(id)) continue;
      final hash = await _pixels((canvas) => switch (slot) {
            'background' =>
              paintBackground(canvas, const Size(240, 200), id, .6),
            'map' => _paintMap(canvas, id),
            _ => paintPet(
                canvas,
                petId: slot == 'pet' ? id : 'pet_capy',
                pose: const PetPose(time: .6),
                loadout: slot == 'pet' ? const {} : {slot: id},
              ),
          });
      expect(seen[hash], isNull, reason: '$id trông giống ${seen[hash]}');
      seen[hash] = id;
    }
  });

  test('bản đồ nào cũng chuyển động', () async {
    final maps = _catalog().keys.where((id) => id.startsWith('map_'));
    expect(maps, hasLength(33));
    for (final id in maps) {
      final frames = {
        for (final time in const [1.0, 1.7, 2.9])
          await _pixels((canvas) => paintInMapUnits(canvas,
              const Size(200, 230), 0, () => paintMapLife(canvas, id, time))),
      };
      expect(frames, hasLength(3), reason: id);
    }
  });

  test('khung của từng phụ kiện ôm sát hình vẽ', () async {
    final accessories =
        _catalog().keys.where((id) => id.startsWith('acc_')).toSet();
    expect(accessoryFrames.keys.toSet(), accessories);
    for (final id in accessories) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(100, 100);
      paintAccessoryIcon(InkCanvas(canvas), id);
      final image = await recorder.endRecording().toImage(400, 420);
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      Rect? drawn;
      for (var y = 0; y < 420; y++) {
        for (var x = 0; x < 400; x++) {
          if (pixels[(y * 400 + x) * 4 + 3] <= 40) continue;
          final pixel = Rect.fromLTWH(x - 100, y - 100, 1, 1);
          drawn = drawn?.expandToInclude(pixel) ?? pixel;
        }
      }
      final frame = accessoryFrames[id]!;
      expect(drawn, isNotNull, reason: id);
      for (final gap in [
        drawn!.left - frame.left,
        drawn.top - frame.top,
        drawn.right - frame.right,
        drawn.bottom - frame.bottom,
      ]) {
        expect(gap.abs(), lessThanOrEqualTo(3), reason: '$id $drawn $frame');
      }
    }
  });

  test('mỗi hiệu ứng có biểu tượng riêng', () async {
    final effects = _catalog().keys.where((id) => id.startsWith('fx_'));
    final icons = {
      await _pixels((canvas) => paintEffectIcon(InkCanvas(canvas), 'unknown')),
      for (final id in effects)
        await _pixels((canvas) => paintEffectIcon(InkCanvas(canvas), id)),
    };
    expect(icons, hasLength(effects.length + 1));
  });
}
