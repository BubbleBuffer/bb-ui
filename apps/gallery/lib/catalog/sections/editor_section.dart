import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

List<Widget> _tools(String tool, Intent Function(String) put) => [
  for (final (id, icon, label) in const [
    ('pointer', Ico.pointer, 'Select'),
    ('hand', Ico.hand, 'Pan'),
    ('pen', Ico.penTool, 'Pen'),
  ])
    ToolButton(
      icon: icon,
      tooltip: label,
      shortcut: label.substring(0, 1),
      selected: tool == id,
      intent: put(id),
    ),
  const ToolRailSeparator(),
  const ToolButton(
    icon: Ico.trash,
    tooltip: 'Delete',
    intent: UnavailableIntent(),
  ),
];

final editorSection = CatalogSection('editor', 'Editor controls', [
  CatalogEntry(
    'ToolRail',
    (context, _) => Examples([
      Example(
        'Vertical',
        Live<String>(
          initial: 'pointer',
          builder: (context, tool, put) =>
              ToolRail(semanticLabel: 'Tools', children: _tools(tool, put)),
        ),
      ),
      Example(
        'Horizontal',
        Live<String>(
          initial: 'hand',
          builder: (context, tool, put) => ToolRail(
            direction: Axis.horizontal,
            semanticLabel: 'Tools',
            children: _tools(tool, put),
          ),
        ),
      ),
    ]),
    also: const ['ToolButton', 'ToolRailSeparator'],
    summary:
        'A vertical or horizontal strip of tool buttons for an editor '
        'bar.',
  ),
  CatalogEntry(
    'NumberField',
    (context, _) => Examples([
      Example(
        'Scrub',
        Live<double>(
          initial: Sample.number,
          builder: (context, value, put) => SizedBox(
            width: Sample.numberWidth,
            child: NumberField(
              value: value,
              label: 'X',
              min: Sample.numberMin,
              max: Sample.numberMax,
              onChanged: (v) => Actions.maybeInvoke(context, put(v)),
            ),
          ),
        ),
      ),
      Example(
        'Unit',
        Live<double>(
          initial: Sample.hundred,
          builder: (context, value, put) => SizedBox(
            width: Sample.numberWidth,
            child: NumberField(
              value: value,
              unit: '%',
              label: 'W',
              onChanged: (v) => Actions.maybeInvoke(context, put(v)),
            ),
          ),
        ),
      ),
      const Example(
        'Disabled',
        SizedBox(
          width: Sample.numberWidth,
          child: NumberField(value: Sample.number, label: 'Y', enabled: false),
        ),
      ),
    ]),
    summary:
        'A small number field that can be typed in, scrubbed or stepped '
        'with arrow keys.',
  ),
  CatalogEntry(
    'BbSlider',
    (context, _) => Examples([
      Example(
        'Continuous',
        Live<double>(
          initial: Sample.slider,
          builder: (context, value, put) => SizedBox(
            width: Sample.sliderWidth,
            child: BbSlider(value: value, semanticLabel: 'Amount', intent: put),
          ),
        ),
      ),
      Example(
        'Steps',
        Live<double>(
          initial: Sample.sliderStep,
          builder: (context, value, put) => SizedBox(
            width: Sample.sliderWidth,
            child: BbSlider(
              value: value,
              divisions: Sample.sliderSteps,
              semanticLabel: 'Amount',
              intent: put,
            ),
          ),
        ),
      ),
      const Example(
        'Disabled',
        SizedBox(
          width: Sample.sliderWidth,
          child: BbSlider(value: Sample.slider, semanticLabel: 'Amount'),
        ),
      ),
    ]),
    summary:
        'A horizontal slider for choosing a value, with optional steps '
        'and keyboard control.',
  ),
  CatalogEntry(
    'SliderRow',
    (context, _) => Examples([
      Example(
        'Steps',
        Live<double>(
          initial: Sample.speed,
          builder: (context, value, put) => SizedBox(
            width: Widths.form,
            child: SliderRow(
              label: 'Speed',
              value: value,
              max: Sample.speedMax,
              divisions: Sample.speedSteps,
              format: (value) => '$value×',
              intent: put,
            ),
          ),
        ),
      ),
      Example(
        'Disabled',
        SizedBox(
          width: Widths.form,
          child: SliderRow(
            label: 'Speed',
            value: Sample.speed,
            max: Sample.speedMax,
            format: (value) => '$value×',
            intent: null,
          ),
        ),
      ),
    ]),
    summary: 'A slider with its label and its value above it.',
  ),
  CatalogEntry(
    'ColorPickerPanel',
    (context, _) {
      final c = context.colors;
      final swatches = [c.accent, c.okBg, c.infoBg, c.attnBg, c.dangerBg];
      return Examples([
        Example(
          'Panel',
          Live<Color?>(
            initial: c.accent,
            builder: (context, value, put) => ColorPickerPanel(
              color: value,
              swatches: swatches,
              onChanged: (colour) => Actions.maybeInvoke(context, put(colour)),
            ),
          ),
        ),
        Example(
          'No alpha',
          Live<Color?>(
            initial: c.okBg,
            builder: (context, value, put) => ColorPickerPanel(
              color: value,
              showAlpha: false,
              allowNone: false,
              onChanged: (colour) => Actions.maybeInvoke(context, put(colour)),
            ),
          ),
        ),
        Example(
          'Popover',
          Live<Color?>(
            initial: c.accent,
            builder: (context, value, put) => Builder(
              builder: (anchor) => Button.secondary(
                label: 'Colour',
                icon: Ico.palette,
                intent: RunIntent(
                  (ctx) => showColorPicker(
                    anchor,
                    anchor: globalRectOf(anchor),
                    color: value,
                    swatches: swatches,
                    onChanged: (colour) =>
                        Actions.maybeInvoke(ctx, put(colour)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    },
    also: const ['showColorPicker'],
    summary:
        'A colour picker with a saturation area, hue and alpha sliders '
        'and a hex field.',
  ),
]);
