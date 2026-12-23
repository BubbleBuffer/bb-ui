// Icons that move from one drawing to another. Internal until the format the
// drawings and their motion come in is settled; Icon20 is the way in.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../foundation/motion_values.dart';
import '../tokens.dart';
import 'bubble_icons.dart';
import 'icons.dart';
import 'stroke_path.dart';

/// The middle of the drawings' grid.
const _centre = Offset(12, 12);
const _halfTurn = 180;

/// How much stiffer a fade is than the move it goes with: gone before the next
/// part is there.
const _quick = 3;

/// Where a part is, as changes from its drawing: scaled, then turned around
/// its pivot, then moved. Moves are in grid units (24 to an icon), turns in
/// degrees clockwise.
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

  PartPose._of(List<double> v)
    : this(
        x: v[0],
        y: v[1],
        rotate: v[2],
        scaleX: v[3],
        scaleY: v[4],
        opacity: v[5],
        drawn: v[6],
      );

  static PartPose lerp(PartPose a, PartPose b, double t) => PartPose._of([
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

enum PartRole { ink, accent }

/// One path of a [MotionArt]: a stroke, or a filled shape without a width.
class MotionPart {
  const MotionPart(
    this.d, {
    this.width,
    this.role = PartRole.ink,
    this.small,
    this.pivot = _centre,
  });
  final String d;
  final double? width;
  final PartRole role;

  /// The outline below 20 px and in one colour, where that differs.
  final String? small;

  /// The point the part turns and scales around.
  final Offset pivot;
}

/// A state of a [MotionArt], and how it is entered from any other one. A part
/// that is not named is where it was drawn.
class MotionState {
  const MotionState({this.set = const {}, this.spring, this.delays = const {}});
  final Map<String, PartPose> set;

  /// Null uses the art's own.
  final SpringDescription? spring;
  final Map<String, Duration> delays;
}

/// Something that plays on top of the state and ends where it began. The keys
/// of a part run from 0 to 1, with ease-in-out from each to the next.
class MotionAction {
  const MotionAction(this.duration, this.parts);
  final Duration duration;
  final Map<String, List<(double, PartPose)>> parts;

  /// The pose of [part] at [t].
  PartPose at(String part, double t) {
    final keys = parts[part];
    if (keys == null) return const PartPose();
    final next = keys.indexWhere((key) => key.$1 > t);
    if (next < 1) return next == 0 ? keys.first.$2 : keys.last.$2;
    final (from, before) = keys[next - 1];
    final (to, after) = keys[next];
    return PartPose.lerp(
      before,
      after,
      Curves.easeInOut.transform((t - from) / (to - from)),
    );
  }
}

/// Named parts, in paint order, and the states they move between.
class MotionArt {
  const MotionArt({
    required this.spring,
    required this.parts,
    required this.states,
    this.actions = const {},
  });
  final SpringDescription spring;
  final Map<String, MotionPart> parts;
  final Map<String, MotionState> states;
  final Map<String, MotionAction> actions;

  /// Which value is how far an action has played, after those of the parts.
  int get clock => parts.length * PartPose.channels;

  List<double> start(String state) => [...valuesOf(state), 1];

  /// Plays [action] from its start.
  void play(MotionValues values, String action) => values
    ..jump(clock, 0)
    ..to(clock, 1, Move.ease(actions[action]!.duration, Curves.linear));

  List<double> valuesOf(String state) => [
    for (final part in parts.keys)
      ...(states[state]!.set[part] ?? const PartPose()).values,
  ];

  /// Sends [values] to [state], or puts them there when [reduced].
  void enter(MotionValues values, String state, {required bool reduced}) {
    final to = states[state]!;
    final spring = to.spring ?? this.spring;
    final move = Move.spring(spring);
    final calm = Move.spring(
      SpringDescription.withDampingRatio(
        mass: spring.mass,
        stiffness: spring.stiffness * _quick,
      ),
    );
    final names = parts.keys.toList();
    for (final (i, target) in valuesOf(state).indexed) {
      if (reduced) {
        values.jump(i, target);
      } else {
        values.to(
          i,
          target,
          PartPose.isShare(i % PartPose.channels) ? calm : move,
          delay: to.delays[names[i ~/ PartPose.channels]] ?? Duration.zero,
        );
      }
    }
  }
}

/// The two sheets shrink away and the check is written in their place.
const copyCheck = MotionArt(
  spring: SpringDescription(mass: 1, stiffness: 520, damping: 24),
  parts: {
    'front': MotionPart(
      'M18.42 8.22L20.41 9.39L21.58 11.38L21.58 18.42L20.41 20.41L18.42 21.58'
      'L11.38 21.58L9.39 20.41L8.22 18.42L8.22 11.38L9.39 9.39L11.38 8.22Z',
      width: 2.4,
    ),
    'back': MotionPart(
      'M4.9 15.7L3.68 15.33L2.31 13.49L2.32 5.65L3.52 3.52L5.65 2.32'
      'L13.49 2.31L15.33 3.68L15.7 4.9',
      width: 2.4,
    ),
    'mark': MotionPart(
      'M4.8 12.8L9.5 17.5L19.2 6.9',
      width: 3,
      pivot: Offset(9.5, 17.5),
    ),
  },
  states: {
    'rest': MotionState(
      set: {'mark': PartPose(drawn: 0, scale: .5)},
      delays: {
        'front': Duration(milliseconds: 60),
        'back': Duration(milliseconds: 30),
      },
    ),
    'done': MotionState(
      set: {
        'front': PartPose(opacity: 0, scale: .4, x: -3, y: -3),
        'back': PartPose(opacity: 0, scale: .4, x: 3, y: 3),
      },
      delays: {'mark': Duration(milliseconds: 70)},
    ),
  },
);

/// The bell swings from its top, and the clapper lags behind.
const bell = MotionArt(
  spring: SpringDescription(mass: 1, stiffness: 520, damping: 24),
  parts: {
    'clapper': MotionPart(
      'M9.5 20.72L10.32 19.9L13.68 19.9L14.5 20.72L14.5 21.88L13.68 22.7'
      'L10.32 22.7L9.5 21.88Z',
      role: PartRole.accent,
      pivot: Offset(12, 2.6),
    ),
    'body': MotionPart(
      'M5.89 6.81L5.5 7.91L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82'
      'L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.41L16.79 4.38'
      'L13.76 2.63L10.26 2.63L8.32 3.74',
      small:
          'M5.78 7.14L5.5 9.2L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82'
          'L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.4'
          'L16.79 4.37L13.77 2.63L10.28 2.63L8.63 3.58',
      width: 2.4,
      pivot: Offset(12, 2.6),
    ),
  },
  states: {'rest': MotionState()},
  actions: {
    'ring': MotionAction(Duration(milliseconds: 900), {
      'body': [
        (0, PartPose()),
        (.2, PartPose(rotate: 15)),
        (.4, PartPose(rotate: -12)),
        (.6, PartPose(rotate: 8)),
        (.8, PartPose(rotate: -4)),
        (1, PartPose()),
      ],
      'clapper': [
        (0, PartPose()),
        (.05, PartPose()),
        (.25, PartPose(rotate: 19)),
        (.45, PartPose(rotate: -16)),
        (.65, PartPose(rotate: 11)),
        (.84, PartPose(rotate: -6)),
        (1, PartPose()),
      ],
    }),
  },
);

/// The icons that are a state of a moving drawing, and what a press plays.
const icoMotions = <Ico, ({MotionArt art, String state, String? action})>{
  Ico.copy: (art: copyCheck, state: 'rest', action: null),
  Ico.check: (art: copyCheck, state: 'done', action: null),
  Ico.bell: (art: bell, state: 'rest', action: 'ring'),
};

/// Tells the icons inside a control that it was pressed.
class PressCue extends InheritedWidget {
  const PressCue({super.key, required this.presses, required super.child});
  final Listenable presses;

  @override
  bool updateShouldNotify(PressCue old) => presses != old.presses;
}

/// Draws [icon] and moves to the next one when it changes. An icon with an
/// action plays it when the control around it is pressed or [playOn] changes.
/// At rest it paints
/// exactly what [IcoPainter] does.
class MovingIcon extends StatefulWidget {
  const MovingIcon(
    this.icon, {
    super.key,
    required this.art,
    required this.size,
    required this.color,
    this.bean,
    this.playOn,
  });
  final Ico icon;
  final Object? playOn;
  final MotionArt art;
  final double size;
  final Color color;
  final Color? bean;

  @override
  State<MovingIcon> createState() => _MovingIconState();
}

class _MovingIconState extends State<MovingIcon>
    with SingleTickerProviderStateMixin {
  late final MotionValues _values;
  Listenable? _presses;

  @override
  void initState() {
    super.initState();
    _values = MotionValues(
      this,
      widget.art.start(icoMotions[widget.icon]!.state),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen(context.dependOnInheritedWidgetOfExactType<PressCue>()?.presses);
  }

  void _listen(Listenable? presses) {
    if (presses == _presses) return;
    _presses?.removeListener(_play);
    _presses = presses?..addListener(_play);
  }

  void _play() {
    final action = icoMotions[widget.icon]!.action;
    if (action == null || Motion.of(context).reduced) return;
    widget.art.play(_values, action);
  }

  @override
  void didUpdateWidget(MovingIcon old) {
    super.didUpdateWidget(old);
    if (old.playOn != widget.playOn) _play();
    if (old.icon == widget.icon) return;
    widget.art.enter(
      _values,
      icoMotions[widget.icon]!.state,
      reduced: Motion.of(context).reduced,
    );
  }

  @override
  void dispose() {
    _listen(null);
    _values.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.size),
    painter: MovingIcoPainter(
      widget.icon,
      widget.color,
      bean: widget.bean,
      art: widget.art,
      values: _values,
    ),
  );
}

class MovingIcoPainter extends IcoPainter {
  const MovingIcoPainter(
    super.icon,
    super.color, {
    super.bean,
    required this.art,
    required this.values,
  }) : super(repaint: values);

  final MotionArt art;
  final MotionValues values;

  @override
  void paint(Canvas canvas, Size size) {
    if (!values.moving) return super.paint(canvas, size);
    final small = bean == null || size.height < IconSize.lg.px;
    final action = art.actions[icoMotions[icon]!.action];
    paintInk(canvas, Offset.zero & size, color, (ink) {
      var at = 0;
      for (final MapEntry(key: name, value: part) in art.parts.entries) {
        var pose = PartPose._of([
          for (var i = 0; i < PartPose.channels; i++) values[at + i],
        ]);
        at += PartPose.channels;
        if (action != null) {
          pose = pose.under(action.at(name, values[art.clock]));
        }
        final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
            pose;
        // Turned around at speed, even a calm spring can run past its target.
        final shown = opacity.clamp(0.0, 1.0);
        final length = drawn.clamp(0.0, 1.0);
        if (shown == 0 || length == 0) continue;
        final base = part.role == PartRole.accent && !small ? bean! : ink;
        // The caller's own colour, fading.
        // ignore: bb_lints/no_raw_colors
        final faded = base.withValues(alpha: shown);
        final path = strokePath(small ? part.small ?? part.d : part.d);
        final width = part.width;
        canvas
          ..save()
          ..translate(part.pivot.dx + x, part.pivot.dy + y)
          ..rotate(rotate * math.pi / _halfTurn)
          ..scale(scaleX, scaleY)
          ..translate(-part.pivot.dx, -part.pivot.dy)
          ..drawPath(
            length == 1 ? path : _start(path, length),
            width == null
                ? (Paint()..color = faded)
                : strokePaint(faded, width),
          )
          ..restore();
      }
    });
  }

  Path _start(Path path, double share) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      out.addPath(metric.extractPath(0, metric.length * share), Offset.zero);
    }
    return out;
  }
}
