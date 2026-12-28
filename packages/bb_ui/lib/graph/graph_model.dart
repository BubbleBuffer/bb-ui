// A graph as plain values: boxes, arrows and a start. No widgets.

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// A box. [data] is the app's own: the editor carries it along and never looks
/// inside.
@immutable
class GraphNode {
  const GraphNode({
    required this.id,
    required this.name,
    this.position,
    this.data,
  });

  final String id;
  final String name;

  /// The middle of the box on the map; null while nobody has placed it.
  final Offset? position;
  final Object? data;

  GraphNode copyWith({
    String? name,
    Offset? position,
    Object? Function()? data,
  }) => GraphNode(
    id: id,
    name: name ?? this.name,
    position: position ?? this.position,
    data: data == null ? this.data : data(),
  );
}

/// An arrow [from] one box [to] another, or back to the same one. [data] is
/// the app's own.
@immutable
class GraphLink {
  const GraphLink({
    required this.id,
    required this.from,
    required this.to,
    this.data,
  });

  final String id;
  final String from, to;
  final Object? data;

  GraphLink copyWith({String? from, String? to, Object? Function()? data}) =>
      GraphLink(
        id: id,
        from: from ?? this.from,
        to: to ?? this.to,
        data: data == null ? this.data : data(),
      );
}

/// Boxes, arrows and where it starts. The order of [links] counts: of the
/// arrows that leave one box, the first that fits is taken.
@immutable
class Graph {
  const Graph({
    this.nodes = const [],
    this.links = const [],
    this.start,
    this.data,
  });

  final List<GraphNode> nodes;
  final List<GraphLink> links;

  /// The id of the box it starts in.
  final String? start;

  /// What the app keeps for the graph as a whole.
  final Object? data;

  GraphNode? node(String? id) => nodes.where((n) => n.id == id).firstOrNull;
  GraphLink? link(String? id) => links.where((l) => l.id == id).firstOrNull;

  /// The arrows that leave [id], in their order.
  List<GraphLink> from(String id) => [
    for (final link in links)
      if (link.from == id) link,
  ];

  /// The arrows that lead to [id] from another box.
  List<GraphLink> into(String id) => [
    for (final link in links)
      if (link.to == id && link.from != id) link,
  ];

  Graph copyWith({
    List<GraphNode>? nodes,
    List<GraphLink>? links,
    String? Function()? start,
    Object? Function()? data,
  }) => Graph(
    nodes: nodes ?? this.nodes,
    links: links ?? this.links,
    start: start == null ? this.start : start(),
    data: data == null ? this.data : data(),
  );

  /// This graph with [node] in place of the one with its id.
  Graph withNode(GraphNode node) =>
      copyWith(nodes: [for (final n in nodes) n.id == node.id ? node : n]);

  /// This graph with [link] in place of the one with its id.
  Graph withLink(GraphLink link) =>
      copyWith(links: [for (final l in links) l.id == link.id ? link : l]);
}
