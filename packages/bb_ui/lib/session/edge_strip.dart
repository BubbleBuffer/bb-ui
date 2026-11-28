// Chrome that hangs from the top edge of a full-screen surface: a small tab at
// rest and a strip of grouped controls when open.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../hover.dart';
import '../icons.dart';
import '../lines.dart';
import '../tokens.dart';
import '../layout.dart';

/// The corners of the tab and the strip: square where they meet the edge,
/// rounded where they hang free.
const _hanging = BorderRadius.only(
  bottomLeft: Radius.circular(Radii.sheet),
  bottomRight: Radius.circular(Radii.sheet),
);

BoxDecoration _surface(AppColors c) => BoxDecoration(
  color: c.bgElevated,
  borderRadius: _hanging,
  border: Border.all(color: c.border),
  boxShadow: c.seam,
);

/// The resting tab: a status [mark], the [label] (a name), a monospace
/// [value] (a latency) and a chevron. It is a button that opens the strip.
class EdgeTab extends StatelessWidget {
  const EdgeTab({
    super.key,
    required this.label,
    this.value,
    this.mark,
    this.opened = false,
    required this.intent,
  });
  final String label;
  final String? value;

  /// The colour of the dot before the label; no dot when null.
  final Color? mark;

  /// Whether the strip is open; turns the chevron.
  final bool opened;

  /// What a tap does (open or close the strip).
  final Intent intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      label: label,
      child: Semantics(
        button: true,
        label: value == null ? label : '$label, $value',
        expanded: opened,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: _surface(c),
          child: Hover(
            onTap: intentHandler(context, intent),
            borderRadius: _hanging,
            lift: 0,
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            child: SizedBox(
              height: ControlSize.sm.height,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mark != null) ...[
                    Container(
                      width: Sizes.dot,
                      height: Sizes.dot,
                      decoration: BoxDecoration(
                        color: mark,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const Gap(Space.sm),
                  ],
                  Text(
                    label,
                    style: ts(
                      context.type.uiSmall,
                      c.textSecondary,
                      weight: Weight.strong,
                    ),
                  ),
                  if (value != null) ...[
                    const Gap(Space.sm),
                    Text(
                      value!,
                      style: ts(
                        context.type.caption,
                        c.textPrimary,
                        mono: true,
                      ),
                    ),
                  ],
                  const Gap(Space.sm),
                  Icon20(
                    opened ? Ico.chevronUp : Ico.chevronDown,
                    size: IconSize.sm,
                    color: c.iconSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The open strip: [groups] side by side with a seam between each. Put a
/// connection group first and the leave action alone in the last group.
class EdgeStrip extends StatelessWidget {
  const EdgeStrip({super.key, required this.groups});
  final List<Widget> groups;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      child: Container(
        height: ControlSize.xl.height,
        padding: const EdgeInsets.symmetric(horizontal: Space.xs),
        decoration: _surface(c),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < groups.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: Space.xxs),
                  child: VLine(height: Space.xl),
                ),
              groups[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// A strip control: an [icon] with an optional [label], and a chevron when it
/// opens a popover ([menu]). [selected] marks the one whose popover is open
/// or whose state is on; [signal] draws the label in the accent colour for the
/// live state ("Captured").
class EdgeStripButton extends StatelessWidget {
  const EdgeStripButton({
    super.key,
    required this.icon,
    this.label,
    this.semanticLabel,
    this.selected = false,
    this.signal = false,
    this.menu = false,
    required this.intent,
  });
  final Ico icon;
  final String? label;

  /// The accessible name when there is no [label].
  final String? semanticLabel;
  final bool selected;
  final bool signal;
  final bool menu;

  /// What a tap does. With no enabled Action for it the button is inert.
  final Intent intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = signal ? c.accentText : c.textPrimary;
    return ControlMark(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      enabled: intentHandler(context, intent) != null,
      label: label,
      semanticLabel: semanticLabel,
      icon: icon,
      child: Semantics(
        button: true,
        selected: selected,
        label: label ?? semanticLabel,
        excludeSemantics: true,
        child: Hover(
          onTap: intentHandler(context, intent),
          selected: selected,
          selectedColor: c.bgPressed,
          radius: Radii.md,
          padding: EdgeInsets.symmetric(
            horizontal: label == null ? Space.xs : Space.md,
          ),
          child: SizedBox(
            height: ControlSize.md.height,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon20(
                  icon,
                  size: IconSize.md,
                  color: signal ? c.accentText : c.iconSecondary,
                ),
                if (label != null) ...[
                  const Gap(Space.xs),
                  Text(
                    label!,
                    style: ts(context.type.uiSmall, ink, weight: Weight.strong),
                  ),
                ],
                if (menu) ...[
                  const Gap(Space.xxs),
                  Icon20(
                    selected ? Ico.chevronUp : Ico.chevronDown,
                    size: IconSize.xs,
                    color: c.iconTertiary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
