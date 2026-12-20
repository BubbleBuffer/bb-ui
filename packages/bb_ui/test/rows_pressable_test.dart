// The five remaining rows take their interaction from Pressable: each is a
// button to semantics and runs its Action on tap and on Enter when focused.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        key: UniqueKey(),
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Center(child: SizedBox(width: 320, child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('the five rows activate on tap and Enter and are buttons', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    final rows = <(String, String, Widget Function(Intent intent))>[
      (
        'TreeRow',
        'Layer',
        (intent) => TreeRow(label: 'Layer', intent: (_) => intent),
      ),
      (
        'MarkedRow',
        'Marked',
        (intent) => MarkedRow(
          label: 'Marked',
          colour: AppColors.light.accent,
          intent: intent,
        ),
      ),
      (
        'PanelRow',
        'Panel',
        (intent) => PanelRow(intent: intent, child: const Text('Panel')),
      ),
      (
        'DeviceRow',
        'Laptop',
        (intent) => DeviceRow(icon: Ico.page, title: 'Laptop', intent: intent),
      ),
      (
        'SearchResultRow',
        'Result',
        (intent) => SearchResultRow(
          result: const SearchResult(id: 'r', title: 'Result'),
          intent: intent,
        ),
      ),
    ];
    for (final (name, label, build) in rows) {
      var runs = 0;
      await _pump(t, Answer(onPing: (_) => runs++, child: build(const Ping())));
      expect(
        t.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
        reason: '$name button semantics',
      );
      await t.tap(find.text(label));
      await t.pump();
      expect(runs, 1, reason: '$name tap');
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(runs, 2, reason: '$name Enter');
    }
    semantics.dispose();
  });

  testWidgets('a TreeRow without an intent still reports a secondary tap', (
    t,
  ) async {
    Offset? at;
    await _pump(
      t,
      TreeRow(label: 'Layer', onSecondaryTap: (position) => at = position),
    );
    final target = t.getCenter(find.text('Layer'));
    await t.tapAt(target, buttons: kSecondaryButton);
    await t.pump();
    expect(at, target);
  });
}
