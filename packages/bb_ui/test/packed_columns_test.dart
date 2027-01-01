// PackedColumns: placement by weight, one column when narrow, columns that
// end level, and the state of a child while the width changes.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester t, double width, Widget child) {
    t.view.physicalSize = const Size(1400, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    return t.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: WidgetsApp(
          color: AppColors.light.bgPrimary,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );
  }

  testWidgets('children pack by weight, stack when narrow and end level, '
      'keeping their state', (t) async {
    Widget page() => PackedColumns(
      minCardWidth: 100,
      gap: 10,
      children: [
        (child: const SizedBox(key: ValueKey('a'), height: 100), weight: 1),
        (child: _Counter(key: const ValueKey('b'), height: 30), weight: 1),
        (child: const SizedBox(key: ValueKey('c'), height: 20), weight: 3),
        (child: const SizedBox(key: ValueKey('d'), height: 30), weight: 1),
      ],
    );
    Rect place(String key) => t.getRect(find.byKey(ValueKey(key)));

    await pump(t, 500, page());
    await t.tap(find.text('Count 0'));
    await t.pump();
    expect(find.text('Count 1'), findsOne);

    // Weights: a and c on the left, b and d on the right. The right column
    // is shorter, so d stretches to the bottom of c.
    expect((place('a').left, place('a').top), (0, 0));
    expect((place('c').left, place('c').top), (0, 110));
    expect(place('b').left, closeTo(255, .01));
    expect((place('b').top, place('b').height), (0, 30));
    expect(place('d').left, closeTo(255, .01));
    expect((place('d').top, place('d').height), (40, 90));
    expect(place('c').bottom, closeTo(place('d').bottom, .01));

    // Narrower than two cards and the gap: one column in the given order.
    await pump(t, 200, page());
    expect(find.text('Count 1'), findsOne);
    expect(place('a').top, 0);
    expect(place('b').top, 110);
    expect(place('c').top, 150);
    expect(place('d').top, 180);
    for (final key in ['a', 'b', 'c', 'd']) {
      expect(place(key).left, 0);
      expect(place(key).width, 200);
    }
    expect(place('d').height, 30);

    // Back to two columns: the same child keeps its count.
    await pump(t, 500, page());
    expect(find.text('Count 1'), findsOne);
    expect(place('b').left, closeTo(255, .01));
    expect((place('b').top, place('b').height), (0, 30));
    expect(place('c').bottom, closeTo(place('d').bottom, .01));
  });
}

class _Counter extends StatefulWidget {
  const _Counter({super.key, required this.height});
  final double height;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _count = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _count++),
    child: SizedBox(height: widget.height, child: Text('Count $_count')),
  );
}
