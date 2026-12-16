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
        SizeClass.mediumWidth,
        SizeClass.expandedWidth,
      ])
        Example(
          'Frame ${width.round()}',
          // Shrunk to fit a narrow page, with the frame's width laid out.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: AdaptiveLayout(
                builder: (context, sizeClass) => switch (sizeClass) {
                  SizeClass.compact => Column(
                    spacing: Space.sm,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _block(context, 'compact: A'),
                      _block(context, 'compact: B'),
                    ],
                  ),
                  SizeClass.medium => Row(
                    spacing: Space.sm,
                    children: [
                      Expanded(child: _block(context, 'medium: A')),
                      Expanded(child: _block(context, 'medium: B')),
                    ],
                  ),
                  SizeClass.expanded => Row(
                    spacing: Space.sm,
                    children: [
                      Expanded(child: _block(context, 'expanded: A')),
                      Expanded(child: _block(context, 'expanded: B')),
                      Expanded(child: _block(context, 'expanded: C')),
                    ],
                  ),
                },
              ),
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
  CatalogEntry(
    'SystemInsets',
    (context, _) => Examples([
      Example(
        'Pane',
        Stage(
          width: Widths.dialog,
          height: Sample.shortFrame,
          child: SystemInsets(
            color: context.colors.bgSecondary,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: sample(context, 'Content clear of the system bars'),
            ),
          ),
        ),
      ),
    ]),
  ),
]);
