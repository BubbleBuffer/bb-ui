import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_state.dart';
import '../catalog_tokens.dart';

/// Every colour role of [c], by name.
List<(String, Color)> _roles(AppColors c) => [
  ('bgPrimary', c.bgPrimary),
  ('bgSecondary', c.bgSecondary),
  ('bgTertiary', c.bgTertiary),
  ('bgElevated', c.bgElevated),
  ('bgHover', c.bgHover),
  ('bgPressed', c.bgPressed),
  ('bgSelectedBlock', c.bgSelectedBlock),
  ('textSelection', c.textSelection),
  ('textPrimary', c.textPrimary),
  ('textSecondary', c.textSecondary),
  ('textTertiary', c.textTertiary),
  ('textDisabled', c.textDisabled),
  ('iconPrimary', c.iconPrimary),
  ('iconSecondary', c.iconSecondary),
  ('iconTertiary', c.iconTertiary),
  ('border', c.border),
  ('borderSubtle', c.borderSubtle),
  ('borderStrong', c.borderStrong),
  ('borderTranslucent', c.borderTranslucent),
  ('divider', c.divider),
  ('accent', c.accent),
  ('accentHover', c.accentHover),
  ('accentInk', c.accentInk),
  ('onAccent', c.onAccent),
  ('focus', c.focus),
  ('thread', c.thread),
  ('threadStrong', c.threadStrong),
  ('okBg', c.okBg),
  ('infoBg', c.infoBg),
  ('attnBg', c.attnBg),
  ('dangerBg', c.dangerBg),
  ('pawBg', c.pawBg),
  ('inlineCodeBg', c.inlineCodeBg),
  ('inlineCodeText', c.inlineCodeText),
  ('overlay', c.overlay),
  ('desk', c.desk),
  ('stage', c.stage),
  ('darkRail', c.darkRail),
  ('darkRail2', c.darkRail2),
  ('darkRailInk', c.darkRailInk),
  ('darkRailMuted', c.darkRailMuted),
  ('darkRailLine', c.darkRailLine),
];

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.colour);

  final String name;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: Chrome.swatchCell,
      child: Row(
        spacing: Space.sm,
        children: [
          DecoratedBox(
            decoration: BlockDecoration(
              color: colour,
              border: Border.all(color: c.borderStrong),
              borderRadius: Radii.all(Radii.sm),
            ),
            child: const SizedBox.square(dimension: Sample.colourChip),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(context.type.caption, c.textPrimary),
                ),
                Text(
                  formatHexColor(colour, includeAlpha: true),
                  style: ts(context.type.micro, c.textTertiary, mono: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A named value with a small mark of it.
class _Row extends StatelessWidget {
  const _Row(this.name, this.value, this.mark);

  final String name;
  final String value;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      spacing: Space.lg,
      children: [
        SizedBox(
          width: Chrome.nameColumn,
          child: Text(
            name,
            style: ts(context.type.caption, c.textPrimary, mono: true),
          ),
        ),
        SizedBox(
          width: Chrome.valueColumn,
          child: Text(
            value,
            style: ts(context.type.caption, c.textTertiary, mono: true),
          ),
        ),
        Flexible(child: mark),
      ],
    );
  }
}

Widget _bar(BuildContext context, double width, [double? height]) => SizedBox(
  width: width,
  height: height ?? Space.md,
  child: DecoratedBox(
    decoration: BlockDecoration(
      color: context.colors.accent,
      borderRadius: Radii.all(Radii.sm),
    ),
  ),
);

const _spaceNames = [
  'hair',
  'xxs',
  'xs',
  'sm',
  'md',
  'lg',
  'xl',
  'xxl',
  'xxxl',
];

const _widths = [
  ('popover', Widths.popover),
  ('menu', Widths.menu),
  ('tooltip', Widths.tooltip),
  ('panel', Widths.panel),
  ('dialog', Widths.dialog),
  ('picker', Widths.picker),
  ('notice', Widths.notice),
  ('form', Widths.form),
  ('sheet', Widths.sheet),
  ('palette', Widths.palette),
  ('content', Widths.content),
];

final tokensSection = CatalogSection('colours', 'Colours', [
  CatalogEntry(
    'AppColors',
    (context, _) => Example(
      'Default',
      Wrap(
        spacing: Space.lg,
        runSpacing: Space.md,
        children: [
          for (final (name, colour) in _roles(context.colors))
            _Swatch(name, colour),
        ],
      ),
    ),
    also: const ['KitInks'],
    summary:
        'The named colours of a theme, one role for each part of the '
        'interface.',
  ),
  CatalogEntry(
    'Tone',
    (context, _) => Examples([
      for (final tone in Tone.values)
        Example(
          tone.name,
          BlockCard(
            tone: tone,
            width: Sample.toneCard,
            padding: const EdgeInsets.all(Space.md),
            child: Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Title',
                    style: ts(
                      context.type.ui,
                      context.colors.textPrimary,
                      weight: Weight.strong,
                    ),
                  ),
                  Text(
                    'Quiet text',
                    style: ts(
                      context.type.uiSmall,
                      context.colors.textSecondary,
                    ),
                  ),
                  Text(
                    'Link',
                    style: ts(context.type.uiSmall, context.colors.accentInk),
                  ),
                ],
              ),
            ),
          ),
        ),
    ]),
    also: const ['ToneColors', 'ToneScope'],
    summary:
        'Six named pastels, and neutral, for a card, a tile, a button, a pill '
        'or a place in an app.',
  ),
  CatalogEntry(
    'ThemeProfile',
    (context, _) => Examples([
      for (final (name, profile) in CatalogController.profiles)
        Example(
          name,
          Wrap(
            spacing: Space.sm,
            children: [
              for (final dark in const [false, true])
                for (final colour in [
                  profile.colors(dark: dark).accent,
                  profile.colors(dark: dark).bgPrimary,
                  profile.colors(dark: dark).okBg,
                  profile.colors(dark: dark).dangerBg,
                ])
                  SizedBox.square(
                    dimension: Sample.colourChip,
                    child: DecoratedBox(
                      decoration: BlockDecoration(
                        color: colour,
                        border: Border.all(color: context.colors.borderStrong),
                        borderRadius: profile.shape.ctl,
                      ),
                    ),
                  ),
            ],
          ),
        ),
    ]),
    summary:
        'A whole look picked once at the root: colours per brightness, corner '
        'shapes and type.',
  ),
]);

final typeSection = CatalogSection('type', 'Type, spacing and radii', [
  CatalogEntry(
    'TypeScale',
    (context, _) {
      final c = context.colors;
      final t = context.type;
      final specs = <(String, TypeSpec, bool)>[
        ('pageTitle', t.pageTitle, true),
        ('display', t.display, true),
        ('h1', t.h1, true),
        ('h2', t.h2, true),
        ('h3', t.h3, true),
        ('title', t.title, false),
        ('body', t.body, false),
        ('item', t.item, false),
        ('ui', t.ui, false),
        ('uiSmall', t.uiSmall, false),
        ('caption', t.caption, false),
        ('micro', t.micro, false),
        ('code', t.code, false),
        ('codeSmall', t.codeSmall, false),
      ];
      return Example(
        'Default',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.md,
          children: [
            for (final (name, spec, display) in specs)
              _Row(
                name,
                '${spec.size.round()} / ${spec.line.round()} '
                '${spec.weight.name}',
                Text(
                  'Quick brown fox',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: display
                      ? tsDisplay(spec, c.textPrimary)
                      : ts(spec, c.textPrimary, mono: name.startsWith('code')),
                ),
              ),
            for (final size in NumeralSize.values)
              _Row(
                'numeral ${size.name}',
                '${size.spec.size.round()} / ${size.spec.line.round()}',
                Text('0123 4567', style: tsNumeral(size, c.textPrimary)),
              ),
          ],
        ),
      );
    },
    also: const ['Weight', 'NumeralSize'],
    summary:
        'The size, line height and weight of every text role, from page '
        'title to code.',
  ),
  CatalogEntry(
    'Space',
    (context, _) => Example(
      'Default',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (var i = 0; i < Space.steps.length; i++)
            _Row(
              _spaceNames[i],
              '${Space.steps[i].round()}',
              Align(
                alignment: Alignment.centerLeft,
                child: _bar(context, Space.steps[i]),
              ),
            ),
        ],
      ),
    ),
    summary:
        'The spacing scale: every gap, padding, margin and inset in the kit.',
  ),
  CatalogEntry(
    'Radii',
    (context, _) {
      final c = context.colors;
      Widget box(BorderRadius radius) => SizedBox.square(
        dimension: Sample.radiusSample,
        child: DecoratedBox(
          decoration: BlockDecoration(
            color: c.bgHover,
            border: Border.all(color: c.borderStrong),
            borderRadius: radius,
          ),
        ),
      );
      return Examples([
        Example('sm', box(Radii.all(Radii.sm))),
        Example('md', box(Radii.all(Radii.md))),
        Example('lg', box(Radii.all(Radii.lg))),
        Example('sheet', box(Radii.all(Radii.sheet))),
        Example('uneven', box(Radii.uneven(Radii.lg))),
        Example('ctl', box(context.shape.ctl)),
        Example('field', box(context.shape.field)),
        Example('panel', box(context.shape.panel)),
        Example('pill', box(Radii.pill)),
      ]);
    },
    also: const ['Shapes'],
    summary: 'The corner shapes for controls, fields, panels and pills.',
  ),
  CatalogEntry(
    'ControlSize',
    (context, _) => Example(
      'Default',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final size in ControlSize.values)
            _Row(
              size.name,
              '${size.height.round()}',
              Align(
                alignment: Alignment.centerLeft,
                child: _bar(context, Chrome.iconCell, size.height),
              ),
            ),
        ],
      ),
    ),
    summary: 'The standard heights for buttons, fields, rows and chips.',
  ),
  CatalogEntry(
    'IconSize',
    (context, _) => Example(
      'Default',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final size in IconSize.values)
            _Row(
              size.name,
              '${size.px.round()}',
              Align(
                alignment: Alignment.centerLeft,
                child: Icon20(
                  Ico.star,
                  size: size,
                  color: context.colors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    ),
    summary:
        'The set sizes for icons, each with a line weight that stays even.',
  ),
  CatalogEntry(
    'Widths',
    (context, _) => Example(
      'Default',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final (name, width) in _widths)
            _Row(
              name,
              '${width.round()}',
              Align(
                alignment: Alignment.centerLeft,
                child: _bar(context, width * Sample.widthScale),
              ),
            ),
        ],
      ),
    ),
    summary:
        'The set widths of floating, side and centred surfaces such as menus '
        'and dialogs.',
  ),
  CatalogEntry(
    'Motion',
    (context, _) => Example(
      'Default',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.sm,
        children: [
          for (final (name, duration) in const [
            ('fast', Motion.fast),
            ('standard', Motion.standard),
            ('sheet', Motion.sheet),
            ('wiggle', Motion.wiggle),
            ('warm', Motion.warm),
            ('toast', Motion.toast),
          ])
            _Row(
              name,
              '${duration.inMilliseconds} ms',
              Align(
                alignment: Alignment.centerLeft,
                child: _bar(context, duration.inMilliseconds * Sample.msScale),
              ),
            ),
        ],
      ),
    ),
    summary:
        'The timing steps for animations and delays, such as a toast or a '
        'tooltip.',
  ),
]);
