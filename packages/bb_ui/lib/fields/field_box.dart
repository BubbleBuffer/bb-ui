// The inside of a framed field: what is before the text, the text, and what is
// after it. Shared by Field and SearchField.

import 'package:flutter/widgets.dart';

import '../layout/layout.dart';
import '../tokens.dart';
import 'fields.dart';

/// A [FieldFrame] around [input], with [leading] and [trailing] inside it. It
/// is [height] tall and grows with the text. A tap anywhere in it goes to the
/// text, and a tap on [trailing] does not take the focus away.
class FieldBox extends StatelessWidget {
  const FieldBox({
    super.key,
    required this.height,
    required this.padding,
    required this.gap,
    required this.focusNode,
    required this.input,
    this.leading,
    this.trailing,
    this.danger = false,
  });

  final double height, gap;
  final EdgeInsetsGeometry padding;
  final FocusNode focusNode;
  final Widget input;
  final Widget? leading, trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(
    child: GestureDetector(
      excludeFromSemantics: true,
      onTap: focusNode.requestFocus,
      child: FieldFrame(
        minHeight: height,
        padding: padding,
        danger: danger,
        child: Row(
          children: [
            if (leading != null) ...[leading!, Gap(gap)],
            Expanded(key: const ValueKey(PlainField), child: input),
            if (trailing != null) ...[
              Gap(gap),
              // A button in the field never makes it taller.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: height - 2 * Stroke.bold,
                ),
                child: trailing,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
