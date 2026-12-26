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
    'MarkedRow': (
      MarkedRow,
      const MarkedRow(
        label: 'Draft',
        colour: Color(0xFFCC3333),
        intent: Ping(),
      ),
    ),
    'ReferenceChip': (
      ReferenceChip,
      const ReferenceChip(
        label: 'Note',
        colour: Color(0xFFCC3333),
        intent: Ping(),
      ),
    ),
    'FooterAction': (
      FooterAction,
      const FooterAction(label: 'Open', intent: Ping()),
    ),
    'EdgeTab': (EdgeTab, const EdgeTab(label: 'Studio', intent: Ping())),
    'EdgeStripButton': (
      EdgeStripButton,
      const EdgeStripButton(icon: Ico.plus, label: 'Add', intent: Ping()),
    ),
    'DeviceRow': (
      DeviceRow,
      const DeviceRow(icon: Ico.page, title: 'Laptop', intent: Ping()),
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
      const SizedBox(
        width: 400,
        child: Column(
          children: [
            StacksCheckbox(checked: false),
            PanelRow(child: SizedBox(width: 80, height: 20)),
            SwatchButton(color: Color(0xFFCC3333)),
            MarkedRow(label: 'Draft', colour: Color(0xFFCC3333)),
            ReferenceChip(label: 'Note', colour: Color(0xFFCC3333)),
            DeviceRow(icon: Ico.page, title: 'Laptop'),
          ],
        ),
      ),
      on: false,
    );
    for (final o in tester.widgetList<Opacity>(find.byType(Opacity))) {
      expect(o.opacity, 1);
    }
  });

  // Label and icon go to textDisabled, also over an explicit colour.
  final inks = <String, (Widget, Color Function(WidgetTester), Color)>{
    'MenuItem': (
      const MenuItem(label: 'Rename', intent: Ping()),
      (t) => t.widget<Text>(find.text('Rename')).style!.color!,
      AppColors.light.textPrimary,
    ),
    'Button.quiet': (
      const Button.quiet(label: 'Share', intent: Ping()),
      (t) => t.widget<Text>(find.text('Share')).style!.color!,
      AppColors.light.textPrimary,
    ),
    'quiet with a colour': (
      Button.quiet(
        label: 'Share',
        intent: const Ping(),
        color: AppColors.light.inlineCodeText,
      ),
      (t) => t.widget<Text>(find.text('Share')).style!.color!,
      AppColors.light.inlineCodeText,
    ),
    'quiet with an icon': (
      const Button.quiet(label: 'Share', intent: Ping(), icon: Ico.plus),
      (t) => t.widget<Icon20>(find.byType(Icon20)).color,
      AppColors.light.textPrimary,
    ),
    'Button.icon': (
      const Button.icon(Ico.plus, intent: Ping()),
      (t) => t.widget<Icon20>(find.byType(Icon20)).color,
      AppColors.light.iconSecondary,
    ),
    'icon only with a colour': (
      Button.icon(
        Ico.plus,
        intent: const Ping(),
        color: AppColors.light.inlineCodeText,
      ),
      (t) => t.widget<Icon20>(find.byType(Icon20)).color,
      AppColors.light.inlineCodeText,
    ),
    'SheetItem': (
      const SheetItem(label: 'Move', intent: Ping()),
      (t) => t.widget<Text>(find.text('Move')).style!.color!,
      AppColors.light.textPrimary,
    ),
    'SheetItem icon': (
      const SheetItem(label: 'Move', icon: Ico.plus, intent: Ping()),
      (t) => t.widget<Icon20>(find.byType(Icon20)).color,
      AppColors.light.iconPrimary,
    ),
  };

  for (final MapEntry(key: name, value: (widget, ink, normal))
      in inks.entries) {
    testWidgets('$name ink is disabled when nothing answers', (tester) async {
      await _pump(tester, widget, on: true);
      expect(ink(tester), normal);
      await _pump(tester, widget, on: false);
      expect(ink(tester), AppColors.light.textDisabled);
    });
  }
}
