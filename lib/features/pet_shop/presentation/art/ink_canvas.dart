import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// Flat fill plus ink outline: the shared drawing language for shop art.
class InkCanvas {
  InkCanvas(this.canvas, {this.stroke = 3.4});

  final Canvas canvas;
  final double stroke;

  void path(Path path, Color fill, {double? width, bool outline = true}) {
    canvas.drawPath(path, Paint()..color = fill);
    if (outline) canvas.drawPath(path, _pen(width));
  }

  void oval(Offset center, double rx, double ry, Color fill,
      {double? width, bool outline = true}) {
    path(
      Path()
        ..addOval(
            Rect.fromCenter(center: center, width: rx * 2, height: ry * 2)),
      fill,
      width: width,
      outline: outline,
    );
  }

  void box(Rect rect, double radius, Color fill,
      {double? width, bool outline = true}) {
    path(
      Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
      fill,
      width: width,
      outline: outline,
    );
  }

  /// A thick limb: ink underlay, then a slightly thinner coloured line.
  void limb(Path line, double width, Color fill) {
    canvas
      ..drawPath(line, _line(width + stroke * 2, AppColors.ink))
      ..drawPath(line, _line(width, fill));
  }

  void line(Path line, {double? width, Color color = AppColors.ink}) {
    canvas.drawPath(line, _line(width ?? stroke, color));
  }

  void rotated(Offset pivot, double radians, VoidCallback draw) {
    canvas
      ..save()
      ..translate(pivot.dx, pivot.dy)
      ..rotate(radians)
      ..translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  Paint _pen(double? width) => Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width ?? stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  static Paint _line(double width, Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;
}
