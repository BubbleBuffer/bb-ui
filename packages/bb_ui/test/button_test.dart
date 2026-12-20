import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('every kind and icon-only invoke their Action and are '
      'disabled without one', (t) async {
    final buttons = <(String, Widget Function(Intent))>[
      for (final kind in ButtonKind.values)
        (
          kind.name,
          (intent) => Button(label: 'Go', intent: intent, kind: kind),
        ),
      (
        'Button.icon',
        (intent) => Button.icon(Ico.plus, intent: intent, semanticLabel: 'Go'),
      ),
    ];
    for (final (name, build) in buttons) {
      var runs = 0;
      await _pump(t, Answer(onPing: (_) => runs++, child: build(const Ping())));
      await t.tap(find.byType(Hover));
      await t.pump();
      expect(runs, 1, reason: name);

      await _pump(t, build(const Ping()));
      expect(
        t.widget<ControlMark>(find.byType(ControlMark)).enabled,
        isFalse,
        reason: name,
      );
      await t.tap(find.byType(Hover));
      await t.pump();
      expect(runs, 1, reason: name);
    }
  });

  testWidgets('busy shows a Spinner and does not invoke', (t) async {
    var runs = 0;
    await _pump(
      t,
      Answer(
        onPing: (_) => runs++,
        child: const Button(
          label: 'Save',
          intent: Ping(),
          kind: ButtonKind.primary,
          busy: true,
        ),
      ),
    );
    expect(find.byType(Spinner), findsOneWidget);
    await t.tap(find.byType(Hover));
    await t.pump();
    expect(runs, 0);
  });

  testWidgets('forwards mark as their own type and a direct Button as Button', (
    t,
  ) async {
    final controls = <(String, Widget, Type)>[
      (
        'PrimaryButton',
        const PrimaryButton(label: 'Go', intent: Ping()),
        PrimaryButton,
      ),
      (
        'SecondaryButton',
        const SecondaryButton(label: 'Go', intent: Ping()),
        SecondaryButton,
      ),
      ('TextBtn', const TextBtn('Go', intent: Ping()), TextBtn),
      (
        'IconBtn',
        const IconBtn(Ico.plus, intent: Ping(), semanticLabel: 'Go'),
        IconBtn,
      ),
      ('Button', const Button(label: 'Go', intent: Ping()), Button),
      (
        'Button.icon',
        const Button.icon(Ico.plus, intent: Ping(), semanticLabel: 'Go'),
        Button,
      ),
    ];
    for (final (name, widget, control) in controls) {
      await _pump(t, widget);
      expect(
        t.widget<ControlMark>(find.byType(ControlMark)).control,
        control,
        reason: name,
      );
    }
  });
}
