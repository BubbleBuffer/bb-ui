// Icons that move from one drawing to another. Internal until the format the
// drawings and their motion come in is settled; Icon20 is the way in.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../foundation/motion_values.dart';
import '../tokens.dart';
import 'bubble_icons.dart';
import 'icons.dart';
import 'stroke_path.dart';

part 'motions.g.dart';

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
    this.smallWidth,
    this.pivot = _centre,
  });
  final String d;
  final double? width;
  final PartRole role;

  /// The outline and line width below 24 px, where they differ.
  final String? small;
  final double? smallWidth;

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

  /// Where [part] is now, with what is left of [action] on top.
  PartPose poseOf(MotionValues values, String part, {String? action}) {
    final at = parts.keys.toList().indexOf(part) * PartPose.channels;
    final pose = PartPose._of([
      for (var i = 0; i < PartPose.channels; i++) values[at + i],
    ]);
    final played = actions[action];
    return played == null ? pose : pose.under(played.at(part, values[clock]));
  }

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

/// The icons that are a state of a moving drawing, and what a press plays.
const icoMotions = <Ico, ({MotionArt art, String state, String? action})>{
  Ico.copy: (art: copyCheck, state: 'rest', action: null),
  Ico.check: (art: copyCheck, state: 'done', action: null),
  Ico.bell: (art: bell, state: 'rest', action: 'ring'),
  Ico.trash: (art: trash, state: 'rest', action: 'toss'),
  Ico.refresh: (art: refresh, state: 'rest', action: 'turn'),
  Ico.heart: (art: heart, state: 'rest', action: 'beat'),
  Ico.search: (art: search, state: 'rest', action: 'look'),
  Ico.home: (art: home, state: 'rest', action: 'peek'),
  Ico.star: (art: star, state: 'rest', action: 'pop'),
  Ico.settings: (art: settings, state: 'rest', action: 'turn'),
  Ico.sendHorizontal: (art: send, state: 'rest', action: 'fly'),
  Ico.lock: (art: lock, state: 'rest', action: 'snap'),
  Ico.eye: (art: eye, state: 'rest', action: 'blink'),
  Ico.download: (art: download, state: 'rest', action: 'drop'),
  Ico.sparkles: (art: sparkles, state: 'rest', action: 'twinkle'),
  Ico.mapPin: (art: pin, state: 'rest', action: 'hop'),
  Ico.mail: (art: mail, state: 'rest', action: 'hop'),
  Ico.paw: (art: paw, state: 'rest', action: 'knead'),
  Ico.smile: (art: smile, state: 'rest', action: 'tilt'),
  Ico.wifi: (art: wifi, state: 'rest', action: 'pulse'),
  Ico.bubbles: (art: bubbles, state: 'rest', action: 'tilt'),
  Ico.baron: (art: baron, state: 'rest', action: 'slow-blink'),
  Ico.plus: (art: add, state: 'rest', action: 'turn'),
  Ico.page: (art: file, state: 'rest', action: 'write'),
  Ico.compose: (art: compose, state: 'rest', action: 'write'),
  Ico.inbox: (art: inbox, state: 'rest', action: 'drop'),
  Ico.arrowUp: (art: arrowUp, state: 'rest', action: 'nudge'),
  Ico.arrowDown: (art: arrowDown, state: 'rest', action: 'nudge'),
  Ico.link: (art: link, state: 'rest', action: 'join'),
  Ico.undo: (art: undo, state: 'rest', action: 'swing'),
  Ico.bullets: (art: list, state: 'rest', action: 'ripple'),
  Ico.todo: (art: todo, state: 'rest', action: 'draw'),
  Ico.code: (art: code, state: 'rest', action: 'spread'),
  Ico.comment: (art: message, state: 'rest', action: 'type'),
  Ico.clock: (art: clock, state: 'rest', action: 'turn'),
  Ico.close: (art: close, state: 'rest', action: 'turn'),
  Ico.hourglass: (art: hourglass, state: 'rest', action: 'turn'),
  Ico.terminal: (art: terminal, state: 'rest', action: 'blink'),
  Ico.folder: (art: folder, state: 'rest', action: 'hop'),
  Ico.pencil: (art: edit, state: 'rest', action: 'write'),
  Ico.info: (art: info, state: 'rest', action: 'hop'),
  Ico.circleCheck: (art: success, state: 'rest', action: 'draw'),
  Ico.circleAlert: (art: error, state: 'rest', action: 'shake'),
  Ico.triangleAlert: (art: warning, state: 'rest', action: 'shake'),
  Ico.pointerClick: (art: cursorClick, state: 'rest', action: 'click'),
  Ico.activity: (art: activity, state: 'rest', action: 'draw'),
  Ico.gauge: (art: gauge, state: 'rest', action: 'swing'),
  Ico.volume: (art: volume, state: 'rest', action: 'pulse'),
  Ico.logOut: (art: logOut, state: 'rest', action: 'leave'),
  Ico.gamepad: (art: gamepad, state: 'rest', action: 'tilt'),
  Ico.globe: (art: globe, state: 'rest', action: 'spin'),
  Ico.arrowRight: (art: forward, state: 'rest', action: 'nudge'),
  Ico.keyboard: (art: keyboard, state: 'rest', action: 'type'),
  Ico.maximize: (art: maximize, state: 'rest', action: 'spread'),
  Ico.eyeOff: (art: eyeOff, state: 'rest', action: 'flutter'),
  Ico.hand: (art: hand, state: 'rest', action: 'wave'),
  Ico.redo: (art: redo, state: 'rest', action: 'swing'),
  Ico.save: (art: save, state: 'rest', action: 'press'),
  Ico.sun: (art: sun, state: 'rest', action: 'turn'),
  Ico.moon: (art: moon, state: 'rest', action: 'rock'),
  Ico.upload: (art: upload, state: 'rest', action: 'lift'),
  Ico.rotateCw: (art: rotateCw, state: 'rest', action: 'turn'),
  Ico.rotateCcw: (art: rotateCcw, state: 'rest', action: 'turn'),
  Ico.zoomIn: (art: zoomIn, state: 'rest', action: 'grow'),
  Ico.zoomOut: (art: zoomOut, state: 'rest', action: 'shrink'),
  Ico.layers: (art: layers, state: 'rest', action: 'spread'),
  Ico.smartphone: (art: phone, state: 'rest', action: 'buzz'),
  Ico.scissors: (art: scissors, state: 'rest', action: 'snip'),
  Ico.play: (art: play, state: 'rest', action: 'nudge'),
  Ico.pause: (art: pause, state: 'rest', action: 'bounce'),
  Ico.arrowLeftRight: (art: swap, state: 'rest', action: 'slide'),
  Ico.slidersHorizontal: (art: filter, state: 'rest', action: 'slide'),
  Ico.palette: (art: palette, state: 'rest', action: 'ripple'),
  Ico.scanLine: (art: scanLine, state: 'rest', action: 'scan'),
  Ico.camera: (art: camera, state: 'rest', action: 'snap'),
  Ico.power: (art: power, state: 'rest', action: 'press'),
  Ico.minimize2: (art: minimize, state: 'rest', action: 'close-in'),
  Ico.pin: (art: tack, state: 'rest', action: 'pin'),
  Ico.wrench: (art: wrench, state: 'rest', action: 'turn'),
  Ico.externalLink: (art: openExternal, state: 'rest', action: 'leave'),
  Ico.keyRound: (art: key, state: 'rest', action: 'turn'),
  Ico.shieldCheck: (art: shieldCheck, state: 'rest', action: 'draw'),
  Ico.cloud: (art: cloud, state: 'rest', action: 'drift'),
  Ico.image: (art: image, state: 'rest', action: 'rise'),
  Ico.menu: (art: menu, state: 'rest', action: 'slide'),
  Ico.bot: (art: bot, state: 'rest', action: 'blink'),
  Ico.reply: (art: reply, state: 'rest', action: 'swing'),
  Ico.arrowLeft: (art: back, state: 'rest', action: 'nudge'),
  Ico.listChecks: (art: checklist, state: 'rest', action: 'draw'),
  Ico.history: (art: history, state: 'rest', action: 'rewind'),
  Ico.attach: (art: attach, state: 'rest', action: 'swing'),
  Ico.bookmark: (art: bookmark, state: 'rest', action: 'pull'),
  Ico.calendar: (art: calendar, state: 'rest', action: 'pop'),
  Ico.help: (art: help, state: 'rest', action: 'tilt'),
  Ico.layoutGrid: (art: grid, state: 'rest', action: 'ripple'),
  Ico.mic: (art: mic, state: 'rest', action: 'listen'),
  Ico.shield: (art: shield, state: 'rest', action: 'pulse'),
  Ico.tag: (art: tag, state: 'rest', action: 'swing'),
  Ico.unlock: (art: unlock, state: 'rest', action: 'open'),
  Ico.user: (art: user, state: 'rest', action: 'nod'),
  Ico.users: (art: users, state: 'rest', action: 'hop'),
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
    final small = isSmallIcon(size.height);
    final action = icoMotions[icon]!.action;
    paintInk(canvas, Offset.zero & size, color, (ink) {
      for (final MapEntry(key: name, value: part) in art.parts.entries) {
        final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
            art.poseOf(values, name, action: action);
        // Turned around at speed, even a calm spring can run past its target.
        final shown = opacity.clamp(0.0, 1.0);
        final length = drawn.clamp(0.0, 1.0);
        if (shown == 0 || length == 0) continue;
        final base = part.role == PartRole.accent ? bean ?? ink : ink;
        // The caller's own colour, fading.
        // ignore: bb_lints/no_raw_colors
        final faded = base.withValues(alpha: shown);
        final path = strokePath(small ? part.small ?? part.d : part.d);
        final width = small ? part.smallWidth ?? part.width : part.width;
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
