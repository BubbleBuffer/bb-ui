import 'dart:ui' show Tristate;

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
  testWidgets('formats 0.5 as 50% and invokes label callback', (t) async {
    var labelTapped = 0;
    await _pump(
      t,
      Answer(
        onPing: (_) => labelTapped++,
        child: const ZoomControl(
          zoom: 0.5,
          zoomIn: Ping('in'),
          zoomOut: Ping('out'),
          label: Ping('label'),
        ),
      ),
    );

    expect(find.text('50%'), findsOneWidget);
    await t.tap(find.text('50%'));
    await t.pump();
    expect(labelTapped, 1);
  });

  testWidgets('buttons disable at min and max', (t) async {
    final handle = t.ensureSemantics();
    var zoomOutCalls = 0;
    var zoomInCalls = 0;
    void answer(Ping ping) => ping.tag == 'in' ? zoomInCalls++ : zoomOutCalls++;

    await _pump(
      t,
      Answer(
        onPing: answer,
        child: const ZoomControl(
          zoom: 0.25,
          min: 0.25,
          max: 4.0,
          zoomOut: Ping('out'),
          zoomIn: Ping('in'),
        ),
      ),
    );

    expect(
      t
          .getSemantics(find.bySemanticsLabel('Zoom out'))
          .getSemanticsData()
          .flagsCollection
          .isEnabled,
      Tristate.isFalse,
    );
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Zoom in'))
          .getSemanticsData()
          .flagsCollection
          .isEnabled,
      Tristate.isTrue,
    );

    await t.tap(find.bySemanticsLabel('Zoom out'));
    await t.tap(find.bySemanticsLabel('Zoom in'));
    await t.pump();
    expect(zoomOutCalls, 0);
    expect(zoomInCalls, 1);

    await _pump(
      t,
      Answer(
        onPing: answer,
        child: const ZoomControl(
          zoom: 4.0,
          min: 0.25,
          max: 4.0,
          zoomOut: Ping('out'),
          zoomIn: Ping('in'),
        ),
      ),
    );

    expect(
      t
          .getSemantics(find.bySemanticsLabel('Zoom in'))
          .getSemanticsData()
          .flagsCollection
          .isEnabled,
      Tristate.isFalse,
    );
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Zoom out'))
          .getSemanticsData()
          .flagsCollection
          .isEnabled,
      Tristate.isTrue,
    );

    await t.tap(find.bySemanticsLabel('Zoom in'));
    await t.tap(find.bySemanticsLabel('Zoom out'));
    await t.pump();
    expect(zoomInCalls, 1);
    expect(zoomOutCalls, 1);
    handle.dispose();
  });

  testWidgets('a canvas cluster renames, keys and hints the parts', (t) async {
    final handle = t.ensureSemantics();
    await _pump(
      t,
      Answer(
        onPing: (_) {},
        child: const ZoomControl(
          key: ValueKey('zc'),
          zoom: 1,
          fit: Ping('fit'),
          zoomIn: Ping('in'),
          zoomOut: Ping('out'),
          fitIcon: Ico.scanLine,
          fitLabel: 'Fit to window',
          fitShortcut: '0',
          readoutButton: false,
        ),
      ),
    );
    String id(String label) => t
        .getSemantics(find.bySemanticsLabel(label))
        .getSemanticsData()
        .identifier;
    expect(id('Fit to window'), 'zc-fit');
    expect(id('Zoom in'), 'zc-in');
    expect(id('Zoom out'), 'zc-out');
    // With the readout not a button, the percentage is only text.
    expect(find.text('100%'), findsOneWidget);
    final readout = t
        .getSemantics(find.bySemanticsLabel('Zoom 100%'))
        .getSemanticsData();
    expect(readout.flagsCollection.isButton, isFalse);
    handle.dispose();
  });
}
