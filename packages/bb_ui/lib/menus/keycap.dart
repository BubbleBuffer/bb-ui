import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// A small key label in a box: a shortcut such as "Ctrl+N", or "Esc". A
/// [raised] one is a single key of a chord: a filled chip with a heavier
/// bottom edge, as in `KeyChord`.
class Keycap extends StatelessWidget {
  const Keycap(this.label, {super.key, this.color, this.raised = false});
  final String label;
  final Color? color;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = color;
    // On a fill or a tinted row the box follows the label's ink, so it stays
    // visible in both themes.
    final edge = raised || ink == null
        ? c.thread
        : ink.withValues(alpha: Alpha.wash);
    final fg = color ?? (raised ? c.textPrimary : c.textTertiary);
    return DecoratedBox(
      decoration: BlockDecoration(
        color: raised ? c.bgTertiary : null,
        border: Border.all(color: edge),
        borderRadius: BorderRadius.circular(Radii.sm),
        boxShadow: raised
            ? [
                BoxShadow(
                  color: c.threadStrong,
                  offset: const Offset(0, Stroke.regular),
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.xs,
          vertical: Space.hair,
        ),
        child: Text(
          label,
          maxLines: 1,
          style: ts(
            context.type.uiSmall,
            fg,
            weight: Weight.regular,
            mono: true,
          ),
        ),
      ),
    );
  }
}
