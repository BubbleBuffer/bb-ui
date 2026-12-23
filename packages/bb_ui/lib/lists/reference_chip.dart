// An inline reference chip: a colour dot and a short label, set in a sentence.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../tokens.dart';
import '../layout/layout.dart';

/// A small label with a colour dot, for a place in running text. Tapping it
/// (when [intent] is set) runs it.
class ReferenceChip extends StatelessWidget {
  const ReferenceChip({
    super.key,
    this.label,
    this.segments = const [],
    required this.colour,
    this.intent,
  });
  final String? label;
  final List<String> segments;
  final Color colour;
  final Intent? intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final control = ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      label: label ?? segments.join(' › '),
      child: Hover(
        radius: Radii.sm,
        onTap: intentHandler(context, intent),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.xs,
          vertical: Space.hair,
        ),
        background: c.bgSecondary,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: Sizes.dot,
              height: Sizes.dot,
              decoration: BlockDecoration(
                color: colour,
                shape: BoxShape.circle,
              ),
            ),
            const Gap(Space.xs),
            Flexible(
              child: Text(
                label ?? segments.join(' › '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(context.type.uiSmall, c.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
    return Opacity(
      opacity: intent != null && intentHandler(context, intent) == null
          ? Alpha.muted
          : 1,
      child: control,
    );
  }
}
