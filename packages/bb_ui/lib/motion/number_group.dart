// Numbers that move together on one spring, from stop to stop.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/physics.dart';

/// Closer than this and slower, a number is there.
const _near = .001;

/// Where a [NumberGroup] heads for from the time [at] on; without a [spring] it
/// is there at once.
typedef GroupStop = ({
  double at,
  List<double> target,
  SpringDescription? spring,
});

/// A few numbers that move together. What they are at a time does not depend on
/// the frames before it.
class NumberGroup {
  NumberGroup(List<double> start)
    : values = Float64List.fromList(start),
      _speeds = Float64List(start.length),
      _from = Float64List(start.length),
      _was = Float64List(start.length);

  final Float64List values;
  final Float64List _speeds;

  /// The values and the speeds the spring started with.
  final Float64List _from;
  final Float64List _was;
  List<double> _target = const [];
  double _since = 0;

  /// What becomes of a distance of 1 and of a speed of 1 on the spring; null at
  /// rest.
  (Simulation, Simulation)? _run;
  List<GroupStop> _stops = const [];
  int _next = 0;

  /// Goes up when the values change.
  int get version => _version;
  int _version = 0;

  bool get moving => _run != null || _next < _stops.length;

  /// Heads for [stops], in place of those that have not come yet.
  void go(double now, List<GroupStop> stops) {
    step(now);
    _stops = stops;
    _next = 0;
  }

  void jump(List<double> target) {
    _stops = const [];
    _next = 0;
    _rest(target);
  }

  /// The values at [now], which is never before that of an earlier call.
  Float64List step(double now) {
    while (_next < _stops.length && _stops[_next].at <= now) {
      final (:at, :target, :spring) = _stops[_next++];
      _advance(at);
      if (spring == null) {
        _rest(target);
        continue;
      }
      _from.setAll(0, values);
      _was.setAll(0, _speeds);
      _target = target;
      _since = at;
      _run = (
        SpringSimulation(spring, 1, 0, 0),
        SpringSimulation(spring, 0, 0, 1),
      );
    }
    _advance(now);
    return values;
  }

  void _advance(double now) {
    final run = _run;
    if (run == null) return;
    final time = math.max(0.0, now - _since);
    final (distance, speed) = run;
    final (a, da) = (distance.x(time), distance.dx(time));
    final (b, db) = (speed.x(time), speed.dx(time));
    var there = true;
    for (var i = 0; i < values.length; i++) {
      final away = _from[i] - _target[i];
      final left = a * away + b * _was[i];
      values[i] = _target[i] + left;
      _speeds[i] = da * away + db * _was[i];
      there = there && left.abs() < _near && _speeds[i].abs() < _near;
    }
    _version++;
    if (there) _rest(_target);
  }

  void _rest(List<double> target) {
    values.setAll(0, target);
    _speeds.fillRange(0, _speeds.length, 0);
    _run = null;
    _version++;
  }
}
