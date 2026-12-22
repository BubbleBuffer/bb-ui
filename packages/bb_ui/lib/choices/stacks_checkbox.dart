import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../icons/icons.dart';
import '../tokens.dart';

/// The shared task box used by Today, the editor and database cells.
class StacksCheckbox extends StatelessWidget {
  const StacksCheckbox({
    super.key,
    required this.checked,
    this.size = Sizes.checkbox,
    this.intent,
    this.fill,
    this.ink,
  });
  final bool checked;
  final double size;

  /// The Intent for the new checked state; null draws a read-only box, in its
  /// normal look. With no enabled Action for it the box is inert and drawn
  /// disabled (half strength, checked or not still readable).
  final Intent Function(bool checked)? intent;
  final Color? fill, ink;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = valueHandler<bool>(context, intent, !checked);
    return ControlMark(
      intent: intent?.call(!checked),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      child: Semantics(
        checked: checked,
        child: Opacity(
          opacity: intent != null && change == null ? Alpha.muted : 1,
          child: Hover(
            onTap: change == null ? null : () => change(!checked),
            borderRadius: context.shape.ctl,
            child: AnimatedContainer(
              duration: Motion.of(context).fast,
              curve: Motion.settle,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: checked ? (fill ?? c.accent) : null,
                borderRadius: context.shape.ctl,
                border: Border.all(
                  color: checked ? (fill ?? c.accent) : c.threadStrong,
                  width: Stroke.regular,
                ),
              ),
              child: checked
                  ? Icon20(
                      Ico.check,
                      size: IconSize.sm,
                      color: ink ?? c.accentInk,
                      mono: true,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
