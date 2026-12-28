import 'dart:math' as math;

import 'package:capy_vocab/core/services/gemini_vision_service.dart';
import 'package:capy_vocab/features/ai_scan/presentation/widgets/vocab_canvas_overlay.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_connector_geometry.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_placement_solver.dart';
import 'package:capy_vocab/features/vocab_scan/domain/label_size_measurer.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Generated photos, not real ones: they show how the layout behaves in
/// general, and say nothing about how well the model finds objects.
const _scenesPerCase = int.fromEnvironment('LAYOUT_SCENES', defaultValue: 15);

const _vocabulary = [
  ('refrigerator', '/rɪˈfrɪdʒəreɪtər/', 'tủ lạnh'),
  ('chair', '/tʃer/', 'cái ghế'),
  ('window', '/ˈwɪndoʊ/', 'cửa sổ'),
  ('laptop', '/ˈlæptɑːp/', 'máy tính xách tay'),
  ('cup', '/kʌp/', 'cái cốc'),
  ('desk lamp', '/ˈdesk læmp/', 'đèn bàn'),
  ('book', '/bʊk/', 'quyển sách'),
  ('potted plant', '/ˌpɑːtɪd ˈplænt/', 'cây trồng trong chậu'),
  ('keyboard', '/ˈkiːbɔːrd/', 'bàn phím'),
  ('curtain', '/ˈkɜːrtn/', 'rèm cửa'),
  ('backpack', '/ˈbækpæk/', 'ba lô'),
  ('shelf', '/ʃelf/', 'cái kệ'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('Nunito')
      ..addFont(rootBundle.load('assets/fonts/Nunito-Variable.ttf'));
    await font.load();
  });

  // The most a layout may cover, in percent of all labels. Wide photos leave
  // little room beside twelve objects.
  for (final (name, photo, most) in [
    ('3:4', const Size(768, 1024), (own: 3, other: 9, clash: 0)),
    ('9:16', const Size(720, 1280), (own: 3, other: 6, clash: 0)),
    ('4:3', const Size(1024, 768), (own: 10, other: 25, clash: 1)),
    ('16:9', const Size(1280, 720), (own: 15, other: 35, clash: 2)),
  ]) {
    test('labels of a $name photo leave the objects visible', () {
      for (final count in [5, 8, 12]) {
        final result = _measure(photo, count);
        debugPrint('LABEL_LAYOUT $name n=$count $result');
        expect(result.hidesTarget, 0, reason: 'an arrow end is hidden');
        expect(result.percent(result.ownObject), lessThanOrEqualTo(most.own));
        expect(
          result.percent(result.otherObject),
          lessThanOrEqualTo(most.other),
        );
        expect(result.percent(result.clashes), lessThanOrEqualTo(most.clash));
      }
    });
  }
}

class _Result {
  var labels = 0;
  var ownObject = 0;
  var ownMiddle = 0;
  var otherObject = 0;
  var hidesTarget = 0;
  var clashes = 0;
  var compact = 0;
  var arrowLength = 0.0;
  var milliseconds = 0.0;
  var slowest = 0.0;

  double percent(int count) => 100 * count / labels;

  @override
  String toString() => [
        for (final (name, count) in [
          ('own', ownObject),
          ('ownMiddle', ownMiddle),
          ('other', otherObject),
          ('target', hidesTarget),
          ('clash', clashes),
          ('compact', compact),
        ])
          '$name=${percent(count).toStringAsFixed(1)}%',
        'arrow=${(arrowLength / labels).toStringAsFixed(0)}',
        'ms=${(milliseconds / _scenesPerCase).toStringAsFixed(0)}',
        'slowest=${slowest.toStringAsFixed(0)}',
      ].join(' ');
}

_Result _measure(Size photo, int count) {
  final random = math.Random(7);
  final canvas = Size(400, 400 * photo.height / photo.width);
  const painter = VocabOverlayPainter(words: [], imageRect: Rect.zero);
  final result = _Result();
  for (var scene = 0; scene < _scenesPerCase; scene++) {
    final boxes = _randomObjects(random, count);
    final words = [
      for (final (index, box) in boxes.indexed)
        () {
          final (word, phonetic, meaning) = _vocabulary[index];
          final core = _middle(box, .25);
          return VocabDetection(
            number: index + 1,
            word: word,
            phonetic: phonetic,
            meaning: meaning,
            x: core.left,
            y: core.top,
            w: core.width,
            h: core.height,
            fullBox: box,
          );
        }(),
    ];
    final watch = Stopwatch()..start();
    final placed = solve(
      words: words,
      labelSizes:
          const LabelSizeMeasurer().measureAll(words, painter.fullStyleConfig),
      compactLabelSizes: const LabelSizeMeasurer()
          .measureAll(words, painter.compactStyleConfig),
      canvasSize: canvas,
    );
    final elapsed = watch.elapsedMicroseconds / 1000;
    result.milliseconds += elapsed;
    result.slowest = math.max(result.slowest, elapsed);

    for (final (index, label) in placed.indexed) {
      final card = painter.geometryFor(label).cardRect;
      final own = label.anchorBox;
      final others = [
        for (final (other, item) in placed.indexed)
          if (other != index) item,
      ];
      result.labels++;
      if (label.quality != PlacementQuality.ideal) result.compact++;
      if (_shared(card, own) > .15 * _area(card)) result.ownObject++;
      final middle = _middle(own, .5);
      if (_shared(card, middle) > .15 * _area(middle)) result.ownMiddle++;
      if (placed.any((item) => card.contains(item.route!.to))) {
        result.hidesTarget++;
      }
      // A label on a big object also lies on what the big object contains.
      if (others.any(
        (item) =>
            _shared(item.anchorBox, own) < .98 * _area(own) &&
            _shared(card, item.anchorBox) > .15 * _area(card),
      )) {
        result.otherObject++;
      }
      if (others.any((item) {
        final otherCard = painter.geometryFor(item).cardRect;
        return _shared(card, otherCard) > 1 ||
            connectorRouteIntersectsRect(
                route: label.route!, rect: otherCard) ||
            connectorRoutesIntersect(label.route!, item.route!);
      })) {
        result.clashes++;
      }
      result.arrowLength += (label.route!.to - label.route!.from).distance;
    }
  }
  return result;
}

/// Objects of mixed sizes. Two may overlap a little, or a small one may lie
/// wholly on a big one, like a cup on a desk.
List<Rect> _randomObjects(math.Random random, int count) {
  final objects = <Rect>[];
  var tries = 0;
  while (objects.length < count && tries++ < 4000) {
    final big = random.nextDouble() < .3;
    final width =
        big ? .3 + random.nextDouble() * .35 : .07 + random.nextDouble() * .2;
    final height =
        big ? .25 + random.nextDouble() * .35 : .07 + random.nextDouble() * .2;
    final box = Rect.fromLTWH(
      random.nextDouble() * (1 - width),
      random.nextDouble() * (1 - height),
      width,
      height,
    );
    final fits = objects.every((other) {
      final smaller = math.min(_area(other), _area(box));
      final share = _shared(other, box) / smaller;
      return share <= .25 ||
          (share > .98 && smaller < .3 * math.max(_area(other), _area(box)));
    });
    if (fits) objects.add(box);
  }
  return objects;
}

Rect _middle(Rect box, double share) => Rect.fromCenter(
      center: box.center,
      width: box.width * share,
      height: box.height * share,
    );

double _area(Rect rect) => rect.width * rect.height;

double _shared(Rect first, Rect second) {
  final shared = first.intersect(second);
  return shared.width <= 0 || shared.height <= 0 ? 0 : _area(shared);
}
