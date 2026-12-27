// The graph being edited: every change, undo and redo, and what is selected.

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import 'graph_model.dart';

const _defaultHistory = 200;

/// Holds a [Graph], changes it and takes changes back.
///
/// ```dart
/// final controller = GraphController(graph)..addListener(save);
/// controller.updateLink(id, (link) => link.copyWith(data: () => event));
/// ```
///
/// Changes with the same [gesture] in a row are one step for [undo]: a drag, or
/// typing in one field.
class GraphController extends ChangeNotifier {
  GraphController(Graph graph, {this.history = _defaultHistory})
    : _graph = graph;

  /// The most steps that can be taken back.
  final int history;

  Graph _graph;
  final _past = <Graph>[], _future = <Graph>[];
  String? _gesture;
  String? _node, _link;

  Graph get graph => _graph;
  bool get canUndo => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;

  /// The selected box or arrow; at most one of the two is set.
  String? get selectedNode => _node;
  String? get selectedLink => _link;

  /// Opens another graph, with nothing to undo.
  void open(Graph graph) {
    _graph = graph;
    _past.clear();
    _future.clear();
    _gesture = _node = _link = null;
    notifyListeners();
  }

  void select({String? node, String? link}) {
    assert(node == null || link == null);
    if (node == _node && link == _link) return;
    _node = node;
    _link = link;
    _gesture = null;
    notifyListeners();
  }

  /// Puts [next] in place of the graph, as one step to undo.
  void edit(Graph next, {String? gesture}) {
    if (gesture == null || gesture != _gesture) {
      _past.add(_graph);
      if (_past.length > history) _past.removeAt(0);
    }
    _gesture = gesture;
    _future.clear();
    _show(next);
  }

  /// The next change is a step of its own.
  void endGesture() => _gesture = null;

  /// Takes the current gesture back as if it never was.
  void cancelGesture(String gesture) {
    if (_gesture != gesture || _past.isEmpty) return;
    _gesture = null;
    _show(_past.removeLast());
  }

  void undo() => _step(_past, _future);
  void redo() => _step(_future, _past);

  void _step(List<Graph> from, List<Graph> to) {
    if (from.isEmpty) return;
    to.add(_graph);
    _gesture = null;
    _show(from.removeLast());
  }

  void _show(Graph next) {
    _graph = next;
    if (next.node(_node) == null) _node = null;
    if (next.link(_link) == null) _link = null;
    notifyListeners();
  }

  /// Puts boxes where nobody has placed them yet. Not a step to undo.
  void place(Map<String, Offset> positions) {
    if (positions.isEmpty) return;
    Graph placed(Graph graph) => graph.copyWith(
      nodes: [
        for (final n in graph.nodes)
          n.position == null ? n.copyWith(position: positions[n.id]) : n,
      ],
    );
    _graph = placed(_graph);
    for (final steps in [_past, _future]) {
      for (var i = 0; i < steps.length; i++) {
        steps[i] = placed(steps[i]);
      }
    }
    notifyListeners();
  }

  String _free(String letter, Iterable<String> taken) {
    final ids = taken.toSet();
    var n = 1;
    while (ids.contains('$letter$n')) {
      n++;
    }
    return '$letter$n';
  }

  /// Adds a box and selects it. With [from] an arrow leads to it, which holds
  /// [linkData]. The first box is the start.
  String addNode({
    required String name,
    Offset? position,
    Object? data,
    String? from,
    Object? linkData,
  }) {
    final id = _free('n', _graph.nodes.map((n) => n.id));
    final node = GraphNode(id: id, name: name, position: position, data: data);
    final next = _graph.copyWith(
      nodes: [..._graph.nodes, node],
      start: () => _graph.start ?? id,
      links: [
        ..._graph.links,
        if (from != null)
          GraphLink(
            id: _free('l', _graph.links.map((l) => l.id)),
            from: from,
            to: id,
            data: linkData,
          ),
      ],
    );
    edit(next);
    select(node: id);
    return id;
  }

  void updateNode(
    String id,
    GraphNode Function(GraphNode node) change, {
    String? gesture,
  }) {
    final node = _graph.node(id);
    if (node != null) edit(_graph.withNode(change(node)), gesture: gesture);
  }

  void setStart(String id) {
    if (id != _graph.start) edit(_graph.copyWith(start: () => id));
  }

  /// Removes a box and the arrows at it. When it was the start, the first box
  /// left is.
  void removeNode(String id) {
    final nodes = [
      for (final n in _graph.nodes)
        if (n.id != id) n,
    ];
    if (nodes.length == _graph.nodes.length) return;
    edit(
      _graph.copyWith(
        nodes: nodes,
        links: [
          for (final l in _graph.links)
            if (l.from != id && l.to != id) l,
        ],
        start: () => _graph.start == id ? nodes.firstOrNull?.id : _graph.start,
      ),
    );
  }

  /// Adds an arrow, after the others that leave [from], and selects it.
  String addLink(String from, String to, {Object? data}) {
    final id = _free('l', _graph.links.map((l) => l.id));
    final link = GraphLink(id: id, from: from, to: to, data: data);
    edit(_graph.copyWith(links: [..._graph.links, link]));
    select(link: id);
    return id;
  }

  void updateLink(
    String id,
    GraphLink Function(GraphLink link) change, {
    String? gesture,
  }) {
    final link = _graph.link(id);
    if (link != null) edit(_graph.withLink(change(link)), gesture: gesture);
  }

  /// Moves an arrow [by] places among those that leave the same box.
  void moveLink(String id, int by) {
    final link = _graph.link(id);
    if (link == null) return;
    final own = _graph.from(link.from);
    final to = own.indexWhere((l) => l.id == id) + by;
    if (to < 0 || to >= own.length) return;
    own
      ..removeWhere((l) => l.id == id)
      ..insert(to, link);
    final next = own.iterator;
    edit(
      _graph.copyWith(
        links: [
          for (final l in _graph.links)
            l.from == link.from ? (next..moveNext()).current : l,
        ],
      ),
    );
  }

  void removeLink(String id) {
    if (_graph.link(id) == null) return;
    edit(
      _graph.copyWith(
        links: [
          for (final l in _graph.links)
            if (l.id != id) l,
        ],
      ),
    );
  }
}
