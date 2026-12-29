// One row of a list of devices: leading icon tile, name with a status, an
// identifier and meta line, and a trailing action.

import 'package:flutter/widgets.dart';

import '../icons/icons.dart';
import '../tokens.dart';
import '../layout/layout.dart';
import '../foundation/pressable.dart';

/// A device or machine in a list.
///
/// [title] is the name, [status] sits after it (a `StatusPill`), [id] is an
/// identifier in monospace, [meta] are short facts on the line below, and
/// [trailing] is the row's action (a button or an overflow menu). The whole
/// row taps when [intent] is set; the trailing widget takes its own taps.
/// A [selected] row has the accent seam on its left edge and a raised tile.
/// A [framed] row is a bordered block; [accent] draws its icon tile, and the
/// border of a framed one, in the accent colour.
class DeviceRow extends StatelessWidget {
  const DeviceRow({
    super.key,
    required this.icon,
    required this.title,
    this.status,
    this.id,
    this.meta = const [],
    this.trailing,
    this.selected = false,
    this.framed = false,
    this.accent = false,
    this.semanticLabel,
    this.intent,
  });
  final Ico icon;
  final String title;
  final Widget? status;
  final String? id;
  final List<String> meta;
  final Widget? trailing;
  final bool selected;
  final bool framed;
  final bool accent;

  /// Read instead of the [title]; the rest of the row is read as it is.
  final String? semanticLabel;
  final Intent? intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final tile = Container(
      width: Sizes.tile,
      height: Sizes.tile,
      decoration: BlockDecoration(
        color: accent
            ? c.accent
            : selected
            ? c.textPrimary
            : c.bgHover,
        borderRadius: context.shape.field,
      ),
      child: Center(
        child: Icon20(
          icon,
          size: IconSize.xl,
          color: accent
              ? c.onAccent
              : selected
              ? c.bgPrimary
              : c.iconSecondary,
          mono: accent,
        ),
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.xxs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              title,
              semanticsLabel: semanticLabel,
              style: tsDisplay(context.type.title, c.textPrimary),
            ),
            ?status,
          ],
        ),
        if (id != null) ...[
          const Gap(Space.hair),
          Text(
            id!,
            style: ts(
              context.type.uiSmall,
              c.textSecondary,
              mono: true,
              weight: Weight.regular,
            ),
          ),
        ],
        if (meta.isNotEmpty) ...[
          const Gap(Space.hair),
          Wrap(
            spacing: Space.md,
            children: [
              for (final m in meta)
                Text(
                  m,
                  style: ts(ty.uiSmall, c.textTertiary, weight: Weight.regular),
                ),
            ],
          ),
        ],
      ],
    );
    // A framed row keeps its own fill under the hover and press washes.
    Color? over(Color wash) =>
        framed ? Color.alphaBlend(wash, c.bgElevated) : null;
    return Stack(
      children: [
        Pressable(
          intent: intent,
          control: DeviceRow,
          controlKey: key,
          touchTarget: false,
          label: title,
          icon: icon,
          selected: selected,
          selectedColor: over(c.bgHover) ?? c.bgHover,
          hoverBackground: over(c.bgHover),
          pressedBackground: over(c.bgPressed),
          background: framed ? c.bgElevated : null,
          border: framed
              ? Border.all(
                  color: accent ? c.accent : c.edge,
                  width: Stroke.hair,
                )
              : null,
          borderRadius: framed ? context.shape.panel : context.shape.ctl,
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.md,
            Space.md,
            Space.md,
          ),
          builder: (context, state) => Opacity(
            opacity: intent != null && !state.enabled ? Alpha.muted : 1,
            // The action goes under the text only when the two no longer fit
            // side by side, at this width and text size.
            child: Row(
              children: [
                tile,
                const Gap(Space.md),
                Expanded(
                  child: trailing == null
                      ? body
                      : InlineOrStacked(main: body, trailing: trailing!),
                ),
              ],
            ),
          ),
        ),
        if (selected)
          Positioned(
            left: 0,
            top: Space.sm,
            bottom: Space.sm,
            child: IgnorePointer(
              child: Container(
                width: Stroke.seam,
                decoration: BlockDecoration(
                  color: c.accent,
                  borderRadius: Radii.pill,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
