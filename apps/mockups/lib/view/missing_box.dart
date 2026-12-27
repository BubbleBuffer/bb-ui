import 'dart:ui' as ui;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../mockup_tokens.dart';

/// Stands for something the kit has no part for yet: a picture of it, or a
/// dashed area with its name.
class MissingBox extends StatelessWidget {
  const MissingBox(
    this.label, {
    super.key,
    this.height,
    this.picture,
    this.round = false,
  });

  final String label;
  final double? height;
  final ui.Image? picture;

  /// Cuts the middle of [picture] to a circle. Otherwise all of it shows.
  final bool round;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (picture != null) {
      final image = RawImage(
        image: picture,
        fit: round ? BoxFit.cover : BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
      return Semantics(
        image: true,
        label: label,
        child: SizedBox(
          height: height ?? BoardSizes.box,
          child: round
              ? Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipOval(child: image),
                  ),
                )
              : image,
        ),
      );
    }
    return CustomPaint(
      painter: _Dashes(c.borderStrong),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height ?? BoardSizes.box),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: ts(context.type.ui, c.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = Stroke.regular
      ..color = color;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(Stroke.hair),
          const Radius.circular(Radii.md),
        ),
      );
    for (final ui.PathMetric line in outline.computeMetrics()) {
      const step = BoardSizes.dash + BoardSizes.dashGap;
      for (var at = 0.0; at < line.length; at += step) {
        canvas.drawPath(line.extractPath(at, at + BoardSizes.dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
