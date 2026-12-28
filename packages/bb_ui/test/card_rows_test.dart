// CardRows: its rows by width, the order it is read and walked in, and what a
// card keeps while the width changes.

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester t, double width, Widget child) {
    t.view.physicalSize = const Size(1400, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    return t.pumpWidget(
      AppTheme(
        colors: AppColors.light,
        density: Density.pointer,
        child: WidgetsApp(
          color: AppColors.light.bgPrimary,
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            settings: settings,
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );
  }

  /// Cards of growing height that lay themselves out by their room.
  Widget cards(String kinds) => CardRows(
    minCardWidth: 200,
    gap: 10,
    wide: {
      for (final (i, kind) in kinds.split('').indexed)
        if (kind == 'w') i,
    },
    children: [
      for (var i = 0; i < kinds.length; i++)
        LayoutBuilder(
          key: ValueKey(i),
          builder: (_, _) => SizedBox(height: 40.0 + i),
        ),
    ],
  );

  /// The sizes of the rows, once their cards are found equally high, in order
  /// and filling the width.
  List<int> rows(WidgetTester t, int count, double width) {
    final boxes = [
      for (var i = 0; i < count; i++) t.getRect(find.byKey(ValueKey(i))),
    ];
    final rows = <int>[];
    for (final (i, box) in boxes.indexed) {
      if (box.left == 0) {
        rows.add(1);
        if (i > 0) expect(box.top, boxes[i - 1].bottom + 10);
      } else {
        rows.last++;
        expect(box.left, closeTo(boxes[i - 1].right + 10, .01));
        expect((box.top, box.bottom), (boxes[i - 1].top, boxes[i - 1].bottom));
      }
      if (i == count - 1 || boxes[i + 1].left == 0) {
        expect(box.right, closeTo(width, .01));
      }
    }
    return rows;
  }

  testWidgets('rows follow the width and the wide cards, with no hole', (
    t,
  ) async {
    for (final (width, kinds, expected) in const [
      (409.0, 'nnn', [1, 1, 1]),
      (410.0, 'nnn', [2, 1]),
      (619.0, 'nnnnn', [2, 2, 1]),
      (620.0, 'nnn', [3]),
      (620.0, 'nnnn', [2, 2]),
      (1300.0, 'nnnnn', [2, 3]),
      (1300.0, 'wnnnnnw', [1, 2, 3, 1]),
      (410.0, 'nwnn', [1, 1, 2]),
      (300.0, 'wnnw', [1, 1, 1, 1]),
    ]) {
      await t.pumpWidget(const SizedBox());
      await pump(t, width, cards(kinds));
      expect(
        rows(t, kinds.length, width),
        expected,
        reason: '$kinds at $width',
      );
    }
  });

  testWidgets('a width that goes back and forth by a scrollbar keeps the rows', (
    t,
  ) async {
    await pump(t, 412, cards('nn'));
    expect(rows(t, 2, 412), [2]);
    // Too narrow for two; the scrollbar's width alone does not bring them back.
    for (final width in const [396.0, 412.0, 396.0, 412.0]) {
      await pump(t, width, cards('nn'));
      expect(rows(t, 2, width), [1, 1], reason: '$width');
    }
    await pump(t, 440, cards('nn'));
    expect(rows(t, 2, 440), [2]);
  });

  testWidgets('focus and a screen reader go through one card, then the next', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    const names = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
    await pump(
      t,
      1200,
      CardRows(
        children: [
          for (final card in ['A', 'B', 'C'])
            Column(
              children: [
                for (final n in [1, 2])
                  Button.secondary(label: '$card$n', intent: Run(() {})),
              ],
            ),
        ],
      ),
    );
    final walked = <String>[];
    for (var i = 0; i < names.length; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      final focused = find.byElementPredicate(
        (e) => e == primaryFocus!.context,
      );
      walked.add(
        t
            .widget<Text>(
              find.descendant(of: focused, matching: find.byType(Text)),
            )
            .data!,
      );
    }
    expect(walked, names);
    expect([
      for (final node in t.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ], names);
    handle.dispose();
  });

  testWidgets('a card keeps its state when the width, the order or the number '
      'of cards changes', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page(List<String> names) => CardRows(
      wide: {
        for (final (i, name) in names.indexed)
          if (name == 'wide') i,
      },
      children: [
        for (final name in names)
          name == 'draft'
              ? _Draft(key: ValueKey(name), focus)
              : SizedBox(key: ValueKey(name), height: 40),
      ],
    );
    double scrolled() => t
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;
    const names = ['wide', 'a', 'b', 'draft'];
    await pump(t, 1200, page(names));
    await t.tap(find.text('Count 0'));
    await t.enterText(find.byType(EditableText), 'half a sent');
    await t.drag(find.byType(ListView), const Offset(0, -80));
    await t.pump();
    final before = scrolled();
    expect(before, greaterThan(0));
    void kept(String when) {
      expect(find.text('Count 1'), findsOneWidget, reason: when);
      expect(find.text('half a sent'), findsOneWidget, reason: when);
      expect(focus.hasFocus, isTrue, reason: when);
      expect(scrolled(), before, reason: when);
    }

    // Rows of three, of two and of one, and back.
    final places = <Offset>{};
    for (final width in const [1200.0, 600.0, 320.0, 600.0, 1200.0]) {
      await pump(t, width, page(names));
      kept('$width');
      places.add(t.getTopLeft(find.byType(_Draft)));
    }
    expect(places, hasLength(3));

    for (final names in const [
      ['new', 'wide', 'a', 'b', 'draft'],
      ['draft', 'b', 'wide', 'new'],
      ['b', 'draft'],
    ]) {
      await pump(t, 1200, page(names));
      kept('$names');
    }
  });

  testWidgets('a row grows with a card that grows later', (t) async {
    final tall = ValueNotifier(20.0);
    addTearDown(tall.dispose);
    await pump(
      t,
      600,
      CardRows(
        children: [
          const SizedBox(key: ValueKey(0), height: 50),
          ValueListenableBuilder(
            key: const ValueKey(1),
            valueListenable: tall,
            builder: (_, height, _) => SizedBox(height: height),
          ),
        ],
      ),
    );
    tall.value = 90;
    await t.pump();
    expect(t.getSize(find.byKey(const ValueKey(0))).height, 90);
  });
}

/// A card with a counter, a field and a list that scrolls.
class _Draft extends StatefulWidget {
  const _Draft(this.focus, {super.key});
  final FocusNode focus;

  @override
  State<_Draft> createState() => _DraftState();
}

class _DraftState extends State<_Draft> {
  final _text = TextEditingController();
  var _count = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Button.secondary(
        label: 'Count $_count',
        intent: Run(() => setState(() => _count++)),
      ),
      Field(controller: _text, focusNode: widget.focus),
      SizedBox(
        height: 60,
        child: ListView(children: const [SizedBox(height: 500)]),
      ),
    ],
  );
}
