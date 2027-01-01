// A control without an enabled Action is still a button to assistive tech, and
// says that it is disabled.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Go extends Intent {
  const _Go();
}

void main() {
  const controls = <String, Widget>{
    'Button.icon': Button.icon(Ico.plus, intent: _Go(), semanticLabel: 'Go'),
    'Button.quiet': Button.quiet(label: 'Go', intent: _Go()),
    'MenuItem': MenuItem(label: 'Go', intent: _Go()),
  };
  for (final entry in controls.entries) {
    testWidgets('${entry.key} reports whether it is enabled', (t) async {
      final handle = t.ensureSemantics();
      for (final enabled in [true, false]) {
        await t.pumpWidget(
          AppTheme(
            colors: AppColors.light,
            density: Density.pointer,
            child: WidgetsApp(
              color: const Color(0xFF000000),
              builder: (context, _) => Overlay(
                key: UniqueKey(),
                initialEntries: [
                  OverlayEntry(
                    builder: (_) => Actions(
                      actions: {
                        if (enabled)
                          _Go: CallbackAction<_Go>(onInvoke: (_) => null),
                      },
                      child: entry.value,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(
          t.getSemantics(find.bySemanticsLabel('Go')),
          isSemantics(
            label: 'Go',
            isButton: true,
            hasEnabledState: true,
            isEnabled: enabled,
          ),
        );
      }
      handle.dispose();
    });
  }

  testWidgets('a control with its own label reports the focus', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => Actions(
            actions: {_Go: CallbackAction<_Go>(onInvoke: (_) => null)},
            child: const Button.icon(
              Ico.plus,
              intent: _Go(),
              semanticLabel: 'Go',
            ),
          ),
        ),
      ),
    );
    final node = find.bySemanticsLabel('Go');
    expect(
      t.getSemantics(node),
      isSemantics(isFocusable: true, isFocused: false),
    );
    FocusScope.of(t.element(find.byType(Button))).nextFocus();
    await t.pumpAndSettle();
    expect(t.getSemantics(node), isSemantics(isFocused: true));
    handle.dispose();
  });
}
