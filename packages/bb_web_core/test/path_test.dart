// The geometry a painter asks of a path, worked out in Dart.
import 'dart:math' as math;

import 'package:bb_web_core/core.dart';
import 'package:test/test.dart';

void main() {
  test('words, box, inside and length of a square and a circle', () {
    final square = Path()
      ..addPolygon(const [
        Offset(0, 0),
        Offset(10, 0),
        Offset(10, 10),
        Offset(0, 10),
      ], true);
    expect(square.svg, 'M0 0L10 0L10 10L0 10Z');
    expect(square.getBounds(), const Rect.fromLTRB(0, 0, 10, 10));
    expect(square.contains(const Offset(5, 5)), isTrue);
    expect(square.contains(const Offset(11, 5)), isFalse);
    final side = square.computeMetrics().single;
    expect(side.length, 40);
    expect(side.getTangentForOffset(15)!.position, const Offset(10, 5));
    expect(side.getTangentForOffset(15)!.vector, const Offset(0, 1));

    final circle = Path()
      ..addOval(Rect.fromCircle(center: const Offset(10, 10), radius: 10));
    expect(
      circle.computeMetrics().single.length,
      closeTo(2 * math.pi * 10, .05),
    );
    expect(circle.contains(const Offset(3, 3)), isTrue);
    expect(circle.contains(const Offset(2, 2)), isFalse);
    // Its corners meet, with no line of no length between them.
    expect(circle.svg, isNot(contains('L')));
    // Told from the point before, a shape reads the same wherever it is drawn.
    final two =
        (Path()
              ..addOval(const Rect.fromLTWH(0, 0, 3, 3))
              ..addOval(const Rect.fromLTWH(8.1, 16.7, 3, 3)))
            .svgFromLast
            .split('M');
    expect(
      two[1].substring(two[1].indexOf('c')),
      two[2].substring(two[2].indexOf('c')),
    );
  });

  test('a curve bounds by its handles, a line after close starts where the last contour did', () {
    final curve = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(5, 10, 10, 0);
    expect(curve.getBounds(), const Rect.fromLTRB(0, 0, 10, 10));
    expect(curve.contains(const Offset(5, 3)), isTrue);
    expect(curve.contains(const Offset(5, 7)), isFalse);
    final bent = Path()
      ..moveTo(1, 2)
      ..lineTo(3, 2)
      ..close()
      ..lineTo(1, 5);
    expect(bent.svg, 'M1 2L3 2ZM1 2L1 5');
    expect(bent.shift(const Offset(1, 1)).svg, 'M2 3L4 3ZM2 3L2 6');
  });
}
