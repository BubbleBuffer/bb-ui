// Blocks on the web: the cut corners are clip paths on layers behind the child.
import 'dart:math' as math;

import 'package:bb_web_core/web.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'tone_scope.dart';

/// The points of a box with its corners cut by the radii of [r], each less
/// [less], standing [inset] inside its element. No cut goes past the block
/// octagon's share of the box: of its shorter side where [unit] is `cqmin`
/// (inside a size container), of each side by itself where it is `%`.
/// Worked out once for each radius and line.
List<String> cutCorners(
  BorderRadius r, {
  double less = 0,
  double inset = 0,
  String unit = '%',
}) =>
    _cuts[(
      r.topLeft.x,
      r.topRight.x,
      r.bottomRight.x,
      r.bottomLeft.x,
      less,
      inset,
      unit,
    )] ??= _cut(
      r,
      less,
      inset,
      unit,
    );

final _cuts =
    <(double, double, double, double, double, double, String), List<String>>{};

List<String> _cut(BorderRadius r, double less, double inset, String unit) {
  final [tl, tr, br, bl] = [
    for (final c in [r.topLeft, r.topRight, r.bottomRight, r.bottomLeft])
      math.max(0.0, c.x),
  ];
  final near = px(inset);
  final far = inset == 0 ? '100%' : 'calc(100% - $near)';
  // The cap holds for the outer edge; a line inside it cuts that much less.
  String cut(double v) {
    if (v <= less) return '0px';
    final outer = 'min(${px(v)},29.3$unit)';
    return less == 0 ? outer : 'calc($outer - ${px(less)})';
  }

  String from(double v) => inset == 0 ? cut(v) : 'calc($near + ${cut(v)})';
  String back(double v) =>
      inset == 0 ? 'calc(100% - ${cut(v)})' : 'calc(100% - $near - ${cut(v)})';
  return [
    '$near ${from(tl)}',
    '${from(tl)} $near',
    '${back(tr)} $near',
    '$far ${from(tr)}',
    '$far ${back(br)}',
    '${back(br)} $far',
    '${from(bl)} $far',
    '$near ${back(bl)}',
  ];
}

String polygon(List<String> points) =>
    _polygons[points] ??= 'polygon(${points.join(',')})';

final _polygons = Expando<String>();

/// What lies between an outer outline and an inner one: around the outer, then
/// around the inner, which the even-odd rule leaves out.
String between(
  List<String> outer,
  List<String> inner,
) => (_betweens[outer] ??= Expando<String>())[inner] ??=
    'polygon(evenodd,${[...outer, outer.first, ...inner, inner.first].join(',')})';

final _betweens = Expando<Expando<String>>();

Widget _span(
  Map<String, String> css, [
  List<Widget> children = const [],
  String? mark,
  String? ink,
]) => Dom(
  tag: 'span',
  attrs: {'aria-hidden': 'true', 'data-block': ?mark, 'data-ink': ?ink},
  css: css,
  children: children,
);

/// A layer of a block, [top] and [bottom] from its edges and [inset] in; with
/// [hole], only the line that wide around its edge.
Widget _layer(
  BorderRadius radius,
  Color? color, {
  double top = 0,
  double bottom = 0,
  double inset = 0,
  double? hole,
  String? ink,
}) {
  List<String> at(double width) =>
      cutCorners(radius, less: width * .586, inset: width, unit: 'cqmin');
  return _span(
    {
      'position': 'absolute',
      'top': px(top + inset),
      'bottom': px(bottom + inset),
      'left': px(inset),
      'right': px(inset),
      'background-color': color?.css ?? 'transparent',
      // 0.586 of the line keeps the slanted edge as thick as the others.
      'clip-path': hole == null
          ? polygon(cutCorners(radius, less: inset * .586, unit: 'cqmin'))
          : between(at(0), at(hole)),
    },
    const [],
    null,
    ink,
  );
}

// These only shape ears, which are an error here: a card draws its own.
// Not on the web, BlockDecoration: earLift, earColor, earInner
Widget webBlockDecoration(
  BuildContext context,
  BlockDecoration d,
  Widget? child,
) {
  if (d.image != null || d.gradient != null)
    throw UnsupportedError('BlockDecoration with an image or gradient');
  if (d.ears != BlockEars.none)
    throw UnsupportedError('BlockDecoration with ears');
  if (d.backgroundBlendMode != null)
    throw UnsupportedError('BlockDecoration.backgroundBlendMode');
  final border = d.border as Border?;
  // Lines that differ by side are drawn over the face and cut as it is.
  final uneven = border != null && !border.isUniform ? border : null;
  final line = uneven == null ? border?.top : null;
  final width = line?.width ?? 0;
  // A circle is cut like any block: an octagon.
  final named = d.borderRadius?.resolve(TextDirection.ltr) ?? BorderRadius.zero;
  final radius = d.shape == BoxShape.circle
      ? BorderRadius.circular(999)
      : named;
  final depth = d.depth;
  final push = depth * (d.press?.value ?? 0);
  final face = d.color;
  final side =
      d.side ??
      (face == null
          ? null
          : Color.lerp(face, const Color(0xFF000000), Blocks.sideShade));
  // Behind a face that shows what is under it, an outline must be a line alone.
  final hole = face != null && face.a == 1 ? null : width;
  final shadow = d.boxShadow;
  final patch = d.patch;
  return Dom(
    // Its own stacking context, so the layers stay right behind the child.
    css: {'position': 'relative', 'isolation': 'isolate'},
    // A box given more height than its content passes it on.
    // A box that is only its face is told apart by an outline where the
    // reader's colours replace the faces'.
    attrs: {
      'data-tight': '',
      if (line == null && face != null && face.a > 0) 'data-box': '',
    },
    children: [
      _span(
        {
          'position': 'absolute',
          'inset': '0',
          'z-index': '-1',
          'pointer-events': 'none',
          // The layers' cuts are measured against this box.
          'container-type': 'size',
        },
        [
          if (depth > 0) ...[
            if (line != null)
              _layer(radius, line.color, top: depth, hole: hole)
            else
              _layer(radius, side, top: depth),
            if (line != null) _layer(radius, side, top: depth, inset: width),
          ],
          if (line != null)
            _layer(
              radius,
              line.color,
              top: push,
              bottom: depth - push,
              hole: hole,
              ink: 'line',
            ),
          _layer(radius, face, top: push, bottom: depth - push, inset: width),
          if (uneven != null)
            _span({
              'position': 'absolute',
              'inset': '0',
              'top': px(push),
              'bottom': px(depth - push),
              'clip-path': polygon(cutCorners(radius, unit: 'cqmin')),
              'border-top': uneven.top.css,
              'border-right': uneven.right.css,
              // Flutter puts it below the side a pressable face shows.
              'border-bottom': depth > 0 ? '0 none' : uneven.bottom.css,
              'border-left': uneven.left.css,
            }),
        ],
        // The corners as the decoration names them, for the parity check.
        '${named.topLeft.x},${named.topRight.x},${named.bottomRight.x},${named.bottomLeft.x}',
      ),
      if (shadow != null && shadow.isNotEmpty)
        _span({
          'position': 'absolute',
          'inset': '0',
          'z-index': '-2',
          'box-shadow': [for (final s in shadow) s.css].join(','),
        }),
      if (patch != null && patch.a > 0)
        _patch(radius, patch, depth: depth, push: push, line: width),
      ?child,
    ],
  );
}

/// The calico patch over the top right corner of a face, cut as the face is.
/// Flutter paints it as a path, so the parity check leaves it to the pictures.
Widget _patch(
  BorderRadius radius,
  Color color, {
  required double depth,
  required double push,
  required double line,
}) {
  final (a, b) = Blocks.patchEdge;
  String at(Offset o) => '${(1 - o.dx) * 100}% ${o.dy * 100}%';
  return Dom(
    tag: 'span',
    attrs: const {'aria-hidden': 'true', 'data-paint': ''},
    css: const {
      'position': 'absolute',
      'inset': '0',
      'z-index': '-1',
      'pointer-events': 'none',
      'container-type': 'size',
    },
    children: [
      _span(
        {
          'position': 'absolute',
          'top': px(push + line),
          'bottom': px(depth - push + line),
          'left': px(line),
          'right': px(line),
          'clip-path': polygon(
            cutCorners(radius, less: line * .586, unit: 'cqmin'),
          ),
        },
        [
          _span({
            'position': 'absolute',
            'top': px(-line),
            'right': px(-line),
            'width':
                'min(${px(Blocks.patchWidth)},${Blocks.patchShare * 100}cqw)',
            // A zero without a unit is no length inside calc().
            'height':
                'min(${px(Blocks.patchHeight)},calc(50cqh - ${depth / 2}px))',
            'background-color': color.css,
            'clip-path': polygon(['0 0', '100% 0', '100% 100%', at(a), at(b)]),
          }),
        ],
      ),
    ],
  );
}

Widget webBlockClip(BuildContext context, BlockClip clip) => Dom(
  css: {
    if (clip.clipBehavior != Clip.none)
      'clip-path': polygon(
        cutCorners(clip.borderRadius.resolve(TextDirection.ltr)),
      ),
  },
  // A clip hands on the height it is held to.
  attrs: const {'data-tight': ''},
  children: [?clip.child],
);

Widget webBlockCard(BuildContext context, BlockCard card) {
  final built = card.ears ? _EaredCard(card) : _card(context, card);
  // As in Flutter, a set width gives way where there is not that much room.
  return card.width == null
      ? built
      : Merge(css: const {'max-width': '100%'}, child: built);
}

Widget _card(BuildContext context, BlockCard card) {
  final c = context.colors;
  final tone = c.tone(card.tone);
  return Container(
    width: card.width,
    padding: card.padding,
    decoration: BlockDecoration(
      color: card.color ?? tone.fill,
      borderRadius: card.borderRadius ?? context.shape.panel,
      border: Border.all(color: c.edge, width: Stroke.bold),
      depth: card.depth,
      side: tone.side,
    ),
    child: ToneScope(tone: card.tone, child: card.child),
  );
}

/// A card whose ears spring up as it shows and twitch under the pointer, as the
/// kit's own does. The ears lie over its top edge.
class _EaredCard extends StatefulWidget {
  const _EaredCard(this.card);
  final BlockCard card;
  @override
  State<_EaredCard> createState() => _EaredCardState();
}

class _EaredCardState extends State<_EaredCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lift;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _lift = AnimationController.unbounded(value: 1, vsync: this)
      ..addListener(_moved);
  }

  void _moved() => setState(() {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    if (!Motion.of(context).reduced) _spring(from: 0);
  }

  void _spring({required double from}) => _lift
    ..value = from
    ..animateTo(1, duration: _Rise.time, curve: const _Rise());

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final c = context.colors;
    final face = card.color ?? c.tone(card.tone).fill;
    final radius = card.borderRadius ?? context.shape.panel;
    return MouseRegion(
      onEnter: (_) {
        if (_lift.isAnimating || Motion.of(context).reduced) return;
        _spring(from: Blocks.twitch);
      },
      child: Dom(
        css: {
          'position': 'relative',
          if (card.width case final width?) 'width': px(width),
        },
        attrs: const {'data-tight': ''},
        children: [
          _card(context, card),
          for (final right in const [false, true])
            _ear(
              right: right,
              radius: right ? radius.topRight.x : radius.topLeft.x,
              up: _lift.value,
              line: c.edge,
              face: right ? c.accent : face,
              inner: right ? face : c.pawBg,
            ),
        ],
      ),
    );
  }
}

/// The way of [Blocks.earSpring] as a curve in a fixed time. The spring itself
/// would be carried by the script of every page, as the choice between cards
/// with and without ears is only known once it is compiled.
class _Rise extends Curve {
  const _Rise();
  static const time = Duration(milliseconds: 900);

  @override
  double transform(double t) {
    if (t >= 1) return 1;
    const s = Blocks.earSpring;
    final seconds = t * time.inMilliseconds / 1000;
    final decay = s.damping / (2 * s.mass);
    final turn = math.sqrt(s.stiffness / s.mass - decay * decay);
    return 1 -
        math.exp(-decay * seconds) *
            (math.cos(turn * seconds) +
                decay / turn * math.sin(turn * seconds));
  }
}

/// One ear above the top edge of a card, [up] of its height, its left or its
/// [right] one: the line around it, its face and its inner ear.
Widget _ear({
  required bool right,
  required double radius,
  required double up,
  required Color line,
  required Color face,
  required Color inner,
}) {
  const size = Blocks.ear;
  const half = Stroke.bold / 2;
  final (a, b) = Blocks.earTip;
  final from = radius + half + Blocks.earInset;
  final wide = from + size * Blocks.earFoot + Stroke.bold;
  // The path of the edge, from the card's corner inwards, its base at 0.
  final path = [
    Offset(from, 0),
    Offset(from + size * a.dx, -size * a.dy * up),
    Offset(from + size * b.dx, -size * b.dy * up),
    Offset(from + size * Blocks.earFoot, 0),
  ];
  final centre = (path.first.dx + path.last.dx) / 2;
  final top = size * math.max(a.dy, b.dy) * up + Stroke.bold;
  Widget part(Color color, List<Offset> points) => _span({
    'position': 'absolute',
    'inset': '0',
    'background-color': color.css,
    'clip-path': polygon([
      for (final p in points)
        '${px(right ? wide - p.dx : p.dx)} ${px(top + half + p.dy)}',
    ]),
  });
  return _span(
    {
      'position': 'absolute',
      'top': px(-top),
      right ? 'right' : 'left': '0',
      'width': px(wide),
      'height': px(top + Stroke.bold),
      'pointer-events': 'none',
    },
    [
      part(line, _offset(path, half, 0)),
      // Down over the card's own line, which does not run under an ear.
      part(face, _offset(path, -half, half)),
      part(inner, [
        for (final p in path)
          Offset(
            p.dx + (centre - p.dx) * Blocks.earInnerX,
            p.dy * (1 - Blocks.earInnerY),
          ),
      ]),
    ],
  );
}

/// The outline [by] outside the open path of an ear, or inside it for less than
/// nothing, ending [below] its base.
List<Offset> _offset(List<Offset> path, double by, double below) {
  // Each edge moved along its normal, which points out of the ear.
  final edges = [
    for (var i = 0; i < path.length - 1; i++)
      () {
        final way = path[i + 1] - path[i];
        final out = Offset(way.dy, -way.dx) / way.distance * by;
        return (path[i] + out, way);
      }(),
  ];
  Offset meet((Offset, Offset) one, (Offset, Offset) other) {
    final (p, r) = one;
    final (q, s) = other;
    final cross = r.dx * s.dy - r.dy * s.dx;
    if (cross.abs() < 1e-6) return q;
    final t = ((q.dx - p.dx) * s.dy - (q.dy - p.dy) * s.dx) / cross;
    return p + r * t;
  }

  final base = (Offset(0, below), const Offset(1, 0));
  return [
    meet(base, edges.first),
    for (var i = 1; i < edges.length; i++) meet(edges[i - 1], edges[i]),
    meet(edges.last, base),
  ];
}
