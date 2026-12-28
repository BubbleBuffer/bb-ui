// By touch a button without a frame is laid out by what it draws, and takes
// presses in a larger area around that.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

/// A row with a title and buttons at its end, in a page with room around it.
Future<List<Object?>> _pump(WidgetTester tester, List<Widget> buttons) async {
  final pressed = <Object?>[];
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.touch,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Answer(
          onPing: (ping) => pressed.add(ping.tag),
          child: Center(
            child: SizedBox(
              width: 300,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => pressed.add('row'),
                child: Row(
                  key: const ValueKey('row'),
                  children: [
                    const Expanded(
                      child: Text('Title', style: TextStyle(height: 1)),
                    ),
                    ...buttons,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return pressed;
}

Widget _button(String tag) =>
    Button.icon(Ico.more, key: ValueKey(tag), intent: Ping(tag));

void main() {
  testWidgets('a press beside the layout box, outside the row too, reaches the '
      'nearest button', (tester) async {
    final pressed = await _pump(tester, [
      _button('a'),
      const Gap(Space.xs),
      _button('b'),
    ]);
    final a = tester.getRect(find.byKey(const ValueKey('a')));
    final b = tester.getRect(find.byKey(const ValueKey('b')));
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    final reach = (Metrics.touch.target.height - a.height) / 2 - 1;
    expect(b.right, row.right);
    expect(b.bottom, row.bottom);
    final gap = (a.right + b.left) / 2;
    for (final (at, wanted) in [
      (Offset(b.right + reach, b.center.dy), 'b'),
      (Offset(b.center.dx, b.bottom + reach), 'b'),
      (Offset(a.center.dx, a.top - reach), 'a'),
      (Offset(a.left - reach, a.center.dy), 'a'),
      // Between two buttons the nearer one, and on a button always itself.
      (Offset(gap - 1, a.center.dy), 'a'),
      (Offset(gap + 1, a.center.dy), 'b'),
      (Offset(a.right - 1, a.center.dy), 'a'),
      (Offset(b.left + 1, a.center.dy), 'b'),
      // Past the area the row is pressed, or nothing.
      (Offset(a.left - reach - 3, a.center.dy), 'row'),
      (Offset(b.center.dx, b.bottom + reach + 3), null),
    ]) {
      pressed.clear();
      await tester.tapAt(at);
      expect(pressed, [?wanted], reason: '$at');
    }
  });

  testWidgets('the press area takes no room: a button ends with its row and '
      'sits on its line', (tester) async {
    await _pump(tester, [_button('a')]);
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    final icon = tester.getRect(find.byType(Icon20));
    expect(row.height, ControlSize.sm.height);
    expect(row.right - icon.right, (ControlSize.sm.height - icon.width) / 2);
    expect(icon.center.dy, tester.getCenter(find.text('Title')).dy);
  });

  testWidgets('what covers a button, or takes presses beside it, keeps its '
      'presses', (tester) async {
    final pressed = await _pump(tester, [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: const SizedBox(width: 20, height: 28),
      ),
      _button('a'),
    ]);
    final a = tester.getRect(find.byKey(const ValueKey('a')));
    await tester.tapAt(Offset(a.left - 2, a.center.dy));
    expect(pressed, isEmpty);
  });

  testWidgets(
    'by touch every swatch takes presses in 44 pixels and is drawn as '
    'large as before',
    (tester) async {
      final picked = <Color?>[];
      const colors = [Color(0xFF111111), Color(0xFF777777), Color(0xFFEEEEEE)];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: AppTheme(
              colors: AppColors.light,
              density: Density.touch,
              child: Overlay.wrap(
                child: Center(
                  child: SwatchGrid(
                    colors: colors,
                    selected: null,
                    intent: (color) => Run(() => picked.add(color)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final reach = Metrics.touch.target.height / 2 - 1;
      for (final (i, color) in colors.indexed) {
        final swatch = tester.getRect(find.byType(SwatchButton).at(i));
        expect(swatch.size, Size.square(ControlSize.md.height));
        for (final way in const [
          Offset(-1, 0),
          Offset(1, 0),
          Offset(0, -1),
          Offset(0, 1),
        ]) {
          picked.clear();
          await tester.tapAt(swatch.center + way * reach);
          expect(picked, [color], reason: '$i $way');
        }
      }
    },
  );
}
