import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

void _nothing() {}

class _Swipe extends StatefulWidget {
  const _Swipe();

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stage(
      width: Widths.dialog,
      height: Sample.shortFrame,
      child: MobileNavigationGesture(
        onUpdate: (details) => setState(() => _dx += details.delta.dx),
        onEnd: (_) => setState(() => _dx = 0),
        onCancel: () => setState(() => _dx = 0),
        child: Transform.translate(
          offset: Offset(_dx, 0),
          child: ColoredBox(
            color: c.bgElevated,
            child: Center(
              child: Text(
                _dx == 0 ? 'Swipe sideways' : 'Swiping',
                style: ts(context.type.ui, c.textSecondary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final navigationSection = CatalogSection('navigation', 'Navigation and focus', [
  CatalogEntry(
    'Hover',
    (context, _) {
      final c = context.colors;
      Widget label(String text) => Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(text, style: ts(context.type.ui, c.textPrimary)),
      );
      return Examples([
        Example('Default', Hover(onTap: _nothing, child: label('Hover me'))),
        Example(
          'Selected',
          Hover(onTap: _nothing, selected: true, child: label('Selected')),
        ),
        Example(
          'Lift and border',
          Hover(
            onTap: _nothing,
            lift: Sample.lift,
            background: c.bgElevated,
            border: Border.all(color: c.border),
            child: label('Raised'),
          ),
        ),
        Example('Not tappable', Hover(child: label('Static'))),
      ]);
    },
    summary:
        'Wraps any content with consistent hover, press and focus feedback.',
  ),
  CatalogEntry(
    'BlockCard',
    (context, _) {
      Widget label(String text) =>
          Text(text, style: ts(context.type.ui, context.colors.textPrimary));
      return Examples([
        Example(
          'Default',
          BlockCard(
            padding: const EdgeInsets.all(Space.lg),
            child: label('A raised card'),
          ),
        ),
        Example(
          'With ears',
          Padding(
            padding: const EdgeInsets.only(top: Blocks.earRise),
            child: BlockCard(
              ears: true,
              padding: const EdgeInsets.all(Space.lg),
              child: label('Waiting for you'),
            ),
          ),
        ),
        Example(
          'In a tone',
          BlockCard(
            tone: Tone.moss,
            padding: const EdgeInsets.all(Space.lg),
            child: label('A card in moss'),
          ),
        ),
      ]);
    },
    also: const ['BlockClip'],
    summary:
        'A raised card with cut corners, an outline and a visible side. Ears '
        'mark one that waits for an answer.',
  ),
  CatalogEntry(
    'DpadScope',
    (context, _) => Examples([
      Example(
        'Focus group',
        DpadScope(
          onBack: _nothing,
          child: Row(
            spacing: Space.xl,
            children: [
              for (final name in const ['One', 'Two', 'Three'])
                DpadFocus(
                  onActivate: _nothing,
                  borderRadius: Radii.field,
                  child: Padding(
                    padding: const EdgeInsets.all(Space.md),
                    child: Text(
                      name,
                      style: ts(context.type.ui, context.colors.textPrimary),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ]),
    also: const ['DpadFocus'],
    summary:
        'Lets a D-pad remote move focus with arrows, activate with OK and '
        'go back.',
  ),
  CatalogEntry(
    'MobileNavigationGesture',
    (context, _) => const Examples([Example('Swipe', _Swipe())]),
    summary:
        'Detects a sideways swipe for mobile back navigation without '
        'stealing inner scrolls.',
  ),
]);
