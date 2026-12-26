import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';

/// A button that opens a popover menu of [items] and shows what was picked.
Widget _menuButton(
  String label,
  List<Widget> Function(BuildContext context) items,
) => Live<String>(
  initial: 'Nothing picked',
  builder: (context, value, put) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Space.sm,
    children: [
      Builder(
        builder: (anchor) => Button.secondary(
          label: label,
          icon: Ico.more,
          intent: RunIntent((ctx) async {
            final picked = await showPopover<String>(
              anchor,
              globalRectOf(anchor),
              (_) => MenuList(children: items(anchor)),
            );
            if (picked != null && ctx.mounted) {
              Actions.maybeInvoke(ctx, put(picked));
            }
          }),
        ),
      ),
      Text(
        value,
        style: ts(context.type.uiSmall, context.colors.textSecondary),
      ),
    ],
  ),
);

final menusSection = CatalogSection('menus', 'Menus and popovers', [
  CatalogEntry(
    'MenuItem',
    (context, _) => Examples([
      Example(
        'Rows',
        MenuList(
          children: [
            MenuItem(label: 'Default', intent: pressed),
            MenuItem(label: 'With icon', icon: Ico.pencil, intent: pressed),
            MenuItem(
              label: 'With detail',
              icon: Ico.pencil,
              detail: 'Edits the title and the notes',
              intent: pressed,
            ),
            MenuItem(
              label: 'Selected',
              icon: Ico.check,
              selected: true,
              intent: pressed,
            ),
            MenuItem(
              label: 'With shortcut',
              icon: Ico.copy,
              trailing: const KeyChord(['Ctrl', 'C']),
              intent: pressed,
            ),
            const MenuSeparator(),
            MenuItem(
              label: 'Disabled',
              icon: Ico.clipboardPaste,
              enabled: false,
              intent: pressed,
            ),
            const MenuItem(
              label: 'No Action answers',
              icon: Ico.clipboardPaste,
              intent: UnavailableIntent(),
            ),
            MenuItem(
              label: 'Danger',
              icon: Ico.trash,
              danger: true,
              intent: pressed,
            ),
          ],
        ),
      ),
      Example(
        'Pick rows',
        _menuButton(
          'Pick',
          (_) => const [
            MenuItem(
              label: 'Rename',
              icon: Ico.pencil,
              intent: PickIntent('Picked Rename'),
            ),
            MenuItem(
              label: 'Duplicate',
              icon: Ico.duplicate,
              intent: PickIntent('Picked Duplicate'),
            ),
            MenuSeparator(),
            MenuItem(
              label: 'Not yet valid',
              enabled: false,
              intent: PickIntent('Picked nothing'),
            ),
            MenuItem(
              label: 'Delete',
              icon: Ico.trash,
              danger: true,
              intent: PickIntent('Picked Delete'),
            ),
          ],
        ),
      ),
      Example(
        'closesMenu',
        Live<String>(
          initial: 'No command run',
          builder: (context, value, put) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.sm,
            children: [
              Builder(
                builder: (anchor) => Button.secondary(
                  label: 'Folder',
                  icon: Ico.folder,
                  intent: RunIntent(
                    (ctx) => showPopover<void>(
                      anchor,
                      globalRectOf(anchor),
                      (_) => MenuList(
                        children: [
                          MenuItem(
                            label: 'Change folder…',
                            icon: Ico.folderOpen,
                            closesMenu: true,
                            intent: RunIntent(
                              (_) => Actions.maybeInvoke(
                                ctx,
                                put('Ran Change folder'),
                              ),
                            ),
                          ),
                          MenuItem(
                            label: 'Stays open when run',
                            icon: Ico.info,
                            intent: pressed,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                value,
                style: ts(context.type.uiSmall, context.colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    ]),
    summary:
        'One command row inside a menu, with optional icon, shortcut and '
        'detail.',
  ),
  CatalogEntry(
    'MenuList',
    (context, _) => Examples([
      Example(
        'With header',
        MenuList(
          header: 'Sort by',
          children: [
            MenuItem(label: 'Name', selected: true, intent: pressed),
            MenuItem(label: 'Date', intent: pressed),
          ],
        ),
      ),
      Example(
        'On a bare surface',
        MenuSurface(
          width: Widths.popover,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MenuHeader('Group'),
              MenuItem(label: 'First', intent: pressed),
              const MenuSeparator(),
              MenuItem(label: 'Second', intent: pressed),
            ],
          ),
        ),
      ),
    ]),
    also: const ['MenuSurface', 'MenuHeader', 'MenuSeparator'],
    summary:
        'A menu surface holding command rows and separators, with an '
        'optional header.',
  ),
  CatalogEntry(
    'AppTooltip',
    (context, _) => Examples([
      Example(
        'Label (hover)',
        AppTooltip(
          label: 'Save',
          child: Button.icon(Ico.save, semanticLabel: 'Save', intent: pressed),
        ),
      ),
      Example(
        'With shortcut (hover)',
        AppTooltip(
          label: 'Search',
          shortcut: 'Ctrl+K',
          child: Button.icon(
            Ico.search,
            semanticLabel: 'Search',
            intent: pressed,
          ),
        ),
      ),
    ]),
    summary:
        'A small elevated label that names an icon-only button, with its '
        'shortcut.',
  ),
  CatalogEntry(
    'Keycap',
    (context, _) => const Examples([
      Example('Key', Keycap('Esc')),
      Example('Raised', Keycap('Ctrl', raised: true)),
      Example('Chord', KeyChord(['Ctrl', 'Shift', 'P'])),
    ]),
    also: const ['KeyChord'],
    summary: 'A small key label showing one shortcut key or a key chord.',
  ),
]);
