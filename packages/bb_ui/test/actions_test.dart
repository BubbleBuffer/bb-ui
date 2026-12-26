import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Widget Function(Widget app)? above,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: (above ?? (w) => w)(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Center(child: child),
        ),
      ),
    ),
  );
}

bool _markEnabled(WidgetTester t, String label) => t
    .widget<ControlMark>(
      find
          .ancestor(of: find.text(label), matching: find.byType(ControlMark))
          .first,
    )
    .enabled;

Future<void> _closeRoute(WidgetTester t) async {
  t.state<NavigatorState>(find.byType(Navigator)).pop();
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a control runs its intent only while an Action answers it', (
    t,
  ) async {
    const ping = Ping();
    final controls = <Widget Function(Intent)>[
      (i) => Button.icon(Ico.check, intent: i, semanticLabel: 'x'),
      (i) => Button.primary(label: 'x', intent: i),
      (i) => Button.secondary(label: 'x', intent: i),
      (i) => Button.quiet(label: 'x', intent: i),
      (i) => MenuItem(label: 'x', intent: i),
      (i) => ToolButton(icon: Ico.check, tooltip: 'x', intent: i),
    ];
    for (final build in controls) {
      var runs = 0;
      await _pump(t, Answer(onPing: (_) => runs++, child: build(ping)));
      await t.tap(find.byWidgetPredicate((w) => w is Hover));
      await t.pump();
      expect(runs, 1, reason: '${build(ping).runtimeType} answered');

      late bool enabledWithout;
      await _pump(
        t,
        Builder(
          builder: (context) {
            enabledWithout = intentHandler(context, ping) != null;
            return build(ping);
          },
        ),
      );
      expect(enabledWithout, isFalse);
    }
  });

  testWidgets('ZoomActions answers the zoom control and stops at the ends', (
    t,
  ) async {
    final zoom = ValueNotifier<double>(1);
    await _pump(
      t,
      ZoomActions(
        zoom: zoom,
        max: 2,
        fit: () => 1.5,
        child: ValueListenableBuilder<double>(
          valueListenable: zoom,
          builder: (context, value, _) =>
              ZoomControl(zoom: value, max: 2, fit: const ZoomFitIntent()),
        ),
      ),
    );

    await t.tap(find.text('100%'));
    await t.pump();
    expect(zoom.value, 1);
    await t.tap(find.bySemanticsLabel('Zoom in'));
    await t.pump();
    expect(zoom.value, 1.25);
    await t.tap(find.bySemanticsLabel('Zoom to fit'));
    await t.pump();
    expect(zoom.value, 1.5);
    await t.tap(find.bySemanticsLabel('Zoom in'));
    await t.tap(find.bySemanticsLabel('Zoom in'));
    await t.pump();
    expect(zoom.value, 2);
    await t.tap(find.bySemanticsLabel('Zoom out'));
    await t.pump();
    expect(zoom.value, 1.6);
  });

  testWidgets('DismissScope hides a banner whose close button dismisses', (
    t,
  ) async {
    var told = 0;
    await _pump(
      t,
      DismissScope(
        onDismissed: () => told++,
        child: const SizedBox(
          width: 300,
          child: NoticeBanner(message: 'Saved', intent: DismissIntent()),
        ),
      ),
    );
    expect(find.text('Saved'), findsOneWidget);
    await t.tap(find.byType(Button));
    await t.pump();
    expect(find.text('Saved'), findsNothing);
    expect(told, 1);
  });

  testWidgets('a close button in a modal route dismisses it', (t) async {
    await _pump(
      t,
      Builder(
        builder: (context) => Button.primary(
          label: 'Open',
          intent: const Ping(),
          size: ControlSize.md,
        ),
      ),
    );
    final context = t.element(find.text('Open'));
    showModalPanel<void>(
      context,
      (_) => const Button.icon(
        Ico.close,
        key: ValueKey('close'),
        intent: DismissIntent(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('close')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('close')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('close')), findsNothing);
  });

  testWidgets('CommandPaletteActions opens the palette and runs the pick', (
    t,
  ) async {
    final ran = <Object?>[];
    await _pump(
      t,
      Answer(
        onPing: (p) => ran.add(p.tag),
        child: CommandPaletteActions(
          commands: const [
            PaletteCommand(id: 'go', title: 'Go there', intent: Ping('go')),
          ],
          child: Builder(
            builder: (context) => Button.primary(
              label: 'Open',
              intent: const OpenCommandPaletteIntent(),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Go there'));
    await t.pumpAndSettle();
    expect(ran, ['go']);
  });

  testWidgets(
    'an IntentAction runs a closure, and its guard disables controls',
    (t) async {
      const intent = _Open(7);
      final ran = <int>[];
      var allowed = false;
      late StateSetter rebuild;
      late bool enabled;
      await _pump(
        t,
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Actions(
              actions: {
                _Open: IntentAction<_Open>(
                  (i, _) => ran.add(i.id),
                  enabled: (_) => allowed,
                ),
              },
              child: Builder(
                builder: (context) {
                  enabled = intentHandler(context, intent) != null;
                  return const Button.quiet(label: 'Go', intent: intent);
                },
              ),
            );
          },
        ),
      );
      expect(enabled, isFalse);
      await t.tap(find.text('Go'));
      expect(ran, isEmpty);

      rebuild(() => allowed = true);
      await t.pump();
      expect(enabled, isTrue);
      await t.tap(find.text('Go'));
      expect(ran, [7]);
    },
  );

  test('ValueIntents of one type are equal when their props are', () {
    final one = 1;
    expect(_Open(one), _Open(one));
    expect(_Open(one).hashCode, _Open(one).hashCode);
    expect(_Open(one), isNot(_Open(2)));
    expect(PickIntent(one), isNot(_Open(one)));
    expect(PickIntent(one), PickIntent(one));
  });

  testWidgets('a PickIntent row closes the popover with its value', (t) async {
    await _pump(t, const Text('anchor'));
    final result = showPopover<int>(
      t.element(find.text('anchor')),
      Rect.zero,
      (_) => const MenuList(
        children: [MenuItem(label: 'Two', intent: PickIntent(2))],
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Two'));
    await t.pumpAndSettle();
    expect(await result, 2);
  });

  testWidgets('route content finds the Actions at the context that opened it', (
    t,
  ) async {
    const row = MenuItem(label: 'Row', intent: Ping('row'));
    final opens = <Future<void> Function(BuildContext)>[
      (c) => showPopover<void>(
        c,
        Rect.zero,
        (_) => const MenuList(children: [row]),
      ),
      (c) => showModalPanel<void>(c, (_) => row),
      (c) => showSheet<void>(c, (_) => row),
    ];
    for (final open in opens) {
      final ran = <Object?>[];
      await _pump(
        t,
        Answer(onPing: (p) => ran.add(p.tag), child: const Text('anchor')),
      );
      open(t.element(find.text('anchor')));
      await t.pumpAndSettle();
      await t.tap(find.text('Row'));
      await t.pumpAndSettle();
      expect(ran, ['row']);
      // The next route opens in a fresh navigator state.
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await t.pumpAndSettle();
    }
  });

  testWidgets(
    'route content of an unmounted opener is disabled, not an error',
    (t) async {
      final ran = <Object?>[];
      late StateSetter hideOpener, rebuildRoute;
      var shown = true;
      await _pump(
        t,
        StatefulBuilder(
          builder: (context, setState) {
            hideOpener = setState;
            return shown
                ? Answer(
                    onPing: (p) => ran.add(p.tag),
                    child: const Text('anchor'),
                  )
                : const SizedBox();
          },
        ),
        above: (app) => Actions(
          actions: {_Open: IntentAction<_Open>((i, _) => ran.add(i.id))},
          child: app,
        ),
      );
      showModalPanel<void>(
        t.element(find.text('anchor')),
        (_) => StatefulBuilder(
          builder: (context, setState) {
            rebuildRoute = setState;
            return MenuList(
              key: UniqueKey(), // a rebuild reaches the rows
              children: const [
                MenuItem(label: 'Row', intent: Ping('row')),
                MenuItem(label: 'Root', intent: _Open(7)),
              ],
            );
          },
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Row'));
      expect(ran, ['row']);

      hideOpener(() => shown = false);
      await t.pump();
      // Only the Action above the navigator still answers, whether or not the
      // route has rebuilt since.
      await t.tap(find.text('Row'));
      await t.tap(find.text('Root'));
      expect(ran, ['row', 7]);
      rebuildRoute(() {});
      await t.pump();
      await t.tap(find.text('Row'));
      await t.tap(find.text('Root'));
      expect(ran, ['row', 7, 7]);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('a disabled pick row stays put and the menu stays open', (
    t,
  ) async {
    await _pump(t, const Text('anchor'));
    final result = showPopover<int>(
      t.element(find.text('anchor')),
      Rect.zero,
      (_) => const MenuList(
        children: [
          MenuItem(label: 'One', intent: PickIntent(1), enabled: false),
          MenuItem(label: 'Two', intent: PickIntent(2)),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(_markEnabled(t, 'One'), isFalse);
    expect(_markEnabled(t, 'Two'), isTrue);
    await t.tap(find.text('One'));
    await t.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);
    await t.tap(find.text('Two'));
    await t.pumpAndSettle();
    expect(await result, 2);
  });

  testWidgets(
    'a closesMenu row closes the popover, then runs the opener Action',
    (t) async {
      final ran = <bool>[]; // whether the menu was still open when it ran
      var allowed = true;
      late StateSetter rebuild;
      const row = MenuItem(label: 'Row', intent: Ping('row'), closesMenu: true);
      await _pump(
        t,
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Actions(
              actions: {
                Ping: IntentAction<Ping>(
                  (_, c) => ran.add(Navigator.of(c).canPop()),
                  enabled: (_) => allowed,
                ),
              },
              child: const Text('anchor'),
            );
          },
        ),
      );
      final anchor = t.element(find.text('anchor'));
      showPopover<void>(
        anchor,
        Rect.zero,
        (_) => const MenuList(children: [row]),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Row'));
      await t.pumpAndSettle();
      expect(ran, [false]);
      expect(find.text('Row'), findsNothing);

      // Disabled while the opener's Action is, and then it closes nothing.
      rebuild(() => allowed = false);
      await t.pump();
      showPopover<void>(
        anchor,
        Rect.zero,
        (_) => const MenuList(children: [row]),
      );
      await t.pumpAndSettle();
      expect(_markEnabled(t, 'Row'), isFalse);
      await t.tap(find.text('Row'));
      await t.pumpAndSettle();
      expect(ran, [false]);
      expect(find.text('Row'), findsOneWidget);
      await _closeRoute(t);

      // Outside a popover it pops nothing and just runs.
      rebuild(() => allowed = true);
      await t.pump();
      showModalPanel<void>(anchor, (_) => row);
      await t.pumpAndSettle();
      await t.tap(find.text('Row'));
      await t.pumpAndSettle();
      expect(ran, [false, true]);
      expect(find.text('Row'), findsOneWidget);
    },
  );

  testWidgets('an Action inside the route is the answer, one above is not', (
    t,
  ) async {
    // Inside the route: a disabled Action disables the pick row.
    await _pump(t, const Text('anchor'));
    final anchor = t.element(find.text('anchor'));
    final inside = showPopover<int>(
      anchor,
      Rect.zero,
      (_) => Actions(
        actions: {
          PickIntent<int>: IntentAction<PickIntent<int>>(
            (_, _) {},
            enabled: (_) => false,
          ),
        },
        child: const MenuList(
          children: [MenuItem(label: 'One', intent: PickIntent(1))],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(_markEnabled(t, 'One'), isFalse);
    await t.tap(find.text('One'));
    await t.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    await _closeRoute(t);
    expect(await inside, isNull);

    // Above the navigator: disabled root Actions block neither the opener's
    // Action nor the pick.
    final ran = <Object?>[];
    await _pump(
      t,
      Answer(onPing: (p) => ran.add(p.tag), child: const Text('anchor')),
      above: (app) => Actions(
        actions: {
          Ping: IntentAction<Ping>((_, _) {}, enabled: (_) => false),
          PickIntent<int>: IntentAction<PickIntent<int>>(
            (_, _) {},
            enabled: (_) => false,
          ),
        },
        child: app,
      ),
    );
    final result = showPopover<int>(
      t.element(find.text('anchor')),
      Rect.zero,
      (_) => const MenuList(
        children: [
          MenuItem(label: 'Ping', intent: Ping('p')),
          MenuItem(label: 'Two', intent: PickIntent(2)),
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Ping'));
    expect(ran, ['p']);
    await t.tap(find.text('Two'));
    await t.pumpAndSettle();
    expect(await result, 2);
  });
}

class _Open extends ValueIntent {
  const _Open(this.id);
  final int id;

  @override
  List<Object?> get props => [id];
}
