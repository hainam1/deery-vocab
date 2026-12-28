import 'package:capy_vocab/core/services/gemini_vision_service.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_connector_geometry.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_placement_solver.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_size_measurer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fixtures/task13b_jacket_layout.dart';
import '../fixtures/wardrobe_words.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returns every word in its own order, inside the photo', () {
    for (final (canvas, boxes) in [
      (const Size(400, 800), wardrobeNormalizedBoxes),
      (const Size(400, 400), _topEdgeWardrobeBoxes),
      (const Size(300, 300), _smallCanvasBoxes),
    ]) {
      final words = _wardrobe(boxes);
      final placed = _solve(words, canvas);
      expect(placed.map((label) => label.word), words);
      for (final (index, label) in placed.indexed) {
        _expectInside(label.labelRect, canvas);
        expect(label.anchorBox.left,
            closeTo(boxes[index].left * canvas.width, 1e-6));
        expect(
          label.anchorBox.bottom,
          closeTo(boxes[index].bottom * canvas.height, 1e-6),
        );
      }
    }
  });

  test('labels and the arrows that are painted keep clear of each other', () {
    for (final (canvas, boxes) in [
      (const Size(400, 800), wardrobeNormalizedBoxes),
      (const Size(400, 400), wardrobeNormalizedBoxes),
      (const Size(400, 400), _topEdgeWardrobeBoxes),
      (const Size(300, 300), _smallCanvasBoxes),
    ]) {
      _expectNoClash(_solve(_wardrobe(boxes), canvas));
    }
    _expectNoClash(
      _solve(
        [
          for (final (index, word) in task13bJacketWords.indexed)
            _word(word.word, task13bJacketNormalizedBoxes[index]),
        ],
        task13bJacketCanvasSize,
      ),
    );
  });

  test('a label stands beside its object when there is room', () {
    final placed = _solve(
      [_word('cup', const Rect.fromLTWH(.4, .4, .2, .2))],
      const Size(400, 400),
    ).single;
    expect(placed.quality, PlacementQuality.ideal);
    // It may touch the object, not lie on it.
    expect(
      placed.labelRect.deflate(1e-6).overlaps(placed.anchorBox),
      isFalse,
    );
    expect(placed.route!.to, placed.anchorBox.center);
  });

  test('the arrow ends at the spot the scan gave, which stays visible', () {
    // The middle of a ring-shaped object shows the background.
    const box = Rect.fromLTWH(.2, .2, .6, .6);
    final placed = _solve(
      [_word('wreath', box, point: const Offset(.25, .5))],
      const Size(400, 400),
    ).single;
    expect(placed.route!.to, const Offset(100, 200));
    expect(placed.labelRect.contains(const Offset(100, 200)), isFalse);
  });

  test('a small object on a big one keeps its middle and its arrow', () {
    final placed = _solve(
      [
        _word('wardrobe', const Rect.fromLTWH(.1, .05, .8, .9)),
        _word('jacket', const Rect.fromLTWH(.6, .2, .2, .2)),
      ],
      const Size(400, 500),
    );
    final [wardrobe, jacket] = placed;
    expect(wardrobe.labelRect.contains(jacket.route!.to), isFalse);
    expect(jacket.labelRect.contains(wardrobe.route!.to), isFalse);
    _expectNoClash(placed);
  });

  test('without a full box the object is estimated from its middle', () {
    const words = [
      VocabDetection(
        word: 'cup',
        phonetic: '/kʌp/',
        meaning: 'cái cốc',
        x: .45,
        y: .45,
        w: .1,
        h: .1,
      ),
    ];
    final placed = _solve(words, const Size(400, 400)).single;
    expect(placed.anchorBox.left, closeTo(120, 1e-6));
    expect(placed.anchorBox.right, closeTo(280, 1e-6));
    expect(
      placed.labelRect.deflate(1e-6).overlaps(placed.anchorBox),
      isFalse,
    );
  });

  test('a flat photo gets the compact card, even one that is too flat', () {
    final words = [_word('cup', const Rect.fromLTWH(.4, .1, .1, .8))];
    final full = const LabelSizeMeasurer().measure(words.single, _fullStyle);
    final compact =
        const LabelSizeMeasurer().measure(words.single, _compactStyle);
    expect(compact.height, lessThan(full.height));

    for (final height in [compact.height + 1, compact.height - 5]) {
      final placed = _solve(words, Size(400, height)).single;
      expect(placed.quality, PlacementQuality.fallbackSmallerFont);
      expect(placed.labelRect.size.height, closeTo(compact.height, 1e-6));
      expect(placed.labelRect.top, greaterThanOrEqualTo(0));
    }
  });

  test('a photo with no room left marks the labels that clash', () {
    final words = [
      for (var index = 0; index < 12; index++)
        _word('refrigerator $index', const Rect.fromLTWH(.4, .4, .2, .2)),
    ];
    final placed = _solve(words, const Size(120, 90));
    expect(placed, hasLength(12));
    expect(
      placed.map((label) => label.quality),
      contains(PlacementQuality.fallbackEdge),
    );
  });

  test('the same words always give the same layout', () {
    List<Object> layout() => [
          for (final label
              in _solve(_wardrobe(_topEdgeWardrobeBoxes), const Size(400, 400)))
            (label.labelRect, label.quality, label.route!.sampledPoints.first),
        ];
    expect(layout(), layout());
  });

  test('fifteen words are placed quickly, sixteen are refused', () {
    final words = [
      for (final (index, box) in _benchmarkBoxes15.indexed)
        _word('word $index', box),
    ];
    _solve(words, const Size(400, 800));
    final watch = Stopwatch()..start();
    for (var run = 0; run < 5; run++) {
      expect(_solve(words, const Size(400, 800)), hasLength(15));
    }
    debugPrint('SOLVER_PERFORMANCE N=15 average='
        '${(watch.elapsedMilliseconds / 5).toStringAsFixed(1)}ms');
    // Far above what it takes; it only catches a layout that got out of hand.
    expect(watch.elapsedMilliseconds / 5, lessThan(400));

    expect(
      () => _solve([...words, _word('more', _benchmarkBoxes15.first)],
          const Size(400, 800)),
      throwsArgumentError,
    );
  });

  test('an unusable box or photo is refused', () {
    const flat = VocabDetection(
      word: 'line',
      phonetic: '',
      meaning: '',
      x: .1,
      y: .1,
      w: 0,
      h: .1,
    );
    expect(() => _solve([flat], const Size(400, 400)), throwsArgumentError);
    expect(
      () => _solve([_word('cup', _benchmarkBoxes15.first)], Size.zero),
      throwsArgumentError,
    );
    expect(_solve(const [], const Size(400, 400)), isEmpty);
  });
}

List<PlacedLabel> _solve(List<VocabDetection> words, Size canvas) => solve(
      words: words,
      labelSizes: const LabelSizeMeasurer().measureAll(words, _fullStyle),
      compactLabelSizes:
          const LabelSizeMeasurer().measureAll(words, _compactStyle),
      canvasSize: canvas,
    );

VocabDetection _word(String word, Rect box, {Offset? point}) => VocabDetection(
      word: word,
      phonetic: '/$word/',
      meaning: 'nghĩa',
      x: box.center.dx - box.width / 8,
      y: box.center.dy - box.height / 8,
      w: box.width / 4,
      h: box.height / 4,
      fullBox: box,
      point: point,
    );

List<VocabDetection> _wardrobe(List<Rect> boxes) => [
      for (final (index, box) in boxes.indexed)
        _word(wardrobeWords[index].word, box),
    ];

void _expectInside(Rect rect, Size canvas) {
  expect(rect.left, greaterThanOrEqualTo(-1e-6));
  expect(rect.top, greaterThanOrEqualTo(-1e-6));
  expect(rect.right, lessThanOrEqualTo(canvas.width + 1e-6));
  expect(rect.bottom, lessThanOrEqualTo(canvas.height + 1e-6));
}

void _expectNoClash(List<PlacedLabel> placed) {
  for (final (index, first) in placed.indexed) {
    for (final second in placed.skip(index + 1)) {
      final names = '${first.word.word} / ${second.word.word}';
      expect(
        first.labelRect.deflate(1e-6).overlaps(second.labelRect),
        isFalse,
        reason: 'labels $names',
      );
      expect(
        connectorRoutesIntersect(first.route!, second.route!),
        isFalse,
        reason: 'arrows $names',
      );
      for (final (arrow, label) in [(first, second), (second, first)]) {
        expect(
          connectorRouteIntersectsRect(
            route: arrow.route!,
            rect: label.labelRect,
          ),
          isFalse,
          reason: 'arrow through label $names',
        );
      }
    }
  }
}

const _fullStyle = LabelStyleConfig(
  badgeTextStyle: TextStyle(fontSize: 7, fontWeight: FontWeight.w700),
  badgeWidth: 16,
  badgeHeight: 16,
  wordStyle: TextStyle(fontSize: 7, fontWeight: FontWeight.w700),
  phoneticStyle: TextStyle(fontSize: 6, fontStyle: FontStyle.italic),
  meaningStyle: TextStyle(fontSize: 7),
  padding: LabelPaddingConfig(horizontal: 6, vertical: 4, bottom: 7),
  mode: LabelCardMode.full,
  lineSpacing: 1,
);

const _compactStyle = LabelStyleConfig(
  badgeTextStyle: TextStyle(fontSize: 7, fontWeight: FontWeight.w700),
  badgeWidth: 16,
  badgeHeight: 16,
  wordStyle: TextStyle(fontSize: 6, fontWeight: FontWeight.w700),
  phoneticStyle: TextStyle(fontSize: 6, fontStyle: FontStyle.italic),
  meaningStyle: TextStyle(fontSize: 6),
  padding: LabelPaddingConfig(horizontal: 4, vertical: 2, bottom: 5),
  mode: LabelCardMode.compact,
  lineSpacing: 0,
);

const _topEdgeWardrobeBoxes = [
  Rect.fromLTWH(
    0.32687691582472977,
    0.014725803827084737,
    0.12079117096763625,
    0.31434780933607609,
  ),
  Rect.fromLTWH(
    0.13197271504842639,
    0.55020576595127879,
    0.078196816987237988,
    0.094657909291416709,
  ),
  Rect.fromLTWH(
    0.083916929541461002,
    0.49838471513620725,
    0.053771440903115267,
    0.077669864258365695,
  ),
  Rect.fromLTWH(
    0.64007498069133062,
    0.063596937811099805,
    0.059904548872090180,
    0.10401657602531873,
  ),
  Rect.fromLTWH(
    0.076673911974644113,
    0.31884273787374739,
    0.11185692860103875,
    0.14101043509416733,
  ),
  Rect.fromLTWH(
    0.73865839513094511,
    0.17978938647035467,
    0.055450457907693984,
    0.087806630549410430,
  ),
  Rect.fromLTWH(
    0.34066237791701526,
    0.12681202419714596,
    0.11711410817272860,
    0.085750549278224258,
  ),
  Rect.fromLTWH(
    0.79986073235722843,
    0.36888753151140941,
    0.080130305983839856,
    0.066577278046346500,
  ),
  Rect.fromLTWH(
    0.28101243913621010,
    0.17482819190230292,
    0.099737735833604457,
    0.13323041006913700,
  ),
  Rect.fromLTWH(
    0.78191107018810846,
    0.15636906389397609,
    0.10650378208236133,
    0.11875626682572077,
  ),
  Rect.fromLTWH(
    0.031101135515714952,
    0.28269591943837358,
    0.066750009658612747,
    0.11416637708982252,
  ),
  Rect.fromLTWH(
    0.73769386097062306,
    0.21051813641196712,
    0.070887553216704036,
    0.069884842012384679,
  ),
];

const _smallCanvasBoxes = [
  Rect.fromLTWH(0.04, 0.04, 0.10, 0.10),
  Rect.fromLTWH(0.32, 0.05, 0.10, 0.10),
  Rect.fromLTWH(0.62, 0.04, 0.10, 0.10),
  Rect.fromLTWH(0.83, 0.07, 0.10, 0.10),
  Rect.fromLTWH(0.05, 0.37, 0.10, 0.10),
  Rect.fromLTWH(0.34, 0.36, 0.10, 0.10),
  Rect.fromLTWH(0.63, 0.38, 0.10, 0.10),
  Rect.fromLTWH(0.84, 0.36, 0.10, 0.10),
  Rect.fromLTWH(0.04, 0.72, 0.10, 0.10),
  Rect.fromLTWH(0.33, 0.70, 0.10, 0.10),
  Rect.fromLTWH(0.62, 0.72, 0.10, 0.10),
  Rect.fromLTWH(0.84, 0.70, 0.10, 0.10),
];

const _benchmarkBoxes15 = [
  Rect.fromLTWH(0.06, 0.08, 0.08, 0.08),
  Rect.fromLTWH(0.25, 0.08, 0.08, 0.08),
  Rect.fromLTWH(0.44, 0.08, 0.08, 0.08),
  Rect.fromLTWH(0.63, 0.08, 0.08, 0.08),
  Rect.fromLTWH(0.82, 0.08, 0.08, 0.08),
  Rect.fromLTWH(0.06, 0.43, 0.08, 0.08),
  Rect.fromLTWH(0.25, 0.43, 0.08, 0.08),
  Rect.fromLTWH(0.44, 0.43, 0.08, 0.08),
  Rect.fromLTWH(0.63, 0.43, 0.08, 0.08),
  Rect.fromLTWH(0.82, 0.43, 0.08, 0.08),
  Rect.fromLTWH(0.06, 0.78, 0.08, 0.08),
  Rect.fromLTWH(0.25, 0.78, 0.08, 0.08),
  Rect.fromLTWH(0.44, 0.78, 0.08, 0.08),
  Rect.fromLTWH(0.63, 0.78, 0.08, 0.08),
  Rect.fromLTWH(0.82, 0.78, 0.08, 0.08),
];
