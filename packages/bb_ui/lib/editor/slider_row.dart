import 'package:flutter/widgets.dart';

import '../layout/layout.dart';
import '../tokens.dart';
import 'slider.dart';

/// A `BbSlider` with its [label] and value above it, for a row in a card or a
/// panel. The arguments are the slider's own.
class SliderRow extends StatelessWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.intent,
    required this.format,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.onChangeEnd,
    this.onChangeCancel,
    this.sliderKey,
  });
  final String label;
  final double value, min, max;
  final int? divisions;

  /// How the value is written, and read out: "40 %", "1.5 s".
  final String Function(double value) format;

  /// The Intent for a new value; with no enabled Action for it the slider is
  /// disabled.
  final Intent Function(double value)? intent;
  final ValueChanged<double>? onChangeEnd, onChangeCancel;

  /// Placed on the slider, for tests and agents.
  final Key? sliderKey;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The slider says both.
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: ts(ty.item, c.textPrimary, weight: Weight.regular),
                  ),
                ),
                const Gap(Space.md),
                Text(
                  format(value),
                  style: ts(ty.ui, c.textSecondary, weight: Weight.strong)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
          BbSlider(
            key: sliderKey,
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            semanticLabel: label,
            semanticFormatter: format,
            intent: intent,
            onChangeEnd: onChangeEnd,
            onChangeCancel: onChangeCancel,
          ),
        ],
      ),
    );
  }
}
