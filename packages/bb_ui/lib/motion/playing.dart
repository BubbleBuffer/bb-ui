// Actions and loops as they play.

import 'motion_data.dart';

/// Loops take over from each other in this many seconds.
const _crossing = .25;

/// The smooth step from one share of a loop to another.
const _smooth = 3;

double secondsOf(Duration d) =>
    d.inMicroseconds / Duration.microsecondsPerSecond;

/// An action or a loop that plays since a time.
class Playing {
  Playing(this.keys, this.since) : _duration = secondsOf(keys.duration);
  final MotionAction keys;
  final double _duration;
  double since;

  double progressAt(double time) =>
      time < since ? 0 : (time - since) / _duration;
  bool overAt(double time) => progressAt(time) >= 1;
}

/// A loop, and the share it has while it comes and goes.
class PlayingLoop extends Playing {
  PlayingLoop(super.keys, super.since) : _at = since;
  double _from = 0;
  double to = 1;
  double _at;

  @override
  double progressAt(double time) => super.progressAt(time) % 1;

  double shareAt(double time) {
    final x = ((time - _at) / _crossing).clamp(0.0, 1.0);
    return _from + (to - _from) * x * x * (_smooth - 2 * x);
  }

  void fade(double to, double now) {
    _from = shareAt(now);
    this.to = to;
    _at = now;
  }

  /// Moves its start on by the time it was stopped.
  void shift(double seconds) {
    since += seconds;
    _at += seconds;
  }

  bool goneAt(double time) => to == 0 && time - _at >= _crossing;
}
