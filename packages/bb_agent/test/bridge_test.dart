import 'dart:convert';
import 'dart:io';

import 'package:bb_agent/bb_agent.dart';
import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _App extends StatefulWidget {
  const _App();
  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  int count = 0, long = 0, secondary = 0;
  Offset box = const Offset(100, 300);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(
          left: 20,
          top: 40,
          child: Semantics(
            button: true,
            label: 'Increment',
            onTap: () => setState(() => count++),
            child: GestureDetector(
              onTap: () => setState(() => count++),
              onLongPress: () => setState(() => long++),
              onSecondaryTap: () => setState(() => secondary++),
              child: const SizedBox(
                width: 120,
                height: 48,
                child: Text('Increment'),
              ),
            ),
          ),
        ),
        Positioned(
          left: 20,
          top: 120,
          child: Text('Count: $count long $long secondary $secondary'),
        ),
        Positioned(
          left: box.dx,
          top: box.dy,
          child: Semantics(
            label: 'Box',
            child: GestureDetector(
              onPanUpdate: (d) => setState(() => box += d.delta),
              child: const SizedBox(
                width: 60,
                height: 60,
                child: ColoredBox(color: Color(0xFF3366FF)),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<(int, List<int>)> _post(
  BbAgent a,
  String cmd, [
  Map<String, Object?> body = const {},
]) async {
  final c = HttpClient();
  final req = await c.postUrl(Uri.parse('http://127.0.0.1:${a.port}/$cmd'));
  req.headers.set('x-bb-token', a.token);
  req.write(jsonEncode(body));
  final res = await req.close();
  final bytes = await res.fold<List<int>>([], (x, y) => x..addAll(y));
  c.close();
  return (res.statusCode, bytes);
}

Future<Map<String, dynamic>> _json(
  BbAgent a,
  String cmd, [
  Map<String, Object?> body = const {},
]) async {
  final (code, bytes) = await _post(a, cmd, body);
  expect(code, 200, reason: utf8.decode(bytes));
  return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
}

late BbAgent agent;

void main() {
  setUp(() async {
    HttpOverrides.global = null; // flutter_test stubs HttpClient with 400s
    agent = (await BbAgent.start(enabled: true, settle: Duration.zero))!;
  });
  tearDown(() => agent.close());

  kitTests();

  testWidgets('read the tree, tap by label, see the change, get a PNG', (
    tester,
  ) async {
    await tester.pumpWidget(const _App());
    await tester.runAsync(() async {
      // No token: refused.
      final c = HttpClient();
      final r = await (await c.postUrl(
        Uri.parse('http://127.0.0.1:${agent.port}/tree'),
      )).close();
      expect(r.statusCode, 401);
      c.close();

      var tree = (await _json(agent, 'tree'))['text'] as String;
      expect(tree, contains('button "Increment"'));
      expect(tree, contains('Count: 0'));
      // Bounds are logical pixels: the button sits at left 20, top 40.
      expect(tree, contains('@20,40 120x48'));

      await _json(agent, 'tap', {'target': 'Increment'});
      await _json(agent, 'tap', {'target': 'Increment', 'kind': 'long'});
      await _json(agent, 'tap', {'target': 'Increment', 'kind': 'secondary'});
    });
    await tester.pump();
    await tester.runAsync(() async {
      final tree = (await _json(agent, 'tree'))['text'] as String;
      expect(tree, contains('Count: 1 long 1 secondary 1'));
      final (code, png) = await _post(agent, 'shot');
      expect(code, 200);
      expect(png.take(4), [0x89, 0x50, 0x4E, 0x47]);
      expect(png.length, greaterThan(200));
    });
  });

  testWidgets('a drag through the API moves a canvas item', (tester) async {
    await tester.pumpWidget(const _App());
    final before = tester.getTopLeft(find.byType(ColoredBox));
    await tester.runAsync(() async {
      await _json(agent, 'drag', {
        'points': [
          [130, 330],
          [190, 360],
          [230, 400],
        ],
        'ms': 120,
      });
    });
    await tester.pump();
    final after = tester.getTopLeft(find.byType(ColoredBox));
    // The pan recognizer eats the touch slop before it starts, as in a real
    // drag, so the box lags the pointer by a few pixels.
    final moved = after - before;
    expect(moved.dx, inInclusiveRange(80, 100));
    expect(moved.dy, inInclusiveRange(55, 70));
  });

  testWidgets('submit runs the field action; tap uses a part tapPoint', (
    tester,
  ) async {
    final focus = FocusNode();
    final submitted = <String>[];
    final downs = <Offset>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              width: 200,
              height: 100,
              child: EditableText(
                controller: TextEditingController(text: 'hi'),
                focusNode: focus,
                style: const TextStyle(),
                cursorColor: const Color(0xFF000000),
                backgroundCursorColor: const Color(0xFF000000),
                textInputAction: TextInputAction.go,
                onSubmitted: submitted.add,
              ),
            ),
            Positioned(
              left: 50,
              top: 200,
              width: 100,
              height: 100,
              child: BbParts(
                parts: const [
                  BbPart(
                    identifier: 'shape',
                    label: 'Shape',
                    rect: Rect.fromLTWH(0, 0, 100, 100),
                    tapPoint: Offset(10, 20),
                  ),
                ],
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => downs.add(e.position),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.runAsync(() async {
      await _json(agent, 'submit');
      await _json(agent, 'tap', {'target': '#shape'});
    });
    expect(submitted, ['hi']);
    expect(downs, [const Offset(60, 220)]);
    // The VM service URI goes into the info file (null where unavailable).
    expect(agent.vmService, anyOf(isNull, startsWith('http')));
  });
}

class _Kit extends StatefulWidget {
  const _Kit();
  @override
  State<_Kit> createState() => _KitState();
}

class _AddIntent extends Intent {
  const _AddIntent();
}

class _KitState extends State<_Kit> {
  int count = 0;
  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: AppColors.light.desk,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (context, a, b) => builder(context),
    ),
    builder: (context, child) => AppTheme.profile(
      profile: ThemeProfile.standard,
      dark: false,
      density: Density.pointer,
      child: Actions(
        actions: {
          _AddIntent: CallbackAction<_AddIntent>(
            onInvoke: (_) {
              setState(() => count++);
              return null;
            },
          ),
        },
        child: child!,
      ),
    ),
    home: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Added: $count'),
        const Button.primary(label: 'Add', intent: _AddIntent()),
        Button.primary(
          key: const ValueKey('save'),
          label: 'Save',
          intent: const _AddIntent(),
        ),
        SizedBox(
          width: 200,
          height: 100,
          child: BbParts(
            parts: [
              BbPart(
                identifier: 'handle-1',
                label: 'Handle one',
                value: '10,20',
                rect: const Rect.fromLTWH(10, 20, 30, 30),
              ),
            ],
            child: const SizedBox.expand(),
          ),
        ),
      ],
    ),
  );
}

void kitTests() {
  testWidgets('kit controls and BbParts carry stable identifiers', (
    tester,
  ) async {
    await tester.pumpWidget(const _Kit());
    await tester.pump();
    await tester.runAsync(() async {
      final tree = (await _json(agent, 'tree'))['text'] as String;
      // ValueKey<String> wins, else the Intent's type name.
      expect(tree, contains('button #_AddIntent "Add"'));
      expect(tree, contains('button #save "Save"'));
      expect(tree, contains('#handle-1 "Handle one" value="10,20"'));
      // Addressing by identifier acts on the control.
      await _json(agent, 'tap', {'target': '#_AddIntent'});
      final found = await _json(agent, 'find', {'text': '#handle-1'});
      expect((found['matches'] as List).single['label'], 'Handle one');
      final (code, png) = await _post(agent, 'shot', {'target': '#handle-1'});
      expect(code, 200);
      expect(png.take(4), [0x89, 0x50, 0x4E, 0x47]);
    });
    await tester.pump();
    expect(find.text('Added: 1'), findsOneWidget);
  });
}
