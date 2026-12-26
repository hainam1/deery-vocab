import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Rounded box with the app's ink outline and a hard shadow below it, for the
/// Material widgets that are styled through the theme.
class InkShape extends RoundedRectangleBorder {
  const InkShape({
    super.side = const BorderSide(color: AppColors.ink, width: 2),
    super.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.depth = 3,
  });

  /// Height of the shadow.
  final double depth;

  @override
  InkShape copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius}) =>
      InkShape(
        side: side ?? this.side,
        borderRadius: borderRadius ?? this.borderRadius,
        depth: depth,
      );

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (depth > 0 && side.style != BorderStyle.none) {
      final box = getOuterPath(rect, textDirection: textDirection);
      canvas.drawPath(
        Path.combine(
            PathOperation.difference, box.shift(Offset(0, depth)), box),
        Paint()..color = side.color,
      );
    }
    super.paint(canvas, rect, textDirection: textDirection);
  }

  @override
  bool operator ==(Object other) =>
      super == other && other is InkShape && other.depth == depth;

  @override
  int get hashCode => Object.hash(super.hashCode, depth);
}
