import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../status/spinner.dart';
import '../tokens.dart';

/// The shared task box used by Today, the editor and database cells.
///
/// With an [intent] it takes up the theme's target height (44 px) in the layout
/// by touch, more than it draws, so a row around it needs no padding of its own
/// for that. A read-only box is only as tall as it looks.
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
  /// disabled (half strength, checked or not still readable). With a [Run]
  /// that returns a future it shows a spinner until that is done.
  final Intent Function(bool checked)? intent;
  final Color? fill, ink;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      intent: intent?.call(!checked),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      checked: checked,
      touchTarget: intent != null,
      wideTarget: false,
      borderRadius: context.shape.ctl,
      builder: (context, state) {
        final on = state.enabled || state.busy;
        return Opacity(
          opacity: on || intent == null ? 1 : Alpha.muted,
          child: AnimatedContainer(
            duration: Motion.of(context).fast,
            curve: Motion.settle,
            width: size,
            height: size,
            decoration: BlockDecoration(
              color: checked ? (fill ?? c.accent) : null,
              borderRadius: context.shape.ctl,
              border: Border.all(
                color: on ? c.edge : c.threadStrong,
                width: Stroke.bold,
              ),
            ),
            child: state.busy
                ? Spinner(
                    size: IconSize.sm,
                    color: checked ? ink ?? c.onAccent : c.iconTertiary,
                  )
                : checked
                ? Icon20(
                    Ico.check,
                    size: IconSize.sm,
                    color: ink ?? c.onAccent,
                    mono: true,
                  )
                : null,
          ),
        );
      },
    );
  }
}
