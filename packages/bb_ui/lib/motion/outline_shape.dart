// Outlines that change their shape, as points and as paths.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'chain_swing.dart';
import 'motion_data.dart';
import 'number_group.dart';

/// Into how many pieces a curve cuts the way between two points, so that a
/// chain has something to bend.
const _pieces = 12;

/// How many points a curve takes at a time.
const _cubic = 3;

/// A [MotionOutline] in motion.
class MovingOutline {
  MovingOutline(this.data, MotionState state)
    : group = NumberGroup(targetOf(data, data.shapeIn(state)));

  final MotionOutline data;

  /// The coordinates, and at the end how much of the first shape is in them.
  final NumberGroup group;
  late final double _lowest = data.lowest;

  static List<double> targetOf(MotionOutline data, String shape) => [
    ...data.shapes[shape]!,
    shape == data.shapes.keys.first ? 1 : 0,
  ];

  List<double> targetIn(MotionState state, [String? shape]) =>
      targetOf(data, shape ?? data.shapeIn(state));

  int get points => group.values.length ~/ 2;
  double get firstShare => group.values.last;

  double _y(int point) => math.min(group.values[2 * point + 1], _lowest);

  double get height {
    var (top, bottom) = (double.infinity, double.negativeInfinity);
    for (var i = 0; i < points; i++) {
      top = math.min(top, _y(i));
      bottom = math.max(bottom, _y(i));
    }
    return bottom - top;
  }
}

/// A [MovingOutline] as it is drawn: all of it or a piece, bent by a chain or
/// not. Parts and clips that draw the same share one, so its path is made once
/// for each change.
class OutlineView {
  OutlineView(this.outline, {(int, int)? span, this.swing})
    : _first = span?.$1 ?? 0,
      _last = span?.$2 ?? outline.points - 1;

  final MovingOutline outline;
  final int _first;
  final int _last;
  final ChainSwing? swing;

  late final int _length =
      (_last - _first) * (outline.data.curve ? _pieces : 1) + 1;
  late final _points = Float64List(2 * _length);

  /// The first shape, where its points hang on the chain, and where the chain
  /// has them now.
  late final Float64List _still = () {
    final shape = outline.data.shapes.values.first;
    final out = Float64List(2 * _length);
    _lay(out, (i) => shape[2 * i], (i) => shape[2 * i + 1]);
    return out;
  }();
  late final _holds = swing!.holdsOf([
    for (var i = 0; i < _still.length; i += 2) Offset(_still[i], _still[i + 1]),
  ]);
  late final _bent = Float64List(2 * _length);

  /// What [_points] and [_path] were made of.
  (int, int)? _made;
  Path? _path;

  /// The numbers of the points as they are drawn, x and y in turn. The list
  /// changes with the next frame.
  Float64List get points {
    final share = outline.firstShare;
    final bends = swing != null && !swing!.resting && share > 0;
    final version = (outline.group.version, bends ? swing!.version : -1);
    if (version == _made) return _points;
    _made = version;
    _path = null;
    final values = outline.group.values;
    _lay(_points, (i) => values[2 * i], outline._y);
    if (bends) {
      swing!.place(_holds, _bent);
      for (var i = 0; i < _points.length; i++) {
        _points[i] += share * (_bent[i] - _still[i]);
      }
    }
    return _points;
  }

  /// Puts the points of the piece into [out], with those between them on a
  /// curve.
  void _lay(
    Float64List out,
    double Function(int point) x,
    double Function(int point) y,
  ) {
    final steps = outline.data.curve ? _pieces : 1;
    for (var i = _first; i <= _last; i++) {
      final at = 2 * (i - _first) * steps;
      out[at] = x(i);
      out[at + 1] = y(i);
      if (i == _first) continue;
      final before = at - 2 * steps;
      for (var k = 1; k < steps; k++) {
        for (final c in const [0, 1]) {
          final from = out[before + c];
          out[before + 2 * k + c] = from + (out[at + c] - from) * k / steps;
        }
      }
    }
  }

  Path get path {
    final p = points;
    if (_path case final made?) return made;
    final MotionOutline(:open, :curve, :breaks) = outline.data;
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 1; i < _length; i++) {
      final at = 2 * i;
      if (curve) {
        if (i % _cubic != 0) continue;
        final [ax, ay, bx, by, x, y] = Float64List.sublistView(
          p,
          at - 2 * (_cubic - 1),
          at + 2,
        );
        path.cubicTo(ax, ay, bx, by, x, y);
      } else if (breaks.contains(i)) {
        if (!open) path.close();
        path.moveTo(p[at], p[at + 1]);
      } else {
        path.lineTo(p[at], p[at + 1]);
      }
    }
    if (!open) path.close();
    return _path = path;
  }
}

/// The inside of a few outlines together.
class OutlineClip {
  OutlineClip(this._views);
  final List<OutlineView> _views;
  List<Path> _parts = const [];
  Path _path = Path();

  Path get path {
    final parts = [for (final view in _views) view.path];
    if (listEquals(parts, _parts)) return _path;
    _parts = parts;
    _path = parts.length == 1 ? parts.single : Path();
    if (parts.length > 1) {
      for (final part in parts) {
        _path.addPath(part, Offset.zero);
      }
    }
    return _path;
  }
}
