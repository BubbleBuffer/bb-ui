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
  final ink = state.enabled ? c.accentInk : c.textDisabled;
  return Container(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.md,
      vertical: Space.sm,
    ),
    decoration: BoxDecoration(color: fill, borderRadius: context.shape.ctl),
    child: Text(text, style: ts(context.type.ui, ink, weight: Weight.strong)),
  );
}

final buttonsSection = CatalogSection('buttons', 'Buttons', [
  CatalogEntry(
    'PrimaryButton',
    (context, _) => Examples([
      Example('Default', PrimaryButton(label: 'Save', intent: pressed)),
      Example(
        'With key hint',
        PrimaryButton(label: 'Save', keyHint: 'Ctrl+S', intent: pressed),
      ),
      Example(
        'With icon',
        PrimaryButton(label: 'Add', icon: Ico.plus, intent: pressed),
      ),
      const Example(
        'Disabled',
        PrimaryButton(label: 'Save', intent: _unavailable),
      ),
      for (final size in ControlSize.values)
        Example(
          'size ${size.name}',
          PrimaryButton(label: 'Save', size: size, intent: pressed),
        ),
      Example(
        'Expand',
        Stage(
          width: Widths.popover,
          child: PrimaryButton(
            label: 'Continue',
            expand: true,
            intent: pressed,
          ),
        ),
      ),
    ]),
    summary: 'The primary action on a view, filled in the accent colour.',
  ),
  CatalogEntry(
    'SecondaryButton',
    (context, _) => Examples([
      Example('Default', SecondaryButton(label: 'Cancel', intent: pressed)),
      Example(
        'With icon',
        SecondaryButton(label: 'Copy', icon: Ico.copy, intent: pressed),
      ),
      Example(
        'Danger',
        SecondaryButton(label: 'Delete', danger: true, intent: pressed),
      ),
      Example(
        'With key hint',
        SecondaryButton(label: 'Cancel', keyHint: 'Esc', intent: pressed),
      ),
      const Example(
        'Disabled',
        SecondaryButton(label: 'Cancel', intent: _unavailable),
      ),
      for (final size in ControlSize.values)
        Example(
          'size ${size.name}',
          SecondaryButton(label: 'Cancel', size: size, intent: pressed),
        ),
    ]),
    summary: 'A bordered button for a second action beside the main one.',
  ),
  CatalogEntry(
    'OutlineButton',
    (context, _) => Examples([
      Example('Default', OutlineButton(label: 'Manage', intent: pressed)),
      Example(
        'With icon',
        OutlineButton(label: 'Export', icon: Ico.download, intent: pressed),
      ),
      Example(
        'Danger',
        OutlineButton(label: 'Remove', danger: true, intent: pressed),
      ),
      Example(
        'With key hint',
        OutlineButton(label: 'Manage', keyHint: 'Ctrl+M', intent: pressed),
      ),
      const Example(
        'Disabled',
        OutlineButton(label: 'Manage', intent: _unavailable),
      ),
    ]),
    summary: 'A secondary button with a thin outline and no fill.',
  ),
  CatalogEntry(
    'TextBtn',
    (context, _) => Examples([
      Example('Default', TextBtn('Share', intent: pressed)),
      Example('With icon', TextBtn('Link', icon: Ico.link, intent: pressed)),
      Example(
        'With key hint',
        TextBtn('Share', keyHint: 'Ctrl+S', intent: pressed),
      ),
      Example(
        'Colour',
        TextBtn(
          'Delete',
          color: KitInks.of(context.colors).danger,
          intent: pressed,
        ),
      ),
      Example('Disabled', TextBtn('Share', intent: _unavailable)),
      for (final size in ControlSize.values)
        Example(
          'size ${size.name}',
          TextBtn('Share', size: size, intent: pressed),
        ),
    ]),
    summary:
        'A button shown as plain text, with a hover background, for quiet '
        'actions.',
  ),
  CatalogEntry(
    'IconBtn',
    (context, _) => Examples([
      Example(
        'Default',
        IconBtn(Ico.settings, semanticLabel: 'Settings', intent: pressed),
      ),
      Example(
        'Selected',
        IconBtn(
          Ico.star,
          selected: true,
          semanticLabel: 'Starred',
          intent: pressed,
        ),
      ),
      const Example(
        'Disabled',
        IconBtn(Ico.trash, semanticLabel: 'Delete', intent: _unavailable),
      ),
      Example(
        'Tooltip',
        IconBtn(
          Ico.copy,
          semanticLabel: 'Copy',
          tooltip: 'Copy',
          intent: pressed,
        ),
      ),
      for (final size in ControlSize.values)
        Example(
          'size ${size.name}',
          IconBtn(Ico.plus, size: size, semanticLabel: 'Add', intent: pressed),
        ),
      for (final glyph in IconSize.values)
        Example(
          'glyph ${glyph.name}',
          IconBtn(
            Ico.plus,
            glyph: glyph,
            size: ControlSize.xxl,
            semanticLabel: 'Add',
            intent: pressed,
          ),
        ),
    ]),
    summary: 'A square button that shows only an icon, for compact actions.',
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
    'Button',
    (context, _) => Examples([
      Example(
        'Primary',
        Button(label: 'Save', kind: ButtonKind.primary, intent: pressed),
      ),
      Example('Secondary', Button(label: 'Cancel', intent: pressed)),
      Example(
        'Quiet',
        Button(label: 'Share', kind: ButtonKind.quiet, intent: pressed),
      ),
      Example('Danger', Button(label: 'Delete', danger: true, intent: pressed)),
      Example(
        'With icon',
        Button(
          label: 'Add',
          icon: Ico.plus,
          kind: ButtonKind.primary,
          intent: pressed,
        ),
      ),
      Example(
        'With key hint',
        Button(
          label: 'Save',
          keyHint: 'Ctrl+S',
          kind: ButtonKind.primary,
          intent: pressed,
        ),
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
      const Example(
        'No Action answers',
        Button(label: 'Save', kind: ButtonKind.primary, intent: _unavailable),
      ),
      Example(
        'Busy',
        TickerMode(
          enabled: false,
          child: Button(
            label: 'Save',
            kind: ButtonKind.primary,
            intent: pressed,
            busy: true,
          ),
        ),
      ),
    ]),
    summary:
        'The one button widget: primary, secondary and quiet kinds, plus '
        'icon-only, with busy and danger states.',
  ),
]);
