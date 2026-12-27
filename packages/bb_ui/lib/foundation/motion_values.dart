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

  /// Around and around, once per [round]: from where the value is up to 1, on
  /// from 0, until something else is asked of it.
  const factory Move.repeat(Duration round) = _RepeatMove;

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

class _RepeatMove extends Move {
  const _RepeatMove(this.round);
  final Duration round;

  @override
  Simulation _from(double value, double velocity, double target) =>
      _Repeat(value, _seconds(round));
}

class _Repeat extends Simulation {
  _Repeat(this.begin, this.round);
  final double begin;
  final double round;

  @override
  double x(double time) => (begin + time / round) % 1;

  @override
  double dx(double time) => 1 / round;

  @override
  bool isDone(double time) => false;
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

/// The kit's one motion engine: a few values that move together on one ticker.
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
    wake();
    track.next = (
      at: whenDone && track.run != null ? null : _now + _seconds(delay),
      target: target,
      move: move,
    );
    track.step(_now);
  }

  /// Starts the frames, which go on for as long as this is [moving].
  @protected
  void wake() {
    if (_ticker.isActive) return;
    _now = 0;
    _ticker.start();
  }

  /// What moves along with the values: called on every frame after them, with
  /// the time since the one before.
  @protected
  void passed(double seconds) {}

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
    final before = _now;
    _now = _seconds(elapsed);
    for (final track in _tracks) {
      track.step(_now);
    }
    passed(_now - before);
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
