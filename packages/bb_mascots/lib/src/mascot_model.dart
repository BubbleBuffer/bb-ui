// All a mascot does, without a widget: its way from pose to pose, its day,
// its walks, its answers to a hand and where it looks. Whoever shows it gives
// it frames and the time, tells it what happens and draws what it says.

import 'dart:async' show Completer, unawaited;
import 'dart:math' as math;
import 'dart:ui';

import 'package:bb_ui/motion/motion_model.dart';

import 'mascot.dart';
import 'mascot_day.dart';
import 'mascot_tokens.dart';

/// What is asked of it at a time of the clock.
typedef _Due = ({Duration at, void Function() run});

class MascotModel {
  /// [art] is the artwork it moves. [clock] only runs forward. [size] is that
  /// of the mascot's box, null before it is laid out, and [toGlobal] says where
  /// a place in the box is on the screen. [changed] says that [step] is new.
  /// [wakeAt] may be new after any call to it, and [armed] says when it is new
  /// without one.
  MascotModel({
    required this.art,
    required this.clock,
    required this.size,
    required this.toGlobal,
    required this.changed,
    required this.armed,
    required MascotPose pose,
    required MascotFacing facing,
    bool followPointer = false,
    MascotDay? day,
  }) : _wanted = pose,
       _facing = facing,
       _follows = followPointer {
    step = Step(pose.stance, facing);
    if (day != null) _takeUp(day);
  }

  final MotionArtActs art;
  final Duration Function() clock;
  final Size? Function() size;
  final Offset Function(Offset local) toGlobal;
  final void Function() changed;
  final void Function() armed;

  /// Which one it is.
  Mascot mascot = Mascot.bubbles;

  MascotPose _wanted;
  MascotFacing _facing;
  bool _follows;
  bool _reduced = false;

  /// What it does now.
  late Step step;

  /// How far it has walked from where it was put.
  double x = 0;

  /// Whether it wants [travel] with every frame.
  bool get going => _going;
  bool _going = false;

  /// What comes after, and whether the artwork has yet to hear of [step], or
  /// to get there.
  List<Step> _next = const [];
  bool _fresh = false, _waiting = false;

  /// Where the hand came down, and whether it pets.
  MotionArtTouch? _touch;
  bool _petted = false;
  Offset? _pointer;

  /// Where it goes on foot, and how fast it is, from -1 to 1.
  ({double to, Completer<bool> arrived})? _trip;
  double _pace = 0;
  Duration _last = Duration.zero;

  // Its day, when it has one.
  MascotDay? _day;
  MascotPose _dayPose = MascotPose.sitting;
  final _random = math.Random();
  bool _held = false, _walking = false, _tired = false;
  double? _around;

  _Due? _hold, _rest, _stroll, _nudges;

  MascotPose get pose => _day != null ? _dayPose : _wanted;

  // ---- Time.

  _Due _after(Duration wait, void Function() run) =>
      (at: clock() + wait, run: run);

  /// The next time it wants a [tick] at; null while it waits for none.
  Duration? get wakeAt {
    Duration? first;
    for (final due in [_hold, _rest, _stroll, _nudges]) {
      if (due != null && (first == null || due.at < first)) first = due.at;
    }
    return first;
  }

  /// Does what has come due at [now].
  void tick(Duration now) {
    while (true) {
      final due = [_hold, _rest, _stroll, _nudges].nonNulls
          .where((due) => due.at <= now)
          .fold<_Due?>(null, (a, b) => a == null || b.at < a.at ? b : a);
      if (due == null) return;
      if (identical(due, _hold)) _hold = null;
      if (identical(due, _rest)) _rest = null;
      if (identical(due, _stroll)) _stroll = null;
      if (identical(due, _nudges)) {
        _nudges = (at: due.at + Tail.nudges, run: due.run);
      }
      due.run();
    }
  }

  // ---- What is around it.

  /// What it is given: its [pose] while it has no day, which way it stands,
  /// its day and whether its eyes follow a pointer.
  void update({
    required MascotPose pose,
    required MascotFacing facing,
    required MascotDay? day,
    required bool followPointer,
  }) {
    if (_follows != followPointer) {
      _follows = followPointer;
      if (!followPointer) {
        _pointer = null;
        art.shift(Eyes.parts, 0, 0);
      }
    }
    final was = this.pose;
    final turning = _facing != facing;
    _wanted = pose;
    _facing = facing;
    if (day == null) {
      _putDown();
    } else if (_day == null) {
      _takeUp(day);
    } else {
      _day = day;
    }
    final turned = this.pose.stance.sided && turning;
    if (was != this.pose || turned) follow();
  }

  /// Whether less motion is asked for, and how wide the window is, which tells
  /// a mascot with a day that its place may have moved.
  void surroundings({required bool reduced, double? width}) {
    if (_day != null) {
      final before = _around;
      _around = width;
      if (before != null && before != width) _moved();
    }
    if (reduced && !_reduced) {
      _hold = null;
      if (_trip case final trip?) {
        x = trip.to;
        _stay(true);
      }
      _next = const [];
      _fresh = _waiting = false;
      step = Step(_petted ? Stance.petted : pose.stance, _facing);
    }
    _reduced = reduced;
  }

  void dispose() {
    _pause();
    _hold = _nudges = null;
    _walking = false;
    _stay();
  }

  // ---- From pose to pose.

  List<Step> _toPose(Step from) => wayTo(pose.stance, _facing, from: from);

  /// Goes to the [pose], which has changed.
  void follow() {
    // While it is petted or on its way it goes there afterwards.
    if (!_petted && _trip == null) _go(_toPose(step));
  }

  /// Starts on new [steps]; what was on its way is dropped.
  void _go(List<Step> steps) {
    _hold = null;
    _next = _reduced ? [steps.last] : steps;
    _step();
  }

  void _step() {
    step = _next.first;
    _next = _next.sublist(1);
    _fresh = true;
    _waiting = false;
    changed();
  }

  /// To be called once the artwork knows its new [step], and then with every
  /// frame while it returns true: the artwork is still on its way there.
  bool settle() {
    if (_fresh) {
      _fresh = false;
      if (step.action case final action?) art.play(action);
      _look();
      _waiting = true;
    }
    if (!_waiting || _next.isEmpty) return false;
    if (art.passing || art.playing) return true;
    _waiting = false;
    _hold = _after(step.hold, _step);
    return false;
  }

  /// Sits up, does [action], and goes back to its pose.
  void act(String action) {
    if (_reduced || _petted) return;
    _stay();
    final sitting = MascotPose.sitting.stance;
    final there = wayTo(sitting, step.facing, from: step);
    final act = Step(sitting, step.facing, action: action);
    _go([
      ...there.take(there.length - 1),
      act,
      if (pose != MascotPose.sitting) ..._toPose(act),
    ]);
  }

  // ---- Walking somewhere.

  /// Where it was put, on the screen; null while it is nowhere.
  Rect? get place {
    final size = this.size();
    return size == null ? null : toGlobal(Offset.zero) & size;
  }

  /// Walks until it is [to] right of where it was put. True when it got there.
  Future<bool> walkTo(double to) {
    _stay();
    if (_reduced || (to - x).abs() < 1) {
      x = to;
      return Future.value(true);
    }
    final trip = _trip = (to: to, arrived: Completer<bool>());
    final facing = to > x ? MascotFacing.right : MascotFacing.left;
    _go(wayTo(MascotPose.walking.stance, facing, from: step));
    if (!_going) {
      _last = Duration.zero;
      _going = true;
    }
    return trip.arrived.future;
  }

  /// Ends its trip where it is.
  void _stay([bool arrived = false]) {
    final trip = _trip;
    _trip = null;
    trip?.arrived.complete(arrived);
  }

  void _goHome() {
    _stay();
    _pace = 0;
    x = 0;
    _go([Step(pose.stance, _facing)]);
  }

  /// Takes it on by the frame at [at], counted from when it got [going].
  void travel(Duration at) {
    final seconds = math.min(
      (at - _last).inMicroseconds / Duration.microsecondsPerSecond,
      Walks.longestFrame,
    );
    _last = at;
    final size = this.size();
    if (size == null) return;
    final velocity = Walks.speed * size.width / MascotUnits.side;
    final side = step.facing == MascotFacing.right ? 1.0 : -1.0;
    final walks = step.stance == MascotPose.walking.stance;
    if (_trip case (:final to, arrived: _)
        when walks && (to - x) * side <= velocity * Walks.slowing) {
      _stay(true);
      _go(_toPose(step));
    }
    // Steps get longer and shorter in the time the walk takes to come and go,
    // so the paws do not slide.
    final by = seconds / Walks.ramp;
    final wanted = _trip != null && walks ? side : 0.0;
    _pace += (wanted - _pace).clamp(-by, by);
    final pace = _pace.abs();
    if (pace > 0) {
      // Slow at both ends.
      final eased = lerpDouble(pace * pace, 1 - (1 - pace) * (1 - pace), pace)!;
      x += _pace.sign * eased * velocity * seconds;
    } else if (_trip == null) {
      _going = false;
    }
  }

  // ---- Hands.

  bool get _touched => _touch?.part != null;

  /// Whether a hand that moves from where it came down strokes it. Elsewhere it
  /// is left to what is around, as a page that scrolls.
  bool get strokable => _touched;

  /// How far beside the cat a finger still touches it, in logical pixels: from
  /// just above its head, or between its ears.
  static const fingerReach = 14.0;

  /// How far a hand moves before it strokes, in logical pixels: less than what
  /// is around takes to move, so that the cat gets the gesture first.
  static double strokeSlop({required bool mouse}) =>
      mouse ? _mouseSlop : _fingerSlop;
  static const _mouseSlop = 2.0, _fingerSlop = 4.0;

  /// A pointer came down on it.
  void down(MotionArtTouch touch) {
    _touch = touch;
    if (_touched && _day != null) _keep();
    _nudge(1);
  }

  void _nudge(double force) {
    if (_touch case MotionArtTouch(:final chain?, :final position)) {
      art.poke(chain, position.dx, position.dy, force);
    }
  }

  /// A tap; true when it was on the mascot.
  bool tapped() {
    if (!_touched) return false;
    if (_touch?.chain == null) act('tap');
    return true;
  }

  /// A key press: there is no part to touch, so it does its trick.
  void pressed() {
    if (_day != null) {
      _wake();
      _strollSoon(least: Days.afterHand);
    }
    act('trick');
  }

  /// The hand stays, or [stroking] has begun. A hand that stays on the tail or
  /// an ear tickles it; one that strokes pets it wherever it began.
  void held({bool stroking = false}) {
    if (!_touched || _petted) return;
    if (!stroking && _touch?.chain != null) {
      _nudges = _after(Tail.nudges, () => _nudge(Tail.nudge));
    } else {
      _nudges = null;
      _petted = true;
      _stay();
      _go(wayTo(Stance.petted, step.facing, from: step));
    }
  }

  /// The hand that stayed or stroked lets go.
  void released() {
    _nudges = null;
    if (!_petted) return;
    _petted = false;
    final glow = Step(Stance.petted, step.facing, hold: Holds.afterglow);
    _go([glow, ..._toPose(glow)]);
  }

  // ---- What happens anywhere in the app.

  /// A pointer at [position] on the screen, wherever it is: [moves] while it
  /// hovers or drags, and [ends] when it is lifted or lost.
  void pointer(
    Offset position, {
    required bool touch,
    required bool moves,
    required bool ends,
  }) {
    if (_follows && !touch && moves) {
      _pointer = position;
      _look();
    }
    if (_day == null) return;
    _stirred();
    if (ends) _letGo();
    final place = this.place;
    if (place == null || pose == MascotPose.sitting || touch) return;
    final middle =
        place.topLeft + Offset(place.width / 2 + x, place.height * Days.belly);
    if ((position - middle).distance < place.width * Days.near) _wake();
  }

  /// A key was pressed somewhere.
  void typed() {
    if (_day != null) _stirred();
  }

  /// The app came to the front, or left it.
  void resumed(bool resumed) {
    if (_day != null) resumed ? _begin() : _pause();
  }

  // ---- Eyes.

  void _look() {
    final pointer = _pointer;
    final size = this.size();
    if (pointer == null || size == null) return;
    final middle = size.center(Offset.zero).dx;
    final eyes = Offset(middle + x, size.height * Eyes.level);
    final way = pointer - toGlobal(eyes);
    final far = way.distance;
    if (step.stance.blind || far == 0) {
      return art.shift(Eyes.parts, 0, 0);
    }
    final EyeRange(x: across, :up, :down) = mascot.eyes;
    final by = way / far * math.min(1, far / Eyes.farOff);
    art.shift(Eyes.parts, by.dx * across, by.dy * (by.dy < 0 ? up : down));
  }

  // ---- Its day: it sits, gets drowsy and falls asleep where it is quiet,
  // wakes when somebody comes near, and stretches its legs in between.

  void _takeUp(MascotDay day) {
    _day = day;
    _dayPose = MascotPose.sitting;
    _held = _walking = _tired = false;
    _around = null;
    _begin();
  }

  void _putDown() {
    _pause();
    _day = null;
    _walking = false;
  }

  void _pause() => _rest = _stroll = null;

  void _begin() {
    // Drowsy when it was put by, it has yet to fall asleep.
    if (_dayPose == MascotPose.drowsy) {
      _rest = _after(_day!.doze, () => _be(MascotPose.asleep));
    }
    _stirred();
    _strollSoon();
  }

  void _stirred() {
    _tired = false;
    if (pose != MascotPose.sitting) return;
    _rest = _after(_day!.quiet, _tire);
  }

  void _tire() {
    // A walk or a hand first; tired stays tired.
    if (_walking || _held) {
      _tired = true;
      return;
    }
    _stroll = null;
    _be(MascotPose.drowsy);
    _rest = _after(_day!.doze, () => _be(MascotPose.asleep));
  }

  void _be(MascotPose next) {
    _dayPose = next;
    follow();
  }

  /// It is woken: by a hand, a key or a pointer that comes near.
  void _wake() {
    if (pose != MascotPose.sitting) {
      _be(MascotPose.sitting);
      _strollSoon();
    }
    _stirred();
  }

  /// A hand is on it: it does not walk until it is let go.
  void _keep() {
    _held = true;
    _wake();
  }

  void _letGo() {
    if (!_held) return;
    _held = false;
    _strollSoon(least: Days.afterHand);
    if (_tired) _tire();
  }

  /// Walks after a rest, and at [least] that long from now.
  void _strollSoon({Duration least = Duration.zero}) {
    _stroll = null;
    final day = _day!;
    if (day.room != null) {
      final spread = day.longestRest - day.shortestRest;
      final rest = day.shortestRest + spread * _random.nextDouble();
      _stroll = _after(rest < least ? least : rest, _walk);
    }
  }

  void _walk() {
    final place = this.place;
    if (_reduced || _held || _walking || pose != MascotPose.sitting) {
      return _strollSoon();
    }
    if (place == null) return _strollSoon();
    final far = _day!.room!(place) - place.width * Days.reach;
    final home = x != 0;
    if (!home && far < Days.worth) return _strollSoon();
    _walking = true;
    final share = Days.least + _random.nextDouble() * (1 - Days.least);
    unawaited(
      walkTo(home ? 0 : -far * share).then((_) {
        // It may be gone by now, or be home without having walked.
        if (!_walking) return;
        _walking = false;
        _strollSoon();
        if (_tired) _tire();
        armed();
      }),
    );
  }

  /// Its place is elsewhere now: back to it without a walk.
  void _moved() {
    if (x == 0 && !_walking) return;
    _walking = false;
    _goHome();
    _strollSoon();
  }
}
