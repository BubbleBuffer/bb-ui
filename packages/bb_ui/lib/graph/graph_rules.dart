// Trying a graph out: the app says what can happen and which arrow it takes.

import '../icons/icons.dart';
import 'graph_model.dart';

/// Something that can happen while the graph is tried out.
class GraphEvent {
  const GraphEvent(this.id, this.label, {this.icon, this.on});
  final String id, label;
  final Ico? icon;

  /// For something that lasts, such as "Dark outside": whether it is so now. Null
  /// for something that just happens.
  final bool? on;
}

/// What came of an event: the arrow that is taken, or none.
class GraphStep {
  const GraphStep(this.link, {this.held = const []});

  /// Nothing happens. [held] are arrows that would have been taken if their
  /// condition were met.
  const GraphStep.none({this.held = const []}) : link = null;

  final String? link;
  final List<String> held;
}

/// An arrow that is taken by itself after a while.
class GraphTimer {
  const GraphTimer(this.link, this.after);
  final String link;
  final Duration after;
}

/// How the app's graph runs. The editor keeps where it is and lights up the
/// way; these say what an event does there.
///
/// One object lives as long as the graph is tried, so it can hold values the
/// graph changes on its way.
abstract class GraphRules {
  const GraphRules();

  /// Starts over.
  void restart(Graph graph) {}

  /// What can happen, in the order to show it.
  List<GraphEvent> events(Graph graph);

  /// Something happens in the box [at].
  GraphStep happen(Graph graph, String at, GraphEvent event);

  /// The arrow that leaves [at] by itself, counted from when it was entered.
  GraphTimer? timer(Graph graph, String at) => null;

  /// [link] was taken.
  void took(Graph graph, GraphLink link) {}
}
