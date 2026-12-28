/// An editor for a graph: named boxes with arrows between them, such as the
/// states of a state machine. `bb_ui.dart` does not export it, so only an app
/// that imports it carries it.
///
/// The kit knows boxes, arrows, their order and a start. What an arrow means
/// is the app's: it stays in [GraphNode.data] and [GraphLink.data], is shown
/// through a [GraphLook] and is tried out through [GraphRules].
library;

export 'graph/graph_arrange.dart' show arrangeGraph;
export 'graph/graph_controller.dart';
export 'graph/graph_editor.dart' show GraphEditor;
export 'graph/graph_look.dart';
export 'graph/graph_model.dart';
export 'graph/graph_rules.dart';
