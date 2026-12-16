// SettingsHeading takes an action, SettingsField a label, an error and a
// trailing widget, KeyValueRow a copy button and a trailing widget.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(600, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 400, child: child),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('SettingsHeading puts its action at the end of the title line', (
    tester,
  ) async {
    await _pump(
      tester,
      const SettingsHeading(
        'Servers',
        action: SizedBox(key: ValueKey('action'), width: 80, height: 48),
      ),
    );
    final action = tester.getRect(find.byKey(const ValueKey('action')));
    final title = tester.getRect(find.text('Servers'));
    expect(action.right, 400);
    expect(action.center.dy, closeTo(title.center.dy, 1));
    expect(action.top, 0);
  });

  testWidgets('SettingsField shows label, error and trailing', (tester) async {
    final controller = TextEditingController(text: 'abc');
    addTearDown(controller.dispose);
    await _pump(
      tester,
      SettingsField(
        controller: controller,
        label: 'Host',
        error: 'Not a host',
        readOnly: true,
        trailing: const SizedBox(key: ValueKey('tail'), width: 30, height: 20),
      ),
    );
    expect(find.text('Host'), findsOneWidget);
    expect(find.text('Not a host'), findsOneWidget);
    final field = tester.getRect(find.byType(FieldFrame));
    expect(
      field.contains(tester.getCenter(find.byKey(const ValueKey('tail')))),
      isTrue,
    );
    expect(
      tester.getRect(find.text('Not a host')).top,
      greaterThan(field.bottom),
    );
    expect(tester.getRect(find.text('Host')).bottom, lessThan(field.top));
  });

  testWidgets('KeyValueRow copyable and trailing follow the value', (
    tester,
  ) async {
    await _pump(
      tester,
      const KeyValueRow(
        'PC ID',
        'ab12',
        mono: true,
        copyable: true,
        trailing: SizedBox(key: ValueKey('tail'), width: 20, height: 20),
      ),
    );
    final value = tester.getRect(find.text('ab12'));
    final copy = tester.getRect(find.byType(CopyButton));
    final tail = tester.getRect(find.byKey(const ValueKey('tail')));
    expect(copy.left, greaterThanOrEqualTo(value.right));
    expect(tail.left, greaterThanOrEqualTo(copy.right));
  });
}
