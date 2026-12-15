import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

Widget _block(BuildContext context, String text) => DecoratedBox(
  decoration: BoxDecoration(
    color: context.colors.bgHover,
    borderRadius: Radii.field,
  ),
  child: Padding(
    padding: const EdgeInsets.all(Space.sm),
    child: Text(text, style: ts(context.type.ui, context.colors.textPrimary)),
  ),
);

final layoutSection = CatalogSection('layout', 'Text and layout', [
  CatalogEntry(
    'Gap',
    (context, _) => Examples([
      for (final step in const [Space.xs, Space.md, Space.xl])
        Example(
          'Space $step',
          Row(
            children: [_block(context, 'A'), Gap(step), _block(context, 'B')],
          ),
        ),
    ]),
  ),
  CatalogEntry(
    'HLine',
    (context, _) => const Examples([
      Example('Rule', SizedBox(width: Widths.dialog, child: HLine())),
      Example(
        'Indented',
        SizedBox(
          width: Widths.dialog,
          child: HLine(indent: Space.xl),
        ),
      ),
    ]),
  ),
  CatalogEntry(
    'VLine',
    (context, _) => const Examples([
      Example('Rule', VLine()),
      Example('Height', VLine(height: Sample.colourChip)),
    ]),
  ),
  CatalogEntry(
    'AdaptiveLayout',
    (context, _) => Examples([
      for (final width in const [
        Sample.narrowFrame,
        Sample.wideFrame,
        Widths.palette,
      ])
        Example(
          'Frame ${width.round()}',
          SizedBox(
            width: width,
            child: AdaptiveLayout(
              builder: (context, sizeClass) =>
                  _block(context, 'Builds as ${sizeClass.name}'),
            ),
          ),
        ),
    ]),
  ),
  CatalogEntry(
    'InlineOrStacked',
    (context, _) => Examples([
      for (final width in const [Sample.narrowFrame, Widths.palette])
        Example(
          'Frame ${width.round()}',
          SizedBox(
            width: width,
            child: InlineOrStacked(
              main: Text(
                'A line of text that wants room',
                style: ts(context.type.ui, context.colors.textPrimary),
              ),
              trailing: SecondaryButton(label: 'Action', intent: pressed),
            ),
          ),
        ),
    ]),
  ),
]);
