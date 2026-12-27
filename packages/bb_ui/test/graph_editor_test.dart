import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/graph.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A lamp: a tap turns it on, a tap or a while turns it off.
const _lamp = Graph(
  start: 'off',
  nodes: [
    GraphNode(id: 'off', name: 'Off', position: Offset.zero, data: 'dark'),
    GraphNode(id: 'on', name: 'On', position: Offset(320, 0)),
  ],
  links: [
    GraphLink(id: 'up', from: 'off', to: 'on', data: 'Tap'),
    GraphLink(id: 'down', from: 'on', to: 'off', data: 'Tap'),
    GraphLink(id: 'late', from: 'on', to: 'off', data: 'Later'),
  ],
);

class _Rules extends GraphRules {
  @override
  List<GraphEvent> events(Graph graph) => const [
    GraphEvent('Tap', 'Tap'),
    GraphEvent('Shake', 'Shake'),
  ];

  @override
  GraphStep happen(Graph graph, String at, GraphEvent event) {
    for (final link in graph.from(at)) {
      if (link.data == event.id) return GraphStep(link.id);
    }
    return const GraphStep.none();
  }

  @override
  GraphTimer? timer(Graph graph, String at) =>
      at == 'on' ? const GraphTimer('late', Duration(seconds: 3)) : null;
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<GraphController> _open(
  WidgetTester tester, {
  Size size = const Size(1200, 800),
  Graph graph = _lamp,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = GraphController(graph);
  addTearDown(controller.dispose);
  final rules = _Rules();
  await tester.pumpWidget(
    WidgetsApp(
      color: AppColors.light.desk,
      builder: (context, child) => AppTheme.profile(
        profile: ThemeProfile.standard,
        dark: false,
        density: size.width < 600 ? Density.touch : Density.pointer,
        child: child!,
      ),
      home: GraphEditor(
        controller: controller,
        look: GraphLook(
          linkLabel: (_, link) => '${link.data ?? 'Nothing yet'}',
          nameProblem: (graph, node, name) =>
              graph.nodes.any((n) => n.id != node.id && n.name == name)
              ? 'Already there'
              : null,
        ),
        rules: rules,
      ),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

/// The first tap waits for a second one nowhere, but two taps in one place are
/// a double tap.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a box moves by mouse as one step, and undo takes it back', (
    tester,
  ) async {
    final controller = await _open(tester);
    await tester.drag(
      _key('graph-node-off'),
      const Offset(0, 120),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.graph.node('off')!.position!.dy, closeTo(120, 8));
    expect(controller.graph.node('off')!.data, 'dark');
    await tester.tap(_key('graph-undo'));
    await tester.pumpAndSettle();
    expect(controller.graph.node('off')!.position, Offset.zero);
    expect(controller.canUndo, isFalse);
  });

  testWidgets('an arrow is pulled from a box to another and to empty space', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _tap(tester, _key('graph-node-off'));
    final handle = tester.getRect(_key('graph-node-off')).centerRight;
    await tester.dragFrom(
      handle,
      tester.getCenter(_key('graph-node-on')) - handle,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final added = controller.graph.links.last;
    expect((added.from, added.to), ('off', 'on'));
    expect(controller.selectedLink, added.id);

    controller.select(node: 'off');
    await tester.pumpAndSettle();
    await tester.dragFrom(
      tester.getRect(_key('graph-node-off')).centerRight,
      const Offset(60, 220),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.graph.nodes, hasLength(3));
    expect(controller.graph.links.last.to, controller.graph.nodes.last.id);
    // One step: the box and its arrow.
    controller.undo();
    expect(controller.graph.nodes, hasLength(2));
    expect(controller.graph.links, hasLength(4));
  });

  testWidgets('on a phone taps connect, and a finger moves the map', (
    tester,
  ) async {
    final controller = await _open(tester, size: const Size(390, 780));
    final before = tester.getCenter(_key('graph-node-off'));
    await tester.drag(_key('graph-node-off'), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(controller.graph.node('off')!.position, Offset.zero);
    expect(tester.getCenter(_key('graph-node-off')), isNot(before));

    await _tap(tester, _key('graph-node-off'));
    await tester.ensureVisible(_key('graph-add-link'));
    await _tap(tester, _key('graph-add-link'));
    await tester.ensureVisible(_key('graph-to-on'));
    await _tap(tester, _key('graph-to-on'));
    final added = controller.graph.links.last;
    expect((added.from, added.to), ('off', 'on'));
    expect(controller.graph.links, hasLength(4));

    // The knob is a part of its own, so a tap that arrives through semantics
    // (always so on the web) does not land on the box under it.
    controller.select(node: 'off');
    await tester.pumpAndSettle();
    tester.semantics.tap(find.semantics.byLabel('Add arrow from Off'));
    await tester.pumpAndSettle();
    expect(_key('graph-connect-cancel'), findsOneWidget);
  });

  test('what the app keeps comes back untouched from every change', () {
    final kept = {'unknown': 1};
    final controller = GraphController(
      Graph(
        start: 'a',
        data: kept,
        nodes: [
          GraphNode(id: 'a', name: 'A', data: kept),
          GraphNode(id: 'b', name: 'B', data: kept),
        ],
        links: [
          GraphLink(id: '1', from: 'a', to: 'b', data: kept),
          GraphLink(id: '2', from: 'b', to: 'a', data: kept),
          GraphLink(id: '3', from: 'a', to: 'a', data: kept),
        ],
      ),
    );
    addTearDown(controller.dispose);
    final whole = controller.graph;
    void check() {
      final graph = controller.graph;
      expect(graph.data, same(kept));
      for (final node in graph.nodes.where((n) => whole.node(n.id) != null)) {
        expect(node.data, same(kept));
      }
      for (final link in graph.links.where((l) => whole.link(l.id) != null)) {
        expect(link.data, same(kept));
      }
    }

    controller
      ..updateNode('a', (n) => n.copyWith(name: 'C', position: Offset.zero))
      ..updateLink('1', (l) => l.copyWith(from: 'b', to: 'b'))
      ..moveLink('3', 1)
      ..setStart('b')
      ..addNode(name: 'D', from: 'a')
      ..addLink('a', 'b')
      ..place({'b': Offset.zero});
    check();
    expect(
      [for (final l in controller.graph.links.take(3)) l.id],
      ['1', '2', '3'],
    );
    controller.removeNode('b');
    check();
    expect([for (final l in controller.graph.links) l.id], ['3', 'l1']);
    while (controller.canUndo) {
      controller.undo();
    }
    check();
    expect(controller.graph.links, hasLength(3));
    expect(controller.graph.node('a')!.name, 'A');
    expect(controller.graph.start, 'a');
  });

  testWidgets('words on arrows never cover each other, and only those of the '
      'selection stay', (tester) async {
    const names = ['a', 'b', 'c', 'd', 'e', 'f'];
    final controller = await _open(
      tester,
      size: const Size(390, 780),
      graph: Graph(
        start: 'a',
        nodes: [for (final n in names) GraphNode(id: n, name: n)],
        links: [
          for (final (i, from) in names.indexed)
            for (final (j, to) in names.indexed)
              if (i != j && (i + j).isOdd)
                GraphLink(id: '$from$to', from: from, to: to, data: 'A signal'),
        ],
      ),
    );
    List<Rect> words() => [
      for (final link in controller.graph.links)
        if (_key('graph-link-${link.id}').evaluate().isNotEmpty)
          tester.getRect(_key('graph-link-${link.id}')),
    ];
    final all = words();
    expect(all, hasLength(controller.graph.links.length));
    for (final (i, a) in all.indexed) {
      expect(all.skip(i + 1).where(a.overlaps), isEmpty);
    }
    controller.select(node: 'b');
    await tester.pumpAndSettle();
    expect(words(), hasLength(6));
  });

  testWidgets('the keyboard goes from box to box, connects, names, removes', (
    tester,
  ) async {
    final controller = await _open(tester);
    await _tap(tester, _key('graph-node-off'));
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.arrowRight);
    expect(controller.selectedNode, 'on');
    await press(LogicalKeyboardKey.keyC);
    await press(LogicalKeyboardKey.arrowLeft);
    await press(LogicalKeyboardKey.enter);
    expect(controller.graph.links.last.to, 'off');
    await press(LogicalKeyboardKey.delete);
    expect(controller.graph.links, hasLength(3));

    controller.select(node: 'on');
    await press(LogicalKeyboardKey.enter);
    tester.testTextInput.enterText('Off');
    await tester.pumpAndSettle();
    expect(find.text('Already there'), findsOneWidget);
    expect(controller.graph.node('on')!.name, 'On');
    for (final typed in ['B', 'Br', 'Bri', 'Bright']) {
      tester.testTextInput.enterText(typed);
      await tester.pumpAndSettle();
    }
    expect(controller.graph.node('on')!.name, 'Bright');
    // All the typing is one step.
    controller.undo();
    expect(controller.graph.node('on')!.name, 'On');
  });

  testWidgets('trying an event lights the arrow it takes, and time goes on', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    bool lit(String id) => tester
        .getSemantics(_key(id))
        .flagsCollection
        .isSelected
        .toBoolOrNull()!;
    await tester.tap(_key('graph-mode-try'));
    await tester.pumpAndSettle();
    expect(lit('graph-node-off'), isTrue);
    await tester.tap(_key('graph-event-Shake'));
    await tester.pumpAndSettle();
    expect(find.text('Shake: nothing happens'), findsOneWidget);
    await tester.tap(_key('graph-event-Tap'));
    await tester.pump(const Duration(seconds: 1));
    expect(lit('graph-link-up'), isTrue);
    expect(lit('graph-node-on'), isTrue);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(lit('graph-link-late'), isTrue);
    expect(lit('graph-node-off'), isTrue);
    semantics.dispose();
  });

  testWidgets('a graph without places is laid out, and that is no step', (
    tester,
  ) async {
    final controller = await _open(
      tester,
      graph: Graph(
        start: 'a',
        nodes: [
          for (final id in ['a', 'b', 'c', 'd']) GraphNode(id: id, name: id),
        ],
        links: const [
          GraphLink(id: '1', from: 'a', to: 'b'),
          GraphLink(id: '2', from: 'a', to: 'c'),
          GraphLink(id: '3', from: 'c', to: 'd'),
          GraphLink(id: '4', from: 'd', to: 'd'),
        ],
      ),
    );
    expect(controller.canUndo, isFalse);
    final boxes = [
      for (final id in ['a', 'b', 'c', 'd'])
        tester.getRect(_key('graph-node-$id')),
    ];
    for (final (i, box) in boxes.indexed) {
      expect(boxes.skip(i + 1).any(box.overlaps), isFalse);
    }
  });
}
