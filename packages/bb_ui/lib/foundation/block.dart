// The block shape: boxes with cut corners, an outline and a visible side.
//
// Every box in the kit is drawn here. A corner radius says how far the cut
// reaches along each edge, so the radius tokens keep their meaning.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:bb_tokens/tokens.dart';

import 'motion_values.dart';
import 'tone_scope.dart';

/// The outline of a box with one straight cut per corner, clockwise in four
/// groups of points: top left, top right, bottom right, bottom left.
List<List<Offset>> _corners(RRect box) {
  final half = math.min(box.width, box.height) / 2;
  final limit = half * Blocks.octagon;
  List<Offset> cut(Offset at, Offset from, Offset to, double radius) {
    final reach = math.min(radius, limit);
    if (reach <= 0) return [at];
    return [at + from * reach, at + to * reach];
  }

  const up = Offset(0, -1), down = Offset(0, 1);
  const left = Offset(-1, 0), right = Offset(1, 0);
  return [
    cut(box.outerRect.topLeft, down, right, box.tlRadiusX),
    cut(box.outerRect.topRight, left, down, box.trRadiusX),
    cut(box.outerRect.bottomRight, up, left, box.brRadiusX),
    cut(box.outerRect.bottomLeft, right, up, box.blRadiusX),
  ];
}

Path _polygon(Iterable<Offset> points) =>
    Path()..addPolygon(points.toList(), true);

/// The path of [box] with its corners cut instead of rounded.
Path blockPath(RRect box) => _polygon(_corners(box).expand((c) => c));

extension BlockCanvas on Canvas {
  /// Draws [box] with cut corners.
  void drawBlock(RRect box, Paint paint) => drawPath(blockPath(box), paint);
}

/// Clips [child] to a box with cut corners.
class BlockClip extends StatelessWidget {
  const BlockClip({
    super.key,
    required this.borderRadius,
    required this.child,
    this.clipBehavior = Clip.antiAlias,
  });

  final BorderRadius borderRadius;
  final Widget? child;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _BlockClipper(borderRadius),
    clipBehavior: clipBehavior,
    child: child,
  );
}

class _BlockClipper extends CustomClipper<Path> {
  const _BlockClipper(this.radius);
  final BorderRadius radius;

  @override
  Path getClip(Size size) => blockPath(radius.toRRect(Offset.zero & size));

  @override
  bool shouldReclip(_BlockClipper old) => old.radius != radius;
}

/// Where a block's cat ears stand.
enum BlockEars {
  none,

  /// Two ears on the top edge of a card or dialog.
  card,

  /// The two top corners are the ears: an avatar.
  corners,
}

/// A [BoxDecoration] drawn as a block.
///
/// Takes everything a [BoxDecoration] takes, and cuts the corners. With a
/// [depth] the box shows a side below its face; [press] pushes the face down
/// into it, from 0 (up) to 1 (level with the bottom).
class BlockDecoration extends BoxDecoration {
  const BlockDecoration({
    super.color,
    super.image,
    super.border,
    super.borderRadius,
    super.boxShadow,
    super.gradient,
    super.backgroundBlendMode,
    super.shape,
    this.depth = 0,
    this.side,
    this.press,
    this.ears = BlockEars.none,
    this.earLift,
    this.earColor,
    this.earInner,
    this.patch,
  });

  /// How much of the side shows below the face.
  final double depth;

  /// The side's colour; null darkens [color].
  final Color? side;

  /// How far the face is pushed in. The box repaints as it changes.
  final Animation<double>? press;

  final BlockEars ears;

  /// How far the ears are up, from 0 to 1; null is up.
  final Animation<double>? earLift;

  /// The calico ear on the right, and the inside of the left one.
  final Color? earColor, earInner;

  /// A calico patch over the top right corner.
  final Color? patch;

  @override
  EdgeInsetsGeometry get padding =>
      super.padding.add(EdgeInsets.only(bottom: depth));

  BlockDecoration _with(BoxDecoration box, {double? depth, Color? patch}) =>
      BlockDecoration(
        color: box.color,
        image: box.image,
        border: box.border,
        borderRadius: box.borderRadius,
        boxShadow: box.boxShadow,
        gradient: box.gradient,
        backgroundBlendMode: box.backgroundBlendMode,
        shape: box.shape,
        depth: depth ?? this.depth,
        side: side,
        press: press,
        ears: ears,
        earLift: earLift,
        earColor: earColor,
        earInner: earInner,
        patch: patch,
      );

  @override
  BoxDecoration scale(double factor) =>
      _with(super.scale(factor), depth: depth * factor, patch: patch);

  @override
  BoxDecoration? lerpFrom(Decoration? a, double t) {
    if (a is! BlockDecoration) return super.lerpFrom(a, t);
    if (t == 0) return a;
    if (t == 1) return this;
    return _with(
      BoxDecoration.lerp(a, this, t)!,
      depth: a.depth + (depth - a.depth) * t,
      patch: Color.lerp(a.patch, patch, t),
    );
  }

  @override
  BoxDecoration? lerpTo(Decoration? b, double t) =>
      b is BlockDecoration ? b.lerpFrom(this, t) : super.lerpTo(b, t);

  @override
  Path getClipPath(Rect rect, TextDirection textDirection) =>
      blockPath(_box(rect, textDirection));

  RRect _box(Rect rect, TextDirection? direction) {
    if (shape == BoxShape.circle) {
      final square = Rect.fromCircle(
        center: rect.center,
        radius: rect.shortestSide / 2,
      );
      return RRect.fromRectAndRadius(
        square,
        Radius.circular(rect.shortestSide / 2),
      );
    }
    return (borderRadius ?? BorderRadius.zero)
        .resolve(direction ?? TextDirection.ltr)
        .toRRect(rect);
  }

  @override
  bool operator ==(Object other) =>
      other is BlockDecoration &&
      super == other &&
      other.depth == depth &&
      other.side == side &&
      other.press == press &&
      other.ears == ears &&
      other.earLift == earLift &&
      other.earColor == earColor &&
      other.earInner == earInner &&
      other.patch == patch;

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    depth,
    side,
    press,
    ears,
    earLift,
    earColor,
    earInner,
    patch,
  );

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _BlockPainter(this, onChanged);
}

class _BlockPainter extends BoxPainter {
  _BlockPainter(this.look, super.onChanged)
    : _moves = Listenable.merge([look.press, look.earLift]) {
    if (onChanged != null) _moves.addListener(onChanged!);
  }

  final BlockDecoration look;
  final Listenable _moves;
  BoxPainter? _image;

  @override
  void dispose() {
    if (onChanged != null) _moves.removeListener(onChanged!);
    _image?.dispose();
    super.dispose();
  }

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final direction = configuration.textDirection;
    final full = offset & configuration.size!;
    final depth = look.depth;
    final box = look._box(
      Rect.fromLTRB(full.left, full.top, full.right, full.bottom - depth),
      direction,
    );
    final border = look.border;
    final line = border is Border && border.isUniform ? border.top : null;
    final width = line == null || line.style == BorderStyle.none
        ? 0.0
        : line.width;
    final push = depth * (look.press?.value ?? 0);
    final resting = box.deflate(width / 2);
    final corners = _corners(_keepReach(resting, box));
    final down = Offset(0, push);
    List<Offset> moved(List<Offset> points, Offset by) => [
      for (final p in points) p + by,
    ];
    final topLeft = moved(corners[0], down);
    final topRight = moved(corners[1], down);
    final bottom = moved([...corners[2], ...corners[3]], down);

    _shadows(canvas, full, direction);

    var top = [...topLeft, ...topRight];
    _Ears? ears;
    if (look.ears != BlockEars.none) {
      ears = _Ears(look, topLeft, topRight, width);
      top = ears.top;
    }
    final face = _polygon([...top, ...bottom]);

    final paint = Paint()..isAntiAlias = true;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width;
    if (line != null) outline.color = line.color;

    final filled = look.color?.a == 1 && look.image == null && width > 0;
    if (depth > 0 && filled) {
      // The face hides all of the side it lies on, so the side can stay as it
      // is while the face moves: only what moves has to be drawn again.
      final low = [...corners[2], ...corners[3]];
      final base = moved(low, Offset(0, depth));
      final room = math.max(0.0, low.first.dy - corners[1].last.dy);
      final start = Offset(0, math.min(depth, room));
      final right = corners[1].last + start, left = corners[0].first + start;
      final side = _polygon([right, ...base, left]);
      canvas.drawPath(side, paint..color = _side(look.color));
      _facets(canvas, moved(low, -start), base, corners[2].length);
      canvas.drawPath(
        Path()..addPolygon([right, ...base, left], false),
        outline,
      );
    } else if (depth > 0 && depth - push > 0) {
      final base = moved([...corners[2], ...corners[3]], Offset(0, depth));
      final right = [topRight.last, ...bottom];
      final under = [topRight.last, ...base];
      canvas.drawPath(
        _polygon([...right, topLeft.first, ...under.reversed]),
        paint..color = _side(look.color),
      );
      _facets(canvas, bottom, base, corners[2].length);
      if (width > 0) {
        canvas.drawPath(
          Path()..addPolygon([topRight.last, ...base, topLeft.first], false),
          outline,
        );
      }
    }

    final gradient = look.gradient;
    if (look.image != null) {
      canvas.save();
      canvas.clipPath(face);
      (_image ??= BoxDecoration(
        color: look.color,
        gradient: gradient,
        image: look.image,
      ).createBoxPainter(onChanged)).paint(canvas, offset, configuration);
      canvas.restore();
    } else if (gradient != null) {
      canvas.drawPath(
        face,
        Paint()..shader = gradient.createShader(full, textDirection: direction),
      );
    } else if (look.color != null) {
      canvas.drawPath(face, paint..color = look.color!);
    }

    ears?.paint(canvas);

    final patch = look.patch;
    if (patch != null && patch.a > 0) {
      final rect = resting.outerRect.shift(down);
      final w = math.min(Blocks.patchWidth, rect.width * Blocks.patchShare);
      final h = math.min(Blocks.patchHeight, rect.height / 2);
      final (a, b) = Blocks.patchEdge;
      canvas.save();
      canvas.clipPath(face);
      canvas.drawPath(
        _polygon([
          rect.topRight.translate(-w, 0),
          rect.topRight,
          rect.topRight.translate(0, h),
          rect.topRight.translate(-w * a.dx, h * a.dy),
          rect.topRight.translate(-w * b.dx, h * b.dy),
        ]),
        paint..color = patch,
      );
      canvas.restore();
    }

    if (width > 0) {
      canvas.drawPath(face, outline);
    } else if (border != null && line == null) {
      // A border that differs per side, such as a line under one edge.
      canvas.save();
      canvas.clipPath(face);
      border.paint(canvas, full, textDirection: direction);
      canvas.restore();
    }
  }

  Color _side(Color? face) =>
      look.side ?? Color.lerp(face, Blocks.shade, Blocks.sideShade)!;

  /// The cut corners of the side catch the light differently. The first [last]
  /// points are the right corner, the others the left one.
  static void _facets(
    Canvas canvas,
    List<Offset> top,
    List<Offset> base,
    int last,
  ) {
    final paint = Paint()..isAntiAlias = true;
    void shade(int from, int to, Color colour) {
      for (var i = from; i < to; i++) {
        canvas.drawPath(
          _polygon([top[i], top[i + 1], base[i + 1], base[i]]),
          paint..color = colour,
        );
      }
    }

    shade(0, last - 1, Blocks.shade.withValues(alpha: Blocks.facetShade));
    shade(
      last,
      top.length - 1,
      Blocks.light.withValues(alpha: Blocks.facetShade),
    );
  }

  /// [inner] with the corner reach of [outer]: an inset outline keeps its
  /// cuts instead of losing half the line width.
  static RRect _keepReach(RRect inner, RRect outer) => RRect.fromRectAndCorners(
    inner.outerRect,
    topLeft: outer.tlRadius,
    topRight: outer.trRadius,
    bottomRight: outer.brRadius,
    bottomLeft: outer.blRadius,
  );

  void _shadows(Canvas canvas, Rect full, TextDirection? direction) {
    for (final shadow in look.boxShadow ?? const <BoxShadow>[]) {
      final rect = full.shift(shadow.offset).inflate(shadow.spreadRadius);
      canvas.drawBlock(look._box(rect, direction), shadow.toPaint());
    }
  }
}

/// The two ears of a block and the top edge that carries them.
class _Ears {
  _Ears(this.look, List<Offset> topLeft, List<Offset> topRight, double line) {
    final lift = look.earLift?.value ?? 1;
    if (look.ears == BlockEars.corners) {
      final from = topLeft.first, to = topRight.last;
      final y = topLeft.last.dy;
      final width = to.dx - from.dx;
      final high = y - width * Blocks.cornerEar * lift;
      final reach = width * Blocks.cornerEarWidth;
      left = [
        from,
        Offset(from.dx, high),
        Offset(from.dx + line, high),
        Offset(from.dx + reach, y),
      ];
      right = [
        Offset(to.dx - reach, y),
        Offset(to.dx - line, high),
        Offset(to.dx, high),
        to,
      ];
      top = [...left, ...right];
      return;
    }
    const size = Blocks.ear;
    final (a, b) = Blocks.earTip;
    final y = topLeft.last.dy;
    List<Offset> ear(double x, double way, double up) => [
      Offset(x, y),
      Offset(x + way * size * a.dx, y - size * a.dy * up),
      Offset(x + way * size * b.dx, y - size * b.dy * up),
      Offset(x + way * size * Blocks.earFoot, y),
    ];
    left = ear(topLeft.last.dx + Blocks.earInset, 1, lift);
    right = ear(
      topRight.first.dx - Blocks.earInset,
      -1,
      lift,
    ).reversed.toList();
    top = [...topLeft, ...left, ...right, ...topRight];
  }

  final BlockDecoration look;
  late final List<Offset> left, right, top;

  void paint(Canvas canvas) {
    final colour = look.earColor;
    if (colour == null) return;
    final paint = Paint()..color = colour;
    canvas.drawPath(_polygon(right), paint);
    if (look.ears == BlockEars.corners) return;
    List<Offset> inner(List<Offset> ear) {
      final base = ear.first.dy;
      final centre = (ear.first.dx + ear.last.dx) / 2;
      return [
        for (final p in ear)
          Offset(
            p.dx + (centre - p.dx) * Blocks.earInnerX,
            p.dy == base ? base : p.dy + (base - p.dy) * Blocks.earInnerY,
          ),
      ];
    }

    if (look.earInner != null) {
      canvas.drawPath(_polygon(inner(left)), paint..color = look.earInner!);
    }
    if (look.color != null) {
      canvas.drawPath(_polygon(inner(right)), paint..color = look.color!);
    }
  }
}

/// Runs a block's press: down at once, and back up on a spring that
/// overshoots a little.
class BlockPress {
  BlockPress(TickerProvider vsync) : _at = MotionValue(vsync, 0);

  final MotionValue _at;
  bool _down = false;

  /// How far the face is in: 0 is up, 1 is level with the bottom.
  Animation<double> get value => _at.animation;

  /// Pushes the face in.
  void down({bool reduced = false}) {
    if (_down) return;
    _down = true;
    if (reduced) {
      _at.jump(1);
    } else {
      _at.to(1, const Move.ease(Motion.pressDown, Curves.easeOut));
    }
  }

  /// Lets the face spring back. A quick tap still goes all the way in first.
  void up({bool reduced = false}) {
    if (!_down) return;
    _down = false;
    if (reduced) {
      _at.jump(0);
    } else {
      _at.to(0, const Move.spring(Blocks.spring), whenDone: true);
    }
  }

  void dispose() => _at.dispose();
}

/// A raised card: outline, side and, for something that waits for an answer,
/// [ears] that pop up when the card appears and twitch when the pointer comes
/// in.
class BlockCard extends StatefulWidget {
  const BlockCard({
    super.key,
    required this.child,
    this.ears = false,
    this.depth = Blocks.cardDepth,
    this.color,
    this.tone = Tone.neutral,
    this.borderRadius,
    this.padding,
    this.width,
  });

  final Widget child;
  final bool ears;

  /// How much of the side shows below the face.
  final double depth;

  /// The face; null uses the [tone], which is the elevated background unless
  /// one is chosen.
  final Color? color;

  /// The colour of the card. What stands on it reads there: see [ToneScope].
  final Tone tone;

  /// Null uses the panel corners.
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final double? width;

  @override
  State<BlockCard> createState() => _BlockCardState();
}

class _BlockCardState extends State<BlockCard>
    with SingleTickerProviderStateMixin {
  late final MotionValue _lift;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _lift = MotionValue(this, 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    if (!Motion.of(context).reduced && widget.ears) _spring(from: 0);
  }

  void _spring({required double from}) => _lift
    ..jump(from)
    ..to(1, const Move.spring(Blocks.earSpring));

  void _twitch() {
    if (_lift.moving || Motion.of(context).reduced) return;
    _spring(from: Blocks.twitch);
  }

  @override
  void dispose() {
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = c.tone(widget.tone);
    final box = Container(
      width: widget.width,
      padding: widget.padding,
      decoration: BlockDecoration(
        color: widget.color ?? t.fill,
        borderRadius: widget.borderRadius ?? context.shape.panel,
        border: Border.all(color: c.edge, width: Stroke.bold),
        depth: widget.depth,
        side: t.side,
        ears: widget.ears ? BlockEars.card : BlockEars.none,
        earLift: widget.ears ? _lift.animation : null,
        earColor: c.accent,
        earInner: c.pawBg,
      ),
      child: ToneScope(tone: widget.tone, child: widget.child),
    );
    // Always the same tree: a card that loses its ears while the keyboard
    // opens must keep what its fields hold.
    return MouseRegion(
      onEnter: widget.ears ? (_) => _twitch() : null,
      child: box,
    );
  }
}
