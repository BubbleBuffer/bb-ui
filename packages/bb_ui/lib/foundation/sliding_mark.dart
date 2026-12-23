import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'motion_values.dart';

/// Draws the mark of a choice behind a row of options and slides it to the
/// next one on a spring when [index] changes.
///
/// [builder] puts one key on each option. The mark is placed while painting,
/// so it follows the options wherever layout puts them.
class SlidingMark extends StatefulWidget {
  const SlidingMark({
    super.key,
    required this.index,
    required this.count,
    required this.decoration,
    required this.builder,
    this.place,
  });

  /// The chosen option; below 0 draws no mark.
  final int index;
  final int count;
  final Decoration decoration;

  /// Where in an option's box the mark sits; null fills the box.
  final Rect Function(Rect option)? place;
  final Widget Function(BuildContext context, List<Key> options) builder;

  @override
  State<SlidingMark> createState() => _SlidingMarkState();
}

class _SlidingMarkState extends State<SlidingMark>
    with SingleTickerProviderStateMixin {
  late final MotionValues _at;
  final _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _at = MotionValues(this, [widget.index.toDouble()]);
  }

  @override
  void didUpdateWidget(SlidingMark old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index && old.count == widget.count) return;
    final target = widget.index.toDouble();
    // Options that came or went are not a choice someone made.
    if (old.index < 0 ||
        widget.index < 0 ||
        old.count != widget.count ||
        Motion.of(context).reduced) {
      _at.jump(0, target);
    } else {
      _at.to(0, target, const Move.spring(Blocks.slideSpring));
    }
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  Rect? _option(int index) {
    final own = context.findRenderObject();
    final box = _keys[index].currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: own) & box.size;
  }

  /// Between two options the mark has a size between theirs.
  Rect? _mark() {
    if (widget.index < 0 || widget.count == 0) return null;
    final at = _at[0];
    final last = widget.count - 1;
    final from = at.floor().clamp(0, last > 0 ? last - 1 : 0);
    final a = _option(from);
    final b = last > 0 ? _option(from + 1) : a;
    if (a == null || b == null) return null;
    final box = Rect.lerp(a, b, at - from)!;
    return widget.place?.call(box) ?? box;
  }

  @override
  Widget build(BuildContext context) {
    while (_keys.length < widget.count) {
      _keys.add(GlobalKey());
    }
    return CustomPaint(
      painter: _MarkPainter(
        _mark,
        widget.decoration,
        widget.index,
        Directionality.of(context),
        _at,
      ),
      child: widget.builder(context, _keys),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(
    this.mark,
    this.decoration,
    this.index,
    this.direction,
    Listenable repaint,
  ) : super(repaint: repaint);
  final Rect? Function() mark;
  final Decoration decoration;
  final int index;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final box = mark();
    if (box == null) return;
    decoration.createBoxPainter()
      ..paint(
        canvas,
        box.topLeft,
        ImageConfiguration(size: box.size, textDirection: direction),
      )
      ..dispose();
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.decoration != decoration ||
      old.index != index ||
      old.direction != direction;
}
