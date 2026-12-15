// A control nothing answers is drawn disabled, not just inert: the same
// control without and with an Action for its Intent differs in how it looks.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(WidgetTester tester, Widget child, {required bool on}) =>
    tester.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: on ? Answer(onPing: (_) {}, child: child) : child,
          ),
        ),
      ),
    );

/// The opacity the control is drawn with.
double _opacity(WidgetTester tester, Type control) => tester
    .widget<Opacity>(
      find.descendant(of: find.byType(control), matching: find.byType(Opacity)),
    )
    .opacity;

void main() {
  final controls = <String, (Type, Widget)>{
    'Toggle': (Toggle, Toggle(value: true, intent: (v) => Ping(v))),
    'SwatchButton': (
      SwatchButton,
      const SwatchButton(color: Color(0xFFCC3333), intent: Ping()),
    ),
    'StacksCheckbox': (
      StacksCheckbox,
      StacksCheckbox(checked: true, intent: (v) => Ping(v)),
    ),
    'PanelRow': (
      PanelRow,
      const PanelRow(intent: Ping(), child: SizedBox(width: 80, height: 20)),
    ),
  };

  for (final MapEntry(key: name, value: (type, control)) in controls.entries) {
    testWidgets('$name is drawn disabled when nothing answers', (tester) async {
      await _pump(tester, control, on: true);
      expect(_opacity(tester, type), 1);
      await _pump(tester, control, on: false);
      expect(_opacity(tester, type), Alpha.muted);
    });
  }

  testWidgets('display-only controls without an Intent keep their look', (
    tester,
  ) async {
    await _pump(
      tester,
      const Row(
        children: [
          StacksCheckbox(checked: false),
          PanelRow(child: SizedBox(width: 80, height: 20)),
          SwatchButton(color: Color(0xFFCC3333)),
        ],
      ),
      on: false,
    );
    for (final o in tester.widgetList<Opacity>(find.byType(Opacity))) {
      expect(o.opacity, 1);
    }
  });

  testWidgets('MenuItem text is disabled when nothing answers', (tester) async {
    const item = MenuItem(label: 'Rename', intent: Ping());
    Color? ink() => tester.widget<Text>(find.text('Rename')).style?.color;
    await _pump(tester, item, on: true);
    expect(ink(), AppColors.light.textPrimary);
    await _pump(tester, item, on: false);
    expect(ink(), AppColors.light.textDisabled);
  });
}
