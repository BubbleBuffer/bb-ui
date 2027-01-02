// A note read leniently from JSON, and the sample note as a page.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/notes.dart';
import 'package:bb_ui/notes/note_parts.dart' show NoteMark;
import 'package:bb_ui/notes/note_text.dart' show noteSpanStyle;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _pixel = MemoryImage(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
    'WjR9awAAAABJRU5ErkJggg==',
  ),
);

Map<String, Object?> _sample() => jsonDecode(
  File('../bb_web_trial/lib/app/note_sample.json').readAsStringSync(),
) as Map<String, Object?>;

Future<void> _pump(WidgetTester tester, double width, Widget child) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.pointer,
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (context, _) =>
            Overlay.wrap(child: FocusScope(autofocus: true, child: child)),
      ),
    ),
  );
}

Finder _text(String words) => find.textContaining(words, findRichText: true);

void main() {
  test('what is wrong in a note is left out, and the rest is read', () {
    final note = Note.fromJson(
      jsonDecode(
        '{"title": 7, "extra": true, "properties": [3, {"name": "a"}], '
        '"blocks": [null, "x", {"kind": "unheard", "spans": [1, '
        '{"text": "a\\ud800", "color": "nope", "bold": "yes"}]}, '
        '{"kind": "image", "width": 900, "color": "red_background", '
        '"children": {}}, {"kind": "table", "rows": [5, [[{"text": "c"}]]]}]}',
      ),
    );
    expect(note.title, '7');
    expect(note.blocks.map((b) => b.kind), [
      NoteBlockKind.paragraph,
      NoteBlockKind.image,
      NoteBlockKind.table,
    ]);
    final span = note.blocks.first.spans.single;
    expect((span.text, span.color, span.bold), ('a\u{fffd}', null, false));
    expect(note.blocks[1].width, 100);
    expect(note.blocks[1].color, const NoteColor(ContentColor.red, fill: true));
    expect(note.blocks[2].table!.columns, 1);
  });

  for (final width in const [360.0, 390.0, 1200.0]) {
    testWidgets('the sample note fits a window $width wide', (tester) async {
      final request = _sample();
      await _pump(
        tester,
        width,
        NotePage(
          Note.fromJson(request['note']! as Map<String, Object?>),
          from: const NoteFrom('Scratch'),
          imageOf: (_) => _pixel,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_text('Shared from'), findsOneWidget);
    });
  }

  testWidgets('a toggle starts closed and opens by keyboard and by press', (
    tester,
  ) async {
    await _pump(
      tester,
      400,
      NoteBlocks(
        Note.fromJson({
          'blocks': [
            {
              'kind': 'toggle',
              'spans': [
                {'text': 'If it rains'},
              ],
              'children': [
                {
                  'kind': 'paragraph',
                  'spans': [
                    {'text': 'Box fort'},
                  ],
                },
              ],
            },
          ],
        }).blocks,
      ),
    );
    expect(_text('Box fort'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_text('Box fort'), findsOneWidget);
    await tester.tap(find.byType(Pressable));
    await tester.pumpAndSettle();
    expect(_text('Box fort'), findsNothing);
  });

  testWidgets('a short note and its line fill a narrow window', (tester) async {
    for (final (width, fills) in const [(390.0, true), (1200.0, false)]) {
      await _pump(
        tester,
        width,
        const NotePage(Note(title: 'Ferry'), from: NoteFrom('Scratch')),
      );
      await tester.pumpAndSettle();
      // The window is 800 tall.
      final foot = tester.getBottomLeft(_text('Shared from')).dy;
      expect(foot > 700, fills, reason: '$width wide ends at $foot');
    }

    // The app's name stands over the sheet too, as a link only where it has an
    // address, and behind its picture where it has one.
    for (final (url, icon) in const [
      (null, null),
      ('https://example.org', 'https://example.org/icon.png'),
    ]) {
      await _pump(
        tester,
        1200,
        NotePage(
          const Note(title: 'Ferry'),
          from: NoteFrom('Scratch', url: url, icon: icon),
          imageOf: (_) => _pixel,
        ),
      );
      await tester.pumpAndSettle();
      final name = find.text('Scratch');
      expect(name, findsOneWidget);
      expect(
        tester.getBottomLeft(name).dy,
        lessThan(tester.getTopLeft(_text('Ferry')).dy),
      );
      expect(
        find.byType(NoteMark),
        icon == null ? findsNothing : findsOneWidget,
      );
      expect(
        find.byType(TextLink),
        url == null ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('boxes and fills keep their room', (tester) async {
    // From one block's words to the next's, over what stands between them.
    Future<double> apart(String first, String second) async {
      Map<String, Object?> block(String kind, String words) => {
        'kind': kind,
        'text': words,
        'spans': [
          {'text': words},
        ],
      };
      await _pump(
        tester,
        400,
        NoteBlocks(
          Note.fromJson({
            'blocks': [block(first, 'one'), block(second, 'two')],
          }).blocks,
        ),
      );
      return tester.getTopLeft(_text('two')).dy -
          tester.getBottomLeft(_text('one')).dy;
    }

    final lines = await apart('paragraph', 'paragraph');
    final box = await apart('paragraph', 'callout');
    final boxes = await apart('callout', 'callout');
    final calloutPad = box - lines - 8;
    expect(boxes, closeTo(lines + 2 * calloutPad + 8, .1));

    // Filled words leave the space between them alone and do not touch the
    // line under them; a fill a bold word cuts in two stays one.
    const colors = ['gray', 'brown', 'orange', 'yellow', 'green', 'blue'];
    await _pump(
      tester,
      400,
      NoteBlocks(
        Note.fromJson({
          'blocks': [
            {
              'kind': 'paragraph',
              'spans': [
                for (final color in colors) ...[
                  {'text': color, 'color': '${color}_background'},
                  {'text': ' '},
                ],
                {'text': 'a ', 'color': 'red_background'},
                {'text': 'bold', 'color': 'red_background', 'bold': true},
              ],
            },
          ],
        }).blocks,
      ),
    );
    final canvas = TestRecordingCanvas();
    tester
        .renderObject<RenderBox>(find.byType(NoteText))
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    final fills = [
      for (final call in canvas.invocations)
        if (call.invocation.memberName == #drawRect)
          call.invocation.positionalArguments.first as Rect,
    ];
    final space = tester
        .renderObject<RenderParagraph>(find.byType(RichText))
        .getBoxesForSelection(
          const TextSelection(baseOffset: 4, extentOffset: 5),
        )
        .single;
    expect(
      fills[1].left - fills[0].right,
      closeTo(space.right - space.left, .1),
    );
    for (final (i, fill) in fills.indexed) {
      for (final other in fills.skip(i + 1)) {
        expect(
          fill.inflate(.4).overlaps(other),
          isFalse,
          reason: '$fill $other',
        );
      }
    }
  });

  testWidgets('a caption keeps to its picture, and what follows keeps off', (
    tester,
  ) async {
    await _pump(
      tester,
      600,
      SingleChildScrollView(
        child: NoteBlocks(
          Note.fromJson({
            'blocks': [
              {
                'kind': 'image',
                'url': 'https://example.org/a.png',
                'width': 50,
                'spans': [
                  {'text': 'A caption long enough to wrap under half a page.'},
                ],
              },
              {
                'kind': 'columns',
                'children': [
                  {
                    'kind': 'column',
                    'children': [
                      {
                        'kind': 'paragraph',
                        'spans': [
                          {'text': 'left'},
                        ],
                      },
                    ],
                  },
                ],
              },
              {
                'kind': 'paragraph',
                'spans': [
                  {'text': 'after'},
                ],
              },
              {
                'kind': 'file',
                'name': 'one.pdf',
                'spans': [
                  {'text': 'about one'},
                ],
              },
              {'kind': 'file', 'name': 'two.pdf'},
              {
                'kind': 'page',
                'title': 'Shared',
                'url': 'https://example.org/p',
              },
              {'kind': 'page', 'title': 'Private'},
              {
                'kind': 'paragraph',
                'spans': [
                  {'text': 'Mention', 'page': true},
                ],
              },
            ],
          }).blocks,
          imageOf: (_) => _pixel,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final picture = tester.getRect(find.byType(Image));
    final caption = tester.getRect(_text('A caption'));
    expect(caption.left, picture.left);
    expect(caption.width, lessThanOrEqualTo(picture.width));
    double apart(String first, String second) =>
        tester.getTopLeft(_text(second)).dy -
        tester.getBottomLeft(_text(first)).dy;
    final close = apart('one.pdf', 'about one');
    expect(apart('about one', 'two.pdf'), greaterThan(close + 8));
    // What follows columns has a box's room on both sides of the gap.
    expect(apart('left', 'after'), greaterThan(2 * NoteSizes.boxSpace));

    // What leads nowhere is muted, and still read on the page.
    Color? ink(String words) => tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: _text(words),
            matching: find.byType(RichText),
            matchRoot: true,
          ),
        )
        .text
        .style
        ?.color;
    final quiet = AppColors.light.textTertiary;
    expect(ink('Private'), quiet);
    expect(ink('Shared'), AppColors.light.textPrimary);
    expect(
      noteSpanStyle(
        const TextStyle(),
        const NoteSpan('Mention', page: true),
        AppColors.light,
      ).color,
      quiet,
    );
    for (final colors in [AppColors.light, AppColors.darkTheme]) {
      final page = colors.forPage();
      final light = page.textTertiary.computeLuminance();
      final dark = page.bgPrimary.computeLuminance();
      expect(
        (math.max(light, dark) + .05) / (math.min(light, dark) + .05),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('a table shares its room by what its columns hold', (
    tester,
  ) async {
    const long =
        'A long cell that says more than one line of a column can hold, and '
        'then a little more after that.';
    const word = 'Seasidecatcar';
    // The sideways room a table of [head] over [rows] rows of [cells] has to
    // scroll, and how wide each of its columns is.
    var room = 0.0;
    // How many of its rows are more than a line high.
    var tall = 0;
    Future<(double, List<double>)> lay(
      double width,
      List<String> head,
      List<String> cells, {
      int rows = 1,
      List<List<String>>? each,
    }) async {
      await _pump(
        tester,
        width,
        SingleChildScrollView(
          child: NoteBlocks(
            Note.fromJson({
              'blocks': [
                {
                  'kind': 'table',
                  'head': [
                    for (final h in head)
                      [
                        {'text': h},
                      ],
                  ],
                  'rows': [
                    for (final row in each ?? List.filled(rows, cells))
                      [
                        for (final c in row)
                          [
                            {'text': c},
                          ],
                      ],
                  ],
                },
              ],
            }).blocks,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final table = tester.renderObject<RenderTable>(find.byType(Table));
      final sideways = tester.state<ScrollableState>(
        find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.horizontal,
        ),
      );
      // Inside the table's border.
      room = sideways.position.viewportDimension - 2;
      tall = [
        for (var y = 0; y < table.rows; y++)
          if (table.row(y).any((cell) => cell.size.height > 50)) y,
      ].length;
      final first = table.row(0);
      return (
        sideways.position.maxScrollExtent,
        [for (final cell in first) cell.size.width],
      );
    }

    // What fits is whole and fills the width, the longest column the widest.
    const six = ['What', 'Who pays', 'When', 'Where', 'Note', 'Euro'];
    var (scrolls, columns) = await lay(720, six, [
      'Ferry, there and back',
      'Sam',
      'May',
      'Harbour office',
      'Two cats travel free',
      '48',
    ]);
    expect(scrolls, closeTo(0, .001));
    expect(columns.reduce((a, b) => a + b), closeTo(room, 1));
    expect(columns[0], greaterThan(columns[5]));

    // Heads stay whole while there is room for them, beside a long cell.
    (scrolls, columns) = await lay(
      640,
      ['Who pays', 'Where to book', 'Note'],
      ['Sam', 'Shop', long],
    );
    expect(scrolls, closeTo(0, .001));
    for (final head in ['Who pays', 'Where to book']) {
      expect(tester.getSize(_text(head)).height, lessThan(40), reason: head);
    }

    // Too narrow for both columns' longest: one row wraps for them, rather
    // than every row in the column each squeezes.
    (scrolls, columns) = await lay(
      380,
      ['A', 'B'],
      [],
      each: [
        ['aaaa aaaa', 'b'],
        ['a', 'bbbb bbbb bbbb'],
        ['aaaa aaaa', 'b'],
      ],
    );
    expect(scrolls, closeTo(0, .001));
    expect(tall, 1);

    // A long cell wraps for the others' sake, an empty one takes little.
    (scrolls, columns) = await lay(360, ['A', 'B'], [long, '']);
    expect(scrolls, closeTo(0, .001));
    expect(columns[0], greaterThan(300));

    // No column is made narrower than its longest word.
    (scrolls, columns) = await lay(390, ['A', 'B'], [long, word]);
    final alone = (await lay(1200, ['B'], [word])).$2;
    expect(alone.single, closeTo(room, 1));
    expect(scrolls, closeTo(0, .001));
    expect(columns[1], greaterThan(200));

    // Too many columns scroll, and many rows change nothing about that.
    (scrolls, columns) = await lay(
      390,
      [for (var i = 0; i < 12; i++) 'Column $i'],
      [for (var i = 0; i < 12; i++) 'value'],
      rows: 300,
    );
    expect(scrolls, greaterThan(100));

    // A word wider than a column may be is broken rather than scrolled to.
    (scrolls, columns) = await lay(390, ['A', 'B'], [word * 10, 'b']);
    expect(scrolls, closeTo(0, .001));
  });
}
