// Toggle reads its purpose to a screen reader when given a label.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

void main() {
  testWidgets('Toggle carries its semantic label and state', (tester) async {
    final handle = tester.ensureSemantics();
    var changed = false;
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Answer(
            onPing: (ping) => changed = ping.tag as bool,
            child: Toggle(
              value: false,
              semanticLabel: 'Wi-Fi',
              intent: (v) => Ping(v),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Wi-Fi'), findsOneWidget);
    await tester.tap(find.byType(Toggle));
    expect(changed, isTrue);
    handle.dispose();
  });

  testWidgets('a focused switch changes with the space bar', (tester) async {
    final changes = <Object?>[];
    await tester.pumpWidget(
      WidgetsApp(
        color: AppColors.light.accent,
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: Center(
            child: Answer(
              onPing: (ping) => changes.add(ping.tag),
              child: Toggle(value: false, intent: (v) => Ping(v)),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(changes, [true]);
  });

  testWidgets('a label shows after the switch; pending holds the switch', (
    tester,
  ) async {
    var changes = 0;
    Future<void> pump({required bool pending}) => tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Answer(
            onPing: (_) => changes++,
            child: Toggle(
              value: true,
              label: 'On',
              pending: pending,
              intent: (v) => Ping(v),
            ),
          ),
        ),
      ),
    );
    await pump(pending: false);
    expect(find.text('On'), findsOneWidget);
    await tester.tap(find.text('On'));
    expect(changes, 1);
    await pump(pending: true);
    await tester.tap(find.text('On'));
    expect(changes, 1);
    expect(find.byType(Spinner), findsOneWidget);
  });

  testWidgets('a switch is big enough for a finger, and its row throws it', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.touch,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 360,
              child: SettingsRow(
                label: 'Wi-Fi',
                trailing: Toggle(
                  value: false,
                  intent: (value) => Run(() => changes++),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final target = Metrics.touch.target.height;
    expect(
      tester.getSize(find.byType(Toggle)).height,
      greaterThanOrEqualTo(target),
    );
    await tester.tap(find.text('Wi-Fi'));
    expect(changes, 1);
    await tester.tap(find.byType(Toggle));
    expect(changes, 2);
  });
}
