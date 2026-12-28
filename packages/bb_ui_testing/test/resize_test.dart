import 'package:bb_ui_testing/bb_ui_testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A page that is right at the size it is first shown at and wrong at others,
/// in each of the ways the check looks for.
class _Page extends StatelessWidget {
  const _Page({this.keyed = false, this.jitter = false, this.fits = false});
  final bool keyed, jitter, fits;
  static final _key = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = jitter ? box.maxWidth ~/ 200 % 2 == 0 : box.maxWidth >= 600;
      final note = _Note(key: keyed ? _key : null);
      return Column(
        children: [
          if (wide)
            Row(
              children: [
                const Text('wide'),
                Expanded(child: note),
              ],
            ),
          if (!wide) note,
          if (!fits) const Row(children: [SizedBox(width: 500, height: 10)]),
          SizedBox(height: fits ? 100 : 600),
          GestureDetector(
            onTap: () {},
            child: const SizedBox(height: 40, width: 80, child: Text('Send')),
          ),
        ],
      );
    },
  );
}

class _Note extends StatefulWidget {
  const _Note({super.key});

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  final text = TextEditingController();
  final node = FocusNode(debugLabel: 'note');

  @override
  void dispose() {
    text.dispose();
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditableText(
    controller: text,
    focusNode: node,
    style: const TextStyle(fontSize: 14),
    cursorColor: const Color(0xFF000000),
    backgroundCursorColor: const Color(0xFF000000),
  );
}

void main() {
  String typed() =>
      (find.byType(EditableText).evaluate().single.widget as EditableText)
          .controller
          .text;

  Future<List<ResizeProblem>> check(WidgetTester t, _Page page) async {
    t.view.physicalSize = const Size(1600, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (_, _) =>
            Overlay(initialEntries: [OverlayEntry(builder: (_) => page)]),
      ),
    );
    await t.enterText(find.byType(EditableText), 'draft');
    return findResizeProblems(
      t,
      keeps: {'the note': typed},
      reachable: {'Send': find.text('Send')},
      arrangement: () => find.text('wide').evaluate().isNotEmpty,
    );
  }

  testWidgets('names the size and the widget of what breaks and gets lost', (
    t,
  ) async {
    final found = await check(t, const _Page());
    expect(
      [for (final p in found) '${p.size.width}x${p.size.height} ${p.what}'],
      [
        '580.0x900.0 the note was draft and is ',
        '580.0x900.0 the focus left note',
        startsWith('480.0x900.0 A RenderFlex overflowed'),
        startsWith('1600.0x640.0 A RenderFlex overflowed'),
        '1600.0x640.0 Send is out of reach',
      ],
    );
    expect(found[2].widget, allOf(contains('Row'), contains('resize_test')));
    // The window is what it was.
    expect(t.view.physicalSize, const Size(1600, 900));
  });

  testWidgets('sees an arrangement that switches back and forth', (t) async {
    final found = await check(
      t,
      const _Page(keyed: true, fits: true, jitter: true),
    );
    expect(found.map((p) => p.what), [
      'the arrangement went back to true',
      'the arrangement went back to false',
    ]);
  });

  testWidgets('a page that keeps to the rules passes', (t) async {
    expect(await check(t, const _Page(keyed: true, fits: true)), isEmpty);
  });
}
