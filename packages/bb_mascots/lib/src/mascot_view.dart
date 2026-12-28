// A mascot that lives on a page: it goes from pose to pose, answers a tap,
// closes its eyes while it is petted and looks at the pointer.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'mascot.dart';
import 'mascot_day.dart';
import 'mascot_tokens.dart';

/// Makes the [MascotView] it is given to do something once.
class MascotController {
  _MascotViewState? _view;

  /// Its big trick. It sits up for it first, and goes back to its pose after.
  /// With less motion it stays as it is.
  void trick() => _view?._act('trick');

  /// A short moment of joy, the same way as the [trick].
  void happy() => _view?._act('happy');

  /// Walks along the edge until it is [x] right of where it was put, then goes
  /// back to its pose. True when it got there, false when something else came in
  /// between.
  Future<bool> walkTo(double x) => _view?.walkTo(x) ?? Future.value(false);
}

/// A mascot. It goes to its [pose] when that changes, by the way a cat takes.
///
/// A tap makes it react, holding it pets it, and its tail and ears wobble when
/// they are touched. When the system asks for less motion it changes pose at
/// once and is still otherwise.
class MascotView extends StatefulWidget {
  const MascotView({
    super.key,
    this.mascot,
    this.pose = MascotPose.sitting,
    this.day,
    this.facing = MascotFacing.left,
    required this.size,
    this.controller,
    this.onTap,
    this.interactive = true,
    this.followPointer = false,
    this.semanticLabel,
    this.named = false,
  }) : assert(
         (onTap == null && day == null) || semanticLabel != null || named,
         'What can be tapped needs a semanticLabel, or to be named.',
       );

  /// Which one; null for the one that fits the theme.
  final Mascot? mascot;
  final MascotPose pose;

  /// Has it choose its pose by itself, instead of [pose]. It can then be tapped
  /// also without [onTap], which wakes it.
  final MascotDay? day;

  /// Which way it stands and walks.
  final MascotFacing facing;

  /// Its width and height. It shrinks to the room it gets. Seen from the side it
  /// reaches a third further to both sides, over what is beside it.
  final double size;
  final MascotController? controller;

  /// Called for a tap on the mascot, besides its own reaction.
  final VoidCallback? onTap;

  /// Whether it can be touched.
  final bool interactive;

  /// Whether its eyes follow a mouse or a pen that hovers.
  final bool followPointer;

  /// What a screen reader calls it. Without one it is decoration, unless it is
  /// [named].
  final String? semanticLabel;

  /// Whether a screen reader calls it by the [Mascot.label] of the one it shows,
  /// where there is no [semanticLabel].
  final bool named;

  @override
  State<MascotView> createState() => _MascotViewState();
}

class _MascotViewState extends State<MascotView>
    with SingleTickerProviderStateMixin
    implements DayMascot {
  /// Read once and kept.
  static final _arts = <Mascot, MotionArt>{};

  final _art = MotionArtController();
  Mascot? _mascot;
  bool _reduced = false, _focused = false;

  /// Its day, when it has one, and the pose it is to have.
  DayKeeper? _day;
  MascotPose get _pose => _day?.pose ?? widget.pose;
  double? _around;

  /// What it does now, what comes after, and what it waits for in between.
  late Step _now = Step(_pose.stance, widget.facing);
  List<Step> _next = const [];
  Timer? _hold;

  /// Where the hand came down, and whether it pets.
  MotionArtTouch? _touch;
  bool _petted = false;
  Timer? _nudges;
  Offset? _pointer;

  /// Where it goes on foot, how far it is from its place, and how fast it is,
  /// from -1 to 1.
  ({double to, Completer<bool> arrived})? _trip;
  final _x = ValueNotifier<double>(0);
  double _pace = 0;
  late final Ticker _walk = createTicker(_travel);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    widget.controller?._view = this;
    if (widget.followPointer) _follow();
    if (widget.day case final day?) _day = DayKeeper(day, this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _choose();
    final reduced = Motion.of(context).reduced;
    _day?.still = reduced;
    if (_day case final day?) {
      // Its place in the window is what may have moved.
      // ignore: bb_lints/no_window_size
      final around = MediaQuery.maybeSizeOf(context)?.width;
      if (_around != null && _around != around) day.moved();
      _around = around;
    }
    if (reduced && !_reduced) {
      _hold?.cancel();
      if (_trip case final trip?) {
        _x.value = trip.to;
        _stay(true);
      }
      _next = const [];
      _now = Step(_petted ? Stance.petted : _pose.stance, widget.facing);
    }
    _reduced = reduced;
  }

  @override
  void didUpdateWidget(MascotView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._view == this) old.controller?._view = null;
      widget.controller?._view = this;
    }
    if (old.followPointer != widget.followPointer) {
      widget.followPointer ? _follow() : _unfollow();
    }
    _choose();
    final was = _day?.pose ?? old.pose;
    if (widget.day case final day?) {
      _day ??= DayKeeper(day, this)..still = _reduced;
      _day!.day = day;
    } else {
      _day?.dispose();
      _day = null;
    }
    final turned = _pose.stance.sided && old.facing != widget.facing;
    if (was != _pose || turned) follow();
  }

  @override
  void dispose() {
    if (widget.controller?._view == this) widget.controller?._view = null;
    if (widget.followPointer) _unfollow();
    _day?.dispose();
    _hold?.cancel();
    _nudges?.cancel();
    _stay();
    _walk.dispose();
    _x.dispose();
    super.dispose();
  }

  void _choose() {
    final mascot = widget.mascot ?? Mascot.fitting(dark: context.colors.dark);
    if (mascot == _mascot) return;
    _mascot = mascot;
    if (!_arts.containsKey(mascot)) unawaited(_load(mascot));
  }

  Future<void> _load(Mascot mascot) async {
    final data = await rootBundle.load(mascot.asset);
    final json = jsonDecode(utf8.decode(Uint8List.sublistView(data)));
    _arts[mascot] ??= MotionArt.fromJson(json as Map<String, Object?>);
    if (mounted) setState(() {});
  }

  // ---- From pose to pose.

  List<Step> _toPose(Step from) =>
      wayTo(_pose.stance, widget.facing, from: from);

  @override
  void follow() {
    // While it is petted or on its way it goes there afterwards.
    if (!_petted && _trip == null) _go(_toPose(_now));
  }

  /// Starts on new [steps]; what was on its way is dropped.
  void _go(List<Step> steps) {
    _hold?.cancel();
    _next = _reduced ? [steps.last] : steps;
    _step();
  }

  void _step() {
    final step = _next.first;
    setState(() {
      _now = step;
      _next = _next.sublist(1);
    });
    // The artwork knows its new state from the end of the frame that brings it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _now != step) return;
      if (step.action case final action?) _art.play(action);
      _look();
      _wait(step);
    });
  }

  /// Goes on when the artwork has got there. That takes frames, so it needs to
  /// ask for none itself.
  void _wait(Step step) {
    if (!mounted || _now != step || _next.isEmpty) return;
    if (_art.passing || _art.playing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _wait(step));
    } else {
      _hold = Timer(step.hold, _step);
    }
  }

  /// Sits up, does it, and goes back to its pose.
  void _act(String action) {
    if (_reduced || _petted) return;
    _stay();
    final sitting = MascotPose.sitting.stance;
    final there = wayTo(sitting, _now.facing, from: _now);
    final act = Step(sitting, _now.facing, action: action);
    _go([
      ...there.take(there.length - 1),
      act,
      if (_pose != MascotPose.sitting) ..._toPose(act),
    ]);
  }

  // ---- Walking somewhere.

  @override
  double get away => _x.value;

  @override
  Rect? get place => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  @override
  Future<bool> walkTo(double x) {
    _stay();
    if (_reduced || (x - _x.value).abs() < 1) {
      _x.value = x;
      return Future.value(true);
    }
    final trip = _trip = (to: x, arrived: Completer<bool>());
    final facing = x > _x.value ? MascotFacing.right : MascotFacing.left;
    _go(wayTo(MascotPose.walking.stance, facing, from: _now));
    if (!_walk.isActive) {
      _last = Duration.zero;
      unawaited(_walk.start());
    }
    return trip.arrived.future;
  }

  /// Ends its trip where it is.
  void _stay([bool arrived = false]) {
    final trip = _trip;
    _trip = null;
    trip?.arrived.complete(arrived);
  }

  @override
  void goHome() {
    _stay();
    _pace = 0;
    _x.value = 0;
    _go([Step(_pose.stance, widget.facing)]);
  }

  void _travel(Duration at) {
    final seconds = math.min(
      (at - _last).inMicroseconds / Duration.microsecondsPerSecond,
      Walks.longestFrame,
    );
    _last = at;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final velocity = Walks.speed * box.size.width / MascotUnits.side;
    final side = _now.facing == MascotFacing.right ? 1.0 : -1.0;
    final walks = _now.stance == MascotPose.walking.stance;
    if (_trip case (:final to, arrived: _)
        when walks && (to - _x.value) * side <= velocity * Walks.slowing) {
      _stay(true);
      _go(_toPose(_now));
    }
    // Steps get longer and shorter in the time the walk takes to come and go,
    // so the paws do not slide.
    final by = seconds / Walks.ramp;
    final wanted = _trip != null && walks ? side : 0.0;
    _pace += (wanted - _pace).clamp(-by, by);
    final size = _pace.abs();
    if (size > 0) {
      // Slow at both ends.
      final eased = lerpDouble(size * size, 1 - (1 - size) * (1 - size), size)!;
      _x.value += _pace.sign * eased * velocity * seconds;
    } else if (_trip == null) {
      _walk.stop();
    }
  }

  // ---- Hands.

  bool get _touched => _touch?.part != null;

  void _down(MotionArtTouch touch) {
    _touch = touch;
    if (_touched) _day?.hold();
    _nudge(1);
  }

  void _nudge(double force) {
    if (_touch case MotionArtTouch(:final chain?, :final position)) {
      _art.poke(chain, position.dx, position.dy, force);
    }
  }

  void _tapped() {
    if (!_touched) return;
    if (_touch?.chain == null) _act('tap');
    widget.onTap?.call();
  }

  /// A key press: there is no part to touch, so it does its trick.
  void _pressed() {
    _day?.busy();
    _act('trick');
    widget.onTap?.call();
  }

  void _held() {
    if (_touch?.chain != null) {
      _nudges = Timer.periodic(Tail.nudges, (_) => _nudge(Tail.nudge));
    } else if (_touched) {
      _petted = true;
      _stay();
      _go(wayTo(Stance.petted, _now.facing, from: _now));
    }
  }

  void _letGo() {
    _nudges?.cancel();
    if (!_petted) return;
    _petted = false;
    final glow = Step(Stance.petted, _now.facing, hold: Holds.afterglow);
    _go([glow, ..._toPose(glow)]);
  }

  // ---- Eyes.

  void _follow() =>
      GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);

  void _unfollow() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    _pointer = null;
    _art.shift(Eyes.parts, 0, 0);
  }

  void _pointed(PointerEvent event) {
    if (event.kind == PointerDeviceKind.touch) return;
    if (event is! PointerHoverEvent && event is! PointerMoveEvent) return;
    _pointer = event.position;
    _look();
  }

  void _look() {
    final pointer = _pointer;
    final box = context.findRenderObject();
    if (pointer == null || box is! RenderBox || !box.hasSize) return;
    final middle = box.size.center(Offset.zero).dx;
    final eyes = Offset(middle + _x.value, box.size.height * Eyes.level);
    final way = pointer - box.localToGlobal(eyes);
    final far = way.distance;
    if (_now.stance.blind || far == 0) {
      return _art.shift(Eyes.parts, 0, 0);
    }
    final EyeRange(:x, :up, :down) = _mascot!.eyes;
    final by = way / far * math.min(1, far / Eyes.farOff);
    _art.shift(Eyes.parts, by.dx * x, by.dy * (by.dy < 0 ? up : down));
  }

  @override
  Widget build(BuildContext context) {
    final MascotView(:size, :onTap, :day, :interactive) = widget;
    final art = _arts[_mascot];
    if (art == null) return SizedBox.square(dimension: size);
    final tappable = interactive && (onTap != null || day != null);
    final label =
        widget.semanticLabel ?? (widget.named ? _mascot?.label : null);
    Widget placed(Widget mascot) => ValueListenableBuilder(
      valueListenable: _x,
      builder: (_, x, child) =>
          Transform.translate(offset: Offset(x, 0), child: child),
      child: mascot,
    );
    final Widget view = MotionArtView(
      art: art,
      state: _now.state,
      loop: _now.loop,
      controller: _art,
      onTouch: interactive ? _down : null,
      width: size,
      height: size,
      semanticLabel: tappable ? null : label,
    );
    if (!interactive) return placed(IgnorePointer(child: view));
    final Widget touched = GestureDetector(
      excludeFromSemantics: true,
      onTap: _tapped,
      onLongPressStart: (_) => _held(),
      onLongPressEnd: (_) => _letGo(),
      onLongPressCancel: _letGo,
      child: view,
    );
    if (!tappable) return placed(touched);
    return placed(
      Semantics(
        button: true,
        label: label,
        onTap: _pressed,
        child: FocusableActionDetector(
          onShowFocusHighlight: (shown) => setState(() => _focused = shown),
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _pressed(),
            ),
          },
          child: CustomPaint(
            foregroundPainter: _focused
                ? _FocusFrame(context.colors.focus)
                : null,
            child: touched,
          ),
        ),
      ),
    );
  }
}

class _FocusFrame extends CustomPainter {
  const _FocusFrame(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.bold,
  );

  @override
  bool shouldRepaint(_FocusFrame old) => old.color != color;
}
