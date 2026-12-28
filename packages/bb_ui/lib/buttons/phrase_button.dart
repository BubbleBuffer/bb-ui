// A short phrase to press, as a small flat block.

import 'package:flutter/widgets.dart';

import '../foundation/pressable.dart';
import '../tokens.dart';

/// A word or a short phrase to press: a question to ask, or the blank in a
/// sentence that a press fills with the next choice. A small flat block, quieter
/// than a `Button`, which it does not replace: a dialog's or a form's actions
/// are Buttons.
///
/// A [label] that changes moves into place, unless motion is reduced.
///
/// ```dart
/// PhraseButton('What is new?', intent: Run(ask))
/// ```
class PhraseButton extends StatefulWidget {
  const PhraseButton(
    this.label, {
    super.key,
    required this.intent,
    this.size,
    this.width,
    this.style,
    this.semanticLabel,
  });

  final String label;
  final Intent? intent;

  /// The height; null is that of a dense control, and more by touch.
  final ControlSize? size;

  /// A width of its own, so that a sentence keeps its place while its blank
  /// changes; null fits the label.
  final double? width;

  /// The label's style; null is that of a control's label at reading weight.
  final TextStyle? style;

  /// Read instead of the label, when the label alone is not enough.
  final String? semanticLabel;

  @override
  State<PhraseButton> createState() => _PhraseButtonState();
}

class _PhraseButtonState extends State<PhraseButton>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(PhraseButton old) {
    super.didUpdateWidget(old);
    if (old.label == widget.label || Motion.of(context).reduced) return;
    _in
      ..value = 0
      ..animateTo(1, duration: Motion.fast, curve: Motion.ease);
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size =
        widget.size ?? (context.touch ? ControlSize.xl : ControlSize.dense);
    return Pressable(
      intent: widget.intent,
      control: PhraseButton,
      controlKey: widget.key,
      label: widget.label,
      semanticLabel: widget.semanticLabel,
      reachTarget: true,
      borderRadius: context.shape.field,
      background: c.bgPrimary,
      hoverBackground: c.bgHover,
      border: Border.all(color: c.edge, width: Stroke.regular),
      padding: EdgeInsets.symmetric(
        horizontal: widget.width == null ? Space.lg - Space.hair : 0,
      ),
      builder: (context, state) => SizedBox(
        width: widget.width == null ? null : widget.width! - Stroke.regular * 2,
        height: size.height - Stroke.regular * 2,
        child: Center(
          widthFactor: widget.width == null ? 1 : null,
          child: AnimatedBuilder(
            animation: _in,
            builder: (context, child) => Opacity(
              opacity: _in.value,
              child: Transform.translate(
                offset: Offset(0, Space.sm * (1 - _in.value)),
                child: child,
              ),
            ),
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  widget.style?.copyWith(
                    color: state.enabled ? null : c.textDisabled,
                  ) ??
                  ts(
                    context.type.ui,
                    state.enabled ? c.textPrimary : c.textDisabled,
                    weight: Weight.book,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}
