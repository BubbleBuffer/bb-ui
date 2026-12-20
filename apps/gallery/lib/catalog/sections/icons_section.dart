import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

/// Every [Ico], with its name, filtered by the search.
class _IconGrid extends StatelessWidget {
  const _IconGrid(this.query);

  final String query;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // A query that names the entry itself shows every icon.
    final all = 'ico'.contains(query) || 'icon20'.contains(query);
    final shown = [
      for (final icon in Ico.values)
        if (all || icon.name.toLowerCase().contains(query)) icon,
    ];
    if (shown.isEmpty) {
      return Text(
        'No icon matches',
        style: ts(context.type.ui, c.textTertiary),
      );
    }
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        for (final icon in shown)
          SizedBox(
            width: Chrome.iconCell,
            height: Chrome.iconCellHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: Space.xs,
              children: [
                Icon20(icon, size: IconSize.xl, color: c.textPrimary),
                Text(
                  icon.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context.type.micro, c.textSecondary, mono: true),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

final iconsSection = CatalogSection('icons', 'Icons', [
  CatalogEntry(
    'Ico',
    (context, query) => Example(
      'Default',
      SizedBox(
        width: Widths.content,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: Heights.list),
          child: SingleChildScrollView(primary: false, child: _IconGrid(query)),
        ),
      ),
    ),
    searchNames: () => [for (final icon in Ico.values) icon.name],
    summary:
        'The set of named icons the app uses for buttons, fields and '
        'markers.',
  ),
  CatalogEntry(
    'Icon20',
    (context, _) => Examples([
      for (final size in IconSize.values)
        Example(
          'size ${size.name}',
          Icon20(Ico.star, size: size, color: context.colors.textPrimary),
        ),
      Example(
        'Stroke hair',
        Icon20(
          Ico.star,
          size: IconSize.xxl,
          stroke: Stroke.hair,
          color: context.colors.textPrimary,
        ),
      ),
      Example(
        'Stroke bold',
        Icon20(
          Ico.star,
          size: IconSize.xxl,
          stroke: Stroke.bold,
          color: context.colors.textPrimary,
        ),
      ),
    ]),
    summary: 'A named icon drawn at a chosen size and line weight.',
  ),
  CatalogEntry(
    'LucideIcon',
    (context, _) => Examples([
      Example(
        'Outline',
        LucideIcon(
          icoGlyphs[Ico.star]!.$2,
          size: IconSize.xxl.px,
          color: context.colors.textPrimary,
        ),
      ),
      Example(
        'Filled',
        LucideIcon(
          icoGlyphs[Ico.star]!.$2,
          size: IconSize.xxl.px,
          color: context.colors.accent,
          fill: lucideStarFill,
        ),
      ),
    ]),
    summary: 'A single Lucide glyph, optionally filled under its outline.',
  ),
]);
