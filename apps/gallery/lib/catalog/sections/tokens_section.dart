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
  ('accentText', c.accentText),
  ('accentInk', c.accentInk),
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
  ('rail', c.rail),
  ('rail2', c.rail2),
  ('railInk', c.railInk),
  ('railMuted', c.railMuted),
  ('railLine', c.railLine),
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
            decoration: BoxDecoration(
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
    decoration: BoxDecoration(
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
    (context, _) => Wrap(
      spacing: Space.lg,
      runSpacing: Space.md,
      children: [
        for (final (name, colour) in _roles(context.colors))
          _Swatch(name, colour),
      ],
    ),
    also: const ['KitInks'],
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
                      decoration: BoxDecoration(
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
  ),
]);

final typeSection = CatalogSection('type', 'Type, spacing and radii', [
  CatalogEntry('TypeScale', (context, _) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.md,
      children: [
        for (final (name, spec, display) in specs)
          _Row(
            name,
            '${spec.size.round()} / ${spec.line.round()} ${spec.weight.name}',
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
    );
  }, also: const ['Weight', 'NumeralSize']),
  CatalogEntry(
    'Space',
    (context, _) => Column(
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
  CatalogEntry('Radii', (context, _) {
    final c = context.colors;
    Widget box(BorderRadius radius) => SizedBox.square(
      dimension: Sample.radiusSample,
      child: DecoratedBox(
        decoration: BoxDecoration(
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
      Example('ctl', box(context.shape.ctl)),
      Example('field', box(context.shape.field)),
      Example('panel', box(context.shape.panel)),
      Example('pill', box(Radii.pill)),
    ]);
  }, also: const ['Shapes']),
  CatalogEntry(
    'ControlSize',
    (context, _) => Column(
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
  CatalogEntry(
    'IconSize',
    (context, _) => Column(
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
  CatalogEntry(
    'Widths',
    (context, _) => Column(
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
  CatalogEntry(
    'Motion',
    (context, _) => Column(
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
]);
