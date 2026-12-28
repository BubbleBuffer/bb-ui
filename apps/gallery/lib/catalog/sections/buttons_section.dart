import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';

const _unavailable = UnavailableIntent();

Widget _pressableLook(BuildContext context, PressableState state, String text) {
  final c = context.colors;
  final fill = !state.enabled
      ? (state.busy ? c.bgHover : c.bgTertiary)
      : state.hovered
      ? c.accentHover
      : c.accent;
  final ink = state.enabled ? c.onAccent : c.textDisabled;
  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.md,
      vertical: Space.sm,
    ),
    decoration: BlockDecoration(color: fill, borderRadius: context.shape.ctl),
    child: Text(text, style: ts(context.type.ui, ink, weight: Weight.strong)),
  );
}

final buttonsSection = CatalogSection('buttons', 'Buttons', [
  CatalogEntry(
    'Button',
    (context, _) => Examples([
      Example('Primary', Button.primary(label: 'Save', intent: pressed)),
      Example('Secondary', Button.secondary(label: 'Cancel', intent: pressed)),
      Example('Quiet', Button.quiet(label: 'Share', intent: pressed)),
      Example('Danger', Button.danger(label: 'Delete', intent: pressed)),
      Example(
        'Destructive',
        Button.destructive(label: 'Delete', intent: pressed),
      ),
      Example(
        'With icon',
        Button.primary(label: 'Add', icon: Ico.plus, intent: pressed),
      ),
      Example(
        'With key hint',
        Button.primary(label: 'Save', keyHint: 'Ctrl+S', intent: pressed),
      ),
      Example(
        'Icon only',
        Button.icon(Ico.settings, semanticLabel: 'Settings', intent: pressed),
      ),
      Example(
        'Icon only, selected',
        Button.icon(
          Ico.star,
          selected: true,
          semanticLabel: 'Starred',
          intent: pressed,
        ),
      ),
      Example(
        'Icon only, tooltip',
        Button.icon(
          Ico.copy,
          semanticLabel: 'Copy',
          tooltip: 'Copy',
          intent: pressed,
        ),
      ),
      Example(
        'Opens something',
        Live<bool>(
          initial: false,
          builder: (context, open, put) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.sm,
            children: [
              Button.secondary(label: 'View', open: open, intent: put(!open)),
              Button.primary(label: 'Add', open: open, intent: put(!open)),
              Button.quiet(
                label: 'Sort',
                icon: Ico.slidersHorizontal,
                open: open,
                intent: put(!open),
              ),
              Button.icon(
                Ico.slidersHorizontal,
                open: open,
                semanticLabel: 'Filters',
                intent: put(!open),
              ),
            ],
          ),
        ),
      ),
      Example(
        'Opens something, open',
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.sm,
          children: [
            Button.secondary(label: 'View', open: true, intent: pressed),
            Button.quiet(label: 'Sort', open: true, intent: pressed),
            Button.icon(
              Ico.slidersHorizontal,
              open: true,
              semanticLabel: 'Filters',
              intent: pressed,
            ),
          ],
        ),
      ),
      Example(
        'Icon only, outlined, beside a field',
        Stage(
          width: Widths.dialog,
          child: Row(
            spacing: Space.sm,
            children: [
              const Expanded(
                child: Field(placeholder: 'Search', leading: Ico.search),
              ),
              Button.icon(
                Ico.slidersHorizontal,
                outline: true,
                open: false,
                semanticLabel: 'Filters',
                intent: pressed,
              ),
            ],
          ),
        ),
      ),
      Example(
        'Quiet, colour',
        Button.quiet(
          label: 'Delete',
          color: KitInks.of(context.colors).danger,
          intent: pressed,
        ),
      ),
      const Example(
        'No Action answers',
        Button.primary(label: 'Save', intent: _unavailable),
      ),
      const Example(
        'Secondary, no Action answers',
        Button.secondary(label: 'Cancel', intent: _unavailable),
      ),
      const Example(
        'Quiet, no Action answers',
        Button.quiet(label: 'Share', intent: _unavailable),
      ),
      const Example(
        'Icon only, no Action answers',
        Button.icon(Ico.trash, semanticLabel: 'Delete', intent: _unavailable),
      ),
      Example(
        'Expand',
        Stage(
          width: Widths.popover,
          child: Button.primary(
            label: 'Continue',
            expand: true,
            intent: pressed,
          ),
        ),
      ),
      for (final size in ControlSize.values)
        Example(
          'size ${size.name}',
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Button.primary(label: 'Save', size: size, intent: pressed),
              const Gap(Space.sm),
              Button.secondary(label: 'Cancel', size: size, intent: pressed),
              const Gap(Space.sm),
              Button.quiet(label: 'Share', size: size, intent: pressed),
              const Gap(Space.sm),
              Button.icon(
                Ico.plus,
                size: size,
                semanticLabel: 'Add',
                intent: pressed,
              ),
            ],
          ),
        ),
      for (final glyph in IconSize.values)
        Example(
          'glyph ${glyph.name}',
          Button.icon(
            Ico.plus,
            glyph: glyph,
            size: ControlSize.xxl,
            semanticLabel: 'Add',
            intent: pressed,
          ),
        ),
      Example(
        'In a tone',
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.sm,
          children: [
            Button.secondary(
              label: 'Paint',
              icon: Ico.palette,
              fillTone: Tone.lilac,
              intent: pressed,
            ),
            Button.icon(
              Ico.star,
              semanticLabel: 'Star',
              fillTone: Tone.sun,
              intent: pressed,
            ),
          ],
        ),
      ),
      Example(
        'Busy',
        TickerMode(
          enabled: false,
          child: Button.primary(label: 'Save', intent: pressed, busy: true),
        ),
      ),
    ]),
    summary:
        'The one button widget: tone, fill and outline properties with '
        'primary, secondary, quiet, danger and destructive presets, plus '
        'icon-only.',
  ),
  CatalogEntry(
    'CopyButton',
    (context, _) => Examples([
      const Example('Default', CopyButton('bb_ui')),
      const Example('size lg', CopyButton('bb_ui', size: ControlSize.lg)),
    ]),
    summary:
        'A small icon button that copies text and shows a tick for a '
        'moment.',
  ),
  CatalogEntry(
    'FooterAction',
    (context, _) => Examples([
      Example('Default', FooterAction(label: 'Open', intent: pressed)),
      Example(
        'Main',
        FooterAction(label: 'Continue', main: true, intent: pressed),
      ),
      const Example(
        'Disabled',
        FooterAction(label: 'Open', intent: _unavailable),
      ),
    ]),
    summary:
        'A quiet text action for the bottom of a card, filled when it is '
        'the main one.',
  ),
  CatalogEntry(
    'Pressable',
    (context, _) => Examples([
      Example(
        'Enabled',
        Pressable(
          intent: pressed,
          control: Pressable,
          label: 'Enabled',
          semanticLabel: 'Enabled',
          builder: (context, state) =>
              _pressableLook(context, state, 'Enabled'),
        ),
      ),
      Example(
        'No Action answers',
        Pressable(
          intent: _unavailable,
          control: Pressable,
          label: 'No Action answers',
          semanticLabel: 'No Action answers',
          builder: (context, state) =>
              _pressableLook(context, state, 'Disabled'),
        ),
      ),
      Example(
        'Busy',
        Pressable(
          intent: pressed,
          control: Pressable,
          label: 'Busy',
          semanticLabel: 'Busy',
          busy: true,
          builder: (context, state) => _pressableLook(context, state, 'Busy'),
        ),
      ),
    ]),
    also: const ['TouchArea'],
    summary:
        'The one base for pressable controls: state, semantics, tooltip and '
        'touch size.',
  ),
  CatalogEntry(
    'PhraseButton',
    summary: 'A short phrase to press: a question, or the blank in a sentence.',
    (context, _) => Examples([
      Example('Question', PhraseButton('What is new?', intent: Run(() {}))),
      Example(
        'Blank',
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: Space.xs,
          children: [
            Text(
              'Every',
              style: ts(context.type.ui, context.colors.textPrimary),
            ),
            PhraseButton(
              'morning',
              width: Widths.label,
              style: ts(context.type.ui, context.colors.textPrimary),
              intent: Run(() {}),
            ),
          ],
        ),
      ),
      const Example('Off', PhraseButton('What is new?', intent: null)),
    ]),
  ),
  CatalogEntry(
    'TextLink',
    summary: 'A link or an action that reads as a part of the text around it.',
    (context, _) => Examples([
      Example(
        'Link',
        TextLink(
          'Repository',
          uri: Uri.parse('https://example.com'),
          style: ts(context.type.ui, context.colors.textPrimary),
        ),
      ),
    ]),
  ),
]);
