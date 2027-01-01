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

// These only shape ears, which are an error here.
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
  if (border != null && !border.isUniform)
    throw UnsupportedError('BlockDecoration with an uneven border');
  final line = border?.top;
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
            'height':
                'min(${px(Blocks.patchHeight)},calc(50cqh - ${px(depth / 2)}))',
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
  if (card.ears) throw UnsupportedError('BlockCard with ears');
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
