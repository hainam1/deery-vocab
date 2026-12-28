import 'dart:math' as math;
import 'dart:ui';

import '../../../core/services/gemini_vision_service.dart';
import '../../../core/utils/object_area.dart';
import 'label_connector_geometry.dart';
import 'label_size_measurer.dart';

enum PlacementQuality {
  /// The normal card.
  ideal,

  /// The compact card, clear of every other label and arrow.
  fallbackSmallerFont,

  /// The compact card in a photo too full to keep it clear of the others.
  fallbackEdge,
}

class PlacedLabel {
  const PlacedLabel({
    required this.word,
    required this.labelRect,
    required this.anchorBox,
    required this.quality,
    this.route,
  });

  final VocabDetection word;
  final Rect labelRect;

  /// The whole object this label belongs to.
  final Rect anchorBox;
  final PlacementQuality quality;

  /// The arrow that was checked against the other labels, and is painted as it
  /// is. Null for a label that [solve] did not place.
  final ConnectorRoute? route;
}

// What a position costs. The amounts only matter relative to each other; they
// were tuned on generated scenes, see label_layout_quality_test.dart.
const double _farFromObject = 14;
const double _coversOwnObject = 6;
const double _coversOtherObject = 2.5;
const double _coversObjectMiddle = 6;
const double _coversArrowTarget = 24;
const double _overLabel = 30;
const double _overLabelShare = 40;
const double _arrowThroughLabel = 20;
const double _arrowThroughArrow = 15;
const double _arrowThroughTarget = 8;
const double _arrowTooShort = 6;
const double _compactCard = 2;

const double _gapToObject = 6;
const double _columnStep = 20;
const double _rowStep = 16;
const int _maximumPasses = 3;

/// A shorter arrow is hard to see between the label and its end.
const double _shortestClearArrow = 12;

/// Places one label for each word, inside the photo unless even the compact
/// card is larger than it.
///
/// Every position is scored by what it hides and by the arrow it would really
/// get. Labels of small objects choose first; then each may move again now
/// that the others are known, until none does.
///
/// With at most 15 words ([maxGeminiVocabularyWords]) trying every position is
/// fast enough, and the same words always give the same layout.
List<PlacedLabel> solve({
  required List<VocabDetection> words,
  required List<LabelSize> labelSizes,
  required List<LabelSize> compactLabelSizes,
  required Size canvasSize,
}) {
  if (words.length > maxGeminiVocabularyWords) {
    throw ArgumentError.value(words.length, 'words', 'has too many words');
  }
  if (labelSizes.length != words.length ||
      compactLabelSizes.length != words.length) {
    throw ArgumentError('every word needs a normal and a compact size');
  }
  if (!canvasSize.isFinite || canvasSize.isEmpty) {
    throw ArgumentError.value(canvasSize, 'canvasSize', 'must be positive');
  }
  if (words.isEmpty) return const [];

  final objects = [for (final word in words) _Object(word, canvasSize)];
  final positions = [
    for (final (index, _) in words.indexed)
      _positionsFor(
        index,
        objects,
        [labelSizes[index], compactLabelSizes[index]],
        canvasSize,
      ),
  ];
  final order = [for (var index = 0; index < words.length; index++) index]
    ..sort((first, second) {
      final byArea = objects[first].area.compareTo(objects[second].area);
      return byArea != 0 ? byArea : first.compareTo(second);
    });

  // Which label chooses first decides where the search gets stuck, so it runs
  // from both ends and the cheaper layout stays.
  final layouts = [
    for (final turn in [order, order.reversed.toList(growable: false)])
      _arrange(turn, positions, objects, Offset.zero & canvasSize),
  ];
  final chosen = layouts[1].cost < layouts[0].cost - 1e-9
      ? layouts[1].chosen
      : layouts[0].chosen;

  return List.unmodifiable([
    for (final (index, word) in words.indexed)
      PlacedLabel(
        word: word,
        labelRect: chosen[index]!.position.footprint,
        anchorBox: objects[index].box,
        quality: !chosen[index]!.position.isCompact
            ? PlacementQuality.ideal
            : _clashes(index, chosen)
                ? PlacementQuality.fallbackEdge
                : PlacementQuality.fallbackSmallerFont,
        route: chosen[index]!.route,
      ),
  ]);
}

({List<_Choice?> chosen, double cost}) _arrange(
  List<int> order,
  List<List<_Position>> positions,
  List<_Object> objects,
  Rect canvas,
) {
  final chosen = List<_Choice?>.filled(order.length, null);
  var cost = 0.0;
  for (var pass = 0; pass < _maximumPasses; pass++) {
    var moved = false;
    cost = 0;
    for (final index in order) {
      final best =
          _bestChoice(index, positions[index], objects, chosen, canvas: canvas);
      moved = moved || best.position != chosen[index]?.position;
      chosen[index] = best;
      cost += best.cost;
    }
    if (!moved) break;
  }
  return (chosen: chosen, cost: cost);
}

class _Object {
  _Object(VocabDetection word, Size canvas)
      : box = _scale(word.objectBox, canvas),
        target = Offset(
          word.arrowTarget.dx * canvas.width,
          word.arrowTarget.dy * canvas.height,
        ) {
    if (!box.isFinite || box.isEmpty || !target.isFinite) {
      throw ArgumentError.value(word.word, 'word', 'has no usable box');
    }
  }

  final Rect box;

  /// Where the arrow ends.
  final Offset target;

  late final double area = box.width * box.height;
  late final Rect middle = Rect.fromCenter(
    center: box.center,
    width: box.width / 2,
    height: box.height / 2,
  );

  /// The part around the arrow's end, which nothing may hide.
  late final Rect core = Rect.fromCenter(
    center: target,
    width: math.max(box.width * objectCoreRatio, 1),
    height: math.max(box.height * objectCoreRatio, 1),
  );

  static Rect _scale(Rect box, Size canvas) => Rect.fromLTRB(
        box.left * canvas.width,
        box.top * canvas.height,
        box.right * canvas.width,
        box.bottom * canvas.height,
      );
}

/// A place where one label could go, and what it costs whatever the other
/// labels do.
class _Position {
  const _Position({
    required this.footprint,
    required this.card,
    required this.isCompact,
    required this.cost,
  });

  final Rect footprint;
  final Rect card;
  final bool isCompact;
  final double cost;
}

typedef _Choice = ({_Position position, ConnectorRoute route, double cost});

/// All places for the label of object [index], the cheapest first.
List<_Position> _positionsFor(
  int index,
  List<_Object> objects,
  List<LabelSize> sizes,
  Size canvas,
) {
  final own = objects[index].box;
  final diagonal = (Offset.zero & canvas).bottomRight.distance;
  final positions = <_Position>[];
  for (final (tier, measured) in sizes.indexed) {
    final size = Size(measured.width, measured.height);
    final isCompact = tier > 0;
    final fits = size.width <= canvas.width && size.height <= canvas.height;
    if (!fits && !isCompact) continue;
    final freeWidth = math.max(0.0, canvas.width - size.width);
    final freeHeight = math.max(0.0, canvas.height - size.height);
    final lefts = {
      for (var x = 0.0; x < freeWidth; x += _columnStep) x,
      freeWidth,
      for (final x in [
        own.left - size.width - _gapToObject,
        own.right + _gapToObject,
        own.center.dx - size.width / 2,
      ])
        x.clamp(0.0, freeWidth),
    };
    final tops = {
      for (var y = 0.0; y < freeHeight; y += _rowStep) y,
      freeHeight,
      for (final y in [
        own.top - size.height - _gapToObject,
        own.bottom + _gapToObject,
        own.center.dy - size.height / 2,
      ])
        y.clamp(0.0, freeHeight),
    };
    final geometry = measured.collisionGeometry;
    for (final left in lefts) {
      for (final top in tops) {
        final footprint = Offset(left, top) & size;
        positions.add(
          _Position(
            footprint: footprint,
            card: geometry?.cardRect.shift(
                  footprint.topLeft - geometry.footprintRect.topLeft,
                ) ??
                footprint,
            isCompact: isCompact,
            cost: (isCompact ? _compactCard : 0) +
                _farFromObject *
                    (footprint.center - own.center).distance /
                    diagonal +
                _hiddenObjects(index, footprint, objects),
          ),
        );
      }
    }
  }
  final order = [for (var i = 0; i < positions.length; i++) i]
    ..sort((first, second) {
      final byCost = positions[first].cost.compareTo(positions[second].cost);
      return byCost != 0 ? byCost : first.compareTo(second);
    });
  return [for (final i in order) positions[i]];
}

double _hiddenObjects(int index, Rect footprint, List<_Object> objects) {
  final area = footprint.width * footprint.height;
  double share(Rect part) {
    final shared = _sharedArea(footprint, part);
    return shared == 0 ? 0 : shared / math.min(area, part.width * part.height);
  }

  var cost = 0.0;
  for (final (other, object) in objects.indexed) {
    final shared = _sharedArea(footprint, object.box);
    if (shared > 0) {
      cost += (other == index ? _coversOwnObject : _coversOtherObject) *
          shared /
          area;
      cost += _coversObjectMiddle * share(object.middle);
    }
    // The target may lie outside the middle of its object.
    cost += _coversArrowTarget * share(object.core);
  }
  return cost;
}

_Choice _bestChoice(
  int index,
  List<_Position> positions,
  List<_Object> objects,
  List<_Choice?> chosen, {
  required Rect canvas,
}) {
  final others = [
    for (final (other, choice) in chosen.indexed)
      if (other != index && choice != null) choice,
  ];
  final otherCores = [
    for (final (other, object) in objects.indexed)
      if (other != index) object.core,
  ];
  final obstacles = [
    for (final other in others) other.position.footprint,
    ...otherCores,
  ];
  final otherRoutes = [for (final other in others) other.route];
  final target = Rect.fromCenter(
    center: objects[index].target,
    width: 0,
    height: 0,
  );

  _Choice? best;
  var bestCost = double.infinity;
  final current = chosen[index]?.position;
  // Where the label is now comes first: it rules out most other places.
  for (final position in [if (current != null) current].followedBy(positions)) {
    // The rest are dearer before the other labels are even looked at.
    if (position.cost >= bestCost) break;
    var cost = position.cost;
    final footprint = position.footprint;
    for (final other in others) {
      final shared = _sharedArea(footprint, other.position.footprint);
      if (shared > 0) {
        cost += _overLabel +
            _overLabelShare * shared / (footprint.width * footprint.height);
      }
      if (connectorRouteIntersectsRect(route: other.route, rect: footprint)) {
        cost += _arrowThroughLabel;
      }
    }
    if (cost >= bestCost) continue;

    final route = selectConnectorRoute(
      labelRect: position.card,
      targetBox: target,
      targetCenter: true,
      obstacleRects: obstacles,
      existingRoutes: otherRoutes,
      canvasRect: canvas,
    );
    if ((route.to - route.from).distance < _shortestClearArrow) {
      cost += _arrowTooShort;
    }
    for (final other in others) {
      if (connectorRouteIntersectsRect(
        route: route,
        rect: other.position.footprint,
      )) {
        cost += _arrowThroughLabel;
      }
      if (connectorRoutesIntersect(route, other.route)) {
        cost += _arrowThroughArrow;
      }
    }
    for (final core in otherCores) {
      if (connectorRouteIntersectsRect(route: route, rect: core)) {
        cost += _arrowThroughTarget;
      }
    }
    if (cost < bestCost) {
      bestCost = cost;
      best = (position: position, route: route, cost: cost);
    }
  }
  return best!;
}

bool _clashes(int index, List<_Choice?> chosen) {
  final own = chosen[index]!;
  for (final (other, choice) in chosen.indexed) {
    if (other == index) continue;
    if (_sharedArea(own.position.footprint, choice!.position.footprint) > 0 ||
        connectorRouteIntersectsRect(
          route: own.route,
          rect: choice.position.footprint,
        ) ||
        connectorRouteIntersectsRect(
          route: choice.route,
          rect: own.position.footprint,
        ) ||
        connectorRoutesIntersect(own.route, choice.route)) {
      return true;
    }
  }
  return false;
}

double _sharedArea(Rect first, Rect second) {
  final width =
      math.min(first.right, second.right) - math.max(first.left, second.left);
  final height =
      math.min(first.bottom, second.bottom) - math.max(first.top, second.top);
  return width <= 0 || height <= 0 ? 0 : width * height;
}
