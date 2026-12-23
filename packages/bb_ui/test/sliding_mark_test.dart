import 'package:bb_ui/foundation/sliding_mark.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Notes where the mark is painted.
class _Recorder extends Decoration {
  const _Recorder(this.marks);
  final List<Rect> marks;
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _RecorderPainter(marks);
}

class _RecorderPainter extends BoxPainter {
  _RecorderPainter(this.marks);
  final List<Rect> marks;
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) =>
      marks.add(offset & configuration.size!);
}

void main() {
  const widths = [40.0, 80.0, 60.0];
  final options = [
    const Rect.fromLTWH(0, 0, 40, 20),
    const Rect.fromLTWH(40, 0, 80, 20),
    const Rect.fromLTWH(120, 0, 60, 20),
  ];
  late List<Rect> marks;
  setUp(() => marks = []);

  Future<void> show(WidgetTester tester, int index, {bool reduced = false}) =>
      tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: SlidingMark(
                index: index,
                count: widths.length,
                decoration: _Recorder(marks),
                builder: (context, keys) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, width) in widths.indexed)
                      SizedBox(key: keys[i], width: width, height: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('the mark slides, turns around where it is, and settles', (
    tester,
  ) async {
    await show(tester, 0);
    expect(marks.last, options[0]);

    await show(tester, 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = marks.last;
    expect(halfway.left, inExclusiveRange(0, 120));

    await show(tester, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(marks.last.left, closeTo(halfway.left, 8));

    await tester.pumpAndSettle();
    expect(marks.last, options[0]);
  });

  testWidgets('it does not slide in from nowhere or with reduced motion', (
    tester,
  ) async {
    await show(tester, -1);
    expect(marks, isEmpty);
    await show(tester, 1);
    expect(marks.last, options[1]);

    await show(tester, 1, reduced: true);
    await show(tester, 2, reduced: true);
    expect(marks.last, options[2]);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
