// What the app says about its graph: words, pictures and its own settings.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../tokens.dart';
import 'graph_model.dart';

const _defaultNodeSize = Size(
  Widths.popover - Space.xxxl,
  Space.xxxl + Space.md,
);
const _defaultMost = 64;

/// A small fact on an arrow or a box: a delay, a condition.
@immutable
class GraphMark {
  const GraphMark(this.icon, this.text, {this.label});
  final Ico icon;
  final String text;

  /// Read in place of [text].
  final String? label;
}

/// The words the editor uses for boxes and arrows.
@immutable
class GraphWords {
  const GraphWords({
    this.node = 'Box',
    this.nodes = 'Boxes',
    this.link = 'Arrow',
    this.start = 'Start',
    this.leaves = 'Leads to',
    this.enters = 'Comes from',
    this.nothing = 'Nothing happens',
  });

  final String node, nodes, link;
  final String start, leaves, enters;

  /// When an event does nothing.
  final String nothing;
}

/// How the app's boxes and arrows look and what can be set on them.
///
/// The functions get the graph as it is now. The settings are drawn in the
/// panel under the editor's own; they change the graph through the controller.
@immutable
class GraphLook {
  const GraphLook({
    required this.linkLabel,
    this.linkMarks,
    this.linkIcon,
    this.nodePicture,
    this.nodeDetail,
    this.nodeSettings,
    this.linkSettings,
    this.graphSettings,
    this.nameProblem,
    this.linkProblem,
    this.newName,
    this.newNode,
    this.newLink,
    this.words = const GraphWords(),
    this.nodeSize = _defaultNodeSize,
    this.mostNodes = _defaultMost,
    this.mostLinks = _defaultMost,
  });

  /// What an arrow says: the event it waits for.
  final String Function(Graph graph, GraphLink link) linkLabel;
  final List<GraphMark> Function(Graph graph, GraphLink link)? linkMarks;
  final Ico? Function(Graph graph, GraphLink link)? linkIcon;

  /// A picture at the start of a box. It is given a square.
  final Widget? Function(BuildContext context, Graph graph, GraphNode node)?
  nodePicture;

  /// A second line in a box.
  final String? Function(Graph graph, GraphNode node)? nodeDetail;

  final Widget Function(BuildContext context, GraphNode node)? nodeSettings;
  final Widget Function(BuildContext context, GraphLink link)? linkSettings;

  /// Shown while nothing is selected.
  final Widget Function(BuildContext context)? graphSettings;

  /// Why a box cannot have this name; null when it can. A name that cannot be
  /// is not taken over.
  final String? Function(Graph graph, GraphNode node, String name)? nameProblem;

  /// What is missing on an arrow; null when it is complete.
  final String? Function(Graph graph, GraphLink link)? linkProblem;

  /// The name of a new box; the editor counts them otherwise.
  final String Function(Graph graph)? newName;

  /// What a new box or arrow holds.
  final Object? Function(Graph graph)? newNode;
  final Object? Function(Graph graph, String from, String to)? newLink;

  final GraphWords words;

  /// The size of a box at normal text size.
  final Size nodeSize;

  /// The most boxes and arrows the graph can have.
  final int mostNodes, mostLinks;
}
