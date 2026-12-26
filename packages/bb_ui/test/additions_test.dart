// The 0.19 additions to existing controls and the new tab strip and resize
// handle: each behaviour once.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ping_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  void Function(Ping ping)? onPing,
}) async {
  await tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: Answer(
          onPing: onPing ?? (_) {},
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a label button shows its key hint after the label', (t) async {
    final buttons = <Widget>[
      Button.primary(label: 'Save', keyHint: 'Ctrl+S', intent: const Ping()),
      Button.secondary(label: 'Save', keyHint: 'Ctrl+S', intent: const Ping()),
      Button.quiet(label: 'Save', keyHint: 'Ctrl+S', intent: const Ping()),
    ];
    for (final button in buttons) {
      await _pump(t, button);
      expect(
        find.text('Ctrl+S'),
        findsOneWidget,
        reason: '${button.runtimeType}',
      );
      expect(
        t.getTopLeft(find.text('Ctrl+S')).dx,
        greaterThan(t.getTopRight(find.text('Save')).dx),
      );
    }
  });

  testWidgets('a SelectButton without a value shows its placeholder', (
    t,
  ) async {
    await _pump(
      t,
      SelectButton<String>(
        placeholder: 'Choose',
        options: const ['a', 'b'],
        labelOf: (o) => o,
        intent: (v) => Ping(v),
      ),
    );
    expect(find.text('Choose'), findsOneWidget);
  });

  testWidgets('Segmented with no value answers every segment; reselect '
      'answers the selected one', (t) async {
    final got = <Object?>[];
    const options = [
      SegmentOption(value: 'a', label: 'A'),
      SegmentOption(value: 'b', label: 'B'),
    ];
    await _pump(
      t,
      Segmented<String>(options: options, intent: (v) => Ping(v)),
      onPing: (p) => got.add(p.tag),
    );
    await t.tap(find.text('A'));
    await t.tap(find.text('B'));
    expect(got, ['a', 'b']);

    got.clear();
    await _pump(
      t,
      Segmented<String>(value: 'a', options: options, intent: (v) => Ping(v)),
      onPing: (p) => got.add(p.tag),
    );
    await t.tap(find.text('A'));
    expect(got, isEmpty);
    await _pump(
      t,
      Segmented<String>(
        value: 'a',
        reselect: true,
        options: options,
        intent: (v) => Ping(v),
      ),
      onPing: (p) => got.add(p.tag),
    );
    await t.tap(find.text('A'));
    expect(got, ['a']);
  });

  testWidgets('a MenuItem detail sits under the label', (t) async {
    await _pump(
      t,
      MenuList(
        children: [
          MenuItem(
            label: 'Rename',
            detail: 'Edits the title',
            intent: const Ping(),
          ),
        ],
      ),
    );
    expect(
      t.getTopLeft(find.text('Edits the title')).dy,
      greaterThan(t.getBottomLeft(find.text('Rename')).dy - 1),
    );
  });

  testWidgets('EmptyState draws no mark without an icon; a compact '
      'NoticeBanner has no fill; ProgressBar takes a height', (t) async {
    await _pump(t, const EmptyState(title: 'None'));
    expect(find.byType(Icon20), findsNothing);

    await _pump(
      t,
      const SizedBox(
        width: 300,
        child: NoticeBanner(message: 'Offline', compact: true),
      ),
    );
    final box = t.widget<Container>(find.byType(Container).first);
    expect((box.decoration! as BoxDecoration).color, isNull);

    await _pump(
      t,
      const SizedBox(width: 200, child: ProgressBar(value: .5, height: 12)),
    );
    expect(t.getSize(find.byType(ProgressBar)).height, 12);
  });

  testWidgets('TabStrip: arrows move between tabs, wrapping, and the strip '
      'answers with the tab\'s value', (t) async {
    final got = <Object?>[];
    var value = 'a';
    late StateSetter set;
    await _pump(
      t,
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return TabStrip<String>(
            value: value,
            intent: (v) => Ping(v),
            tabs: const [
              TabOption(value: 'a', label: 'One', count: 2),
              TabOption(value: 'b', label: 'Two'),
              TabOption(value: 'c', label: 'Three'),
            ],
          );
        },
      ),
      onPing: (p) {
        got.add(p.tag);
        set(() => value = p.tag! as String);
      },
    );
    expect(find.text('2'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    // A screen reader hears which tab has the keyboard focus.
    final semantics = t.ensureSemantics();
    await t.pump();
    expect(
      t.getSemantics(find.bySemanticsLabel('One, 2')),
      isSemantics(isFocused: true),
    );
    semantics.dispose();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pump();
    expect(got.last, 'c');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pump();
    expect(got.last, 'a');
  });

  testWidgets('ResizeHandle: drag reports the distance, a double tap evens '
      'out, arrows nudge', (t) async {
    final log = <String>[];
    await _pump(
      t,
      SizedBox(
        height: 100,
        child: ResizeHandle(
          axis: Axis.horizontal,
          onDragStart: () => log.add('start'),
          onDragUpdate: (d) => log.add('drag ${d.round()}'),
          onDragEnd: (ok) => log.add('end $ok'),
          onNudge: (d) => log.add('nudge ${d.round()}'),
          onEven: () => log.add('even'),
        ),
      ),
    );
    final at = t.getCenter(find.byType(ResizeHandle));
    final drag = await t.startGesture(at);
    await drag.moveBy(const Offset(30, 0));
    await drag.up();
    expect(log, ['start', 'drag 30', 'end true']);

    log.clear();
    await t.tapAt(at);
    await t.pump(const Duration(milliseconds: 50));
    await t.tapAt(at);
    await t.pump();
    expect(log, contains('even'));

    log.clear();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(log, ['nudge -16', 'nudge 16']);
    // Let the double-tap tracker's timer run out.
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'a quiet Button at ControlSize.xs is the compact form and cuts a long '
    'label with an ellipsis',
    (t) async {
      double fontOf() => t.widget<Text>(find.text('Open')).style!.fontSize!;

      await _pump(
        t,
        Button.quiet(label: 'Open', icon: Ico.plus, intent: const Ping()),
      );
      final normalFont = fontOf();
      final normalIcon = t.getSize(find.byType(Icon20)).width;
      await _pump(
        t,
        Button.quiet(
          label: 'Open',
          icon: Ico.plus,
          size: ControlSize.xs,
          intent: const Ping(),
        ),
      );
      expect(fontOf(), lessThan(normalFont));
      expect(t.getSize(find.byType(Icon20)).width, lessThan(normalIcon));

      await _pump(
        t,
        SizedBox(
          width: 70,
          child: Button.quiet(
            label: 'Show the original messages',
            icon: Ico.plus,
            size: ControlSize.xs,
            intent: const Ping(),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(Button)).width, lessThanOrEqualTo(70));
    },
  );

  testWidgets('SelectButton shows a menu header and a detail per option', (
    t,
  ) async {
    await _pump(
      t,
      SelectButton<String>(
        placeholder: 'Choose',
        menuHeader: 'Model',
        options: const ['a', 'b'],
        labelOf: (o) => o.toUpperCase(),
        detailOf: (o) => o == 'a' ? 'The first' : null,
        intent: (v) => Ping(v),
      ),
    );
    await t.tap(find.text('Choose'));
    await t.pumpAndSettle();
    expect(find.text('Model'), findsOneWidget);
    expect(find.text('The first'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });
}
