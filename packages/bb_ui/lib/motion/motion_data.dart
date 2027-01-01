// An artwork made of named parts, the states it can be in and what it can
// play. The web kit's twin is motion-art.ts.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/physics.dart';

import 'path_data.dart';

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

  /// What moves on the spring of a state, and what must not bounce: something
  /// faded out would flicker back.
  List<double> get place => [x, y, rotate, scaleX, scaleY];
  List<double> get shares => [opacity, drawn];

  PartPose.of(List<double> place, List<double> shares)
    : this(
        x: place[0],
        y: place[1],
        rotate: place[2],
        scaleX: place[3],
        scaleY: place[4],
        opacity: shares[0],
        drawn: shares[1],
      );

  static PartPose lerp(PartPose a, PartPose b, double t) => PartPose(
    x: a.x + (b.x - a.x) * t,
    y: a.y + (b.y - a.y) * t,
    rotate: a.rotate + (b.rotate - a.rotate) * t,
    scaleX: a.scaleX + (b.scaleX - a.scaleX) * t,
    scaleY: a.scaleY + (b.scaleY - a.scaleY) * t,
    opacity: a.opacity + (b.opacity - a.opacity) * t,
    drawn: a.drawn + (b.drawn - a.drawn) * t,
  );

  /// This with a [share] of [other] on top: moves and turns add up, the rest
  /// multiplies.
  PartPose under(PartPose other, [double share = 1]) {
    double times(double value) => 1 + share * (value - 1);
    return PartPose(
      x: x + share * other.x,
      y: y + share * other.y,
      rotate: rotate + share * other.rotate,
      scaleX: scaleX * times(other.scaleX),
      scaleY: scaleY * times(other.scaleY),
      opacity: opacity * times(other.opacity),
      drawn: drawn * times(other.drawn),
    );
  }
}

/// What a line or a fill is painted in: one of the two colours the caller
/// gives, or a colour of its own.
class PartColor {
  const PartColor.own(Color this._own) : _accent = false;
  const PartColor._role(this._accent) : _own = null;

  /// Red, green and blue, up to [_most]; more or less counts as the end.
  factory PartColor.rgb(List<double> rgb) {
    final [r, g, b] = [for (final c in rgb) c.round().clamp(0, _most)];
    // The artwork's own colour, on its way to another one.
    // ignore: bb_lints/no_raw_colors
    return PartColor.own(Color.fromARGB(_most, r, g, b));
  }
  static const ink = PartColor._role(false);
  static const accent = PartColor._role(true);

  final Color? _own;
  final bool _accent;

  /// Red, green and blue, up to [_most], of a colour of its own.
  List<double>? get channels => switch (_own) {
    final own? => [own.r * _most, own.g * _most, own.b * _most],
    null => null,
  };
  static const _most = 255;

  Color pick({required Color ink, required Color accent}) =>
      _own ?? (_accent ? accent : ink);
}

/// A line through points that states and transitions give different shapes.
class MotionOutline {
  const MotionOutline(
    this.shapes, {
    this.open = false,
    this.curve = false,
    this.breaks = const [],
  });

  /// The coordinates, x and y in turn, as many in every shape. The first shape
  /// stands in where a state names none, and is the one a chain bends.
  final Map<String, List<double>> shapes;
  final bool open;

  /// Whether a chain bends it smoothly.
  final bool curve;

  /// The points that start another piece.
  final List<int> breaks;

  /// The shape it has in [state].
  String shapeIn(MotionState state) =>
      state.shape.where(shapes.containsKey).firstOrNull ?? shapes.keys.first;

  /// The greatest y of all shapes. A bounce does not go below it.
  double get lowest => [
    for (final shape in shapes.values)
      for (final (i, number) in shape.indexed)
        if (i.isOdd) number,
  ].reduce(math.max);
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
    this.outline,
    this.span,
    this.hideBelow,
    this.clip = const [],
  });

  /// Empty for a part with an [outline].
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

  /// The [MotionOutline] it is drawn from, in place of [d], and the first and
  /// the last point of the piece of it when that is not all.
  final String? outline;
  final (int, int)? span;

  /// It is not drawn while its outline is less high than this.
  final double? hideBelow;

  /// The closed outlines it is only drawn inside of.
  final List<String> clip;
}

/// What a state changes in how a part is painted.
class PartPaint {
  const PartPaint({this.width, this.fill, this.pivot});
  final double? width;

  /// A colour of its own, like that of the part.
  final PartColor? fill;
  final Offset? pivot;
}

/// A line across the drawing, such as the top of a panel, that hides what is
/// below it while the part [by] is moved down.
class MotionEdge {
  const MotionEdge({
    required this.y,
    this.over = 0,
    required this.by,
    required this.parts,
  });
  final double y;

  /// How far below [y] it still starts, before [by] has moved that far.
  final double over;
  final String by;

  /// A part is behind one of them at most.
  final List<String> parts;

  /// Where it cuts with [by] moved [down]; null while it is open.
  double? cutAt(double down) => down <= 0 ? null : y + math.max(0, over - down);
}

/// A state of a [MotionData], and how it is entered from any other one. A part
/// that is not named is where it was drawn.
class MotionState {
  const MotionState({
    this.shape = const [],
    this.order,
    this.set = const {},
    this.paint = const {},
    this.spring,
    this.delays = const {},
  });

  /// Names of shapes. An outline takes the first one it has.
  final List<String> shape;

  /// One of [MotionData.orders]; that of the parts when left out.
  final String? order;
  final Map<String, PartPose> set;
  final Map<String, PartPaint> paint;

  /// Null uses the art's own.
  final SpringDescription? spring;
  final Map<String, Duration> delays;
}

/// Where an outline or a part heads for from a time on, in a transition. The
/// last one of a list is what the entered state says.
class MotionStop {
  const MotionStop(
    this.at, {
    this.shape,
    this.pose = const PartPose(),
    this.spring,
    this.jump = false,
    this.settled = false,
  });

  /// In seconds from the start of the move.
  final double at;

  /// Of an outline; that of the entered state when left out.
  final String? shape;

  /// Of a part, on top of the pose in the entered state.
  final PartPose pose;

  /// Null uses that of the move.
  final SpringDescription? spring;

  /// Whether it is there at once.
  final bool jump;

  /// Whether this is only for what is at rest where it was.
  final bool settled;
}

/// A state on the way to another one, and how close the leading part must be
/// to it before the next move starts.
typedef MotionPassage = ({String state, double near});

/// From when on the parts are painted in an order; without one, in that of the
/// entered state.
typedef OrderChange = ({double at, String? order});

/// How the states [to] are entered from the states [from], any when left out.
/// What is null here, the next one that applies may say.
class MotionTransition {
  const MotionTransition({
    this.from,
    this.to,
    this.through,
    this.spring,
    this.order,
    this.outlines = const {},
    this.parts = const {},
  });
  final List<String>? from;
  final List<String>? to;
  final List<MotionPassage>? through;
  final SpringDescription? spring;
  final List<OrderChange>? order;
  final Map<String, List<MotionStop>> outlines;
  final Map<String, List<MotionStop>> parts;

  bool applies(String from, String to) =>
      (this.from?.contains(from) ?? true) && (this.to?.contains(to) ?? true);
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

/// Something at [t], from 0 to 1, and the way from there to the next one.
sealed class _Key {
  const _Key(this.t, this.easing);
  final double t;
  final MotionEasing easing;

  /// The keys around [t], and how far it is from the first of them to the
  /// second.
  static (K, K, double) around<K extends _Key>(List<K> keys, double t) {
    final next = keys.indexWhere((key) => key.t > t);
    if (next < 1) {
      final only = next == 0 ? keys.first : keys.last;
      return (only, only, 0);
    }
    final before = keys[next - 1];
    final after = keys[next];
    return (
      before,
      after,
      before.easing.at((t - before.t) / (after.t - before.t)),
    );
  }
}

/// A [pose] of a part.
class MotionKey extends _Key {
  const MotionKey(
    double t,
    this.pose, [
    MotionEasing easing = MotionEasing.easeInOut,
  ]) : super(t, easing);
  final PartPose pose;
}

/// The angle the first joint of a chain follows, in degrees.
class BendKey extends _Key {
  const BendKey(super.t, this.bend, super.easing);
  final double bend;
}

/// Something that plays on top of the state: once, ending where it began, or
/// as a loop.
class MotionAction {
  const MotionAction(
    this.duration,
    this.parts, {
    this.chains = const {},
    this.near,
  });
  final Duration duration;
  final Map<String, List<MotionKey>> parts;

  /// What a loop does to chains.
  final Map<String, List<BendKey>> chains;

  /// An action with this waits until the leading part is that close to its
  /// place in the state.
  final double? near;

  /// The pose of [part] at [t]; null when this leaves it alone.
  PartPose? at(String part, double t) {
    final keys = parts[part];
    if (keys == null) return null;
    final (from, to, share) = _Key.around(keys, t);
    return PartPose.lerp(from.pose, to.pose, share);
  }

  /// The angle for [chain] at [t]; null when this leaves it alone.
  double? bendAt(String chain, double t) {
    final keys = chains[chain];
    if (keys == null) return null;
    final (from, to, share) = _Key.around(keys, t);
    return from.bend + (to.bend - from.bend) * share;
  }
}

/// A curve that parts hang on, such as a ribbon. Its joints are springs, each
/// following the one before, so what happens at the root runs on to the tip.
class MotionChain {
  const MotionChain({
    required this.parts,
    required this.joints,
    required this.line,
    required this.stiffness,
    required this.ratio,
    required this.kick,
    required this.limit,
  });

  /// How many points a [line] has.
  static const linePoints = 31;

  /// Their own paths are [PlainPath]s.
  final List<String> parts;
  final int joints;

  /// The curve at rest, from the root to the tip.
  final List<Offset> line;
  final double stiffness;

  /// The damping ratio of the joints.
  final double ratio;

  /// The speed a poke gives, in degrees per second.
  final double kick;

  /// About how far the tip may bend, in degrees.
  final double limit;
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
    this.outlines = const {},
    required this.parts,
    this.chains = const {},
    this.edges = const [],
    this.lead,
    this.orders = const {},
    this.initial = 'rest',
    required this.states,
    this.transitions = const [],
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
  final Map<String, MotionOutline> outlines;
  final Map<String, MotionPart> parts;

  /// A part is on one of them at most.
  final Map<String, MotionChain> chains;
  final List<MotionEdge> edges;

  /// The part that tells how far a move has come.
  final String? lead;

  /// All parts, from the back to the front.
  final Map<String, List<String>> orders;
  final String initial;
  final Map<String, MotionState> states;

  /// For every field, outline and part the first one that applies and names it
  /// counts.
  final List<MotionTransition> transitions;
  final Map<String, MotionAction> actions;
  final Map<String, MotionAction> loops;

  /// The chain that [part] is on.
  String? chainOf(String part) {
    for (final MapEntry(key: id, value: chain) in chains.entries) {
      if (chain.parts.contains(part)) return id;
    }
    return null;
  }

  /// Where [part] is in [state].
  PartPose poseIn(String state, String part) =>
      states[state]!.set[part] ?? const PartPose();
}
