// Where the boxes go when nobody has placed them, and how the arrows run
// between them. Plain geometry, in the map's own units.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Axis;

import '../tokens.dart';
import 'graph_model.dart';

// Room between the boxes: along the way the arrows run, where their words stand,
// and across it.
const _alongRow = 216.0, _alongColumn = 132.0;
const _acrossRow = 68.0, _acrossColumn = 28.0;

/// More room between the steps for each arrow a step has above this many.
const _calm = 3, _busyRoom = 14.0, _mostRoom = 120.0;

/// The most rounds that bring boxes in line with those before them.
const _rounds = 4;

/// How many boxes stand side by side when nobody says.
const _across = 4;

/// Places every box of [graph] in steps from the start, so the arrows mostly
/// run one way: to the right, or down for a narrow view. [across] is the most
/// boxes side by side in one step.
Map<String, Offset> arrangeGraph(
  Graph graph, {
  required Size nodeSize,
  Axis axis = Axis.horizontal,
  int across = _across,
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
    required this.way,
  });

  final String from, to;
  final List<String> links;
  final Path path;

  /// Where the arrow's head is, and which way it points.
  final Offset tip;
  final double direction;

  /// Points along [path], evenly spread.
  final List<Offset> way;

  late final PathMetric metric = path.computeMetrics().first;
}

/// Where the words of an arrow stand. [brief] when there is only room for an
/// icon.
class GraphLabel {
  const GraphLabel(this.rect, {this.brief = false});
  final Rect rect;
  final bool brief;
}

const _labelGap = Space.xxs, _clear = 10.0;
const _samples = 20;
const _bends = [0.0, 40.0, -40.0, 80.0, -80.0, 130.0, -130.0, 190.0, -190.0];

/// How far the two directions between the same boxes bow apart.
const _pairBow = 52.0;

/// How far apart arrows leave a side of a box, and what stays free of them at
/// its ends.
const _portGap = 20.0, _portMargin = 6.0;

// What a line costs that is bent, passes a box or leaves no room for words.
const _bendCost = .5, _throughCost = 90.0, _nodeCost = 900.0;
const _labelCost = 500.0;

/// Finds a way for every arrow round the other boxes. [boxes] are the boxes by
/// id, [labelSize] the size of an arrow's words.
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
  final ports = _ports(bundles.keys, boxes);
  final taken = <Rect>[];
  final out = <GraphRoute>[];
  for (final MapEntry(key: (from, to), value: links) in bundles.entries) {
    final block = _block([for (final link in links) labelSize(link)]);
    final (curve, words) = from == to
        ? _loop(from, boxes, block, taken)
        : _between(
            from,
            to,
            ports[(from, to)]!,
            boxes,
            block,
            taken,
            pair: bundles.containsKey((to, from)),
          );
    taken.add(words);
    out.add(
      GraphRoute(
        from: from,
        to: to,
        links: [for (final link in links) link.id],
        path: curve.path,
        tip: curve.last,
        direction: curve.direction,
        way: curve.way,
      ),
    );
  }
  return out;
}

/// The room words need that stand below each other.
Size _block(List<Size> sizes) => Size(
  sizes.map((s) => s.width).reduce(math.max),
  sizes.fold(-_labelGap, (sum, s) => sum + s.height + _labelGap),
);

/// The point on the edge of [box] on the way to [other], and the way out of it.
(Offset, Offset) _side(Rect box, Offset other) {
  final way = other - box.center;
  return way.dx.abs() * box.height > way.dy.abs() * box.width
      ? way.dx > 0
            ? (box.centerRight, const Offset(1, 0))
            : (box.centerLeft, const Offset(-1, 0))
      : way.dy > 0
      ? (box.bottomCenter, const Offset(0, 1))
      : (box.topCenter, const Offset(0, -1));
}

/// Where each arrow leaves and arrives. Those on one side of a box stand next
/// to each other, in the order of the boxes they lead to.
Map<(String, String), (Offset, Offset)> _ports(
  Iterable<(String, String)> arrows,
  Map<String, Rect> boxes,
) {
  final sides =
      <
        (String, Offset),
        List<(double, double, Offset, bool, (String, String))>
      >{};
  for (final arrow in arrows) {
    final (from, to) = arrow;
    if (from == to) continue;
    final a = boxes[from]!, b = boxes[to]!;
    final way = b.center - a.center;
    // The side the arrow bows to, so a pair does not cross itself.
    final bow = Offset(-way.dy, way.dx);
    for (final (id, box, other, starts) in [
      (from, a, b, true),
      (to, b, a, false),
    ]) {
      final (at, out) = _side(box, other.center);
      final upright = out.dx != 0;
      (sides[(id, out)] ??= []).add((
        upright ? other.center.dy : other.center.dx,
        upright ? bow.dy : bow.dx,
        at + out * (starts ? _labelGap / 2 : _labelGap),
        starts,
        arrow,
      ));
    }
  }
  final starts = <(String, String), Offset>{};
  final ends = <(String, String), Offset>{};
  for (final MapEntry(key: (id, out), value: side) in sides.entries) {
    side.sort((a, b) {
      final order = a.$1.compareTo(b.$1);
      return order != 0 ? order : a.$2.compareTo(b.$2);
    });
    final length = out.dx != 0 ? boxes[id]!.height : boxes[id]!.width;
    final gap = side.length < 2
        ? 0.0
        : math.min(_portGap, (length - _portMargin * 2) / (side.length - 1));
    for (final (i, (_, _, at, isStart, arrow)) in side.indexed) {
      final off = (i - (side.length - 1) / 2) * gap;
      (isStart ? starts : ends)[arrow] =
          at + Offset(out.dy.abs() * off, out.dx.abs() * off);
    }
  }
  return {
    for (final MapEntry(key: arrow, value: from) in starts.entries)
      arrow: (from, ends[arrow]!),
  };
}

/// What two things cost that only touch; the rest is for how much they cover.
const _touching = .2;

double _overlap(Rect a, Rect b) {
  final both = a.intersect(b);
  if (both.width <= 0 || both.height <= 0) return 0;
  final least = math.min(a.width * a.height, b.width * b.height);
  return _touching + (1 - _touching) * both.width * both.height / least;
}

(_Curve, Rect) _between(
  String from,
  String to,
  (Offset, Offset) ports,
  Map<String, Rect> boxes,
  Size block,
  List<Rect> taken, {
  required bool pair,
}) {
  final a = boxes[from]!, b = boxes[to]!;
  // Boxes on top of each other leave nothing in between.
  final (start, end) = a.overlaps(b) ? (a.center, b.center) : ports;
  final way = end - start;
  final length = math.max(way.distance, 1.0);
  final side = Offset(-way.dy, way.dx) / length;
  _Curve? best;
  var bestAt = Rect.zero, bestCost = double.infinity;
  for (final bend in _bends) {
    final bow = (pair ? _pairBow : 0) + bend;
    final curve = _Curve(start, (start + end) / 2 + side * bow, end);
    var cost = bend.abs() * _bendCost;
    for (final MapEntry(:key, value: box) in boxes.entries) {
      final own = key == from || key == to;
      final near = own ? box : box.inflate(_clear);
      for (final at in curve.way) {
        if (near.contains(at)) cost += _throughCost;
      }
    }
    if (cost >= bestCost) continue;
    for (final at in _along) {
      final words = Rect.fromCenter(
        center: curve.at(at),
        width: block.width,
        height: block.height,
      );
      var total = cost + _offMiddle(at);
      for (final box in boxes.values) {
        total += _overlap(words, box) * _nodeCost;
      }
      for (final other in taken) {
        total += _overlap(words, other) * _labelCost;
      }
      if (total < bestCost) {
        bestCost = total;
        best = curve;
        bestAt = words;
      }
    }
  }
  return (best!, bestAt);
}

const _loopRise = 34.0, _loopFoot = .36;

/// An arrow back to its own box: over it, or under it when that is freer.
(_Curve, Rect) _loop(
  String id,
  Map<String, Rect> boxes,
  Size block,
  List<Rect> taken,
) {
  final box = boxes[id]!;
  final foot = box.width * _loopFoot;
  _Curve? best;
  var bestAt = Rect.zero, bestCost = double.infinity;
  for (final up in [true, false]) {
    final edge = up ? box.top - _labelGap / 2 : box.bottom + _labelGap / 2;
    final sign = up ? -1.0 : 1.0;
    final rise = _loopRise + block.height / 2;
    final curve = _Curve.loop(
      Offset(box.center.dx - foot, edge),
      Offset(box.center.dx + foot, edge),
      sign * rise * _cubicReach,
    );
    final words = Rect.fromCenter(
      center: curve.at(_middle),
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
      bestAt = words;
    }
  }
  return (best!, bestAt);
}

// Words ---------------------------------------------------------------------

/// Where words may stand on their line, the middle first.
const _middle = .5;
const _along = [_middle, .42, .58, .34, .66, .26, .74, .18, .82];

/// What words cost off the middle, and for each point of another line they
/// cover.
const _offCost = 60.0, _coverCost = 14.0;

/// How far words stay from each other and from boxes.
const _wordGap = 2.0;

double _offMiddle(double along) => (along - _middle).abs() * _offCost;

/// Gives the words of the arrows in [shown] a place on their lines where they
/// cover no box and no other words. Those that do not fit anywhere are brief,
/// of the size [brief]. Words that have their full size in [before] stay where
/// they are.
Map<String, GraphLabel> placeLabels(
  List<GraphRoute> routes,
  Iterable<Rect> boxes,
  Map<String, Size> full,
  Size brief, {
  required bool Function(String link) shown,
  Map<String, GraphLabel> before = const {},
}) {
  final out = <String, GraphLabel>{};
  final taken = <Rect>[for (final box in boxes) box.inflate(_wordGap)];
  void put(String link, GraphLabel label) {
    out[link] = label;
    taken.add(label.rect.inflate(_wordGap));
  }

  final open = <(GraphRoute, List<String>)>[];
  for (final route in routes) {
    final rest = <String>[];
    for (final link in route.links.where(shown)) {
      final old = before[link];
      old != null && !old.brief ? put(link, old) : rest.add(link);
    }
    if (rest.isNotEmpty) open.add((route, rest));
  }
  // Short lines have the fewest places, so their words choose first.
  open.sort((a, b) => a.$1.metric.length.compareTo(b.$1.metric.length));

  for (final (route, links) in open) {
    List<Rect>? best;
    var small = false;
    for (final sizes in [
      [for (final link in links) full[link]!],
      [for (final _ in links) brief],
    ]) {
      final block = _block(sizes);
      var bestCost = double.infinity;
      for (final along in _along) {
        final at = route.way[(along * _samples).round()];
        final words = Rect.fromCenter(
          center: at,
          width: block.width,
          height: block.height,
        );
        var cost = _offMiddle(along), over = 0.0;
        for (final other in taken) {
          over += _overlap(words, other);
        }
        // Full words have to fit; an icon stands where it covers least.
        if (over > 0 && !small) continue;
        cost += over * _labelCost;
        for (final other in routes) {
          if (identical(other, route)) continue;
          cost += other.way.where(words.contains).length * _coverCost;
        }
        if (cost >= bestCost) continue;
        bestCost = cost;
        var top = words.top;
        best = [
          for (final size in sizes)
            Rect.fromLTWH(
              at.dx - size.width / 2,
              (top += size.height + _labelGap) - size.height - _labelGap,
              size.width,
              size.height,
            ),
        ];
      }
      if (best != null) break;
      small = true;
    }
    for (final (i, link) in links.indexed) {
      put(link, GraphLabel(best![i], brief: small));
    }
  }
  return out;
}

/// A cubic whose two handles stand [_cubicReach] times as far out passes
/// through its height in the middle.
const _cubicReach = 4 / 3;

/// How far the two handles of a cubic stand towards the one of a bow.
const _handleShare = 2 / 3;

/// How often each handle counts on the way.
const _handleWeight = 3;

/// A cubic from [p0] to [p3].
class _Curve {
  _Curve.cubic(this.p0, this.p1, this.p2, this.p3);

  /// Through a bow with one handle.
  factory _Curve(Offset from, Offset handle, Offset to) => _Curve.cubic(
    from,
    from + (handle - from) * _handleShare,
    to + (handle - to) * _handleShare,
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
        p1 * (_handleWeight * u * u * t) +
        p2 * (_handleWeight * u * t * t) +
        p3 * (t * t * t);
  }

  late final way = [for (var i = 0; i <= _samples; i++) at(i / _samples)];
}
