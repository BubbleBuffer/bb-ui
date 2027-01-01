// A tree row on the web: a link or a button, its chevron a button of its own.
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../tokens.dart';
import 'tree_row.dart';

// The keys a press was made with are not told, and the arrow keys do not open
// or close a row.

// A row with trailing actions is an error here, so there is nothing to keep in
// view.
// Not on the web, TreeRow: trailingAlwaysVisible
Widget webTreeRow(BuildContext context, TreeRow row) {
  if (row.onRename != null ||
      row.onSecondaryTap != null ||
      row.trailing.isNotEmpty) {
    throw UnsupportedError('TreeRow.onRename, onSecondaryTap or trailing');
  }
  final c = context.colors;
  final m = context.metrics;
  final chevron = ControlSize.xs.height;
  final expanded = row.expanded;
  final lead =
      row.leading ??
      (row.icon == null
          ? null
          : Icon20(
              row.icon!,
              size: m.iconSmall,
              color: row.selected ? c.accentInk : c.iconSecondary,
            ));

  final press = Pressable(
    intent: row.intent?.call(const TreeRowPress()),
    control: TreeRow,
    controlKey: row.key,
    touchTarget: false,
    isValue: true,
    label: row.label,
    semanticLabel: row.semanticLabel,
    linkUrl: row.linkUrl,
    selected: row.selected,
    expanded: expanded,
    selectedColor: c.bgSelectedBlock,
    borderRadius: context.shape.ctl,
    lift: 0,
    builder: (context, state) => Padding(
      padding: EdgeInsets.only(
        left: Space.xs + row.depth * Space.lg,
        right: Space.xs,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: m.row.height),
        child: Row(
          children: [
            SizedBox(width: chevron, height: chevron),
            if (lead != null) ...[const Gap(Space.hair), lead],
            const Gap(Space.xs),
            Expanded(
              child: Text(
                row.label,
                maxLines: row.maxLines,
                overflow: TextOverflow.ellipsis,
                style: ts(
                  context.type.uiSmall,
                  c.textPrimary,
                  weight: row.selected ? Weight.strong : Weight.regular,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  return Stack(
    // Nothing here stands outside, and the row's focus ring does: Flutter's
    // Stack clips only what is placed past it.
    clipBehavior: Clip.none,
    children: [
      press,
      if (row.selected)
        Positioned(
          left: 0,
          top: Space.xxs,
          bottom: Space.xxs,
          child: IgnorePointer(
            child: Container(
              width: Stroke.seam,
              height: double.infinity,
              decoration: BlockDecoration(
                color: c.accent,
                borderRadius: Radii.pill,
              ),
            ),
          ),
        ),
      if (expanded != null)
        Positioned(
          left: Space.xs + row.depth * Space.lg,
          top: 0,
          bottom: 0,
          child: Center(
            widthFactor: 1,
            child: Pressable(
              key: row.chevronKey,
              intent: row.onToggleExpanded == null
                  ? null
                  : Run(row.onToggleExpanded!, id: 'tree-row-chevron'),
              control: TreeRow,
              isValue: true,
              touchTarget: false,
              label: '${expanded ? 'Collapse' : 'Expand'} ${row.label}',
              semanticLabel: '${expanded ? 'Collapse' : 'Expand'} ${row.label}',
              borderRadius: context.shape.ctl,
              lift: 0,
              builder: (context, state) => SizedBox(
                width: chevron,
                height: chevron,
                child: Center(
                  child: Icon20(
                    expanded ? Ico.chevronDown : Ico.chevronRight,
                    size: IconSize.xs,
                    color: c.iconSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
