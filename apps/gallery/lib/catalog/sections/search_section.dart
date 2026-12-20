import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/widgets.dart';

import '../../gallery_actions.dart';
import '../catalog_model.dart';
import '../catalog_tokens.dart';

const _titles = [
  ('Quarterly plan', 'Documents', Ico.page),
  ('Colour tokens', 'Documents', Ico.page),
  ('Pairing a new device', 'Chats', Ico.comment),
  ('Release checklist', 'Chats', Ico.comment),
];

SearchResult _result(int index, String query) {
  final (title, kind, icon) = _titles[index];
  return SearchResult(
    id: title,
    title: title,
    icon: icon,
    typeLabel: kind,
    secondary: 'Notes / $kind',
    snippet: 'A line from the text that matched.',
    titleHighlights: termHighlights(title, [query]),
  );
}

List<SearchResultSection> _sections(String query) {
  final q = query.trim();
  final all = [
    for (var i = 0; i < _titles.length; i++)
      if (_titles[i].$1.toLowerCase().contains(q.toLowerCase())) _result(i, q),
  ];
  return [
    for (final kind in const ['Documents', 'Chats'])
      if (all.any((r) => r.typeLabel == kind))
        SearchResultSection(
          id: kind,
          label: kind,
          results: [
            for (final r in all)
              if (r.typeLabel == kind) r,
          ],
        ),
  ];
}

List<PaletteCommand> _commands() => [
  PaletteCommand(
    id: 'new',
    title: 'New note',
    group: 'Notes',
    icon: Ico.plus,
    shortcutLabel: 'Ctrl+N',
    intent: pressed,
  ),
  PaletteCommand(
    id: 'open',
    title: 'Open note',
    subtitle: 'By title',
    group: 'Notes',
    icon: Ico.page,
    intent: pressed,
  ),
  PaletteCommand(
    id: 'theme',
    title: 'Switch theme',
    group: 'View',
    icon: Ico.sun,
    intent: pressed,
  ),
  PaletteCommand(
    id: 'export',
    title: 'Export',
    group: 'View',
    icon: Ico.download,
    enabled: false,
    disabledReason: 'Nothing selected',
    intent: pressed,
  ),
];

final searchSection = CatalogSection('search', 'Search', [
  CatalogEntry(
    'SearchPanel',
    (context, _) => Examples([
      Example(
        'Live',
        // The panel takes focus when it opens, which would scroll the page to
        // it; it is built when asked for.
        Live<bool>(
          initial: false,
          builder: (context, shown, show) => !shown
              ? SecondaryButton(label: 'Show panel', intent: show(true))
              : Stage(
                  width: Widths.palette,
                  height: Sample.panelStage,
                  child: Typed(
                    builder: (context, controller, _) => Live<String?>(
                      initial: null,
                      builder: (context, kind, put) => ListenableBuilder(
                        listenable: controller,
                        builder: (context, _) => SearchPanel(
                          controller: controller,
                          placeholder: 'Search the notes…',
                          idleNote: 'Type to search.',
                          onQueryChanged: (_) {},
                          onPick: (_) {},
                          sections: [
                            for (final section in _sections(controller.text))
                              if (kind == null || section.id == kind) section,
                          ],
                          narrowedNote: kind == null
                              ? null
                              : 'Showing only $kind',
                          filters: SearchTypeChips(
                            chips: [
                              SearchTypeChip(
                                id: 'all',
                                label: 'All',
                                selected: kind == null,
                                intent: put(null),
                              ),
                              for (final name in const ['Documents', 'Chats'])
                                SearchTypeChip(
                                  id: name,
                                  label: name,
                                  selected: kind == name,
                                  intent: put(kind == name ? null : name),
                                ),
                            ],
                          ),
                          selectionResetKey: Object.hash(controller.text, kind),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    ]),
    summary:
        'A search field with filter chips, grouped results and keyboard '
        'selection.',
  ),
  CatalogEntry(
    'SearchResultRow',
    (context, _) => Examples([
      Example(
        'With type label',
        SizedBox(
          width: Widths.form,
          child: SearchResultRow(
            result: _result(0, 'plan'),
            showTypeLabel: true,
            intent: pressed,
          ),
        ),
      ),
      Example(
        'Disabled',
        SizedBox(
          width: Widths.form,
          child: SearchResultRow(
            result: _result(0, 'plan'),
            intent: UnavailableIntent(),
          ),
        ),
      ),
      Example(
        'Muted title',
        SizedBox(
          width: Widths.form,
          child: SearchResultRow(
            result: const SearchResult(
              id: 'untitled',
              title: 'Untitled',
              titleTone: SearchTitleTone.muted,
              icon: Ico.page,
            ),
            intent: pressed,
          ),
        ),
      ),
      Example(
        'Stand-in title',
        SizedBox(
          width: Widths.form,
          child: SearchResultRow(
            result: const SearchResult(
              id: 'first-line',
              title: 'The first line of an untitled page',
              titleTone: SearchTitleTone.standIn,
              icon: Ico.page,
            ),
            intent: pressed,
          ),
        ),
      ),
    ]),
    summary:
        'One search result showing its icon, marked title, snippet and type.',
  ),
  CatalogEntry(
    'SearchResultsList',
    (context, _) => Examples([
      Example(
        'Grouped',
        Stage(
          width: Widths.form,
          height: Sample.midFrame,
          child: SearchResultsList(sections: _sections(''), onPick: (_) {}),
        ),
      ),
    ]),
    also: const ['SearchGroupHeader'],
    summary:
        'A grouped list of search results that reports the row the user '
        'picks.',
  ),
  CatalogEntry(
    'SearchTypeChips',
    (context, _) => Examples([
      Example(
        'Single choice',
        Live<String>(
          initial: 'all',
          builder: (context, value, put) => SearchTypeChips(
            chips: [
              for (final name in const ['all', 'documents', 'chats'])
                SearchTypeChip(
                  id: name,
                  label: name,
                  selected: value == name,
                  intent: put(name),
                ),
            ],
          ),
        ),
      ),
      Example(
        'Disabled',
        SearchTypeChips(
          chips: [
            SearchTypeChip(
              id: 'documents',
              label: 'Documents',
              selected: false,
              intent: UnavailableIntent(),
            ),
          ],
        ),
      ),
      Example(
        'Removable',
        SearchTypeChips(
          chips: [
            SearchTypeChip(
              id: 'documents',
              label: 'Documents',
              selected: true,
              removable: true,
              intent: pressed,
            ),
          ],
        ),
      ),
    ]),
    summary:
        'A row of filter chips for narrowing search results by kind.',
  ),
  CatalogEntry(
    'HighlightedText',
    (context, _) => Examples([
      Example(
        'Marked ranges',
        HighlightedText(
          'Release checklist',
          style: ts(context.type.ui, context.colors.textPrimary),
          highlights: termHighlights('Release checklist', ['check']),
        ),
      ),
    ]),
    summary:
        'Text with the matching parts of a search marked in colour.',
  ),
  CatalogEntry(
    'CommandPalette',
    (context, _) => Examples([
      Example(
        'Palette',
        opener<PaletteCommand>(
          'Open palette',
          (ctx) => showCommandPalette(ctx, commands: _commands()),
          icon: Ico.search,
          describe: (command) => 'Picked ${command.title}',
        ),
      ),
      Example(
        'Static',
        Stage(
          width: Widths.palette,
          height: Sample.panelStage,
          child: CommandPalette(
            commands: _commands(),
            onRun: (_) {},
            onClose: () {},
            autofocus: false,
          ),
        ),
      ),
      Example(
        'With a query',
        Stage(
          width: Widths.palette,
          height: Sample.midFrame,
          child: CommandPalette(
            commands: _commands(),
            initialQuery: 'note',
            onRun: (_) {},
            onClose: () {},
            autofocus: false,
          ),
        ),
      ),
      Example(
        'By Intent',
        Live<String>(
          initial: 'No command run',
          builder: (context, value, put) => CommandPaletteActions(
            commands: [
              PaletteCommand(
                id: 'ran',
                title: 'Run a command',
                intent: RunIntent(
                  (ctx) => Actions.maybeInvoke(ctx, put('Ran a command')),
                ),
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.sm,
              children: [
                SecondaryButton(
                  label: 'Open palette',
                  intent: const OpenCommandPaletteIntent(),
                ),
                Text(
                  value,
                  style: ts(context.type.uiSmall, context.colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    ]),
    also: const ['CommandPaletteActions', 'showCommandPalette'],
    summary:
        'A searchable popup of commands, grouped and run from the keyboard.',
  ),
]);
