import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

final panelsSection = CatalogSection('panels', 'Panels and settings', [
  CatalogEntry(
    'SettingsRow',
    (context, _) => Examples([
      Example(
        'With a toggle',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Live<bool>(
              initial: true,
              builder: (context, value, put) => SettingsRow(
                label: 'Sync',
                description: 'Keep notes the same on every device.',
                trailing: Toggle(
                  value: value,
                  semanticLabel: 'Sync',
                  intent: put,
                ),
              ),
            ),
          ),
        ),
      ),
      Example(
        'Label only',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: SettingsRow(
              label: 'Version',
              trailing: Text(
                '0.17.0',
                style: ts(
                  context.type.ui,
                  context.colors.textSecondary,
                  mono: true,
                ),
              ),
            ),
          ),
        ),
      ),
      Example(
        'Stacked',
        Stage(
          width: Widths.form,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: Live<String>(
              initial: 'Ask',
              builder: (context, value, put) => SettingsRow(
                label: 'Notifications',
                stack: true,
                trailing: SelectButton<String>(
                  value: value,
                  options: const ['Ask', 'Always', 'Never'],
                  labelOf: (option) => option,
                  intent: put,
                ),
              ),
            ),
          ),
        ),
      ),
    ]),
    summary:
        'One setting with a label, optional description and its control on '
        'the right.',
  ),
  CatalogEntry(
    'SettingsHeading',
    (context, _) => Examples([
      const Example(
        'Heading',
        SizedBox(width: Widths.form, child: SettingsHeading('Sync')),
      ),
      const Example(
        'Primary',
        SizedBox(
          width: Widths.form,
          child: SettingsHeading('Appearance', primary: true, top: Space.lg),
        ),
      ),
      Example(
        'With action',
        SizedBox(
          width: Widths.form,
          child: SettingsHeading(
            'Sync',
            action: Button.quiet(label: 'Add', icon: Ico.plus, intent: pressed),
          ),
        ),
      ),
    ]),
    summary:
        'A section title with a hairline below and an optional action '
        'button.',
  ),
  CatalogEntry(
    'SectionHeader',
    (context, _) => Examples([
      Example(
        'Large',
        SizedBox(
          width: Widths.form,
          child: SectionHeader(
            'Today',
            subtitle: 'Three things left',
            trailing: Button.quiet(
              label: 'Add',
              icon: Ico.plus,
              intent: pressed,
            ),
          ),
        ),
      ),
      const Example(
        'Small',
        SizedBox(
          width: Widths.form,
          child: SectionHeader('Today', large: false),
        ),
      ),
    ]),
    summary: 'A screen section title with an optional subtitle and action.',
  ),
  CatalogEntry(
    'SectionLabel',
    (context, _) => const Examples([
      Example('Label', SectionLabel('This PC')),
      Example('With icon', SectionLabel('Selected', icon: Ico.check)),
    ]),
    summary: 'A small label above a group of rows, with an optional icon.',
  ),
  CatalogEntry(
    'PropertySection',
    (context, _) => Examples([
      Example(
        'With rows',
        Stage(
          width: Widths.panel,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: PropertySection(
              title: 'Position',
              children: [
                PropertyRow(
                  label: 'X',
                  secondary: NumberField(
                    value: Sample.number,
                    onChanged: (_) {},
                  ),
                  child: NumberField(value: Sample.number, onChanged: (_) {}),
                ),
                PropertyRow(
                  label: 'Opacity',
                  child: NumberField(
                    value: Sample.hundred,
                    unit: '%',
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      Example(
        'Collapsed',
        Stage(
          width: Widths.panel,
          child: Padding(
            padding: const EdgeInsets.all(Space.md),
            child: PropertySection(
              title: 'Effects',
              initiallyExpanded: false,
              children: [sample(context, 'Hidden')],
            ),
          ),
        ),
      ),
    ]),
    also: const ['PropertyRow'],
    summary:
        'A titled collapsible group of inspector rows for editing '
        'properties.',
  ),
  CatalogEntry(
    'FoldableStackCard',
    (context, _) {
      final c = context.colors;
      Widget text(String s) =>
          Text(s, style: ts(context.type.uiSmall, c.textSecondary));
      return Examples([
        Example(
          'Closed, stacked',
          SizedBox(
            width: Widths.form,
            child: FoldableStackCard(
              edge: c.accent,
              label: 'Three items',
              title: 'Sample stack',
              stacked: true,
              peek: text('Open to see the contents.'),
              body: text('A stack keeps related items together.'),
            ),
          ),
        ),
        Example(
          'With footer',
          SizedBox(
            width: Widths.form,
            child: FoldableStackCard(
              edge: c.okBg,
              title: 'Single card',
              initiallyOpen: true,
              body: text('The body.'),
              footer: (open) => Row(
                spacing: Space.sm,
                children: [
                  FooterAction(label: 'Open', main: true, intent: pressed),
                  FooterAction(label: 'Later', intent: pressed),
                ],
              ),
            ),
          ),
        ),
      ]);
    },
    summary:
        'A card that folds open to reveal its body and footer, optionally '
        'stacked.',
  ),
]);
