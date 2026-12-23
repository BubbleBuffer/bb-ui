// A thin bar for work with a known or unknown amount left, such as a file
// transfer: determinate or indeterminate, with progress semantics.

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The share of the track the sliding segment of an indeterminate bar covers.
const _segmentShare = 0.35;
const _percentScale = 100;

/// A horizontal progress bar. Give [value] (0 to 1) for a determinate bar;
/// leave it null for an indeterminate one, where a segment slides along the
/// track (it rests when the platform asks for reduced motion).
///
/// The bar reports `value` through semantics as a percentage, and
/// [semanticLabel] names what is in progress ("Uploading").
class ProgressBar extends StatefulWidget {
  const ProgressBar({
    super.key,
    this.value,
    this.semanticLabel,
    this.color,
    this.trackColor,
    this.height = Space.xs,
    this.borderRadius = Radii.pill,
  }) : assert(value == null || (value >= 0 && value <= 1));

  /// The fraction done, from 0 to 1; null when the amount is unknown.
  final double? value;

  /// What the bar measures, for assistive technology.
  final String? semanticLabel;

  /// The fill colour; the accent colour when null.
  final Color? color;

  /// The track behind the fill; `bgPressed` when null.
  final Color? trackColor;

  /// The bar's thickness.
  final double height;

  /// The corners of the track and the fill.
  final BorderRadius borderRadius;

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar>
    with SingleTickerProviderStateMixin {
  late final _ctl = AnimationController(vsync: this, duration: Motion.spin * 2);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = widget.color ?? c.accent;
    final value = widget.value;
    final moving = value == null && !MediaQuery.disableAnimationsOf(context);
    if (moving && !_ctl.isAnimating) _ctl.repeat();
    if (!moving && _ctl.isAnimating) _ctl.stop();
    return Semantics(
      label: widget.semanticLabel,
      value: value == null ? null : '${(value * _percentScale).round()}%',
      child: ExcludeSemantics(
        child: BlockClip(
          borderRadius: widget.borderRadius,
          child: SizedBox(
            height: widget.height,
            child: ColoredBox(
              color: widget.trackColor ?? c.bgPressed,
              child: AnimatedBuilder(
                animation: _ctl,
                builder: (context, _) {
                  final bar = DecoratedBox(
                    decoration: BlockDecoration(
                      color: fill,
                      borderRadius: widget.borderRadius,
                    ),
                  );
                  if (value != null) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value,
                        heightFactor: 1,
                        child: bar,
                      ),
                    );
                  }
                  // The segment enters from beyond the left edge and leaves
                  // beyond the right; at rest it sits at the left.
                  final t = moving ? _ctl.value : 0.0;
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: FractionalTranslation(
                      translation: Offset(
                        (t * (1 + _segmentShare) -
                                (moving ? _segmentShare : 0)) /
                            _segmentShare,
                        0,
                      ),
                      child: FractionallySizedBox(
                        widthFactor: _segmentShare,
                        heightFactor: 1,
                        child: bar,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
