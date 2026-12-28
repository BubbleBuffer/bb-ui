import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/files.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

final listsSection = CatalogSection('lists', 'Lists and rows', [
  CatalogEntry(
    'MarkedRow',
    (context, _) {
      final c = context.colors;
      return Examples([
        Example(
          'Default',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedRow(label: 'Write the draft', colour: c.accent),
            ),
          ),
        ),
        Example(
          'Disabled',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedRow(
                label: 'Write the draft',
                colour: c.accent,
                intent: const UnavailableIntent(),
              ),
            ),
          ),
        ),
        Example(
          'Dot, small',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedRow(
                label: 'Reviewed',
                colour: c.okBg,
                dot: true,
                small: true,
              ),
            ),
          ),
        ),
        Example(
          'Detail and trailing',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedRow(
                label: 'Send the file',
                colour: c.attnBg,
                detail: Text(
                  'Due tomorrow',
                  style: ts(context.type.caption, c.textSecondary),
                ),
                trailing: const Keycap('D'),
              ),
            ),
          ),
        ),
        Example(
          'Tappable',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedRow(
                label: 'Open it',
                colour: c.infoBg,
                oneLine: true,
                intent: pressed,
              ),
            ),
          ),
        ),
      ]);
    },
    summary:
        'One list row with a colour bar or dot marking its section or '
        'chapter.',
  ),
  CatalogEntry(
    'MarkedList',
    (context, _) {
      final c = context.colors;
      return Examples([
        Example(
          'Plain',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedList(
                rows: [
                  MarkedRow(label: 'First', colour: c.accent),
                  MarkedRow(label: 'Second', colour: c.okBg),
                  MarkedRow(label: 'Third', colour: c.dangerBg),
                ],
              ),
            ),
          ),
        ),
        Example(
          'Divided',
          Stage(
            width: Widths.dialog,
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: MarkedList(
                divided: true,
                rows: [
                  MarkedRow(label: 'First', colour: c.accent),
                  MarkedRow(label: 'Second', colour: c.okBg),
                  MarkedRow(label: 'Third', colour: c.dangerBg),
                ],
              ),
            ),
          ),
        ),
      ]);
    },
    summary:
        'A column of colour-marked rows, optionally with hairlines between '
        'them.',
  ),
  CatalogEntry(
    'TreeRow',
    (context, _) => Examples([
      Example(
        'Tree',
        Stage(
          width: Widths.panel,
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: Live<String>(
              initial: 'notes',
              builder: (context, selected, pick) => Live<bool>(
                initial: true,
                builder: (context, open, setOpen) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TreeRow(
                      label: 'Projects',
                      icon: Ico.folder,
                      expanded: open,
                      onToggleExpanded: () =>
                          Actions.maybeInvoke(context, setOpen(!open)),
                      intent: (_) => pressed,
                    ),
                    if (open) ...[
                      for (final name in const ['notes', 'plans'])
                        TreeRow(
                          label: name,
                          depth: 1,
                          icon: Ico.page,
                          selected: selected == name,
                          intent: (_) => pick(name),
                        ),
                    ],
                    TreeRow(
                      label: 'Archive',
                      icon: Ico.folder,
                      expanded: false,
                      onToggleExpanded: () {},
                      intent: (_) => pressed,
                    ),
                    TreeRow(label: 'Unavailable', icon: Ico.page),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      Example(
        'Trailing actions',
        Stage(
          width: Widths.panel,
          child: Padding(
            padding: const EdgeInsets.all(Space.xs),
            child: TreeRow(
              label: 'Always shown',
              icon: Ico.page,
              trailingAlwaysVisible: true,
              trailing: [
                Button.icon(
                  Ico.more,
                  size: ControlSize.xs,
                  semanticLabel: 'More',
                  intent: pressed,
                ),
              ],
              intent: (_) => pressed,
            ),
          ),
        ),
      ),
    ]),
    summary:
        'One row in a hierarchical tree, with indentation, expand chevron '
        'and actions.',
  ),
  CatalogEntry(
    'ReferenceChip',
    (context, _) {
      final c = context.colors;
      return Examples([
        Example('Label', ReferenceChip(label: 'Reference', colour: c.accent)),
        Example(
          'Other colour',
          ReferenceChip(label: 'Collection', colour: c.pawBg),
        ),
        Example(
          'Tappable',
          ReferenceChip(label: 'Open', colour: c.infoBg, intent: pressed),
        ),
        Example(
          'Disabled',
          ReferenceChip(
            label: 'Open',
            colour: c.infoBg,
            intent: const UnavailableIntent(),
          ),
        ),
      ]);
    },
    summary:
        'A small label with a colour dot that links to a place inside '
        'running text.',
  ),
  CatalogEntry(
    'ListRow',
    (context, _) => Examples([
      Example(
        'Default',
        SizedBox(
          width: Widths.menu,
          child: ListRow(label: 'Default', intent: pressed),
        ),
      ),
      Example(
        'With icon',
        SizedBox(
          width: Widths.menu,
          child: ListRow(label: 'With icon', icon: Ico.pencil, intent: pressed),
        ),
      ),
      Example(
        'With detail',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'With detail',
            icon: Ico.pencil,
            detail: 'Edits the title and the notes',
            intent: pressed,
          ),
        ),
      ),
      Example(
        'Selected',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'Selected',
            icon: Ico.check,
            selected: true,
            intent: pressed,
          ),
        ),
      ),
      Example(
        'With shortcut',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'With shortcut',
            icon: Ico.copy,
            shortcut: 'Ctrl+C',
            intent: pressed,
          ),
        ),
      ),
      Example(
        'Danger',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'Danger',
            icon: Ico.trash,
            danger: true,
            intent: pressed,
          ),
        ),
      ),
      const Example(
        'No Action answers',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'No Action answers',
            icon: Ico.clipboardPaste,
            intent: UnavailableIntent(),
          ),
        ),
      ),
      Example(
        'Busy',
        TickerMode(
          enabled: false,
          child: SizedBox(
            width: Widths.menu,
            child: ListRow(label: 'Busy', intent: pressed, busy: true),
          ),
        ),
      ),
      Example(
        'Tall',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'Tall',
            icon: Ico.pencil,
            intent: pressed,
            tall: true,
          ),
        ),
      ),
      Example(
        'Tall, selected',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'Selected',
            icon: Ico.check,
            selected: true,
            intent: pressed,
            tall: true,
          ),
        ),
      ),
      const Example(
        'Tall, no Action answers',
        SizedBox(
          width: Widths.menu,
          child: ListRow(
            label: 'No Action answers',
            icon: Ico.clipboardPaste,
            intent: UnavailableIntent(),
            tall: true,
          ),
        ),
      ),
    ]),
    summary:
        'One list or menu row built on Pressable, with icon, detail, shortcut, '
        'danger, busy and tall sheet forms.',
  ),
  CatalogEntry(
    'FileBrowser',
    (context, _) => Examples([
      for (final width in const [280.0, 720.0])
        Example(
          'Frame ${width.round()}',
          Stage(
            width: width,
            height: Sample.wideFrame,
            child: FileBrowser(
              crumbs: [
                Crumb(label: 'Home', intent: pressed),
                Crumb(label: 'Projects', intent: pressed),
                Crumb(label: 'Blueprint', intent: pressed),
              ],
              items: const [
                FileItem(name: 'Docs', folder: true),
                FileItem(name: 'Archive', folder: true, hidden: true),
                FileItem(name: 'notes.md', size: 4301),
                FileItem(name: 'invoice.pdf', size: 1363148),
                FileItem(name: 'bundle.zip', size: 987654321),
              ],
              open: (_) => pressed,
              up: pressed,
              selected: 'notes.md',
              partial: true,
            ),
          ),
        ),
    ]),
    also: const ['CrumbBar', 'Crumb', 'FileItem'],
    summary:
        'A folder to browse: crumbs, one filter field and a lazy list of files '
        'and folders with sizes.',
  ),
]);
