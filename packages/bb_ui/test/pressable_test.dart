// Pressable resolves its Intent, owns disabled and busy state, semantics,
// tooltip, ControlMark and the touch target size, and leaves the look to its
// builder.

import 'dart:async' show Completer, runZonedGuarded;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Density density = Density.pointer,
  VoidCallback? onPing,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: density,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, _) => Overlay(
          key: UniqueKey(),
          initialEntries: [
            OverlayEntry(
              builder: (_) => Center(
                child: onPing == null
                    ? child
                    : Answer(onPing: (_) => onPing(), child: child),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('no Action for the intent leaves the control disabled', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    PressableState? seen;
    await _pump(
      t,
      Pressable(
        intent: const Ping(),
        control: Pressable,
        semanticLabel: 'Press',
        builder: (context, state) {
          seen = state;
          return const SizedBox(key: ValueKey('look'), width: 40, height: 20);
        },
      ),
    );
    await t.tap(find.byType(Pressable));
    await t.pump();
    expect(seen, isNotNull);
    expect(seen!.enabled, isFalse);
    expect(seen!.busy, isFalse);
    final node = t.getSemantics(find.bySemanticsLabel('Press'));
    expect(
      node,
      isSemantics(
        label: 'Press',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    semantics.dispose();
  });

  testWidgets('without an intent it is plain content, not a disabled button', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await _pump(
      t,
      Pressable(
        intent: null,
        control: Pressable,
        semanticLabel: 'Row',
        builder: (_, _) => const SizedBox.square(dimension: 10),
      ),
    );
    expect(
      t.getSemantics(find.bySemanticsLabel('Row')),
      isSemantics(isButton: false, hasEnabledState: false),
    );
    semantics.dispose();
  });

  testWidgets('an enabled Action runs once on tap, Enter and Space', (t) async {
    final semantics = t.ensureSemantics();
    var runs = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await _pump(
      t,
      Pressable(
        intent: const Ping(),
        control: Pressable,
        focusNode: focus,
        builder: (context, state) => const Text('Go'),
      ),
      onPing: () => runs++,
    );
    expect(
      t.getSemantics(find.bySemanticsLabel('Go')),
      isSemantics(
        label: 'Go',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
      ),
    );
    final buttonNodes = find.semantics.byPredicate(
      (node) => node.flagsCollection.isButton,
    );
    expect(buttonNodes.evaluate(), hasLength(1));
    expect(
      find.semantics.byAction(SemanticsAction.tap).evaluate(),
      hasLength(1),
    );
    await t.tap(find.text('Go'));
    await t.pump();
    expect(runs, 1, reason: 'tap');

    focus.requestFocus();
    await t.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(runs, 2, reason: 'Enter');

    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await t.pump();
    expect(runs, 3, reason: 'Space');
    semantics.dispose();
  });

  testWidgets('busy disables the control and does not run the Action', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    var runs = 0;
    PressableState? seen;
    await _pump(
      t,
      Pressable(
        intent: const Ping(),
        control: Pressable,
        semanticLabel: 'Busy',
        busy: true,
        builder: (context, state) {
          seen = state;
          return const SizedBox(key: ValueKey('look'), width: 40, height: 20);
        },
      ),
      onPing: () => runs++,
    );
    await t.tap(find.byType(Pressable));
    await t.pump();
    expect(runs, 0);
    expect(seen!.busy, isTrue);
    expect(seen!.enabled, isFalse);
    expect(
      t.getSemantics(find.bySemanticsLabel('Busy')),
      isSemantics(
        label: 'Busy',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    semantics.dispose();
  });

  testWidgets('touch density adds a target-sized hit box around the look', (
    t,
  ) async {
    var runs = 0;
    await _pump(
      t,
      Pressable(
        intent: const Ping(),
        control: Pressable,
        semanticLabel: 'Press',
        builder: (context, state) =>
            const SizedBox(key: ValueKey('look'), width: 20, height: 10),
      ),
      density: Density.touch,
      onPing: () => runs++,
    );
    final target = Metrics.touch.target.height;
    final area = find.byType(TouchArea);
    expect(area, findsOneWidget);
    expect(t.getSize(area), Size(target, target));
    expect(t.getSize(find.byKey(const ValueKey('look'))), const Size(20, 10));
    await t.tapAt(t.getTopLeft(area) + const Offset(4, 4));
    await t.pump();
    expect(runs, 1, reason: 'a tap in the surplus reaches the pressable');
  });

  testWidgets('pointer density adds no extra size', (t) async {
    await _pump(
      t,
      Pressable(
        intent: const Ping(),
        control: Pressable,
        semanticLabel: 'Press',
        builder: (context, state) =>
            const SizedBox(key: ValueKey('look'), width: 20, height: 10),
      ),
    );
    expect(find.byType(TouchArea), findsNothing);
    expect(t.getSize(find.byType(Pressable)), const Size(20, 10));
  });

  testWidgets('ControlMark carries the intent, control and label; tooltip', (
    t,
  ) async {
    const ping = Ping();
    const tipKey = ValueKey('app-tooltip');
    await _pump(
      t,
      Pressable(
        intent: ping,
        control: Pressable,
        controlKey: const ValueKey('press'),
        label: 'Save',
        semanticLabel: 'Save',
        tooltip: 'Save',
        shortcut: 'Ctrl+S',
        builder: (context, state) =>
            const SizedBox(key: ValueKey('look'), width: 40, height: 20),
      ),
      onPing: () {},
    );
    final mark = t.widget<ControlMark>(find.byType(ControlMark));
    expect(mark.intent, same(ping));
    expect(mark.control, Pressable);
    expect(mark.controlKey, const ValueKey<String>('press'));
    expect(mark.label, 'Save');
    expect(mark.enabled, isTrue);
    expect(find.byKey(tipKey), findsNothing);

    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(t.getCenter(find.byKey(const ValueKey('look'))));
    await t.pump(AppTooltip.hoverDelay);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byKey(tipKey), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(tipKey),
        matching: find.textContaining('Save'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('enabled and wrapHandler gate and wrap the resolved handler', (
    t,
  ) async {
    final order = <String>[];
    final cases =
        <(String, bool, VoidCallback Function(VoidCallback)?, List<String>)>[
          ('enabled: false', false, null, const []),
          (
            'wrapHandler',
            true,
            (run) => () {
              order.add('wrapped');
              run();
            },
            const ['wrapped', 'run'],
          ),
        ];
    for (final (name, enabled, wrap, expected) in cases) {
      order.clear();
      var runs = 0;
      PressableState? seen;
      await _pump(
        t,
        Pressable(
          intent: const Ping(),
          control: Pressable,
          enabled: enabled,
          wrapHandler: wrap,
          semanticLabel: 'Go',
          builder: (context, state) {
            seen = state;
            return const Text('Go');
          },
        ),
        onPing: () {
          runs++;
          order.add('run');
        },
      );
      await t.tap(find.byType(Pressable));
      await t.pump();
      expect(order, expected, reason: name);
      expect(runs, expected.isEmpty ? 0 : 1, reason: name);
      expect(seen!.enabled, expected.isNotEmpty, reason: name);
    }
  });

  testWidgets('a function needs no Action, and a slow one shows busy', (
    t,
  ) async {
    var saves = 0;
    final saving = Completer<void>();
    var on = false;
    var level = 0.0;
    await _pump(
      t,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Button.primary(
            label: 'Save',
            intent: Run(() {
              saves++;
              return saving.future;
            }),
          ),
          const Button(label: 'Off', intent: Run(null)),
          Toggle(value: on, intent: (value) => Run(() => on = value)),
          SizedBox(
            width: 200,
            child: BbSlider(
              value: level,
              semanticLabel: 'Level',
              intent: (value) => Run(() => level = value),
            ),
          ),
        ],
      ),
    );
    final off = t.widget<Hover>(
      find.descendant(
        of: find.widgetWithText(Button, 'Off'),
        matching: find.byType(Hover),
      ),
    );
    expect(off.onTap, isNull);
    await t.tap(find.byType(Toggle));
    expect(on, isTrue);
    await t.tap(find.byType(BbSlider));
    expect(level, greaterThan(0));

    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.byType(Spinner), findsOneWidget);
    await t.tap(find.text('Save'));
    expect(saves, 1, reason: 'busy');
    saving.complete();
    await t.pump();
    await t.pump();
    expect(find.byType(Spinner), findsNothing);
    await t.tap(find.text('Save'));
    expect(saves, 2);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a failed Run says so for a moment', (t) async {
    final handle = t.ensureSemantics();
    late Completer<void> saving;
    await _pump(
      t,
      Button.primary(
        label: 'Save',
        intent: Run(() => (saving = Completer()).future),
      ),
    );
    String value() => t.getSemantics(find.text('Save')).value;
    final errors = <Object>[];
    runZonedGuarded(
      t.widget<Hover>(find.byType(Hover)).onTap!,
      (error, _) => errors.add(error),
    );
    await t.pump();
    expect(value(), isEmpty);
    saving.completeError(StateError('offline'));
    await t.pump();
    expect(errors.single, isStateError, reason: 'the app still hears of it');
    await t.pump(const Duration(milliseconds: 50));
    expect(find.byType(Spinner), findsNothing);
    expect(value(), 'Failed');
    await t.pumpAndSettle();
    expect(value(), isEmpty);
    handle.dispose();
  });

  testWidgets('a control that goes busy keeps the keyboard focus', (t) async {
    var runs = 0;
    var saving = Completer<void>();
    await _pump(
      t,
      Button.primary(
        label: 'Save',
        intent: Run(() {
          runs++;
          return saving.future;
        }),
      ),
    );
    Focus.of(t.element(find.text('Save'))).requestFocus();
    await t.pump();
    final focused = FocusManager.instance.primaryFocus;
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    await t.pump();
    expect(runs, 1);
    expect(FocusManager.instance.primaryFocus, focused);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(runs, 1, reason: 'busy');
    saving.complete();
    await t.pump();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(runs, 2, reason: 'the next press needs no click first');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a Run with an id is one action across rebuilds', (t) async {
    final ran = <String>[];
    final work = <String, Completer<void>>{};
    late StateSetter rebuild;
    var file = 'a', built = 1;
    await _pump(
      t,
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          final tag = '$file$built';
          return Button(
            label: 'Get',
            intent: Run(() {
              ran.add(tag);
              return (work[tag] = Completer()).future;
            }, id: file),
          );
        },
      ),
    );
    Future<void> show(String next) async {
      rebuild(() {
        file = next;
        built++;
      });
      await t.pump();
    }

    Future<void> tap() async {
      await t.tap(find.text('Get'));
      await t.pump();
    }

    await show('a');
    await tap();
    expect(ran, ['a2'], reason: 'the newest function');
    await show('a');
    expect(find.byType(Spinner), findsOneWidget, reason: 'the same action');
    await tap();
    expect(ran, hasLength(1));

    await show('b');
    expect(find.byType(Spinner), findsNothing, reason: 'another action');
    await tap();
    expect(ran, ['a2', 'b4']);
    await show('a');
    expect(find.byType(Spinner), findsOneWidget, reason: 'still at work');
    work['a2']!.complete();
    await t.pump();
    await t.pump();
    expect(find.byType(Spinner), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Run.open leaves the control free while the panel is up, and a '
      'failure still shows', (t) async {
    final handle = t.ensureSemantics();
    late Completer<void> panel;
    var opened = 0;
    await _pump(
      t,
      Button.secondary(
        label: 'Rename',
        intent: Run.open(() {
          opened++;
          return (panel = Completer()).future;
        }),
      ),
    );
    final errors = <Object>[];
    runZonedGuarded(
      t.widget<Hover>(find.byType(Hover)).onTap!,
      (error, _) => errors.add(error),
    );
    await t.pump();
    expect(find.byType(Spinner), findsNothing);
    panel.completeError(StateError('no such page'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(errors.single, isStateError, reason: 'the app hears of it');
    expect(t.getSemantics(find.text('Rename')).value, 'Failed');
    await t.pumpAndSettle();
    await t.tap(find.text('Rename'));
    await t.pump();
    await t.tap(find.text('Rename'));
    expect(opened, 3, reason: 'not waiting for the panel to close');
    handle.dispose();
  });
}
