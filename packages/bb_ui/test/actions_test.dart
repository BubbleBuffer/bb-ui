import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Center(child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('a control runs its intent only while an Action answers it', (
    t,
  ) async {
    const ping = Ping();
    final controls = <Widget Function(Intent)>[
      (i) => IconBtn(Ico.check, intent: i, semanticLabel: 'x'),
      (i) => PrimaryButton(label: 'x', intent: i),
      (i) => SecondaryButton(label: 'x', intent: i),
      (i) => TextBtn('x', intent: i),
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
    await t.tap(find.byType(IconBtn));
    await t.pump();
    expect(find.text('Saved'), findsNothing);
    expect(told, 1);
  });

  testWidgets('a close button in a modal route dismisses it', (t) async {
    await _pump(
      t,
      Builder(
        builder: (context) => PrimaryButton(
          label: 'Open',
          intent: const Ping(),
          size: ControlSize.md,
        ),
      ),
    );
    final context = t.element(find.text('Open'));
    showModalPanel<void>(
      context,
      (_) => const IconBtn(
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
            builder: (context) => PrimaryButton(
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
}
