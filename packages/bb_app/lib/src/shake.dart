import 'dart:math' as math;

/// Decides from accelerometer samples whether a phone was shaken: three jolts
/// of [thresholdG] or more within a second. Pure, so the app brings the
/// sensor. Sample every 20 ms or so; the usual 200 ms misses short shakes.
class ShakeDetector {
  ShakeDetector({this.thresholdG = defaultThresholdG});

  static const defaultThresholdG = 2.7;

  /// The total force of a jolt, gravity included, in g. A phone at rest is 1.
  final double thresholdG;

  static const _gravity = 9.80665;
  static const _jolts = 3;
  static const _window = Duration(seconds: 1);

  /// A sensor reports one swing many times: samples this close are one jolt.
  static const _joltGap = Duration(milliseconds: 150);

  /// After a shake, samples are ignored for this long.
  static const _pause = Duration(seconds: 2);

  final _seen = <DateTime>[];
  DateTime? _lastShake;

  /// Feeds one sample in m/s², gravity included. True when it completes a
  /// shake.
  bool add(double x, double y, double z, DateTime time) {
    final lastShake = _lastShake;
    if (lastShake != null && time.difference(lastShake) < _pause) return false;
    if (math.sqrt(x * x + y * y + z * z) < thresholdG * _gravity) return false;
    if (_seen.isNotEmpty && time.difference(_seen.last) < _joltGap) {
      return false;
    }
    _seen
      ..removeWhere((t) => time.difference(t) > _window)
      ..add(time);
    if (_seen.length < _jolts) return false;
    _seen.clear();
    _lastShake = time;
    return true;
  }

  /// Forgets the jolts so far. Call it when a shake should not count, for
  /// example while the report is already open or the app is in the background.
  void reset() => _seen.clear();
}
