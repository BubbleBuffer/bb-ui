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
  for (final colors in [AppColors.light, AppColors.darkTheme]) {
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

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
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

  testWidgets(
    'a raised face stays opaque, and a quick tap goes all the way in',
    (tester) async {
      const rest = Color(0xFFF6E7D8);
      await tester.pumpWidget(
        AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: Hover(
                onTap: () {},
                background: rest,
                depth: Blocks.depth,
                child: const SizedBox(width: 80, height: 40),
              ),
            ),
          ),
        ),
      );
      BlockDecoration look() =>
          tester
                  .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                  .decoration!
              as BlockDecoration;

      final finger = await tester.startGesture(
        tester.getCenter(find.byType(Hover)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(look().color!.a, 1);
      expect(look().color, isNot(rest));
      await finger.up();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Hover));
      var deepest = 0.0;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 8));
        final at = look().press!.value;
        if (at > deepest) deepest = at;
      }
      expect(deepest, closeTo(1, .02));
      await tester.pumpAndSettle();
      expect(look().press!.value, 0);
    },
  );
}
