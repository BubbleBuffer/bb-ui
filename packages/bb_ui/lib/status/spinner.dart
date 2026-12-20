import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// A small rotating arc (work in progress).
class Spinner extends StatefulWidget {
  const Spinner({super.key, this.size = IconSize.sm, this.color});
  final IconSize size;
  final Color? color;

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<Spinner> with SingleTickerProviderStateMixin {
  late final _ctl = AnimationController(vsync: this, duration: Motion.spin)
    ..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size.px,
    height: widget.size.px,
    child: AnimatedBuilder(
      animation: _ctl,
      builder: (context, _) => CustomPaint(
        painter: _ArcPainter(
          _ctl.value,
          widget.color ?? context.colors.iconSecondary,
        ),
      ),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.t, this.color);
  final double t;
  final Color color;

  /// The arc's sweep in half turns.
  static const _sweep = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.bold
      ..strokeCap = StrokeCap.round;
    final r = (Offset.zero & size).deflate(Stroke.bold);
    canvas.drawArc(r, t * 2 * math.pi, math.pi * _sweep, false, p);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.t != t || old.color != color;
}
