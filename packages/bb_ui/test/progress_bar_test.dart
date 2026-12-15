import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget bar, {bool reduce = false}) =>
    tester.pumpWidget(
      AppTheme(
        colors: AppColors.darkTheme,
        density: Density.pointer,
        child: WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 200, child: bar),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('a determinate ProgressBar fills its share and says it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      const ProgressBar(value: 0.25, semanticLabel: 'Uploading'),
    );
    final fill = tester.getSize(find.byType(FractionallySizedBox));
    expect(fill.width, closeTo(50, 0.01));
    final node = tester.getSemantics(find.bySemanticsLabel('Uploading'));
    expect(node.value, '25%');
    handle.dispose();
  });

  testWidgets('an indeterminate ProgressBar moves, and rests when asked', (
    tester,
  ) async {
    await _pump(tester, const ProgressBar());
    final start = tester.getRect(find.byType(FractionallySizedBox)).left;
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      tester.getRect(find.byType(FractionallySizedBox)).left,
      isNot(start),
    );

    await _pump(tester, const ProgressBar(), reduce: true);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.getRect(find.byType(FractionallySizedBox)).left, 0);
  });
}
