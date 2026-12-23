// How the strokes of a drawing get onto a canvas, moving or not.

import 'package:flutter/widgets.dart';

/// The units of the square the drawings are made on.
const _grid = 24.0;
final _paths = <String, Path>{};

/// Facets stay crisp: corners up to about 74 degrees keep their point, wider
/// ones are cut flat.
const double _miterLimit = 1.25;

/// The path [d] describes, parsed once.
Path strokePath(String d) => _paths[d] ??= _parse(d);

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.miter
  ..strokeMiterLimit = _miterLimit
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

final _command = RegExp('([MLCZ])([^MLCZ]*)');

Path _parse(String d) {
  final path = Path();
  for (final m in _command.allMatches(d)) {
    final v = [
      for (final n in m[2]!.split(' '))
        if (n.isNotEmpty) double.parse(n),
    ];
    switch ((m[1], v)) {
      case ('M', [final x, final y]):
        path.moveTo(x, y);
      case ('L', [final x, final y]):
        path.lineTo(x, y);
      case ('C', [final a, final b, final c, final e, final x, final y]):
        path.cubicTo(a, b, c, e, x, y);
      case ('Z', []):
        path.close();
      default:
        throw FormatException('Unknown path command', d);
    }
  }
  return path;
}
