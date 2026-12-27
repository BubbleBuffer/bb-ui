import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/motion.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';
import '../lantern.dart';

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

/// An artwork whose state, loop and action are there to try. The loop is off at
/// first, so that a picture of it is always the same.
class _MovingArt extends StatefulWidget {
  const _MovingArt();

  @override
  State<_MovingArt> createState() => _MovingArtState();
}

class _MovingArtState extends State<_MovingArt> {
  final _controller = MotionArtController();
  bool _lit = true;
  bool _sways = false;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: Space.xl,
    children: [
      MotionArtView(
        art: lantern,
        state: _lit ? 'lit' : 'off',
        loop: _sways ? 'sway' : null,
        controller: _controller,
        semanticLabel: 'A lantern',
        height: Chrome.artHeight,
      ),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.sm,
        children: [
          Toggle(
            value: _lit,
            label: 'Lit',
            intent: (value) => Run(() => setState(() => _lit = value)),
          ),
          Toggle(
            value: _sways,
            label: 'Sways',
            intent: (value) => Run(() => setState(() => _sways = value)),
          ),
          Button.secondary(
            label: 'Flare',
            intent: Run(() => _controller.play('flare')),
          ),
        ],
      ),
    ],
  );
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
        'Filled',
        Icon20(
          Ico.star,
          size: IconSize.xxl,
          color: context.colors.accent,
          filled: true,
        ),
      ),
      Example(
        'On an accent and disabled',
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.sm,
          children: [
            for (final color in [
              context.colors.accentInk,
              context.colors.textDisabled,
            ])
              Icon20(Ico.lock, size: IconSize.xl, color: color),
          ],
        ),
      ),
    ]),
    summary:
        'A named icon at a chosen size, with apricot details in plain '
        'ink.',
  ),
  CatalogEntry(
    'MotionArtView',
    (context, _) => Examples([
      const Example('State, loop and action', _MovingArt()),
      Example(
        'Other ink and accent',
        MotionArtView(
          art: lantern,
          height: Chrome.artHeight,
          ink: context.colors.accent,
          accent: context.colors.textTertiary,
        ),
      ),
    ]),
    also: const ['MotionArt', 'MotionArtController', 'MotionArtTouch'],
    summary:
        'An artwork from a JSON file that moves between states, plays '
        'actions and repeats loops.',
  ),
]);
