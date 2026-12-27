import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/graph.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';

const _wide = Widths.content + Space.xxxl, _narrow = Widths.picker;
const _height = Heights.list + Heights.preview;

const _open = 'Open', _close = 'Close', _lock = 'Lock', _unlock = 'Unlock';

/// Arrows with a delay are taken by themselves.
class _Event {
  const _Event(this.name) : after = null;
  const _Event.after(Duration this.after) : name = '';
  final String name;
  final Duration? after;
}

const _door = Graph(
  start: 'closed',
  nodes: [
    GraphNode(id: 'closed', name: 'Closed'),
    GraphNode(id: 'open', name: 'Open'),
    GraphNode(id: 'locked', name: 'Locked'),
  ],
  links: [
    GraphLink(id: 'a', from: 'closed', to: 'open', data: _Event(_open)),
    GraphLink(id: 'b', from: 'closed', to: 'locked', data: _Event(_lock)),
    GraphLink(id: 'c', from: 'open', to: 'closed', data: _Event(_close)),
    GraphLink(
      id: 'd',
      from: 'open',
      to: 'closed',
      data: _Event.after(Duration(seconds: 5)),
    ),
    GraphLink(id: 'e', from: 'locked', to: 'closed', data: _Event(_unlock)),
  ],
);

String _says(GraphLink link) => switch (link.data) {
  _Event(:final after?) => 'After ${after.inSeconds} s',
  _Event(:final name) => name,
  _ => _open,
};

final _look = GraphLook(
  words: const GraphWords(node: 'State', nodes: 'States'),
  linkLabel: (_, link) => _says(link),
  linkIcon: (_, link) =>
      (link.data as _Event?)?.after == null ? null : Ico.clock,
  newLink: (_, _, _) => const _Event(_open),
);

class _DoorRules extends GraphRules {
  const _DoorRules();

  @override
  List<GraphEvent> events(Graph graph) => const [
    GraphEvent(_open, _open),
    GraphEvent(_close, _close),
    GraphEvent(_lock, _lock),
    GraphEvent(_unlock, _unlock),
  ];

  @override
  GraphStep happen(Graph graph, String at, GraphEvent event) {
    for (final link in graph.from(at)) {
      if ((link.data as _Event?)?.name == event.id) return GraphStep(link.id);
    }
    return const GraphStep.none();
  }

  @override
  GraphTimer? timer(Graph graph, String at) {
    for (final link in graph.from(at)) {
      if (link.data case _Event(:final after?)) {
        return GraphTimer(link.id, after);
      }
    }
    return null;
  }
}

class _GraphDemo extends StatefulWidget {
  const _GraphDemo({required this.width, this.selected});

  final double width;
  final String? selected;

  @override
  State<_GraphDemo> createState() => _GraphDemoState();
}

class _GraphDemoState extends State<_GraphDemo> {
  late final _controller = GraphController(_door)
    ..select(node: widget.selected);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
    width: widget.width,
    height: _height,
    child: GraphEditor(
      controller: _controller,
      look: _look,
      rules: const _DoorRules(),
    ),
  );
}

final graphSection = CatalogSection('graph', 'Graph editor', [
  CatalogEntry(
    'GraphEditor',
    (context, _) => const Examples([
      Example('Wide', _GraphDemo(width: _wide)),
      Example('Narrow', _GraphDemo(width: _narrow)),
      Example('Selected', _GraphDemo(width: _wide, selected: 'open')),
    ]),
    summary:
        'Edits boxes with arrows between them by mouse, touch and keyboard, '
        'with undo and a way to try them (`package:bb_ui/graph.dart`).',
  ),
]);
