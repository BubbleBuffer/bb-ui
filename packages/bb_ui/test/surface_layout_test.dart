// The parts of a Surface that share the room: the examples other programs test
// against too, their width, and what a tile sends.

import 'dart:convert';
import 'dart:io';

import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/surface.dart';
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
