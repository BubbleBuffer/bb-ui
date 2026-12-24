// What stays in place in an AnchoredList while its rows change around it.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A row that keeps a count of its taps, to tell whether its state survived.
class _Row extends StatefulWidget {
  const _Row(this.id, this.height);
  final String id;
  final double height;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => taps++),
    child: SizedBox(height: widget.height, child: Text('${widget.id}:$taps')),
  );
}

void main() {
  late AnchoredListController controller;
  setUp(() => controller = AnchoredListController());
  tearDown(() => controller.dispose());

  /// Only one frame is pumped: a place found a frame later is a jump on screen.
  Future<void> show(
    WidgetTester tester,
    List<String> ids, {
    Map<String, double> heights = const {},
    double height = 400,
    bool following = false,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          height: height,
          child: AnchoredList(
            controller: controller,
            following: following,
            itemCount: ids.length,
            keyOf: (i) => ids[i],
            indexOf: (id) => ids.contains(id) ? ids.indexOf(id) : null,
            itemBuilder: (_, i) => _Row(ids[i], heights[ids[i]] ?? 50),
          ),
        ),
      ),
    ),
  );

  List<String> rows(int from, int to) => [
    for (var i = from; i < to; i++) 'r$i',
  ];
  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('the row being read keeps its place and state in a drag', (
    tester,
  ) async {
    await show(tester, rows(100, 200), following: true);
    controller.jumpToIndex(40, offset: 10);
    await tester.pump();
    expect(top(tester, 'r140:0'), -10);
    await tester.tap(find.text('r142:0'));
    final finger = await tester.startGesture(const Offset(20, 200));
    await finger.moveBy(const Offset(0, -30));
    await finger.moveBy(const Offset(0, -20));
    await tester.pump();
    final y = top(tester, 'r142:1');

    // Older rows load, a row above grows, new ones arrive, one is added
    // between the reader and the end, and the list gets shorter.
    final grown = {'r139': 400.0};
    await show(tester, rows(0, 200));
    expect(top(tester, 'r142:1'), y);
    await show(tester, rows(0, 200), heights: grown);
    expect(top(tester, 'r142:1'), y);
    await show(tester, [
      ...rows(0, 180),
      'x',
      ...rows(180, 230),
    ], heights: grown);
    expect(top(tester, 'r142:1'), y);
    await show(tester, rows(0, 230), heights: grown, height: 250);
    expect(top(tester, 'r142:1'), y);

    // The finger still moves the list by what it moves.
    await finger.moveBy(const Offset(0, 25));
    await tester.pump();
    expect(top(tester, 'r142:1'), y + 25);
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a row that shrinks off the top and then grows stays in place', (
    tester,
  ) async {
    await show(tester, rows(0, 100), heights: {'r40': 280});
    controller.jumpToIndex(40, offset: 220);
    await tester.pump();
    controller.scroll.jumpTo(controller.scroll.offset + 10);
    await tester.pump();
    for (final height in [150.0, 450.0, 510.0]) {
      await show(tester, rows(0, 100), heights: {'r40': height});
      expect(top(tester, 'r43:0'), height - 230 + 100);
    }
    // Once the reader scrolls on, the row on screen is the one that stays.
    await show(tester, rows(0, 100), heights: {'r40': 150});
    controller.scroll.jumpTo(controller.scroll.offset + 10);
    await tester.pump();
    final y = top(tester, 'r43:0');
    await show(tester, rows(0, 100), heights: {'r40': 450});
    expect(top(tester, 'r43:0'), y);
  });

  testWidgets('following: short rows start at the top, then the end stays', (
    tester,
  ) async {
    await show(tester, rows(0, 2), following: true);
    expect(top(tester, 'r0:0'), 0);
    await tester.tap(find.text('r1:0'));
    await show(tester, rows(0, 3), following: true);
    expect(top(tester, 'r0:0'), 0);
    for (final (count, last) in [(9, 50.0), (40, 50.0), (40, 90.0)]) {
      await show(
        tester,
        rows(0, count),
        following: true,
        heights: {'r${count - 1}': last},
      );
      expect(top(tester, 'r${count - 1}:0'), 400 - last);
      expect(controller.scroll.position.extentAfter, 0);
      if (count == 9) expect(find.text('r1:1'), findsOneWidget);
    }
    await show(tester, rows(0, 40), following: true, height: 300);
    expect(top(tester, 'r39:0'), 250);
  });

  testWidgets('a row is scrolled into view where it belongs', (tester) async {
    await show(tester, rows(0, 100), following: true);
    for (final (alignment, y) in [(0.0, 0.0), (1.0, 350.0)]) {
      await Scrollable.ensureVisible(
        tester.element(find.text('r94:0')),
        alignment: alignment,
      );
      await show(tester, rows(0, 100));
      // At the end there is nothing below to bring r94 to the top.
      expect(top(tester, 'r94:0'), alignment == 0 ? 100 : y);
    }
  });

  testWidgets('a jump near an end leaves no empty space', (tester) async {
    await show(tester, rows(0, 100));
    controller.jumpToIndex(98, alignment: .3);
    await tester.pump();
    expect(top(tester, 'r99:0'), 350);
    controller.jumpToIndex(1, alignment: .3);
    await tester.pump();
    expect(top(tester, 'r0:0'), 0);
  });
}
