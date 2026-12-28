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
}
