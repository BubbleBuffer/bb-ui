import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../choices/settings_controls.dart';
import '../foundation/pressable.dart';
import '../layout/layout.dart';
import '../layout/lines.dart';
import '../tokens.dart';

/// A section title ("Sync") with a hairline below. A [primary] heading
/// names the whole section; on a compact screen the top bar shows that
/// instead. An [action] (a button such as "Add") sits at the right end of the
/// title line, which grows to the action's height.
class SettingsHeading extends StatelessWidget {
  const SettingsHeading(
    this.text, {
    super.key,
    this.top = 0,
    this.primary = false,
    this.action,
  });
  final String text;
  final double top;
  final bool primary;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (primary && context.windowSizeClass.isCompact) {
      return const SizedBox(height: Space.xxs);
    }
    final title = Text(
      text,
      style: primary
          ? tsDisplay(context.type.h3, c.textPrimary)
          : ts(context.type.body, c.textPrimary, weight: Weight.strong),
    );
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (action == null)
            title
          else
            Row(
              children: [
                Expanded(child: title),
                const Gap(Space.md),
                action!,
              ],
            ),
          const Gap(Space.md),
          HLine(color: c.border),
          const Gap(Space.lg),
        ],
      ),
    );
  }
}

/// One setting: label and description on the left, [trailing] on the right.
/// On mobile the trailing control goes below when [stack] is set.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.label,
    this.description,
    this.trailing,
    this.stack = false,
  });
  final String label;
  final String? description;
  final Widget? trailing;
  final bool stack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: ts(ty.item, c.textPrimary, weight: Weight.regular)),
        if (description != null) ...[
          const Gap(Space.hair),
          Text(
            description!,
            style: ts(ty.uiSmall, c.textSecondary, weight: Weight.regular),
          ),
        ],
      ],
    );
    if (trailing == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: text,
      );
    }
    if (stack) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [text, const Gap(Space.md), trailing!],
        ),
      );
    }
    final toggle = trailing;
    const space = EdgeInsets.symmetric(vertical: Space.sm);
    // Under a finger a switch brings room of its own above and below, so the
    // row's space goes around the text only and does not add to it.
    final roomy = toggle is Toggle && context.touch;
    final row = Padding(
      padding: roomy ? EdgeInsets.zero : space,
      // The control keeps its own width at the right edge while the label
      // still fits beside it; on a narrow row or with large text it moves
      // under the label instead of squeezing it or overflowing.
      child: InlineOrStacked(
        main: roomy ? Padding(padding: space, child: text) : text,
        trailing: trailing!,
        gap: Space.lg,
        runGap: Space.md,
      ),
    );
    if (toggle is! Toggle ||
        toggle.pending ||
        intentHandler(context, toggle.intent(!toggle.value)) == null) {
      return row;
    }
    // The whole row throws its switch. Keys and screen readers use the switch
    // itself.
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () => Pressable.pressIn(context),
        child: row,
      ),
    );
  }
}
