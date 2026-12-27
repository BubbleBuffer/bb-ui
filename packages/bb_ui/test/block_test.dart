// The block shape: how corners are cut, and how a button's face moves.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

class _Unanswered extends Intent {
  const _Unanswered();
}

double _push(WidgetTester tester) =>
    (tester
                .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                .decoration!
            as BlockDecoration)
        .press!
        .value;

Future<void> _pump(WidgetTester tester, Widget child, {bool reduced = false}) =>
    tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: AppTheme(
          colors: AppColors.light,
          density: Density.pointer,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: Answer(onPing: (_) {}, child: child),
            ),
          ),
        ),
      ),
    );

void main() {
  test('every corner is one straight cut, at any size', () {
    bool hit(double radius, Offset at) =>
        blockPath(RRect.fromLTRBR(0, 0, 100, 100, Radius.circular(radius)))
            .contains(at);
    // One cut from (0, 8) to (8, 0).
    expect(hit(8, const Offset(3, 3)), isFalse);
    expect(hit(8, const Offset(5, 5)), isTrue);
    // A large corner follows the same straight line, from (0, 20) to (20, 0).
    expect(hit(20, const Offset(9, 9)), isFalse);
    expect(hit(20, const Offset(11, 11)), isTrue);
    // A full radius gives an octagon, not a diamond.
    expect(hit(50, const Offset(1, 40)), isTrue);
    expect(hit(50, const Offset(10, 10)), isFalse);
  });

  testWidgets('a card has four different corners and so does its focus ring', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final manager = FocusManager.instance;
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => manager.highlightStrategy = FocusHighlightStrategy.automatic,
    );
    await _pump(
      tester,
      Pressable(
        focusNode: node,
        intent: const Ping('card'),
        control: Pressable,
        radius: Radii.lg,
        builder: (_, _) => const SizedBox.square(dimension: 80),
      ),
    );
    node.requestFocus();
    await tester.pumpAndSettle();
    final surface = find.byType(AnimatedContainer);
    final box =
        (tester.widget<AnimatedContainer>(surface).decoration!
                as BlockDecoration)
            .borderRadius!
            .resolve(TextDirection.ltr);
    expect({
      box.topLeft,
      box.topRight,
      box.bottomRight,
      box.bottomLeft,
    }, hasLength(4));
    final ring = tester
        .widgetList<CustomPaint>(
          find.descendant(of: surface, matching: find.byType(CustomPaint)),
        )
        .map((paint) => paint.foregroundPainter)
        .nonNulls
        .single;
    expect((ring as dynamic).radius, box);
  });

  testWidgets('a press pushes the face in and it springs back', (tester) async {
    await _pump(tester, const Button.primary(label: 'Go', intent: Ping()));
    final rest = tester.getTopLeft(find.text('Go'));

    final finger = await tester.startGesture(tester.getCenter(find.text('Go')));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(Motion.pressDown);
    await tester.pump();
    expect(_push(tester), 1);
    expect(tester.getTopLeft(find.text('Go')).dy, rest.dy + Blocks.depth);

    await finger.up();
    var lowest = 1.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (_push(tester) < lowest) lowest = _push(tester);
    }
    expect(lowest, lessThan(-.05), reason: 'overshoots');
    await tester.pumpAndSettle();
    expect(_push(tester), closeTo(0, .01));
  });

  testWidgets(
    'a switched-off button stays in, and jumps under reduced motion',
    (tester) async {
      await _pump(
        tester,
        const Button.primary(label: 'Go', intent: _Unanswered()),
      );
      expect(_push(tester), 1);

      await _pump(
        tester,
        const Button.primary(key: ValueKey('on'), label: 'Go', intent: Ping()),
        reduced: true,
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Go')),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(_push(tester), 1);
      await finger.up();
      await tester.pump();
      expect(_push(tester), 0);
    },
  );
}
