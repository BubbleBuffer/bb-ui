// Where a LabelledRow puts the name of its control, and who says it.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the name stands before its control, above it where the control '
      'has no room, and the control says it', (tester) async {
    Future<(Rect, Rect)> rects(double width, {double scale = 1}) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: AppTheme.profile(
              profile: ThemeProfile.standard,
              dark: false,
              child: Center(
                child: SizedBox(
                  width: width,
                  child: LabelledRow(
                    label: 'Night',
                    control: (name) => Toggle(
                      value: true,
                      semanticLabel: name,
                      intent: (_) => Run(() {}),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return (
        tester.getRect(find.text('Night')),
        tester.getRect(find.byType(Toggle)),
      );
    }

    final (name, control) = await rects(300);
    expect(control.left, name.left + Widths.label + Space.md);
    expect(find.bySemanticsLabel('Night'), findsOne);
    for (final narrow in [await rects(200), await rects(300, scale: 2)]) {
      expect(narrow.$2.top, greaterThan(narrow.$1.bottom));
      expect(narrow.$2.left, narrow.$1.left);
    }
  });

  testWidgets('a press on the name acts on the control, and a row that gets '
      'narrow keeps it', (tester) async {
    final field = TextEditingController();
    final focus = FocusNode();
    addTearDown(field.dispose);
    addTearDown(focus.dispose);
    var night = false;
    var asked = 0;
    var amount = .5;
    Future<void> show(double width) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: AppTheme(
            colors: AppColors.light,
            density: Density.pointer,
            child: Overlay.wrap(
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: StatefulBuilder(
                    builder: (context, setState) => Column(
                      children: [
                        LabelledRow(
                          label: 'Night',
                          control: (name) => Toggle(
                            value: night,
                            semanticLabel: name,
                            intent: (on) =>
                                Run(() => setState(() => night = on)),
                          ),
                        ),
                        LabelledRow(
                          label: 'Ask',
                          control: (name) => PhraseButton(
                            'Now',
                            semanticLabel: name,
                            intent: Run(() => asked++),
                          ),
                        ),
                        LabelledRow(
                          label: 'Name',
                          control: (name) => PlainField(
                            controller: field,
                            focusNode: focus,
                            style: ts(
                              TypeScale.pointer.ui,
                              AppColors.light.textPrimary,
                            ),
                            placeholder: '',
                            semanticLabel: name,
                          ),
                        ),
                        SliderRow(
                          label: 'Size',
                          value: amount,
                          format: (value) => value.toStringAsFixed(2),
                          intent: (value) =>
                              Run(() => setState(() => amount = value)),
                        ),
                        LabelledRow(
                          label: 'Colour',
                          control: (name) => SwatchGrid(
                            colors: const [
                              Color(0xFF111111),
                              Color(0xFFEEEEEE),
                            ],
                            semanticLabel: name,
                            selected: null,
                            intent: (_) => Run(() => asked = -1),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await show(400);
    await tester.tap(find.text('Night'));
    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    expect((night, asked), (true, 1));

    await tester.tap(find.text('Size'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('0.55'), findsOne);

    // Which of several is meant, a press on their name does not say.
    await tester.tap(find.text('Colour'));
    await tester.pump();
    expect(asked, 1);
    expect(
      FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<SwatchGrid>(),
      isNotNull,
    );

    await tester.tap(find.text('Name'));
    await tester.pump();
    final editable = tester.state<EditableTextState>(find.byType(EditableText));
    expect(focus.hasPrimaryFocus, isTrue);
    await show(200);
    expect(tester.state(find.byType(EditableText)), same(editable));
    expect(focus.hasPrimaryFocus, isTrue);
  });
}
