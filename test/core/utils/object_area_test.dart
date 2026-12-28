import 'dart:ui';

import 'package:capy_vocab/core/services/gemini_vision_service.dart';
import 'package:capy_vocab/core/utils/object_area.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectRect(Rect actual, Rect expected) {
    for (final (a, b) in [
      (actual.left, expected.left),
      (actual.top, expected.top),
      (actual.right, expected.right),
      (actual.bottom, expected.bottom),
    ]) {
      expect(a, closeTo(b, .0061), reason: '$actual is not $expected');
    }
  }

  test('grows the middle back to the object the server shrank', () {
    // What the scan function makes of these full boxes.
    for (final (core, full) in const [
      ((434, 389, 177, 174), Rect.fromLTWH(.169, .127, .707, .697)),
      ((375, 375, 250, 250), Rect.fromLTWH(0, 0, 1, 1)),
      ((938, 875, 25, 50), Rect.fromLTWH(.9, .8, .1, .2)),
    ]) {
      final (x, y, w, h) = core;
      expectRect(
        estimateObjectBox(
          Rect.fromLTWH(x / 1000, y / 1000, w / 1000, h / 1000),
        ),
        full,
      );
    }
  });

  test('older scans kept half of each side', () {
    const core = Rect.fromLTWH(.45, .45, .1, .1);
    expectRect(
      estimateObjectBox(core, scannedAt: DateTime.utc(2026, 8, 20)),
      const Rect.fromLTWH(.4, .4, .2, .2),
    );
    expectRect(
      estimateObjectBox(core, scannedAt: DateTime.utc(2026, 9)),
      const Rect.fromLTWH(.3, .3, .4, .4),
    );
    // Four times this box leaves the photo, so it was not shrunk that much.
    expectRect(
      estimateObjectBox(const Rect.fromLTWH(.1, .1, .2, .2)),
      const Rect.fromLTWH(0, 0, .4, .4),
    );
    const whole = Rect.fromLTWH(0, 0, 1, 1);
    expect(estimateObjectBox(whole), whole);
  });

  test('the estimate never leaves the photo', () {
    for (var i = 0; i < 400; i++) {
      final w = .01 + (i % 20) * .049, h = .01 + (i ~/ 20) * .049;
      final box = estimateObjectBox(Rect.fromLTWH(1 - w, 0, w, h));
      expect(box.left >= 0 && box.top >= 0, isTrue);
      expect(box.right <= 1.0000001 && box.bottom <= 1.0000001, isTrue);
    }
  });

  group('scan answer', () {
    Map<String, dynamic> answer([Map<String, dynamic> extra = const {}]) => {
          'number': 1,
          'word': 'laptop',
          'phonetic': '/x/',
          'meaning_vi': 'máy tính',
          'box': {'x': 434, 'y': 389, 'w': 177, 'h': 174},
          ...extra,
        };
    const full = {'x': 169, 'y': 127, 'w': 707, 'h': 697};

    test('reads the full box and the spot, and writes them back', () {
      final word = VocabDetection.fromJson(
        answer({
          'full_box': full,
          'point': {'x': 200, 'y': 800},
        }),
      );
      expectRect(word.objectBox, const Rect.fromLTWH(.169, .127, .707, .697));
      expect(word.arrowTarget, const Offset(.2, .8));
      expect(word.x, .434);
      final copy = VocabDetection.fromJson(word.withNumber(3).toJson());
      expect(copy.fullBox, word.fullBox);
      expect(copy.point, word.point);
      expect(copy.number, 3);
    });

    test('an older or damaged answer still gives an object and a target', () {
      for (final extra in <Map<String, dynamic>>[
        {},
        {'full_box': null},
        {'full_box': 'no'},
        {
          'full_box': {'x': 900, 'y': 0, 'w': 200, 'h': 10},
        },
        {
          'full_box': {'x': 1, 'y': 1, 'w': 0, 'h': 10},
        },
      ]) {
        final word = VocabDetection.fromJson(
          answer({
            ...extra,
            'point': {'x': 200, 'y': 800},
          }),
        );
        expect(word.fullBox, isNull);
        expect(word.point, isNull);
        expectRect(word.objectBox, const Rect.fromLTWH(.169, .127, .707, .697));
        expect(word.arrowTarget, word.objectBox.center);
      }
      final outside = VocabDetection.fromJson(
        answer({
          'full_box': full,
          'point': {'x': 1, 'y': 1},
        }),
      );
      expect(outside.fullBox, isNotNull);
      expect(outside.point, isNull);
    });
  });
}
