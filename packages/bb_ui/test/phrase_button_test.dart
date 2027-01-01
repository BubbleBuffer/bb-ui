// A phrase to press, and the blank of a sentence.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a blank says what it is for, a press fills it with the next '
      'choice, and its width stays', (tester) async {
    const choices = ['tapped', 'left alone'];
    var at = 0;
    Future<void> pump({bool enabled = true}) => tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: PhraseButton(
              choices[at],
              width: 90,
              semanticLabel: 'When: ${choices[at]}',
              intent: enabled ? Run(() => at = 1) : null,
            ),
          ),
        ),
      ),
    );
    await pump();
    final size = tester.getSize(find.byType(PhraseButton));
    expect(size.width, 90);
    await tester.tap(find.text('tapped'));
    await pump();
    final shown = find.ancestor(
      of: find.text('left alone'),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(shown).opacity, greaterThan(.3));
    await tester.pumpAndSettle();
    expect(find.text('left alone'), findsOne);
    expect(tester.getSize(find.byType(PhraseButton)), size);
    expect(
      tester.getSemantics(find.bySemanticsLabel('When: left alone')),
      isSemantics(isButton: true, isEnabled: true),
    );

    at = 0;
    await pump(enabled: false);
    await tester.tap(find.byType(PhraseButton), warnIfMissed: false);
    expect(at, 0);
  });

  testWidgets('while it is pressed, nothing behind it shows through', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: PhraseButton('tapped', intent: Run(() {}))),
        ),
      ),
    );
    Color face() => tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(PhraseButton),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((box) => (box.decoration as dynamic).color as Color?)
        .nonNulls
        .first;
    final rest = face();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(PhraseButton)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(face(), isNot(rest));
    expect(face().a, 1);
    await finger.up();
    await tester.pumpAndSettle();
  });
}
