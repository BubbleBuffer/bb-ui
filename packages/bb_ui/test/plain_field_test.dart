// PlainField: one line by default, wraps and grows up to maxLines, and a
// read-only field takes focus but not edits.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _long =
    'one two three four five six seven eight nine ten eleven twelve '
    'thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty';

Future<(TextEditingController, FocusNode)> _pump(
  WidgetTester tester, {
  String text = '',
  int? minLines,
  int maxLines = 1,
  bool readOnly = false,
}) async {
  tester.view.physicalSize = const Size(600, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = TextEditingController(text: text);
  final focus = FocusNode();
  addTearDown(controller.dispose);
  addTearDown(focus.dispose);
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: AppColors.light.bgPrimary,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Builder(
          builder: (context) => Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 160,
              child: PlainField(
                key: const ValueKey('field'),
                controller: controller,
                focusNode: focus,
                style: ts(context.type.ui, context.colors.textPrimary),
                placeholder: 'Name',
                minLines: minLines,
                maxLines: maxLines,
                readOnly: readOnly,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return (controller, focus);
}

double _height(WidgetTester tester) =>
    tester.getSize(find.byKey(const ValueKey('field'))).height;

void main() {
  testWidgets('maxLines wraps the text and grows the field up to that many', (
    tester,
  ) async {
    await _pump(tester, text: _long);
    final one = _height(tester);
    await _pump(tester, text: _long, maxLines: 2);
    final two = _height(tester);
    await _pump(tester, text: _long, maxLines: 20);
    final all = _height(tester);
    expect(two, closeTo(one * 2, 1));
    expect(all, greaterThan(two));
    await _pump(tester, minLines: 3, maxLines: 5);
    expect(_height(tester), closeTo(one * 3, 1));
  });

  testWidgets('a read-only field is focusable and refuses edits', (
    tester,
  ) async {
    final (controller, focus) = await _pump(
      tester,
      text: 'fixed',
      readOnly: true,
    );
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    tester.testTextInput.enterText('changed');
    await tester.pump();
    expect(controller.text, 'fixed');
  });
}
