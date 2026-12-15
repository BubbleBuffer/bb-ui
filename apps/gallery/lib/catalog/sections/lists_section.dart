import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';

final listsSection = CatalogSection('lists', 'Lists and rows', [
  CatalogEntry('MarkedRow', (context, _) {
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
  }),
  CatalogEntry('MarkedList', (context, _) {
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
  }),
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
                IconBtn(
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
  ),
  CatalogEntry('ReferenceChip', (context, _) {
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
  }),
]);
