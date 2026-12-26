// An artwork made of named parts, the states it can be in and what it can
// play. The web kit's twin is motion-art.ts.

import 'package:flutter/widgets.dart';

/// Where a part is, as changes from its drawing: scaled, then turned around
/// its pivot, then moved. Moves are in view box units, turns in degrees
/// clockwise.
class PartPose {
  const PartPose({
    this.x = 0,
    this.y = 0,
    this.rotate = 0,
    double scale = 1,
    double? scaleX,
    double? scaleY,
    this.opacity = 1,
    this.drawn = 1,
  }) : scaleX = scaleX ?? scale,
       scaleY = scaleY ?? scale;
  final double x;
  final double y;
  final double rotate;
  final double scaleX;
  final double scaleY;
  final double opacity;

  /// How much of the line is there, from its start. At 0 there is nothing.
  final double drawn;

  static const channels = 7;
  static const _shares = 5;

  /// Whether a channel is a share. It must not bounce: something faded out
  /// would flicker back.
  static bool isShare(int channel) => channel >= _shares;

  List<double> get values => [x, y, rotate, scaleX, scaleY, opacity, drawn];

  PartPose.of(List<double> v)
    : this(
        x: v[0],
        y: v[1],
        rotate: v[2],
        scaleX: v[3],
        scaleY: v[4],
        opacity: v[5],
        drawn: v[6],
      );

  static PartPose lerp(PartPose a, PartPose b, double t) => PartPose.of([
    for (final (i, from) in a.values.indexed) from + (b.values[i] - from) * t,
  ]);

  /// This with [action] on top: moves and turns add up, the rest multiplies.
  PartPose under(PartPose action) => PartPose(
    x: x + action.x,
    y: y + action.y,
    rotate: rotate + action.rotate,
    scaleX: scaleX * action.scaleX,
    scaleY: scaleY * action.scaleY,
    opacity: opacity * action.opacity,
    drawn: drawn * action.drawn,
  );
}

/// What a line or a fill is painted in: one of the two colours the caller
/// gives, or a colour of its own.
class PartColor {
  const PartColor.own(Color this._own) : _accent = false;
  const PartColor._role(this._accent) : _own = null;
  static const ink = PartColor._role(false);
  static const accent = PartColor._role(true);

  final Color? _own;
  final bool _accent;

  Color pick({required Color ink, required Color accent}) =>
      _own ?? (_accent ? accent : ink);
}

/// One path of a [MotionData]: a line, a filled shape or both.
class MotionPart {
  const MotionPart(
    this.d, {
    this.fill,
    this.stroke,
    this.width = 0,
    this.small,
    this.smallWidth,
    this.pivot,
  });
  final String d;
  final PartColor? fill;
  final PartColor? stroke;

  /// Of the line, when there is a [stroke].
  final double width;

  /// The outline and line width of the small drawing, where they differ.
  final String? small;
  final double? smallWidth;

  /// The point the part turns and scales around; the middle of the view box
  /// when left out.
  final Offset? pivot;
}

/// A state of a [MotionData], and how it is entered from any other one. A part
/// that is not named is where it was drawn.
class MotionState {
  const MotionState({this.set = const {}, this.spring, this.delays = const {}});
  final Map<String, PartPose> set;

  /// Null uses the art's own.
  final SpringDescription? spring;
  final Map<String, Duration> delays;
}

/// How a part gets from one key to the next: CSS's curves of the same names,
/// each a bezier through ([x1], 0) and ([x2], 1).
enum MotionEasing {
  linear(0, 1),
  easeIn(_slowStart, 1),
  easeOut(0, _slowEnd),
  easeInOut(_slowStart, _slowEnd);

  const MotionEasing(this.x1, this.x2);
  final double x1;
  final double x2;

  static const _slowStart = .42;
  static const _slowEnd = .58;

  /// How often each of the two inner points of a cubic bezier counts.
  static const _inner = 3;

  /// Halvings until the place on the curve is exact to a ten-millionth. The
  /// curves of the framework stop within a thousandth, which is a degree in a
  /// full turn.
  static const _halvings = 24;

  double at(double x) {
    if (this == linear || x <= 0 || x >= 1) return x;
    double bezier(double a, double b, double t) =>
        t * (_inner * (1 - t) * (a * (1 - t) + b * t) + t * t);
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < _halvings; i++) {
      final middle = (low + high) / 2;
      if (bezier(x1, x2, middle) < x) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return bezier(0, 1, (low + high) / 2);
  }
}

/// A [pose] at [t], from 0 to 1, and the way from there to the next one.
class MotionKey {
  const MotionKey(this.t, this.pose, [this.easing = MotionEasing.easeInOut]);
  final double t;
  final PartPose pose;
  final MotionEasing easing;
}

/// Something that plays on top of the state: once, ending where it began, or
/// as a loop.
class MotionAction {
  const MotionAction(this.duration, this.parts);
  final Duration duration;
  final Map<String, List<MotionKey>> parts;

  /// The pose of [part] at [t].
  PartPose at(String part, double t) {
    final keys = parts[part];
    if (keys == null) return const PartPose();
    final next = keys.indexWhere((key) => key.t > t);
    if (next < 1) return (next == 0 ? keys.first : keys.last).pose;
    final before = keys[next - 1];
    final after = keys[next];
    return PartPose.lerp(
      before.pose,
      after.pose,
      before.easing.at((t - before.t) / (after.t - before.t)),
    );
  }
}

/// The view box of a file that names none, and of every icon.
const _grid = Rect.fromLTWH(0, 0, 24, 24);

/// Named parts, in paint order, the states they move between and what they can
/// play.
class MotionData {
  const MotionData({
    this.name = '',
    this.viewBox = _grid,
    this.cap = StrokeCap.round,
    this.join = StrokeJoin.miter,
    this.miterLimit = miter,
    required this.spring,
    required this.parts,
    this.initial = 'rest',
    required this.states,
    this.actions = const {},
    this.loops = const {},
  });

  /// Corners up to about 74 degrees keep their point, wider ones are cut flat.
  static const miter = 1.25;

  final String name;
  final Rect viewBox;
  final StrokeCap cap;
  final StrokeJoin join;
  final double miterLimit;
  final SpringDescription spring;
  final Map<String, MotionPart> parts;
  final String initial;
  final Map<String, MotionState> states;
  final Map<String, MotionAction> actions;
  final Map<String, MotionAction> loops;

  /// The channels of every part in [state], one part after the other.
  List<double> valuesOf(String state) => [
    for (final part in parts.keys)
      ...(states[state]!.set[part] ?? const PartPose()).values,
  ];
}
