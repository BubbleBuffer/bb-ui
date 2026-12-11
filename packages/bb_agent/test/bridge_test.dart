import 'dart:convert';
import 'dart:io';

import 'package:bb_agent/bb_agent.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _App extends StatefulWidget {
  const _App();
  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  int count = 0;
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
              child: const SizedBox(width: 120, height: 48, child: Text('Increment')),
            ),
          ),
        ),
        Positioned(left: 20, top: 120, child: Text('Count: $count')),
        Positioned(
          left: box.dx,
          top: box.dy,
          child: Semantics(
            label: 'Box',
            child: GestureDetector(
              onPanUpdate: (d) => setState(() => box += d.delta),
              child: const SizedBox(width: 60, height: 60, child: ColoredBox(color: Color(0xFF3366FF))),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<(int, List<int>)> _post(BbAgent a, String cmd, [Map<String, Object?> body = const {}]) async {
  final c = HttpClient();
  final req = await c.postUrl(Uri.parse('http://127.0.0.1:${a.port}/$cmd'));
  req.headers.set('x-bb-token', a.token);
  req.write(jsonEncode(body));
  final res = await req.close();
  final bytes = await res.fold<List<int>>([], (x, y) => x..addAll(y));
  c.close();
  return (res.statusCode, bytes);
}

Future<Map<String, dynamic>> _json(BbAgent a, String cmd, [Map<String, Object?> body = const {}]) async {
  final (code, bytes) = await _post(a, cmd, body);
  expect(code, 200, reason: utf8.decode(bytes));
  return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
}

void main() {
  late BbAgent agent;

  setUp(() async {
    HttpOverrides.global = null; // flutter_test stubs HttpClient with 400s
    agent = (await BbAgent.start(enabled: true, settle: Duration.zero))!;
  });
  tearDown(() => agent.close());

  testWidgets('read the tree, tap by label, see the change, get a PNG', (tester) async {
    await tester.pumpWidget(const _App());
    await tester.runAsync(() async {
      // No token: refused.
      final c = HttpClient();
      final r = await (await c.postUrl(Uri.parse('http://127.0.0.1:${agent.port}/tree'))).close();
      expect(r.statusCode, 401);
      c.close();

      var tree = (await _json(agent, 'tree'))['text'] as String;
      expect(tree, contains('button "Increment"'));
      expect(tree, contains('Count: 0'));
      // Bounds are logical pixels: the button sits at left 20, top 40.
      expect(tree, contains('@20,40 120x48'));

      await _json(agent, 'tap', {'target': 'Increment'});
    });
    await tester.pump();
    await tester.runAsync(() async {
      final tree = (await _json(agent, 'tree'))['text'] as String;
      expect(tree, contains('Count: 1'));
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
        'points': [[130, 330], [190, 360], [230, 400]],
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
}
