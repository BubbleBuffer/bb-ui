// ListRow: one row on Pressable; normal and tall rows, enabled, wrapHandler
// and the MenuItem and SheetItem forwards.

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
  testWidgets('normal and tall rows invoke their Action and are disabled '
      'without one', (t) async {
    final cases = <(String, Widget Function(Intent))>[
      ('normal', (i) => ListRow(label: 'Go', intent: i)),
      ('tall', (i) => ListRow(label: 'Go', intent: i, tall: true)),
    ];
    for (final (name, build) in cases) {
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

  testWidgets('enabled: false disables the row although an Action answers', (
    t,
  ) async {
    var runs = 0;
    await _pump(
      t,
      Answer(
        onPing: (_) => runs++,
        child: const ListRow(label: 'Go', intent: Ping(), enabled: false),
      ),
    );
    expect(t.widget<ControlMark>(find.byType(ControlMark)).enabled, isFalse);
    await t.tap(find.byType(Hover));
    await t.pump();
    expect(runs, 0);
  });

  testWidgets('wrapHandler wraps the resolved handler', (t) async {
    final order = <String>[];
    await _pump(
      t,
      Answer(
        onPing: (_) => order.add('run'),
        child: ListRow(
          label: 'Go',
          intent: const Ping(),
          wrapHandler: (run) => () {
            order.add('before');
            run();
            order.add('after');
          },
        ),
      ),
    );
    await t.tap(find.byType(Hover));
    await t.pump();
    expect(order, ['before', 'run', 'after']);
  });

  testWidgets('forwards mark as their own type', (t) async {
    final controls = <(String, Widget, Type)>[
      ('MenuItem', const MenuItem(label: 'Go', intent: Ping()), MenuItem),
      ('SheetItem', const SheetItem(label: 'Go', intent: Ping()), SheetItem),
      ('ListRow', const ListRow(label: 'Go', intent: Ping()), ListRow),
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
