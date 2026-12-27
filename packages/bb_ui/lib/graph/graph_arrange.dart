// Where the boxes go when nobody has placed them, and how the arrows run
// between them. Plain geometry, in the map's own units.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Axis;

import 'graph_model.dart';

// Room between the boxes: along the way the arrows run, where their words stand,
// and across it.
const _alongRow = 216.0, _alongColumn = 132.0;
const _acrossRow = 68.0, _acrossColumn = 28.0;

/// More room between the steps for each arrow a step has above this many.
const _calm = 3, _busyRoom = 14.0, _mostRoom = 120.0;

/// The most rounds that bring boxes in line with those before them.
const _rounds = 4;

/// Places every box of [graph] in steps from the start, so the arrows mostly
/// run one way: to the right, or down for a narrow view. [across] is the most
/// boxes side by side in one step.
Map<String, Offset> arrangeGraph(
  Graph graph, {
  required Size nodeSize,
  Axis axis = Axis.horizontal,
  int across = 4,
}) {
  final steps = <List<String>>[];
  final seen = <String>{};
  for (final root in [?graph.start, for (final n in graph.nodes) n.id]) {
    if (!seen.add(root)) continue;
    var wave = [root];
    // What the start does not lead to stands after everything else.
    while (wave.isNotEmpty) {
      steps.add(wave);
      wave = [
        for (final id in wave)
          for (final link in graph.from(id))
            if (graph.node(link.to) != null && seen.add(link.to)) link.to,
      ];
    }
  }
  final places = <String, double>{};
  for (final step in steps) {
    for (final (i, id) in step.indexed) {
      places[id] = i - (step.length - 1) / 2;
    }
  }
  for (var round = 0; round < _rounds; round++) {
    for (final step in steps) {
      double pull(String id) {
        final near = [
          for (final l in graph.links)
            if (l.from == id && l.to != id)
              places[l.to]
            else if (l.to == id && l.from != id)
              places[l.from],
        ].nonNulls;
        return near.isEmpty ? 0 : near.reduce((a, b) => a + b) / near.length;
      }

      final pulls = {for (final id in step) id: pull(id)};
      final order = [...step.indexed]
        ..sort((a, b) {
          final by = pulls[a.$2]!.compareTo(pulls[b.$2]!);
          return by != 0 ? by : a.$1.compareTo(b.$1);
        });
      for (final (i, (_, id)) in order.indexed) {
        places[id] = i - (step.length - 1) / 2;
      }
    }
  }
  final row = axis == Axis.horizontal;
  final parts = steps.fold(0, (n, s) => n + (s.length / across).ceil());
  final busy = graph.links.length / math.max(parts, 1) - _calm;
  final room = (busy * _busyRoom).clamp(0.0, _mostRoom);
  final along =
      room +
      (row ? nodeSize.width + _alongRow : nodeSize.height + _alongColumn);
  final side = row
      ? nodeSize.height + _acrossRow
      : nodeSize.width + _acrossColumn;
  final out = <String, Offset>{};
  var at = 0.0;
  for (final step in steps) {
    final ids = [...step]..sort((a, b) => places[a]!.compareTo(places[b]!));
    for (var i = 0; i < ids.length; i += across) {
      final part = ids.sublist(i, math.min(i + across, ids.length));
      for (final (j, id) in part.indexed) {
        final off = (j - (part.length - 1) / 2) * side;
        out[id] = row ? Offset(at, off) : Offset(off, at);
      }
      at += along;
    }
  }
  return out;
}

/// All arrows from one box to another: one line, with the words of each on it.
class GraphRoute {
  GraphRoute({
    required this.from,
    required this.to,
    required this.links,
    required this.path,
    required this.tip,
    required this.direction,
    required this.labels,
  });

  final String from, to;
  final List<String> links;
  final Path path;

  /// Where the arrow's head is, and which way it points.
  final Offset tip;
  final double direction;

  /// Where the words of each of [links] stand.
  final List<Rect> labels;

  late final PathMetric metric = path.computeMetrics().first;
}

const _labelGap = 4.0, _clear = 10.0;
const _samples = 20;
const _bends = [0.0, 40.0, -40.0, 80.0, -80.0, 130.0, -130.0, 190.0, -190.0];
const _along = [.5, .38, .62, .26, .74];

// What a line costs that is bent, has its words off the middle, or meets
// something.
const _bendCost = .5, _offCost = 60.0, _nodeCost = 900.0, _labelCost = 500.0;
const _throughCost = 90.0;

/// Finds a way for every arrow that keeps its words clear of the boxes and of
/// each other. [boxes] are the boxes by id, [labelSize] the size of an arrow's
/// words.
List<GraphRoute> routeGraph(
  Graph graph,
  Map<String, Rect> boxes,
  Size Function(GraphLink link) labelSize,
) {
  final bundles = <(String, String), List<GraphLink>>{};
  for (final link in graph.links) {
    if (boxes.containsKey(link.from) && boxes.containsKey(link.to)) {
      (bundles[(link.from, link.to)] ??= []).add(link);
    }
  }
  final taken = <Rect>[];
  final out = <GraphRoute>[];
  for (final MapEntry(key: (from, to), value: links) in bundles.entries) {
    final sizes = [for (final link in links) labelSize(link)];
    final block = Size(
      sizes.map((s) => s.width).reduce(math.max),
      sizes.fold(-_labelGap, (sum, s) => sum + s.height + _labelGap),
    );
    final (curve, middle) = from == to
        ? _loop(from, boxes, block, taken)
        : _between(
            from,
            to,
            boxes,
            block,
            taken,
            pair: bundles.containsKey((to, from)),
          );
    final labels = <Rect>[];
    var top = middle.dy - block.height / 2;
    for (final size in sizes) {
      labels.add(
        Rect.fromLTWH(middle.dx - size.width / 2, top, size.width, size.height),
      );
      top += size.height + _labelGap;
    }
    taken.addAll(labels);
    out.add(
      GraphRoute(
        from: from,
        to: to,
        links: [for (final link in links) link.id],
        path: curve.path,
        tip: curve.last,
        direction: curve.direction,
        labels: labels,
      ),
    );
  }
  return out;
}

double _overlap(Rect a, Rect b) {
  final both = a.intersect(b);
  if (both.width <= 0 || both.height <= 0) return 0;
  final least = math.min(a.width * a.height, b.width * b.height);
  return .2 + .8 * both.width * both.height / least;
}

(_Curve, Offset) _between(
  String from,
  String to,
  Map<String, Rect> boxes,
  Size block,
  List<Rect> taken, {
  required bool pair,
}) {
  final a = boxes[from]!, b = boxes[to]!;
  final way = b.center - a.center;
  final length = math.max(way.distance, 1.0);
  final side = Offset(-way.dy, way.dx) / length;
  // Room beside the straight line for half of the words, so those of the two
  // directions stand next to each other.
  final room =
      side.dx.abs() * block.width / 2 +
      side.dy.abs() * block.height / 2 +
      _labelGap;
  final shift = pair ? room * 2 : 0.0;
  _Curve? best;
  var bestAt = Offset.zero, bestCost = double.infinity;
  for (final bend in _bends) {
    final bow = shift + bend;
    final curve = _Curve(
      a.center,
      (a.center + b.center) / 2 + side * bow,
      b.center,
    ).between(a.inflate(_labelGap / 2), b.inflate(_labelGap));
    var cost = bend.abs() * _bendCost;
    for (final MapEntry(:key, value: box) in boxes.entries) {
      if (key == from || key == to) continue;
      final near = box.inflate(_clear);
      for (var i = 0; i <= _samples; i++) {
        if (near.contains(curve.at(i / _samples))) cost += _throughCost;
      }
    }
    if (cost >= bestCost) continue;
    for (final t in _along) {
      final middle = curve.at(t);
      final words = Rect.fromCenter(
        center: middle,
        width: block.width,
        height: block.height,
      );
      var total = cost + (t - .5).abs() * _offCost;
      for (final box in boxes.values) {
        total += _overlap(words, box) * _nodeCost;
      }
      for (final other in taken) {
        total += _overlap(words, other) * _labelCost;
      }
      if (total < bestCost) {
        bestCost = total;
        best = curve;
        bestAt = middle;
      }
    }
  }
  return (best!, bestAt);
}

const _loopRise = 34.0, _loopFoot = .22;

/// An arrow back to its own box: over it, or under it when that is freer.
(_Curve, Offset) _loop(
  String id,
  Map<String, Rect> boxes,
  Size block,
  List<Rect> taken,
) {
  final box = boxes[id]!;
  final foot = box.width * _loopFoot;
  _Curve? best;
  var bestAt = Offset.zero, bestCost = double.infinity;
  for (final up in [true, false]) {
    final edge = up ? box.top - _labelGap / 2 : box.bottom + _labelGap / 2;
    final sign = up ? -1.0 : 1.0;
    final rise = _loopRise + block.height / 2;
    final curve = _Curve.loop(
      Offset(box.center.dx - foot, edge),
      Offset(box.center.dx + foot, edge),
      sign * rise * _cubicReach,
    );
    final middle = curve.at(.5);
    final words = Rect.fromCenter(
      center: middle,
      width: block.width,
      height: block.height,
    );
    var cost = up ? 0.0 : 1.0;
    for (final other in boxes.values) {
      cost += _overlap(words, other) * _nodeCost;
    }
    for (final other in taken) {
      cost += _overlap(words, other) * _labelCost;
    }
    if (cost < bestCost) {
      bestCost = cost;
      best = curve;
      bestAt = middle;
    }
  }
  return (best!, bestAt);
}

/// A cubic whose two handles stand [_cubicReach] times as far out passes
/// through its height in the middle.
const _cubicReach = 4 / 3;

/// A cubic from [p0] to [p3].
class _Curve {
  const _Curve.cubic(this.p0, this.p1, this.p2, this.p3);

  /// Through a bow with one handle.
  factory _Curve(Offset from, Offset handle, Offset to) => _Curve.cubic(
    from,
    from + (handle - from) * (2 / 3),
    to + (handle - to) * (2 / 3),
    to,
  );

  factory _Curve.loop(Offset from, Offset to, double reach) => _Curve.cubic(
    from,
    from.translate(from.dx - to.dx, reach),
    to.translate(to.dx - from.dx, reach),
    to,
  );

  final Offset p0, p1, p2, p3;

  Offset get last => p3;
  double get direction => (p3 - p2).direction;

  Path get path => Path()
    ..moveTo(p0.dx, p0.dy)
    ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);

  Offset at(double t) {
    final u = 1 - t;
    return p0 * (u * u * u) +
        p1 * (3 * u * u * t) +
        p2 * (3 * u * t * t) +
        p3 * (t * t * t);
  }

  /// The part of it outside [a] at the beginning and [b] at the end.
  _Curve between(Rect a, Rect b) {
    double edge(Rect box, double inside, double outside) {
      for (var i = 0; i < _samples; i++) {
        final mid = (inside + outside) / 2;
        if (box.contains(at(mid))) {
          inside = mid;
        } else {
          outside = mid;
        }
      }
      return outside;
    }

    final middle = at(.5);
    // Boxes on top of each other leave nothing in between.
    if (a.contains(middle) || b.contains(middle)) return this;
    return _part(edge(a, 0, .5), edge(b, 1, .5));
  }

  _Curve _part(double from, double to) {
    final end = _split(to).$1;
    return end._split(from / to).$2;
  }

  (_Curve, _Curve) _split(double t) {
    Offset mix(Offset a, Offset b) => a + (b - a) * t;
    final a = mix(p0, p1), b = mix(p1, p2), c = mix(p2, p3);
    final d = mix(a, b), e = mix(b, c);
    final f = mix(d, e);
    return (_Curve.cubic(p0, a, d, f), _Curve.cubic(f, e, c, p3));
  }
}
