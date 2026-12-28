import 'package:flutter/widgets.dart';

import '../layout/layout.dart';
import '../tokens.dart';
import 'slider.dart';

/// A `BbSlider` in a [LabelledRow] with its [label] and value above it, for a row
/// in a card or a panel. The arguments are the slider's own.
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: LabelledRow(
        label: label,
        value: format(value),
        style: ts(
          context.type.item,
          context.colors.textPrimary,
          weight: Weight.regular,
        ),
        minControl: double.infinity,
        // The slider's own height keeps it apart from its name.
        gap: 0,
        control: (name) => BbSlider(
          key: sliderKey,
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          semanticLabel: name,
          semanticFormatter: format,
          intent: intent,
          onChangeEnd: onChangeEnd,
          onChangeCancel: onChangeCancel,
        ),
      ),
    );
  }
}
