import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

Intent _unavailable(Object? value) => const UnavailableIntent();

final choicesSection = CatalogSection('choices', 'Choices and values', [
  CatalogEntry(
    'Toggle',
    (context, _) => Examples([
      Example(
        'Off and on',
        Live<bool>(
          initial: false,
          builder: (context, value, put) =>
              Toggle(value: value, semanticLabel: 'Sync', intent: put),
        ),
      ),
      Example(
        'On',
        Live<bool>(
          initial: true,
          builder: (context, value, put) =>
              Toggle(value: value, semanticLabel: 'Sync', intent: put),
        ),
      ),
      Example(
        'Disabled, off',
        Toggle(value: false, semanticLabel: 'Sync', intent: _unavailable),
      ),
      Example(
        'Disabled, on',
        Toggle(value: true, semanticLabel: 'Sync', intent: _unavailable),
      ),
      Example(
        'With label',
        Live<bool>(
          initial: true,
          builder: (context, value, put) =>
              Toggle(value: value, label: 'On', intent: put),
        ),
      ),
      Example(
        'Pending',
        TickerMode(
          enabled: false,
          child: Live<bool>(
            initial: true,
            builder: (context, value, put) =>
                Toggle(value: value, label: 'On', pending: true, intent: put),
          ),
        ),
      ),
    ]),
    summary:
        'A switch that turns one setting on or off, with an optional label.',
  ),
  CatalogEntry(
    'StacksCheckbox',
    (context, _) => Examples([
      Example(
        'Unchecked',
        Live<bool>(
          initial: false,
          builder: (context, value, put) =>
              StacksCheckbox(checked: value, intent: put),
        ),
      ),
      Example(
        'Checked',
        Live<bool>(
          initial: true,
          builder: (context, value, put) =>
              StacksCheckbox(checked: value, intent: put),
        ),
      ),
      Example('Disabled', StacksCheckbox(checked: false, intent: _unavailable)),
      Example(
        'Disabled, checked',
        StacksCheckbox(checked: true, intent: _unavailable),
      ),
      const Example('Read-only', StacksCheckbox(checked: true)),
      Example(
        'Size',
        Live<bool>(
          initial: true,
          builder: (context, value, put) => StacksCheckbox(
            checked: value,
            size: Sample.checkboxLarge,
            intent: put,
          ),
        ),
      ),
    ]),
    summary:
        'A square checkbox that shows whether a task is checked, with '
        'read-only and disabled forms.',
  ),
  CatalogEntry(
    'Segmented',
    (context, _) => Examples([
      Example(
        'Text',
        Live<String>(
          initial: 'day',
          builder: (context, value, put) => Segmented<String>(
            value: value,
            options: const [
              SegmentOption(value: 'day', label: 'Day'),
              SegmentOption(value: 'week', label: 'Week'),
              SegmentOption(value: 'month', label: 'Month'),
            ],
            intent: put,
          ),
        ),
      ),
      Example(
        'Icons',
        Live<String>(
          initial: 'list',
          builder: (context, value, put) => Segmented<String>(
            value: value,
            options: const [
              SegmentOption(
                value: 'list',
                icon: Ico.bullets,
                tooltip: 'List',
                semanticLabel: 'List',
              ),
              SegmentOption(
                value: 'grid',
                icon: Ico.grid,
                tooltip: 'Grid',
                semanticLabel: 'Grid',
              ),
            ],
            intent: put,
          ),
        ),
      ),
      Example(
        'Expand',
        Stage(
          width: Widths.menu,
          child: Live<String>(
            initial: 'a',
            builder: (context, value, put) => Segmented<String>(
              value: value,
              expand: true,
              options: const [
                SegmentOption(value: 'a', label: 'Left'),
                SegmentOption(value: 'b', label: 'Right'),
              ],
              intent: put,
            ),
          ),
        ),
      ),
      Example(
        'Nothing selected',
        Live<String?>(
          initial: null,
          builder: (context, value, put) => Segmented<String>(
            value: value,
            options: const [
              SegmentOption(value: 'day', label: 'Day'),
              SegmentOption(value: 'week', label: 'Week'),
            ],
            intent: put,
          ),
        ),
      ),
      Example(
        'Selected segment answers again',
        Live<String>(
          initial: 'day',
          builder: (context, value, put) => Segmented<String>(
            value: value,
            reselect: true,
            options: const [
              SegmentOption(value: 'day', label: 'Day'),
              SegmentOption(value: 'week', label: 'Week'),
            ],
            intent: put,
          ),
        ),
      ),
      Example(
        'Disabled',
        Segmented<String>(
          value: 'day',
          options: const [
            SegmentOption(value: 'day', label: 'Day'),
            SegmentOption(value: 'week', label: 'Week'),
          ],
          intent: _unavailable,
        ),
      ),
    ]),
    also: const ['SegmentOption'],
    summary:
        'A row of mutually exclusive options where one segment is selected.',
  ),
  CatalogEntry(
    'SelectButton',
    (context, _) => Examples([
      Example(
        'Menu or sheet',
        Live<String>(
          initial: 'Ask',
          builder: (context, value, put) => SelectButton<String>(
            value: value,
            title: 'Notifications',
            options: const ['Ask', 'Always', 'Never'],
            labelOf: (option) => option,
            intent: put,
          ),
        ),
      ),
      Example(
        'Placeholder',
        Live<String?>(
          initial: null,
          builder: (context, value, put) => SelectButton<String>(
            value: value,
            placeholder: 'Choose',
            options: const ['Ask', 'Always', 'Never'],
            labelOf: (option) => option,
            intent: put,
          ),
        ),
      ),
      Example(
        'Header and details',
        Live<String>(
          initial: 'Ask',
          builder: (context, value, put) => SelectButton<String>(
            value: value,
            menuHeader: 'Notifications',
            options: const ['Ask', 'Always', 'Never'],
            labelOf: (option) => option,
            detailOf: (option) => option == 'Ask' ? 'Once per session' : null,
            intent: put,
          ),
        ),
      ),
      Example(
        'As tall as a field',
        Live<String>(
          initial: 'Ask',
          builder: (context, value, put) => Stage(
            width: Widths.dialog,
            child: Row(
              spacing: Space.sm,
              children: [
                const Expanded(child: Field(placeholder: 'Address')),
                SelectButton<String>(
                  value: value,
                  size: context.blockSize,
                  options: const ['Ask', 'Always', 'Never'],
                  labelOf: (option) => option,
                  intent: put,
                ),
              ],
            ),
          ),
        ),
      ),
      Example(
        'Disabled',
        SelectButton<String>(
          value: 'Ask',
          options: const ['Ask', 'Always', 'Never'],
          labelOf: (option) => option,
          intent: _unavailable,
        ),
      ),
    ]),
    summary:
        'A value with a chevron that opens a menu of choices to pick from.',
  ),
  CatalogEntry(
    'SwatchGrid',
    (context, _) {
      final c = context.colors;
      final colours = [
        c.accent,
        c.okBg,
        c.infoBg,
        c.attnBg,
        c.dangerBg,
        c.pawBg,
      ];
      return Examples([
        Example(
          'Selected',
          Stage(
            width: Widths.menu,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Live<Color?>(
                initial: colours[1],
                builder: (context, value, put) =>
                    SwatchGrid(colors: colours, selected: value, intent: put),
              ),
            ),
          ),
        ),
        Example(
          'With none',
          Stage(
            width: Widths.menu,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Live<Color?>(
                initial: null,
                builder: (context, value, put) => SwatchGrid(
                  colors: colours,
                  selected: value,
                  allowNone: true,
                  intent: put,
                ),
              ),
            ),
          ),
        ),
      ]);
    },
    summary:
        'A wrapped grid of colour swatches with an optional "none" choice.',
  ),
  CatalogEntry(
    'SwatchButton',
    (context, _) {
      final c = context.colors;
      return Examples([
        Example('Default', SwatchButton(color: c.accent, intent: pressed)),
        Example(
          'Selected',
          SwatchButton(color: c.accent, selected: true, intent: pressed),
        ),
        Example(
          'Disabled',
          SwatchButton(color: c.accent, intent: const UnavailableIntent()),
        ),
        Example('Display only', SwatchButton(color: c.accent)),
      ]);
    },
    summary:
        'A square colour swatch button that shows a colour or a "none" mark.',
  ),
]);
