import 'package:bb_app/bb_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026);

  /// The times (ms) at which jolts of [g] at [at] made a shake.
  List<int> shakes(List<int> at, {double g = 3, double threshold = 2.7}) {
    final detector = ShakeDetector(thresholdG: threshold);
    return [
      for (final ms in at)
        if (detector.add(
          0,
          0,
          g * 9.80665,
          start.add(Duration(milliseconds: ms)),
        ))
          ms,
    ];
  }

  test('three jolts within a second are a shake, then a pause', () {
    expect(shakes([0, 300, 600]), [600]);
    expect(shakes([0, 300, 600, 900, 1200, 1500, 2700, 3000, 3300]), [
      600,
      3300,
    ]);
  });

  test('anything less is not', () {
    expect(shakes([0, 300]), isEmpty, reason: 'two jolts');
    expect(shakes([0, 600, 1300]), isEmpty, reason: 'too slow');
    expect(shakes([0, 20, 40, 60, 80, 100]), isEmpty, reason: 'one swing');
    expect(shakes([0, 300, 600], g: 2.6), isEmpty, reason: 'too soft');
    expect(shakes([0, 300, 600], threshold: 3.5), isEmpty);
  });

  test('reset forgets the jolts so far', () {
    final detector = ShakeDetector();
    bool jolt(int ms) =>
        detector.add(30, 0, 0, start.add(Duration(milliseconds: ms)));
    jolt(0);
    jolt(300);
    detector.reset();
    expect(jolt(600), isFalse);
  });
}
