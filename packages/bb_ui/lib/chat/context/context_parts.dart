// Small widgets the context pane shares: a dashed outline, the flash that
// marks the target of a jump, the grey tag (`E3`, `Chapter 1`) and a label
// for a block of the pane. Not exported from the barrel.

import 'dart:math' as math;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../theme/kit_tokens.dart';
import '../theme/theme.dart';

/// How long a jump's target pulses.
const _pulseDuration = Duration(milliseconds: 1400);

/// The pulse's strongest tint as it fades.
const _pulsePeak = .55;

/// Paints a dashed outline with cut corners, or only a dashed vertical line
/// down the left edge ([leftOnly]), inside the box it covers.
class DashedPainter extends CustomPainter {
  const DashedPainter({
    required this.color,
    this.radius = BorderRadius.zero,
    this.width = 1,
    this.dash = KitDash.outlineDash,
    this.gap = KitDash.outlineGap,
    this.leftOnly = false,
  });

  final Color color;
  final BorderRadius radius;
  final double width, dash, gap;
  final bool leftOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (leftOnly) {
      path
        ..moveTo(width / 2, 0)
        ..lineTo(width / 2, size.height);
    } else {
      final box = (Offset.zero & size).deflate(width / 2);
      path.addPath(blockPath(radius.toRRect(box)), Offset.zero);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final metric in path.computeMetrics()) {
      var at = 0.0;
      while (at < metric.length) {
        canvas.drawPath(
          metric.extractPath(at, math.min(at + dash, metric.length)),
          paint,
        );
        at += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(DashedPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.width != width ||
      old.leftOnly != leftOnly;
}

/// Lights [child] for a moment when [active] turns true or [token] changes
/// while it is. Off under reduced motion: the jump itself still lands.
class CxFlash extends StatefulWidget {
  const CxFlash({
    super.key,
    required this.active,
    required this.token,
    required this.child,
    this.radius,
  });

  final bool active;
  final int token;

  /// Null uses the theme's field corners.
  final BorderRadius? radius;
  final Widget child;

  @override
  State<CxFlash> createState() => _CxFlashState();
}

class _CxFlashState extends State<CxFlash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  );

  bool _startPending = false;

  @override
  void initState() {
    super.initState();
    _startPending = widget.active;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startPending) {
      _startPending = false;
      _start();
    }
  }

  @override
  void didUpdateWidget(CxFlash old) {
    super.didUpdateWidget(old);
    if (widget.active && (!old.active || old.token != widget.token)) _start();
  }

  void _start() {
    if (BbTheme.reducedMotion(context)) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final a = _c.isAnimating ? (1 - _c.value) * _pulsePeak : 0.0;
        return DecoratedBox(
          decoration: BlockDecoration(
            borderRadius: widget.radius ?? context.shape.field,
            color: a == 0 ? null : t.accent.withValues(alpha: a * Alpha.wash),
          ),
          child: child,
        );
      },
    );
  }
}

/// The grey tag: `E3`, `Chapter 1`, `Now`.
class CxTag extends StatelessWidget {
  const CxTag(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return DecoratedBox(
      decoration: BlockDecoration(
        color: t.pressed,
        borderRadius: Radii.uneven(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
        child: Text(
          text,
          maxLines: 1,
          style: ts(t.typeScale.caption, t.muted, weight: Weight.strong),
        ),
      ),
    );
  }
}

/// A group label with a size at the right (`.cx-grp`).
class CxGroup extends StatelessWidget {
  const CxGroup(this.label, this.trailing, {super.key});

  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.hair,
        Space.lg,
        Space.hair,
        Space.xxs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              label,
              style: ts(t.typeScale.uiSmall, t.muted, weight: Weight.strong),
            ),
          ),
          if (trailing != null)
            Text(trailing!, style: ts(t.typeScale.uiSmall, t.faint)),
        ],
      ),
    );
  }
}

/// A quiet paragraph (`.cx-note`).
class CxNote extends StatelessWidget {
  const CxNote(this.text, {super.key, this.top = Space.md});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    final t = context.bb;
    return Padding(
      padding: EdgeInsets.fromLTRB(Space.hair, top, Space.hair, Space.xxs),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: KitSizes.noteMaxWidth),
        child: Text(
          text,
          style: ts(t.typeScale.ui, t.muted, weight: Weight.regular),
        ),
      ),
    );
  }
}
