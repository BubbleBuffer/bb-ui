// A search panel: the field, a slot for filters, the grouped results and the
// explanation lines. Up and down move the selection through the flattened
// results, Enter picks it, and the field takes focus on open. The host owns
// the query, the results and what picking one does.

import 'package:flutter/widgets.dart';

import '../fields/fields.dart';
import '../layout/lines.dart';
import '../lists/list_cursor.dart';
import '../tokens.dart';
import 'search_result.dart';
import 'search_result_widgets.dart';

class SearchPanel extends StatefulWidget {
  const SearchPanel({
    super.key,
    required this.controller,
    required this.onQueryChanged,
    required this.onPick,
    required this.sections,
    this.fieldKey,
    this.placeholder,
    this.filters,
    this.idleNote = '',
    this.emptyNote = 'No results',
    this.narrowedNote,
    this.correction,
    this.correctionPrefix = 'Showing results for ',
    this.selectionResetKey,
    this.autofocus = true,
  });
  final TextEditingController controller;

  /// Called with the new query text after the user types.
  final ValueChanged<String> onQueryChanged;

  /// Called with the result the user picked, by tap or by Enter.
  final ValueChanged<SearchResult> onPick;

  /// The results for the current query, or null when the query is empty.
  final List<SearchResultSection>? sections;

  /// The query field's key, and its placeholder (the field's own by default).
  final Key? fieldKey;
  final String? placeholder;

  /// Shown between the field and the results, such as a [SearchTypeChips] row.
  final Widget? filters;

  /// Shown instead of the results while the query is empty, and when no
  /// result matches.
  final String idleNote;
  final String emptyNote;

  /// A line under the results saying they are narrowed, or null for none.
  /// Keyed `search-narrowed-hint`.
  final String? narrowedNote;

  /// The query the results are really for when it differs from the typed
  /// one, or null. It follows [correctionPrefix] in italics, under the
  /// results, keyed `search-correction-hint`.
  final String? correction;
  final String correctionPrefix;

  /// The selection returns to the first row whenever this value changes
  /// (compared with `==`). Without one, the selected row stays selected for
  /// as long as it is among the results.
  final Object? selectionResetKey;

  /// Whether the query field takes the focus when the panel opens. False
  /// leaves the focus where it is (a panel shown beside other content).
  final bool autofocus;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> {
  late final _focus = FocusNode(onKeyEvent: _key);
  final _reveal = ListReveal();
  late final _cursor = ListCursor<SearchResult>(
    items: _order,
    idOf: (result) => result.id,
  )..addListener(_changed);

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(SearchPanel old) {
    super.didUpdateWidget(old);
    // A new result list starts at the first row.
    final reset = old.selectionResetKey != widget.selectionResetKey;
    if (reset || old.sections != widget.sections) {
      _cursor.setItems(_order, reset: reset);
    }
    if (reset) _reveal.top();
  }

  @override
  void dispose() {
    _focus.dispose();
    _cursor.dispose();
    _reveal.dispose();
    super.dispose();
  }

  List<SearchResult> get _order => [
    for (final section in widget.sections ?? const <SearchResultSection>[])
      ...section.results,
  ];

  KeyEventResult _key(FocusNode _, KeyEvent e) => _cursor.onKey(
    e,
    onPick: widget.onPick,
    editing: widget.controller.value,
    reveal: _reveal,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final sections = widget.sections;
    final total = _cursor.items.length;
    final correction = widget.correction;
    final narrowed = widget.narrowedNote;
    final filters = widget.filters;
    Widget note(String s) => Padding(
      padding: const EdgeInsets.all(Space.lg),
      child: Text(s, style: ts(ty.ui, c.textTertiary, weight: Weight.regular)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.md,
            Space.md,
            Space.sm,
          ),
          child: SearchField(
            fieldKey: widget.fieldKey,
            controller: widget.controller,
            focusNode: _focus,
            onChanged: widget.onQueryChanged,
            placeholder: widget.placeholder,
          ),
        ),
        if (filters != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.md, 0, Space.md, Space.sm),
            child: filters,
          ),
        HLine(color: c.divider),
        Expanded(
          child: sections == null
              ? note(widget.idleNote)
              : total == 0
              ? note(widget.emptyNote)
              : SearchResultsList(
                  sections: sections,
                  showActive: true,
                  active: _cursor.active,
                  reveal: _reveal,
                  padding: const EdgeInsets.all(Space.xs),
                  onPick: widget.onPick,
                ),
        ),
        if (narrowed != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.lg,
              Space.sm,
              Space.lg,
              Space.md,
            ),
            child: Text(
              narrowed,
              key: const ValueKey('search-narrowed-hint'),
              style: ts(ty.uiSmall, c.textTertiary, weight: Weight.regular),
            ),
          ),
        if (correction != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.lg,
              Space.sm,
              Space.lg,
              Space.md,
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: widget.correctionPrefix),
                  TextSpan(
                    text: correction,
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                ],
              ),
              key: const ValueKey('search-correction-hint'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(ty.uiSmall, c.textTertiary, weight: Weight.regular),
            ),
          ),
      ],
    );
  }
}
