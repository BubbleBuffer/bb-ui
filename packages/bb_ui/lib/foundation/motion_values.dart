import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

/// How a value gets to its target.
sealed class Move {
  const Move();

  /// On a spring, from the speed the value has.
  const factory Move.spring(SpringDescription spring) = _SpringMove;

  /// Along a curve in a fixed time.
  const factory Move.ease(Duration duration, Curve curve) = _EaseMove;

  Simulation _from(double value, double velocity, double target);
}

class _SpringMove extends Move {
  const _SpringMove(this.spring);
  final SpringDescription spring;

  @override
  Simulation _from(double value, double velocity, double target) =>
      SpringSimulation(spring, value, target, velocity);
}

class _EaseMove extends Move {
  const _EaseMove(this.duration, this.curve);
  final Duration duration;
  final Curve curve;

  @override
  Simulation _from(double value, double velocity, double target) =>
      _Ease(value, target, _seconds(duration), curve);
}

class _Ease extends Simulation {
  _Ease(this.begin, this.end, this.length, this.curve);
  final double begin;
  final double end;
  final double length;
  final Curve curve;

  @override
  double x(double time) => time >= length
      ? end
      : begin + (end - begin) * curve.transform(time / length);

  @override
  double dx(double time) {
    if (time >= length) return 0;
    final step = length / _steps;
    return (x(time + step) - x(time)) / step;
  }

  @override
  bool isDone(double time) => time >= length;
}

/// How finely the speed along a curve is measured.
const _steps = 100;

double _seconds(Duration d) =>
    d.inMicroseconds / Duration.microsecondsPerSecond;

/// One value that moves as those of [MotionValues] do, on a controller of its
/// own. Its whole way is known when it sets out, so a browser can run it
/// without a frame of ours.
class MotionValue {
  MotionValue(TickerProvider vsync, double start)
    : _controller = AnimationController.unbounded(value: start, vsync: vsync);

  final AnimationController _controller;
  _Way? _way;

  Animation<double> get animation => _controller;
  bool get moving => _controller.isAnimating;

  /// Sends it to [target] by [move]. With [whenDone] it first finishes the
  /// move it is on.
  void to(double target, Move move, {bool whenDone = false}) {
    final before = moving ? _way : null;
    final next = whenDone && before != null
        ? _Way(
            move._from(before.target, 0, target),
            target,
            before: before,
            since: _seconds(_controller.lastElapsedDuration ?? Duration.zero),
          )
        : _Way(
            move._from(
              _controller.value,
              before == null ? 0 : _controller.velocity,
              target,
            ),
            target,
          );
    _way = next;
    _controller.animateWith(next);
  }

  /// Puts it at [target] at once.
  void jump(double target) => _controller.value = target;

  void dispose() => _controller.dispose();
}

/// A move to [target], after the rest of the one [before] it.
class _Way extends Simulation {
  _Way(this.move, this.target, {this.before, this.since = 0})
    : wait = before == null ? 0 : math.max(0, before.length - since);
  final Simulation move;
  final double target;
  final _Way? before;

  /// How far [before] was, and how long it goes on.
  final double since, wait;

  /// When it is there.
  late final double length = () {
    final move = this.move;
    if (move is _Ease) return wait + move.length;
    var taken = 0.0;
    while (!move.isDone(taken)) {
      taken += 1 / _steps;
    }
    return wait + taken;
  }();

  @override
  double x(double time) => time < wait
      ? before!.x(since + time)
      : move.isDone(time - wait)
      ? target
      : move.x(time - wait);

  @override
  double dx(double time) =>
      time < wait ? before!.dx(since + time) : move.dx(time - wait);

  @override
  bool isDone(double time) => time >= wait && move.isDone(time - wait);
}

/// The motion engine of the kit's controls: a few values that move together on
/// one ticker. Artworks and icons have the `MotionPlayer`.
///
/// A value sent somewhere else halfway goes on from where it is, at the speed
/// it has, so motion can be interrupted at any point without a jump.
class MotionValues extends ChangeNotifier {
  MotionValues(TickerProvider vsync, List<double> start)
    : _tracks = [for (final value in start) _Track(value)] {
    _ticker = vsync.createTicker(_tick);
  }

  final List<_Track> _tracks;
  late final Ticker _ticker;
  double _now = 0;

  double operator [](int index) => _tracks[index].value;

  /// Whether any value is moving or waiting to.
  bool get moving => _tracks.any((t) => t.busy);

  /// Sends a value to [target] by [move], after [delay]. With [whenDone] it
  /// first finishes the move it is on.
  void to(
    int index,
    double target,
    Move move, {
    Duration delay = Duration.zero,
    bool whenDone = false,
  }) {
    final track = _tracks[index];
    _wake();
    track.next = (
      at: whenDone && track.run != null ? null : _now + _seconds(delay),
      target: target,
      move: move,
    );
    track.step(_now);
  }

  /// Starts the frames, which go on for as long as this is [moving].
  void _wake() {
    if (_ticker.isActive) return;
    _now = 0;
    _ticker.start();
  }

  /// Puts a value at [target] at once.
  void jump(int index, double target) {
    _tracks[index]
      ..value = target
      ..velocity = 0
      ..run = null
      ..next = null;
    notifyListeners();
  }

  /// One of the values, for something that takes an [Animation].
  Animation<double> animation(int index) => _MotionValue(this, index);

  void _tick(Duration elapsed) {
    _now = _seconds(elapsed);
    for (final track in _tracks) {
      track.step(_now);
    }
    if (!moving) _ticker.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Track {
  _Track(this.value);
  double value;
  double velocity = 0;
  double target = 0;
  double since = 0;
  Simulation? run;

  /// What comes after [run]; without a time, when that is done.
  ({double? at, double target, Move move})? next;

  bool get busy => run != null || next != null;

  void step(double now) {
    final next = this.next;
    final at = next?.at;
    _advance(at != null && at < now ? at : now);
    if (next == null || (at == null ? run != null : at > now)) return;
    this.next = null;
    target = next.target;
    since = at ?? now;
    run = next.move._from(value, velocity, target);
    _advance(now);
  }

  void _advance(double now) {
    final run = this.run;
    if (run == null) return;
    final time = now - since;
    if (run.isDone(time)) {
      value = target;
      velocity = 0;
      this.run = null;
    } else {
      value = run.x(time);
      velocity = run.dx(time);
    }
  }
}

class _MotionValue extends Animation<double> {
  _MotionValue(this._values, this._index);
  final MotionValues _values;
  final int _index;

  @override
  double get value => _values[_index];

  @override
  AnimationStatus get status =>
      _values.moving ? AnimationStatus.forward : AnimationStatus.completed;

  @override
  void addListener(VoidCallback listener) => _values.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _values.removeListener(listener);

  // Nothing in the kit waits for these: a spring has no begin and end.
  @override
  void addStatusListener(AnimationStatusListener listener) {}

  @override
  void removeStatusListener(AnimationStatusListener listener) {}
}
