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
}

enum PartRole { ink, accent }

/// One path of a [MotionArt]: a stroke, or a filled shape without a width.
class MotionPart {
  const MotionPart(
    this.d, {
    this.width,
    this.role = PartRole.ink,
    this.pivot = _centre,
  });
  final String d;
  final double? width;
  final PartRole role;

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

/// Named parts, in paint order, and the states they move between.
class MotionArt {
  const MotionArt({
    required this.spring,
    required this.parts,
    required this.states,
  });
  final SpringDescription spring;
  final Map<String, MotionPart> parts;
  final Map<String, MotionState> states;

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

/// The icons that are a state of a moving drawing.
const icoMotions = <Ico, ({MotionArt art, String state})>{
  Ico.copy: (art: copyCheck, state: 'rest'),
  Ico.check: (art: copyCheck, state: 'done'),
};

/// Draws [icon] and moves to the next one when it changes. At rest it paints
/// exactly what [IcoPainter] does.
class MovingIcon extends StatefulWidget {
  const MovingIcon(
    this.icon, {
    super.key,
    required this.art,
    required this.size,
    required this.color,
    this.bean,
  });
  final Ico icon;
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

  @override
  void initState() {
    super.initState();
    _values = MotionValues(
      this,
      widget.art.valuesOf(icoMotions[widget.icon]!.state),
    );
  }

  @override
  void didUpdateWidget(MovingIcon old) {
    super.didUpdateWidget(old);
    if (old.icon == widget.icon) return;
    widget.art.enter(
      _values,
      icoMotions[widget.icon]!.state,
      reduced: Motion.of(context).reduced,
    );
  }

  @override
  void dispose() {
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
    paintInk(canvas, Offset.zero & size, color, (ink) {
      var at = 0;
      for (final part in art.parts.values) {
        final [x, y, rotate, scaleX, scaleY, opacity, drawn] = [
          for (var i = 0; i < PartPose.channels; i++) values[at + i],
        ];
        at += PartPose.channels;
        // Turned around at speed, even a calm spring can run past its target.
        final shown = opacity.clamp(0.0, 1.0);
        final length = drawn.clamp(0.0, 1.0);
        if (shown == 0 || length == 0) continue;
        final base = part.role == PartRole.accent ? bean ?? ink : ink;
        // The caller's own colour, fading.
        // ignore: bb_lints/no_raw_colors
        final faded = base.withValues(alpha: shown);
        final path = strokePath(part.d);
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
