import 'dart:ui' show Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/chat_testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Density density = Density.pointer,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: density,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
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
  setUpAll(() async {
    await loadKitFonts('../../apps/gallery/assets/fonts');
  });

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

  testWidgets('a narrow Segmented stacks its labels, keeps the focus and the '
      'value across the switch, and arrows work when stacked', (t) async {
    const labels = ['Automatic', 'Only on Wi-Fi', 'Always ask'];
    const keys = [ValueKey('automatic'), ValueKey('wifi'), ValueKey('ask')];
    t.view.physicalSize = const Size(600, 480);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var value = 'wifi';

    final semantics = t.ensureSemantics();
    await _pump(
      t,
      StatefulBuilder(
        builder: (context, set) => Answer(
          onPing: (ping) {
            set(() => value = ping.tag! as String);
          },
          child: Segmented<String>(
            value: value,
            options: const [
              SegmentOption(
                value: 'auto',
                label: 'Automatic',
                key: ValueKey('automatic'),
              ),
              SegmentOption(
                value: 'wifi',
                label: 'Only on Wi-Fi',
                key: ValueKey('wifi'),
              ),
              SegmentOption(
                value: 'ask',
                label: 'Always ask',
                key: ValueKey('ask'),
              ),
            ],
            intent: Ping.new,
          ),
        ),
      ),
      textScale: 1.5,
    );
    await t.pumpAndSettle();

    Rect labelAt(String label) => t.getRect(find.text(label));
    void visible(String label) {
      final paragraph = t.renderObject<RenderParagraph>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      final box = t.getRect(find.byType(Segmented<String>));
      final text = labelAt(label);
      expect(box.left <= text.left && text.right <= box.right, isTrue);
      expect(box.top <= text.top && text.bottom <= box.bottom, isTrue);
    }

    // Wide enough for the three labels side by side.
    expect(t.takeException(), isNull);
    final top = labelAt('Automatic').center.dy;
    for (final label in labels) {
      expect(labelAt(label).center.dy, closeTo(top, 0.1), reason: label);
      visible(label);
    }
    expect(
      labelAt('Automatic').left < labelAt('Only on Wi-Fi').left &&
          labelAt('Only on Wi-Fi').left < labelAt('Always ask').left,
      isTrue,
    );

    final hover = find.widgetWithText(Hover, 'Only on Wi-Fi');
    final focus = Focus.of(
      t.element(
        find.descendant(of: hover, matching: find.byType(Padding)).first,
      ),
    )..requestFocus();
    await t.pump();
    expect(focus.hasPrimaryFocus, isTrue);

    // Narrow: the segments go under each other at the full width.
    t.view.physicalSize = const Size(360, 480);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final options = [for (final key in keys) t.getRect(find.byKey(key))];
    final box = t.getRect(find.byType(Segmented<String>));
    for (final (i, label) in labels.indexed) {
      visible(label);
      expect(options[i].left, options[0].left, reason: label);
      expect(options[i].width, options[0].width, reason: label);
      expect(options[i].left, greaterThanOrEqualTo(box.left), reason: label);
      expect(options[i].right, lessThanOrEqualTo(box.right), reason: label);
      if (i > 0) {
        expect(options[i].top, greaterThanOrEqualTo(options[i - 1].bottom));
      }
    }
    expect(options[0].width, greaterThan(box.width / 2));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Only on Wi-Fi'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );

    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
    expect(value, 'ask');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump();
    expect(value, 'wifi');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pump();
    expect(value, 'ask');
    expect(focus.hasPrimaryFocus, isTrue);

    // And back: a row again, with the focus and the chosen value kept.
    t.view.physicalSize = const Size(600, 480);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    for (final label in labels) {
      expect(labelAt(label).center.dy, closeTo(top, 0.1), reason: label);
      visible(label);
    }
    expect(value, 'ask');
    expect(focus.hasPrimaryFocus, isTrue);
    expect(
      t
          .getSemantics(find.bySemanticsLabel('Always ask'))
          .getSemanticsData()
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    semantics.dispose();

    // With no width limit, or asked for its intrinsic width, it stays in a
    // row even where the page is narrow.
    Widget segmented() => Segmented<String>(
      value: 'wifi',
      options: const [
        SegmentOption(value: 'auto', label: 'Automatic'),
        SegmentOption(value: 'wifi', label: 'Only on Wi-Fi'),
        SegmentOption(value: 'ask', label: 'Always ask'),
      ],
      intent: Ping.new,
    );
    t.view.physicalSize = const Size(360, 480);
    await _pump(
      t,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: segmented(),
      ),
      textScale: 1.5,
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    var y = labelAt('Automatic').center.dy;
    expect(labelAt('Only on Wi-Fi').center.dy, closeTo(y, 0.1));
    expect(labelAt('Always ask').center.dy, closeTo(y, 0.1));

    // A name beside it stands on the same line of text.
    t.view.physicalSize = const Size(900, 480);
    await _pump(
      t,
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [const Text('Sync', maxLines: 1), segmented()],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    double lineOf(String text) {
      final box = t.renderObject<RenderBox>(find.text(text));
      return box.localToGlobal(Offset.zero).dy +
          box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
    }

    expect(lineOf('Sync'), closeTo(lineOf('Automatic'), 1));

    t.view.physicalSize = const Size(600, 480);
    await _pump(t, IntrinsicWidth(child: segmented()), textScale: 1.5);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    y = labelAt('Automatic').center.dy;
    expect(labelAt('Only on Wi-Fi').center.dy, closeTo(y, 0.1));
    expect(labelAt('Always ask').center.dy, closeTo(y, 0.1));
  });
}
