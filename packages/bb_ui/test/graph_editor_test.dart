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
    tester.testTextInput.enterText('Bright');
    await tester.pumpAndSettle();
    expect(controller.graph.node('on')!.name, 'Bright');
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
