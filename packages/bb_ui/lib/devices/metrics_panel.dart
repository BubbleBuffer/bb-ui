// A panel of live measurements: a title, a trend line and label/value rows.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../buttons/buttons.dart';
import '../icons/icons.dart';
import '../tokens.dart';
import '../layout/layout.dart';

const _barGap = Space.hair;
const _minBarSlot = 2 * _barGap;
const _half = 0.5;
const _minBarHeight = 1.0;

/// One measurement: a [label] and its [value] in monospace.
class Metric {
  const Metric(this.label, this.value);
  final String label, value;
}

/// A trend line through [values], scaled to fit its box. A single value or
/// none draws nothing. With [bars] each value is a bar
/// from zero at the bottom; a value below zero draws as zero.
class Sparkline extends StatelessWidget {
  const Sparkline(
    this.values, {
    super.key,
    this.height = Sizes.sparkline,
    this.color,
    this.bars = false,
  });
  final List<double> values;
  final double height;
  final Color? color;
  final bool bars;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          values,
          color ?? context.colors.accent,
          bars: bars,
        ),
      ),
    ),
  );
}

/// A line needs two points; a single bar already shows a value.
const _minLinePoints = 2;

class _SparklinePainter extends CustomPainter {
  const _SparklinePainter(this.values, this.color, {required this.bars});
  final List<double> values;
  final Color color;
  final bool bars;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < (bars ? 1 : _minLinePoints)) return;
    var lo = values.first, hi = values.first;
    for (final v in values) {
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    final span = hi - lo == 0 ? 1.0 : hi - lo;
    if (bars) {
      // Bars start at zero, so their heights compare as the values do.
      final top = math.max(hi, 0.0);
      final slot = size.width / values.length;
      final gap = slot >= _minBarSlot ? _barGap : slot * _half;
      final barWidth = slot - gap;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      for (var i = 0; i < values.length; i++) {
        final normalized = top == 0 ? 0.0 : math.max(values[i], 0.0) / top;
        final barHeight = math.max(_minBarHeight, size.height * normalized);
        final x = i * slot + gap * _half;
        canvas.drawRect(
          Rect.fromLTWH(x, size.height - barHeight, barWidth, barHeight),
          paint,
        );
      }
      return;
    }
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      // Half a stroke of room above and below keeps the line unclipped.
      final y =
          size.height -
          Stroke.bold -
          (size.height - 2 * Stroke.bold) * (values[i] - lo) / span;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = Stroke.regular
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.color != color || old.values != values || old.bars != bars;
}

/// A corner panel of evidence: [title] with a [hint] at the end (a shortcut),
/// an optional trend ([trend] with its [trendCaption] and [trendValue]) and
/// the [metrics] as rows. It is meant to sit over live content, so it is
/// opaque.
class MetricsPanel extends StatelessWidget {
  const MetricsPanel({
    super.key,
    required this.title,
    required this.metrics,
    this.hint,
    this.trend = const [],
    this.trendCaption,
    this.trendValue,
    this.width = Widths.panel,
    this.intent,
  });
  final String title;
  final String? hint;
  final List<Metric> metrics;
  final List<double> trend;
  final String? trendCaption, trendValue;
  final double width;

  /// What the close button does; null draws no close button.
  final Intent? intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final mono = ts(context.type.caption, c.textSecondary, mono: true);
    return BlockCard(
      width: width,
      borderRadius: context.shape.ctl,
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.md,
        Space.lg,
        Space.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: ts(ty.uiSmall, c.textPrimary, weight: Weight.strong),
                ),
              ),
              if (hint != null)
                Text(hint!, style: mono.copyWith(color: c.textTertiary)),
              if (intent != null)
                Button.icon(
                  Ico.close,
                  glyph: IconSize.sm,
                  semanticLabel: 'Close',
                  intent: intent!,
                ),
            ],
          ),
          if (trend.length > 1) ...[
            const Gap(Space.sm),
            Sparkline(trend),
            if (trendCaption != null || trendValue != null) ...[
              const Gap(Space.xxs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      trendCaption ?? '',
                      style: mono.copyWith(color: c.textTertiary),
                    ),
                  ),
                  if (trendValue != null) Text(trendValue!, style: mono),
                ],
              ),
            ],
          ],
          const Gap(Space.sm),
          for (final m in metrics)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.hair),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      m.label,
                      style: mono.copyWith(color: c.textTertiary),
                    ),
                  ),
                  Text(m.value, style: mono.copyWith(color: c.textPrimary)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
