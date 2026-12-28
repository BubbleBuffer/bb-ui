// What the editor is doing right now: connecting two boxes, or trying the
// graph out. Shared by the map and the panel.

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'graph_controller.dart';
import 'graph_look.dart';
import 'graph_model.dart';
import 'graph_rules.dart';

/// Steps the trail shows.
const _trail = 6;

/// One step of the way so far.
class GraphTrace {
  const GraphTrace(this.event, this.to);

  /// What happened, or the words for "nothing".
  final String event;

  /// The box it led to; null when nothing happened.
  final String? to;
}

class GraphSession extends ChangeNotifier {
  GraphSession(this.controller, this._look, this._rules) {
    controller.addListener(_changed);
  }

  final GraphController controller;

  GraphLook get look => _look;
  GraphLook _look;
  GraphRules? get rules => _rules;
  GraphRules? _rules;

  Graph get graph => controller.graph;

  void update(GraphLook look, GraphRules? rules) {
    _look = look;
    if (rules == _rules) return;
    _rules = rules;
    if (trying) rules == null ? edit() : tryOut();
  }

  void _changed() {
    if (graph.node(_from) == null) _from = _target = null;
    if (graph.node(_target) == null) _target = null;
    if (controller.selectedNode != null || controller.selectedLink != null) {
      _wholeShown = false;
    }
    notifyListeners();
  }

  // The panel --------------------------------------------------------------

  /// Whether a narrow view shows the settings of the graph as a whole.
  bool get wholeShown => _wholeShown;
  bool _wholeShown = false;

  void showWhole({required bool shown}) {
    controller.select();
    _wholeShown = shown;
    notifyListeners();
  }

  /// Counts the wishes to type a name, for the name field to take the focus.
  int get naming => _naming;
  int _naming = 0;

  /// The box whose name is to be typed, until a field has taken it.
  String? lastNamed;

  void editName(String node) {
    controller.select(node: node);
    lastNamed = node;
    _naming++;
    notifyListeners();
  }

  // Connecting -------------------------------------------------------------

  /// The box a new arrow leaves, while its other end is being chosen.
  String? get connecting => _from;
  String? _from;

  /// The box the keyboard is on while connecting.
  String? get target => _target;
  String? _target;

  bool get canAddNode => !trying && graph.nodes.length < look.mostNodes;
  bool get canAddLink => !trying && graph.links.length < look.mostLinks;

  void connectFrom(String node) {
    if (!canAddLink) return;
    _from = node;
    _target = null;
    notifyListeners();
  }

  void aim(String? node) {
    _target = node;
    notifyListeners();
  }

  void stopConnecting() {
    if (_from == null) return;
    _from = _target = null;
    notifyListeners();
  }

  void connectTo(String to) {
    final from = _from;
    _from = _target = null;
    if (from == null || !canAddLink) return notifyListeners();
    controller.addLink(from, to, data: look.newLink?.call(graph, from, to));
  }

  String _newName() {
    if (look.newName case final name?) return name(graph);
    final names = {for (final n in graph.nodes) n.name};
    var n = graph.nodes.length + 1;
    while (names.contains('${look.words.node} $n')) {
      n++;
    }
    return '${look.words.node} $n';
  }

  /// Adds a box in the middle of [position], and an arrow to it from the box
  /// that is being connected.
  void addNode(Offset position) {
    if (!canAddNode) return;
    final from = _from;
    _from = _target = null;
    lastNamed = controller.addNode(
      name: _newName(),
      position: position,
      data: look.newNode?.call(graph),
      from: from,
      linkData: from == null ? null : look.newLink?.call(graph, from, ''),
    );
    _naming++;
    notifyListeners();
  }

  // Trying -----------------------------------------------------------------

  bool get trying => _at != null;

  /// The box it is in while it is tried out.
  String? get at => _at;
  String? _at;

  /// The arrow that was just taken, and those whose condition held it back.
  String? get lit => _lit;
  String? _lit;
  List<String> get held => _held;
  List<String> _held = const [];

  /// Changes with every step, for what moves along the way.
  int get beat => _beat;
  int _beat = 0;

  List<GraphTrace> get trail => _path;
  List<GraphTrace> _path = const [];

  /// The arrow that is taken by itself, and when.
  GraphTimer? get timer => _wait;
  GraphTimer? _wait;
  Timer? _clock;

  /// Changes when the clock starts anew.
  int get waits => _waits;
  int _waits = 0;

  void tryOut() {
    final start = graph.start;
    final rules = _rules;
    if (start == null || rules == null) return;
    controller.select();
    _from = _target = null;
    _wholeShown = false;
    rules.restart(graph);
    _at = start;
    _lit = null;
    _held = const [];
    _path = const [];
    _beat++;
    _wait = null;
    _setClock();
    notifyListeners();
  }

  void edit() {
    _clock?.cancel();
    _at = _lit = _wait = null;
    _held = const [];
    _path = const [];
    notifyListeners();
  }

  void happen(GraphEvent event) {
    final at = _at;
    if (at == null) return;
    final step = _rules!.happen(graph, at, event);
    final link = graph.link(step.link);
    if (link != null) return _take(link, event.label);
    _lit = null;
    _held = step.held;
    _beat++;
    // A switch can change what the clock waits for.
    event.on == null
        ? _note(
            GraphTrace(
              '${event.label}: ${look.words.nothing.toLowerCase()}',
              null,
            ),
          )
        : _setClock();
    notifyListeners();
  }

  /// Takes the arrow the clock waits for, now.
  void skipWait() {
    final link = graph.link(_wait?.link);
    if (link != null) _take(link, look.linkLabel(graph, link));
  }

  void _take(GraphLink link, String what) {
    _rules!.took(graph, link);
    _at = link.to;
    _lit = link.id;
    _held = const [];
    _beat++;
    _note(GraphTrace(what, link.to));
    _wait = null;
    _setClock();
    notifyListeners();
  }

  void _note(GraphTrace trace) => _path = [trace, ..._path.take(_trail - 1)];

  void _setClock() {
    final next = _rules!.timer(graph, _at!);
    // What it already waits for goes on.
    if (next?.link == _wait?.link && next?.after == _wait?.after) return;
    _clock?.cancel();
    _wait = next;
    _waits++;
    if (_wait case final wait?) _clock = Timer(wait.after, skipWait);
  }

  @override
  void dispose() {
    _clock?.cancel();
    controller.removeListener(_changed);
    super.dispose();
  }
}
