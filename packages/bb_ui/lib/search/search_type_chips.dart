// The filter chips of a search panel: a wrapped row of pills, the selected ones
// filled. What a chip means, and what its tap does, is the host's.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icons.dart';
import '../foundation/hover.dart';
import '../tokens.dart';
import 'search_result.dart';
import '../layout/layout.dart';

/// A wrapped row of [chips]. Each is keyed `search-type-<id>`.
class SearchTypeChips extends StatelessWidget {
  const SearchTypeChips({super.key, required this.chips});
  final List<SearchTypeChip> chips;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.xs,
    runSpacing: Space.xs,
    children: [
      for (final chip in chips)
        _TypeChip(
          key: ValueKey('search-type-${chip.id}'),
          label: chip.label,
          selected: chip.selected,
          removable: chip.removable,
          intent: chip.intent,
        ),
    ],
  );
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.intent,
    required this.removable,
  });
  final String label;
  final bool selected;
  final Intent intent;

  /// Whether the chip ends with a close mark (its tap removes the value).
  final bool removable;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final m = context.touch;
    final ink = selected ? c.bgPrimary : c.textSecondary;
    final control = ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      label: label,
      child: Semantics(
        button: true,
        selected: selected,
        child: Hover(
          onTap: intentHandler(context, intent),
          borderRadius: Radii.pill,
          background: selected ? c.textPrimary : c.bgElevated,
          hoverBackground: selected ? c.textPrimary : null,
          pressedBackground: selected ? c.textPrimary : null,
          border: Border.all(
            color: selected ? c.textPrimary : c.edge,
            width: Stroke.regular,
          ),
          depth: Space.hair,
          // The chosen one stays pushed in.
          held: selected && !removable,
          padding: const EdgeInsets.symmetric(horizontal: Space.md),
          // No alignment here: an aligned Container fills the Wrap's width, and
          // each chip would then take its own row.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  context.metrics.target.height -
                  Space.hair -
                  Stroke.regular * 2,
            ),
            // Centred at the content's own width, so the pill keeps its minimum
            // height without stretching across the Wrap.
            child: Center(
              widthFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: ts(
                      m ? ty.ui : ty.uiSmall,
                      ink,
                      weight: Weight.strong,
                    ),
                  ),
                  if (removable) ...[
                    const Gap(Space.xxs),
                    Icon20(Ico.close, size: IconSize.xs, color: ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Opacity(
      opacity: intentHandler(context, intent) == null ? Alpha.muted : 1,
      child: control,
    );
  }
}
