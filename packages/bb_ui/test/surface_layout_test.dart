// The parts of a Surface that share the room: the examples other programs test
// against too, their width, and what a tile sends.

import 'dart:convert';
import 'dart:io';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Map<String, Object?>> _examples(String kind) => {
  for (final file in Directory('test/surface_examples/$kind').listSync())
    if (file is File)
      file.uri.pathSegments.last:
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
};

Future<void> _pump(WidgetTester t, double width, Widget child) {
  t.view.physicalSize = const Size(1400, 4000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  return t.pumpWidget(
    AppTheme(
      colors: AppColors.light,
      density: Density.touch,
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

void main() {
  test('a valid example is read whole and written as it was', () {
    final examples = _examples('valid');
    expect(examples, hasLength(5));
    examples.forEach((name, json) {
      final surface = Surface.fromJson(json);
      expect(jsonEncode(surface.toJson()), isNot(contains('unknown')));
      expect(surface.toJson(), json, reason: name);
    });
  });

  test('a wrong part is its fallback', () {
    final examples = _examples('wrong');
    expect(examples, hasLength(4));
    examples.forEach((name, json) {
      final sent = json['children']! as List<Object?>;
      final read = Surface.fromJson(json).children;
      expect(read, hasLength(sent.length), reason: name);
      for (final (i, node) in read.indexed) {
        expect(
          node,
          isA<UnknownNode>().having(
            (n) => n.fallback,
            'fallback',
            (sent[i]! as Map)['fallback'],
          ),
          reason: name,
        );
      }
    });
  });

  test('an unknown tone is neutral, and a number is a value', () {
    final read = SurfaceNode.fromJson({
      'type': 'stat',
      'label': 'Open',
      'value': 7,
      'tone': 'glitter',
    });
    expect((read as StatNode).tone, SurfaceTone.neutral);
    expect(read.value, '7');
  });

  testWidgets('nothing overflows, also nested and narrow', (t) async {
    final overview = _examples('valid')['build-overview.json']!;
    final nested = Surface(
      children: [
        for (final json in [overview])
          GridNode(
            children: [
              GridNode(children: Surface.fromJson(json).children),
              SplitNode(
                main: [SplitNode(main: Surface.fromJson(json).children)],
                side: Surface.fromJson(json).children,
              ),
            ],
          ),
      ],
    );
    for (final width in const [280.0, 320.0, 720.0, 1200.0]) {
      await _pump(t, width, SurfaceView(Surface.fromJson(overview)));
      await _pump(t, width, SingleChildScrollView(child: SurfaceView(nested)));
    }
  });

  testWidgets('a split has two columns where both fit, and a draft stays', (
    t,
  ) async {
    final surface = Surface.fromJson(_examples('valid')['split.json']);
    final field = find.byKey(const ValueKey('name'));
    final facts = find.text('Pages');
    await _pump(t, 1200, SurfaceView(surface));
    await t.enterText(field, 'Harbour wall');
    expect(t.getTopLeft(facts).dx, greaterThan(t.getTopRight(field).dx));
    await _pump(t, 320, SurfaceView(surface));
    expect(t.getTopLeft(facts).dy, greaterThan(t.getBottomLeft(field).dy));
    expect(find.text('Harbour wall'), findsOneWidget);
    final input = t.widget<EditableText>(find.byType(EditableText));
    expect(input.focusNode.hasFocus, isTrue);
  });

  testWidgets('numbers next to each other stand closer than cards, in even '
      'rows', (t) async {
    for (final (width, kinds, expected) in const [
      (291.0, 'nn', [1, 1]),
      (292.0, 'nnnn', [2, 2]),
      (444.0, 'nnnn', [2, 2]),
      (444.0, 'nnnnn', [3, 2]),
      (596.0, 'nnnn', [4]),
      (596.0, 'nnnnn', [3, 2]),
      (1200.0, 'nnnnnn', [3, 3]),
      (1200.0, 'nnnnnnnn', [4, 4]),
      (1200.0, 'nnnnw', [4, 1]),
      (1200.0, 'nnnnc', [2, 3]),
    ]) {
      final names = [for (var i = 0; i < kinds.length; i++) 'part $i'];
      await t.pumpWidget(const SizedBox());
      await _pump(
        t,
        width,
        SurfaceView(
          Surface(
            children: [
              GridNode(
                children: [
                  for (final (i, name) in names.indexed)
                    kinds[i] == 'n'
                        ? StatNode(label: name, value: '4')
                        : CardNode(title: name, wide: kinds[i] == 'w'),
                ],
              ),
            ],
          ),
        ),
      );
      final rows = <double, int>{};
      for (final name in names) {
        final top = t.getTopLeft(find.text(name)).dy;
        rows[top] = (rows[top] ?? 0) + 1;
      }
      expect(rows.values, expected, reason: '$kinds at $width');
    }
  });

  testWidgets('a status stands beside a value only where that keeps its line', (
    t,
  ) async {
    const value = '3 min 12 s';
    final beside = <bool>{};
    for (var width = 140.0; width <= 600; width += 20) {
      await _pump(
        t,
        width,
        const SurfaceView(
          Surface(
            children: [
              StatNode(
                label: 'Typical time',
                value: value,
                status: StatusNode(text: 'Good', tone: StatusTone.good),
              ),
            ],
          ),
        ),
      );
      final words = t.getRect(find.text(value));
      final pill = t.getRect(find.byType(StatusPill));
      expect(pill.right, lessThanOrEqualTo(width), reason: '$width');
      final sameLine = pill.top < words.bottom;
      beside.add(sameLine);
      if (sameLine) {
        final text = t.renderObject<RenderParagraph>(find.text(value));
        expect(
          text.size.width,
          closeTo(text.getMaxIntrinsicWidth(double.infinity), .01),
          reason: '$width',
        );
      }
    }
    expect(beside, {false, true});
  });

  testWidgets('two frames beside each other end together', (t) async {
    ListNode list(int count) => ListNode(
      items: [for (var i = 0; i < count; i++) ListItem(id: '$i', title: 'Row')],
    );
    final frame = find.byWidgetPredicate(
      (w) => w is Container && w.clipBehavior == Clip.antiAlias,
    );
    for (final count in const [1, 6]) {
      await _pump(
        t,
        1200,
        SurfaceView(
          Surface(
            children: [
              SplitNode(
                main: [list(count)],
                side: const [StatNode(label: 'Waiting', value: '2')],
              ),
            ],
          ),
        ),
      );
      expect(frame, findsNWidgets(2));
      expect(
        t.getBottomLeft(frame.first).dy,
        t.getBottomLeft(frame.last).dy,
        reason: '$count rows',
      );
    }
  });

  testWidgets('a draft stays when its side of a split gets another part', (
    t,
  ) async {
    const form = CardNode(
      children: [FieldNode(id: 'name', value: '')],
    );
    const side = [StatNode(label: 'Pages', value: '4')];
    Widget page(List<SurfaceNode> main) => SurfaceView(
      Surface(
        children: [SplitNode(main: main, side: side)],
      ),
    );
    await _pump(t, 1200, page(const [form]));
    await t.enterText(find.byType(EditableText), 'Harbour wall');
    await _pump(t, 1200, page(const [form, StatNode(label: 'A', value: '1')]));
    expect(find.text('Harbour wall'), findsOneWidget);
  });

  testWidgets('an id that is used twice crashes nothing', (t) async {
    const tile = {'type': 'tile', 'id': 'x', 'title': 'Tile', 'tappable': true};
    const still = {'type': 'tile', 'id': 'x', 'title': 'Tile'};
    const field = {'type': 'field', 'id': 'x', 'label': 'Name', 'value': ''};
    const parts = [tile, tile, still, still, field, field];
    final surface = Surface.fromJson({
      'v': 1,
      'children': [
        {'type': 'grid', 'children': parts},
        {'type': 'split', 'main': parts, 'side': parts},
        {
          'type': 'split',
          'main': [tile],
          'side': [tile],
        },
      ],
    });
    for (final width in const [1200.0, 320.0, 1200.0]) {
      await _pump(t, width, SurfaceView(surface));
      expect(t.takeException(), isNull);
      expect(find.text('Tile'), findsNWidgets(14));
      expect(find.byType(EditableText), findsOneWidget);
    }
  });

  testWidgets('a tappable tile sends its id, another one nothing', (t) async {
    final sent = <SurfaceIntent>[];
    await _pump(
      t,
      400,
      Actions(
        actions: {
          SurfaceIntent: IntentAction<SurfaceIntent>((i, _) => sent.add(i)),
        },
        child: SurfaceView(Surface.fromJson(_examples('valid')['tile.json'])),
      ),
    );
    await t.tap(find.text('Not a button'));
    await t.tap(find.text('Harbour'));
    expect(sent, const [SurfaceIntent('harbour')]);
  });
}
