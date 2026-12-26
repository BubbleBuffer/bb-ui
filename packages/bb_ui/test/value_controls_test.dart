// The rules every toggle, checkbox, select and segmented control shares with
// a button: busy while a slow Run is at work, disabled without one, a failure
// that shows, and room for a finger.

import 'dart:async' show Completer, runZonedGuarded;
import 'dart:ui' show Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Build = Widget Function(Intent Function() run);

/// Each control, and the text of the part that takes the press.
final _controls = <String, (_Build, String?)>{
  'Toggle': ((run) => Toggle(value: false, intent: (_) => run()), null),
  'StacksCheckbox': (
    (run) => StacksCheckbox(checked: false, intent: (_) => run()),
    null,
  ),
  'SelectButton': (
    (run) => SelectButton<String>(
      value: 'one',
      options: const ['one', 'two'],
      labelOf: (o) => o,
      intent: (_) => run(),
    ),
    'one',
  ),
  'Segmented': (
    (run) => Segmented<String>(
      value: 'one',
      options: const [
        SegmentOption(value: 'one', label: 'one'),
        SegmentOption(value: 'two', label: 'two'),
      ],
      intent: (_) => run(),
    ),
    'two',
  ),
};

Future<void> _pump(
  WidgetTester t,
  Widget child, {
  Density density = Density.pointer,
}) => t.pumpWidget(
  AppTheme(
    colors: AppColors.light,
    density: density,
    child: WidgetsApp(
      key: UniqueKey(),
      color: AppColors.light.accent,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: Center(child: child),
    ),
  ),
);

Finder _surface(String? text) =>
    text == null ? find.byType(Hover) : find.widgetWithText(Hover, text);

void main() {
  for (final MapEntry(key: name, value: (build, part)) in _controls.entries) {
    testWidgets('$name is busy while its Run works, then says it failed', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      var runs = 0;
      var work = Completer<void>();
      await _pump(
        t,
        build(
          () => Run(() {
            runs++;
            return (work = Completer()).future;
          }),
        ),
      );
      Future<void> press() async {
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        final option = find.byKey(const ValueKey('option-two'));
        if (option.evaluate().isEmpty) return;
        await t.tap(option);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
      }

      final node = Focus.of(
        t.element(
          find
              .descendant(of: _surface(part), matching: find.byType(Padding))
              .first,
        ),
      )..requestFocus();
      await t.pump();
      final errors = <Object>[];
      await runZonedGuarded(press, (error, _) => errors.add(error));
      expect(runs, 1);
      expect(find.byType(Spinner), findsOneWidget);
      expect(node.hasPrimaryFocus, isTrue, reason: 'keeps the focus');
      await press();
      await t.tap(_surface(part), warnIfMissed: false);
      await t.pump();
      expect(runs, 1, reason: 'busy');

      Iterable<Object> failed() => find.semantics
          .byPredicate((node) => node.value == 'Failed')
          .evaluate();
      expect(failed(), isEmpty);
      work.completeError(StateError('offline'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      expect(errors.single, isStateError);
      expect(find.byType(Spinner), findsNothing);
      expect(failed(), hasLength(1));
      await t.pumpAndSettle();
      expect(failed(), isEmpty);
      semantics.dispose();
    });

    testWidgets('$name is disabled without a function, and fits a finger', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      await _pump(t, build(() => const Run(null)), density: Density.touch);
      final flags = find.semantics
          .byPredicate(
            (node) => node.flagsCollection.isEnabled != Tristate.none,
          )
          .evaluate()
          .map((node) => node.flagsCollection.isEnabled);
      expect(flags, isNotEmpty);
      expect(flags, everyElement(Tristate.isFalse));

      var runs = 0;
      await _pump(t, build(() => Run(() => runs++)), density: Density.touch);
      final area = t.getRect(find.byType(TouchArea));
      expect(area.height, Metrics.touch.target.height);
      final x = t.getCenter(_surface(part)).dx;
      await t.tapAt(Offset(x, area.top + 1));
      await t.pumpAndSettle();
      final option = find.byKey(const ValueKey('option-two'));
      if (option.evaluate().isNotEmpty) await t.tap(option);
      await t.pumpAndSettle();
      expect(runs, 1);
      semantics.dispose();
    });
  }

  testWidgets('a tap on its row makes a switch busy too', (t) async {
    var runs = 0;
    final work = Completer<void>();
    await _pump(
      t,
      SettingsRow(
        label: 'Wi-Fi',
        trailing: Toggle(
          value: false,
          intent: (_) => Run(() {
            runs++;
            return work.future;
          }),
        ),
      ),
    );
    await t.tap(find.text('Wi-Fi'));
    await t.pump();
    expect(find.byType(Spinner), findsOneWidget);
    await t.tap(find.text('Wi-Fi'));
    expect(runs, 1);
    await t.pumpWidget(const SizedBox());
  });
}
