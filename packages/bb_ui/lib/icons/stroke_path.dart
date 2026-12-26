// How the strokes of a drawing get onto a canvas, moving or not.

import 'package:flutter/widgets.dart';

import '../motion/motion_data.dart';

/// The units of the square the drawings are made on.
const _grid = 24.0;

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.miter
  ..strokeMiterLimit = MotionData.miter
  ..strokeWidth = width;

/// Runs [paint] on the drawings' grid, laid over [rect]. It gets [color]
/// opaque: strokes overlap, so a see-through colour goes on the whole at once.
void paintInk(
  Canvas canvas,
  Rect rect,
  Color color,
  void Function(Color ink) paint,
) {
  if (color.a < 1) {
    // A moving icon may swing past its box.
    final layer = rect.inflate(rect.height / 2);
    canvas.saveLayer(layer, Paint()..color = color);
  } else {
    canvas.save();
  }
  canvas
    ..translate(rect.left, rect.top)
    ..scale(rect.height / _grid);
  // The caller's own colour, opaque inside the layer.
  // ignore: bb_lints/no_raw_colors
  paint(color.withValues(alpha: 1));
  canvas.restore();
}
