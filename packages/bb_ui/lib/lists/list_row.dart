// ListRow: one list or menu row, built on Pressable.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../layout/layout.dart';
import '../status/spinner.dart' show Spinner;
import '../menus/keycap.dart' show Keycap;
import '../foundation/pressable.dart';
import '../tokens.dart';

/// One list or menu row, built on `Pressable`. A normal row is the menu row:
/// icon or leading widget, label with an optional [detail] second line, and a
/// trailing slot. [tall] is the 48 px sheet look with gutter padding and a
/// check mark when [selected].
///
/// [icon] is a leading glyph and [leading] replaces it; [busy] shows a
/// `Spinner` in the leading slot, disables the row and keeps the enabled
/// colours, as `Button` does. [shortcut] is a trailing `Keycap`, drawn before
/// [trailing]. [danger] colours the label and icon for a destructive step.
///
/// [markAs] is for the kit's forwards only: it sets the type the control
/// inventory sees, so `MenuItem` and `SheetItem` keep their old names. A
/// direct [ListRow] marks as [ListRow].
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.label,
    required this.intent,
    this.icon,
    this.leading,
    this.detail,
    this.trailing,
    this.shortcut,
    this.selected = false,
    this.danger = false,
    this.quiet = false,
    this.busy = false,
    this.tall = false,
    this.tooltip,
    this.touchTarget = true,
    this.controlKey,
    this.markAs,
    this.enabled = true,
    this.firstLine = false,
    this.onHover,
    this.wrapHandler,
    this.semanticLabel,
  });

  /// The row's label.
  final String label;

  /// What a tap does. With no enabled Action for it the row is inert and
  /// drawn disabled.
  final Intent intent;

  /// A leading glyph.
  final Ico? icon;

  /// A leading widget; replaces [icon].
  final Widget? leading;

  /// A second, quieter line under the label.
  final String? detail;

  /// A trailing widget.
  final Widget? trailing;

  /// A shortcut drawn as a trailing `Keycap`, before [trailing].
  final String? shortcut;

  /// Whether the row is selected.
  final bool selected;

  /// Whether a destructive step colours the label and icon.
  final bool danger;

  /// Whether the label and icon are drawn in the quiet text colour.
  final bool quiet;

  /// Whether the row shows a `Spinner` in the leading slot and ignores taps.
  final bool busy;

  /// Whether the row uses the 48 px sheet look: gutter padding and a check
  /// mark when selected.
  final bool tall;

  /// Tooltip text.
  final String? tooltip;

  /// Whether touch density gives the control a target-sized hit area.
  final bool touchTarget;

  /// The key `ControlMark` reports; defaults to the widget's [key]. For the
  /// kit's forwards only, so a forward's key is not duplicated on its child.
  final Key? controlKey;

  /// The type `ControlMark.control` reports. For the kit's forwards only.
  final Type? markAs;

  /// False draws the row disabled and does not run [intent], whatever the
  /// Intent would resolve to. For the `MenuItem` forward only.
  final bool enabled;

  /// Whether [label] stands in for a missing page title (the page's first
  /// line): tertiary italics. For the `MenuItem` forward only.
  final bool firstLine;

  /// Called when a pointer enters the row. For the `MenuItem` forward only.
  final VoidCallback? onHover;

  /// Wraps the resolved handler before a tap runs it. For the `MenuItem`
  /// forward only.
  final VoidCallback Function(VoidCallback handler)? wrapHandler;

  /// Read by a screen reader instead of the label and trailing content.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    Widget press = Pressable(
      intent: intent,
      control: markAs ?? ListRow,
      controlKey: controlKey ?? key,
      label: label,
      semanticLabel: semanticLabel,
      icon: icon,
      selected: selected,
      busy: busy,
      touchTarget: touchTarget,
      enabled: enabled,
      wrapHandler: wrapHandler,
      tooltip: tooltip,
      shortcut: shortcut,
      radius: Radii.md,
      patch: context.colors.accent,
      padding: tall
          ? const EdgeInsets.symmetric(horizontal: Layout.gutter)
          : const EdgeInsets.symmetric(horizontal: Space.sm),
      builder: (lookContext, state) =>
          tall ? _tallLook(lookContext, state) : _look(lookContext, state),
    );
    if (onHover != null) {
      press = MouseRegion(onEnter: (_) => onHover!(), child: press);
    }
    return press;
  }

  Widget _look(BuildContext context, PressableState state) {
    final c = context.colors;
    final ty = context.type;
    final m = context.metrics;
    final on = state.enabled || state.busy;
    final color = !on
        ? c.textDisabled
        : danger
        ? c.palette.dangerInk
        : quiet
        ? c.textSecondary
        : null;
    final lead = state.busy
        ? Spinner(size: m.icon, color: color ?? c.iconPrimary)
        : leading ??
              (icon == null
                  ? null
                  : Icon20(icon!, size: m.icon, color: color ?? c.iconPrimary));
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: m.row.height),
      child: Row(
        children: [
          if (lead != null) ...[lead, Gap(m.iconGap)],
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: detail == null ? 0 : Space.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: firstLine
                        ? ts(
                            ty.item,
                            on ? c.textTertiary : c.textDisabled,
                            weight: Weight.regular,
                          ).copyWith(fontStyle: FontStyle.italic)
                        : ts(
                            ty.item,
                            color ?? c.textPrimary,
                            weight: Weight.regular,
                          ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        ty.uiSmall,
                        on ? c.textTertiary : c.textDisabled,
                        weight: Weight.regular,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (shortcut != null)
            Keycap(shortcut!, color: on ? null : c.textDisabled),
          if (shortcut != null && trailing != null) const Gap(Space.xs),
          ?trailing,
        ],
      ),
    );
  }

  Widget _tallLook(BuildContext context, PressableState state) {
    final c = context.colors;
    final on = state.enabled || state.busy;
    final color = !on
        ? c.textDisabled
        : danger
        ? c.palette.dangerInk
        : quiet
        ? c.textSecondary
        : null;
    final lead = state.busy
        ? Spinner(size: IconSize.xl, color: color ?? c.iconPrimary)
        : leading ??
              (icon == null
                  ? SizedBox(width: IconSize.xl.px)
                  : Icon20(
                      icon!,
                      size: IconSize.xl,
                      color: color ?? c.iconPrimary,
                    ));
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: ControlSize.xxl.height),
      child: Row(
        children: [
          lead,
          const Gap(Space.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: ts(context.type.body, color ?? c.textPrimary),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Text(
                    detail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(
                      context.type.uiSmall,
                      on ? c.textTertiary : c.textDisabled,
                      weight: Weight.regular,
                    ),
                  ),
              ],
            ),
          ),
          if (shortcut != null)
            Keycap(shortcut!, color: on ? null : c.textDisabled),
          if (shortcut != null && trailing != null) const Gap(Space.xs),
          ?trailing,
          if (selected) ...[
            if (shortcut != null || trailing != null) const Gap(Space.xs),
            Icon20(
              Ico.check,
              size: IconSize.md,
              color: on ? c.accentInk : c.textDisabled,
            ),
          ],
        ],
      ),
    );
  }
}
