// The parts fields share, not exported: the inside of a framed field (Field and
// SearchField), the label above a control and the lines below it (Field and
// Labelled), and Esc (Field and SearchField).

import 'package:flutter/services.dart';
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

/// Empties [controller] on Esc while the field in [child] has the focus. With no
/// text the key goes on, except for the rest of the press that emptied it.
class ClearOnEscape extends StatefulWidget {
  const ClearOnEscape({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onChanged,
    required this.child,
  });
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final Widget child;

  @override
  State<ClearOnEscape> createState() => _ClearOnEscapeState();
}

class _ClearOnEscapeState extends State<ClearOnEscape> {
  bool _cleared = false;

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    // Held down, the key must not close the panel right after.
    if (event is KeyRepeatEvent && _cleared) return KeyEventResult.handled;
    _cleared =
        event is KeyDownEvent &&
        widget.enabled &&
        widget.controller.text.isNotEmpty;
    if (!_cleared) return KeyEventResult.ignored;
    widget.controller.clear();
    widget.onChanged?.call('');
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    includeSemantics: false,
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: _key,
    child: widget.child,
  );
}

/// The lines below a control: the error in place of the hint, or after it.
class Below {
  const Below(String? hint, this.error, {required bool keepHint})
    : hint = error == null || keepHint ? hint : null;
  final String? hint, error;

  /// What a screen reader reads with the control.
  String? get spoken {
    final lines = [?hint, ?error];
    return lines.isEmpty ? null : lines.join('\n');
  }
}

/// The column itself. Its [child] says [label] and [below] to a screen reader,
/// so the texts are silent here, but for an error that appears.
class LabelledColumn extends StatelessWidget {
  const LabelledColumn({
    super.key,
    required this.label,
    required this.below,
    required this.child,
  });
  final String? label;
  final Below below;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final small = context.type.uiSmall;
    final Below(:hint, :error) = below;
    Widget line(String text, Color ink) => Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Text(text, style: ts(small, ink, weight: Weight.regular)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.xs),
            child: ExcludeSemantics(
              child: Text(
                label!,
                style: ts(small, c.textPrimary, weight: Weight.strong),
              ),
            ),
          ),
        child,
        if (hint != null) ExcludeSemantics(child: line(hint, c.textSecondary)),
        if (error != null)
          Semantics(
            container: true,
            liveRegion: true,
            child: line(error, c.palette.dangerInk),
          ),
      ],
    );
  }
}
