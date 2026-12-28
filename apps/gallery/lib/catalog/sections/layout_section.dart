import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

/// Of a sample slider.
const _size = .4;

Widget _block(BuildContext context, String text) => DecoratedBox(
  decoration: BlockDecoration(
    color: context.colors.bgHover,
    borderRadius: Radii.field,
  ),
  child: Padding(
    padding: const EdgeInsets.all(Space.sm),
    child: Text(text, style: ts(context.type.ui, context.colors.textPrimary)),
  ),
);

class _SplitDemo extends StatefulWidget {
  const _SplitDemo();

  @override
  State<_SplitDemo> createState() => _SplitDemoState();
}

class _SplitDemoState extends State<_SplitDemo> {
  static const _min = 80.0, _even = 160.0;
  double _first = _even, _start = _even;
  bool _dragging = false;

  void _set(double v) =>
      setState(() => _first = v.clamp(_min, _even * 2 - _min));

  @override
  Widget build(BuildContext context) => SizedBox(
    width: Widths.dialog,
    height: Sample.shortFrame,
    child: Row(
      children: [
        SizedBox(width: _first, child: _block(context, 'Left')),
        ResizeHandle(
          axis: Axis.horizontal,
          dragging: _dragging,
          onDragStart: () => setState(() {
            _start = _first;
            _dragging = true;
          }),
          onDragUpdate: (d) => _set(_start + d),
          onDragEnd: (_) => setState(() => _dragging = false),
          onNudge: (d) => _set(_first + d),
          onEven: () => _set(_even),
        ),
        Expanded(child: _block(context, 'Right')),
      ],
    ),
  );
}

/// An app with three places, as wide as its stage.
class _FrameDemo extends StatelessWidget {
  const _FrameDemo(this.width);
  final double width;

  @override
  Widget build(BuildContext context) => Stage(
    width: width,
    height: Sample.frameHeight,
    child: Live<String>(
      initial: 'models',
      builder: (context, value, put) => AppFrame<String>(
        value: value,
        intent: put,
        destinations: const [
          Destination(
            value: 'models',
            label: 'Models',
            icon: Ico.home,
            tone: Tone.sky,
          ),
          Destination(
            value: 'library',
            label: 'Library',
            icon: Ico.library,
            tone: Tone.moss,
          ),
          Destination(
            value: 'settings',
            label: 'Settings',
            icon: Ico.settings,
            tone: Tone.sun,
          ),
        ],
        child: const SingleChildScrollView(
          padding: EdgeInsets.all(Space.lg),
          child: _Grid(),
        ),
      ),
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid();

  @override
  Widget build(BuildContext context) => TileGrid(
    wide: 0,
    children: [
      Tile(title: 'Harbour', tone: Tone.sky, intent: pressed),
      Tile(title: 'Lighthouse', tone: Tone.apricot, intent: pressed),
      Tile(title: 'Ferry', intent: pressed),
      AddTile(label: 'New model', intent: pressed),
    ],
  );
}

/// Four cards of which the first has a row to itself.
class _Cards extends StatelessWidget {
  const _Cards();

  static const _texts = [
    ('Harbour', Tone.sky, 'A model of the old harbour, with every boat.'),
    ('Lighthouse', Tone.apricot, 'It turns.'),
    ('Ferry', Tone.neutral, 'Two decks, a ramp and room for twelve cars.'),
    ('Crane', Tone.moss, 'Lifts a container.'),
  ];

  @override
  Widget build(BuildContext context) => CardRows(
    wide: const {0},
    children: [
      for (final (title, tone, text) in _texts)
        TitledCard(
          title: title,
          tone: tone,
          children: [
            Text(text, style: ts(context.type.ui, context.colors.textPrimary)),
          ],
        ),
    ],
  );
}

const _filesCount = 12, _tasksCount = 3;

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
    summary:
        'An empty space of a set size between items in a row, column or '
        'wrap.',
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
    summary:
        'A thin horizontal divider line, optionally indented from the '
        'sides.',
  ),
  CatalogEntry(
    'VLine',
    (context, _) => const Examples([
      Example('Rule', VLine()),
      Example('Height', VLine(height: Sample.colourChip)),
    ]),
    summary: 'A thin vertical divider line, optionally given a height.',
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
    summary:
        'Lays its content out as compact, medium or expanded based on '
        'its own width.',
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
              trailing: Button.secondary(label: 'Action', intent: pressed),
            ),
          ),
        ),
    ]),
    summary:
        'Puts an action beside text on one line, or below it when the '
        'space runs out.',
  ),
  CatalogEntry(
    'LabelledRow',
    (context, _) => Examples([
      for (final width in const [Sample.narrowFrame, Widths.dialog])
        Example(
          'Frame ${width.round()}',
          SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.md,
              children: [
                LabelledRow(
                  label: 'Size',
                  control: (name) => BbSlider(
                    value: _size,
                    semanticLabel: name,
                    intent: (_) => pressed,
                  ),
                ),
                LabelledRow(
                  label: 'Night',
                  control: (name) => Toggle(
                    value: true,
                    semanticLabel: name,
                    intent: (_) => pressed,
                  ),
                ),
              ],
            ),
          ),
        ),
    ]),
    summary:
        'A control with its name in a column before it, or above it when the '
        'space runs out.',
  ),
  CatalogEntry(
    'Overhang',
    (context, _) => Examples([
      Example(
        'Over an edge',
        Padding(
          padding: const EdgeInsets.only(top: Space.lg),
          child: Overhang(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                BlockCard(
                  padding: const EdgeInsets.all(Space.xl),
                  child: Text(
                    'A card with its button on the edge',
                    style: ts(context.type.ui, context.colors.textPrimary),
                  ),
                ),
                Positioned(
                  top: -Space.lg,
                  right: Space.lg,
                  child: PhraseButton('New', intent: pressed),
                ),
              ],
            ),
          ),
        ),
      ),
    ]),
    summary: 'Lets a press reach what hangs out of a Stack.',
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
    summary:
        'Pads content clear of the phone status bar, gesture bar and '
        'keyboard.',
  ),
  CatalogEntry(
    'AppFrame',
    (context, _) => const Examples([
      Example('Compact', _FrameDemo(Widths.form)),
      Example('Wide', _FrameDemo(Sample.wideWindow)),
    ]),
    also: const ['Destination'],
    summary:
        'The main places of an app: a bar below the page on a phone, a rail '
        'beside it on a wide window.',
  ),
  CatalogEntry(
    'TileGrid',
    (context, _) => const Examples([
      Example('Two columns', SizedBox(width: Widths.form, child: _Grid())),
      Example('Wide', SizedBox(width: Sample.wideWindow, child: _Grid())),
    ]),
    summary:
        'A grid of tiles, one of them wide, that leaves no hole at any width.',
  ),
  CatalogEntry(
    'CardRows',
    (context, _) => const Examples([
      Example('Narrow', SizedBox(width: Widths.dialog, child: _Cards())),
      Example('Wide', SizedBox(width: Sample.wideWindow, child: _Cards())),
    ]),
    summary:
        'Cards of any height in rows of one, two or three by the room there '
        'is, with no hole and in their own order.',
  ),
  CatalogEntry(
    'TabStrip',
    (context, _) => Examples([
      Example(
        'Tabs with counts',
        Live<String>(
          initial: 'files',
          builder: (context, value, put) => SizedBox(
            width: Widths.dialog,
            child: TabStrip<String>(
              value: value,
              intent: put,
              tabs: const [
                TabOption(value: 'files', label: 'Files', count: _filesCount),
                TabOption(value: 'notes', label: 'Notes'),
                TabOption(value: 'tasks', label: 'Tasks', count: _tasksCount),
              ],
            ),
          ),
        ),
      ),
    ]),
    also: const ['TabOption'],
    summary: 'A row of tabs that chooses which view is shown in one pane.',
  ),
  CatalogEntry(
    'ResizeHandle',
    (context, _) =>
        const Examples([Example('Between two panes', _SplitDemo())]),
    summary:
        'The thin line between two panes that the user drags to resize '
        'them.',
  ),
]);
