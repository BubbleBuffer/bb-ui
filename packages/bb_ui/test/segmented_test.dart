import 'dart:ui' show Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Density density = Density.pointer,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: density,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Center(child: child),
      ),
    ),
  );
}

void main() {
  testWidgets('tap selects a segment and semantics mark the selected one', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    var value = 'design';

    await _pump(
      t,
      StatefulBuilder(
        builder: (context, setState) => Answer(
          onPing: (ping) => setState(() => value = ping.tag! as String),
          child: Segmented<String>(
            value: value,
            options: const [
              SegmentOption(value: 'design', label: 'Design'),
              SegmentOption(value: 'animate', label: 'Animate'),
              SegmentOption(value: 'preview', label: 'Preview'),
            ],
            intent: (next) => Ping(next),
          ),
        ),
      ),
    );

    expect(
      t
          .getSemantics(find.bySemanticsLabel('Design'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Animate'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isFalse,
    );

    await t.tap(find.text('Animate'));
    await t.pump();

    expect(value, 'animate');
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Design'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isFalse,
    );
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Animate'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    handle.dispose();
  });

  testWidgets('by touch a tap just above or below an option still picks it', (
    t,
  ) async {
    final picked = <Object?>[];
    await _pump(
      t,
      Answer(
        onPing: (ping) => picked.add(ping.tag),
        child: Segmented<String>(
          value: 'a',
          options: const [
            SegmentOption(value: 'a', label: 'A', key: ValueKey('a')),
            SegmentOption(value: 'b', label: 'B', key: ValueKey('b')),
          ],
          intent: Ping.new,
        ),
      ),
      density: Density.touch,
    );
    final area = t.getRect(find.byType(Segmented<String>));
    final option = t.getRect(find.byKey(const ValueKey('b')));
    final context = t.element(find.byKey(const ValueKey('b')));
    expect(area.height, context.metrics.target.height);
    expect(option.top, greaterThan(area.top + 1));
    await t.tapAt(Offset(option.center.dx, area.top + 1));
    await t.tapAt(Offset(option.center.dx, area.bottom - 1));
    expect(picked, ['b', 'b']);
  });
}
