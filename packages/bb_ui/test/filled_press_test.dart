// A filled control keeps its own fill while hovered and pressed, and the fill
// differs from the resting one, so the label stays readable and a press shows.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Color? _fill(WidgetTester tester) =>
    (tester
                .widget<AnimatedContainer>(
                  find.descendant(
                    of: find.byType(Hover),
                    matching: find.byType(AnimatedContainer),
                  ),
                )
                .decoration!
            as BoxDecoration)
        .color;

void main() {
  for (final colors in [AppColors.light, AppColors.dark]) {
    final mode = colors.dark ? 'dark' : 'light';
    final danger = colors.palette.dangerInk;
    final controls = <String, (Widget, Color, Color)>{
      'FooterAction main': (
        const FooterAction(label: 'Open', intent: Ping(), main: true),
        colors.accent,
        colors.accentHover,
      ),
      'Button.destructive': (
        const Button.destructive(label: 'Delete', intent: Ping()),
        danger,
        danger.withValues(alpha: Alpha.strong),
      ),
    };
    for (final MapEntry(key: name, value: (control, rest, active))
        in controls.entries) {
      testWidgets('$name keeps its fill on hover and press ($mode)', (
        tester,
      ) async {
        await tester.pumpWidget(
          AppTheme(
            colors: colors,
            density: Density.pointer,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: Answer(onPing: (_) {}, child: control),
              ),
            ),
          ),
        );
        expect(_fill(tester), rest);

        final mouse = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.byType(Hover)));
        await tester.pump();
        expect(_fill(tester), active, reason: 'hover');

        await mouse.down(tester.getCenter(find.byType(Hover)));
        await tester.pump(const Duration(milliseconds: 200));
        expect(_fill(tester), active, reason: 'press');
        await mouse.up();
        await mouse.removePointer();
        await tester.pumpAndSettle();
      });
    }
  }
}
