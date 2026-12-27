import 'dart:ui' show Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Density density = Density.pointer,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: density,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('every preset and icon-only invoke their Action and are '
      'disabled without one', (t) async {
    final buttons = <(String, Widget Function(Intent))>[
      (
        'Button.primary',
        (intent) => Button.primary(label: 'Go', intent: intent),
      ),
      (
        'Button.secondary',
        (intent) => Button.secondary(label: 'Go', intent: intent),
      ),
      ('Button.quiet', (intent) => Button.quiet(label: 'Go', intent: intent)),
      ('Button.danger', (intent) => Button.danger(label: 'Go', intent: intent)),
      (
        'Button.destructive',
        (intent) => Button.destructive(label: 'Go', intent: intent),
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

  testWidgets('an expanded button fills a bounded width and fits its label in '
      'a plain Row', (t) async {
    final buttons = <String, Widget Function({bool expand})>{
      'outlined': ({expand = false}) =>
          Button.secondary(label: 'Go', intent: const Ping(), expand: expand),
      'quiet': ({expand = false}) =>
          Button.quiet(label: 'Go', intent: const Ping(), expand: expand),
    };
    for (final MapEntry(key: name, value: build) in buttons.entries) {
      Size size() => t.getSize(find.byType(Hover));
      await _pump(t, Row(children: [build()]));
      final fitted = size();
      await _pump(t, Row(children: [build(expand: true)]));
      expect(size(), fitted, reason: name);
      await _pump(t, SizedBox(width: 300, child: build(expand: true)));
      expect(size(), Size(300, fitted.height), reason: name);
    }
  });

  testWidgets('without a size a button fits the density', (t) async {
    const go = Run(null);
    final buttons = <String, (Widget, double, double)>{
      'filled': (const Button.primary(label: 'Go', intent: go), 36, 48),
      'outlined': (const Button.secondary(label: 'Go', intent: go), 36, 48),
      'quiet': (const Button.quiet(label: 'Go', intent: go), 28, 28),
      'icon': (const Button.icon(Ico.plus, intent: go), 28, 28),
      'given': (
        const Button.primary(label: 'Go', intent: go, size: ControlSize.md),
        32,
        32,
      ),
    };
    for (final MapEntry(key: name, value: (button, pointer, touch))
        in buttons.entries) {
      await _pump(t, button);
      expect(t.getSize(find.byType(Hover)).height, pointer, reason: name);
      await _pump(t, button, density: Density.touch);
      expect(t.getSize(find.byType(Hover)).height, touch, reason: name);
    }
  });

  testWidgets('busy shows a Spinner and does not invoke', (t) async {
    var runs = 0;
    await _pump(
      t,
      Answer(
        onPing: (_) => runs++,
        child: const Button.primary(label: 'Save', intent: Ping(), busy: true),
      ),
    );
    expect(find.byType(Spinner), findsOneWidget);
    await t.tap(find.byType(Hover));
    await t.pump();
    expect(runs, 0);
  });

  testWidgets('a button that opens something has a chevron that turns, and '
      'says whether it is open', (t) async {
    final handle = t.ensureSemantics();
    final buttons = <String, Widget Function(bool? open)>{
      'primary': (open) =>
          Button.primary(label: 'Go', open: open, intent: const Ping()),
      'quiet': (open) =>
          Button.quiet(label: 'Go', open: open, intent: const Ping()),
      'icon': (open) => Button.icon(
        Ico.plus,
        semanticLabel: 'Go',
        open: open,
        intent: const Ping(),
      ),
    };
    for (final MapEntry(key: name, value: build) in buttons.entries) {
      for (final open in [null, false, true]) {
        await _pump(t, Answer(onPing: (_) {}, child: build(open)));
        await t.pumpAndSettle();
        expect(
          t
              .getSemantics(find.bySemanticsLabel('Go'))
              .flagsCollection
              .isExpanded,
          switch (open) {
            null => Tristate.none,
            false => Tristate.isFalse,
            true => Tristate.isTrue,
          },
          reason: name,
        );
        final turn = find.byType(RotationTransition);
        expect(turn, open == null ? findsNothing : findsOneWidget);
        if (open == null) continue;
        expect(
          t.widget<RotationTransition>(turn).turns.value,
          open ? .5 : 0,
          reason: name,
        );
      }
    }
    handle.dispose();
  });

  testWidgets('a block with a chevron or without a label is as tall as a '
      'field beside it', (t) async {
    for (final density in [Density.pointer, Density.touch]) {
      await _pump(
        t,
        density: density,
        Answer(
          onPing: (_) {},
          child: Builder(
            builder: (context) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Button.secondary(
                  label: 'Go',
                  open: false,
                  intent: const Ping(),
                ),
                const Button.icon(
                  Ico.plus,
                  outline: true,
                  open: false,
                  intent: Ping(),
                ),
                SelectButton<int>(
                  value: 1,
                  size: context.blockSize,
                  options: const [1],
                  labelOf: (o) => '$o',
                  intent: Ping.new,
                ),
              ],
            ),
          ),
        ),
      );
      final field = density == Density.touch
          ? ControlSize.xxl.height
          : ControlSize.lg.height;
      expect(t.widgetList(find.byType(Hover)).length, 3);
      for (var i = 0; i < 3; i++) {
        expect(
          t.getSize(find.byType(Hover).at(i)).height,
          field,
          reason: '$i, $density',
        );
      }
    }
  });
}
