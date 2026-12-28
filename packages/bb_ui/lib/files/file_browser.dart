// A folder's contents to browse: its crumbs, a filter field and the rows.
// The app brings the items and the Intents; this reads no disk and knows no
// protocol.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart' show Run, intentHandler;
import '../buttons/buttons.dart';
import '../fields/field.dart';
import '../icons/icons.dart';
import '../lists/list_cursor.dart';
import '../lists/list_row.dart';
import '../search/list_search.dart';
import '../status/spinner.dart';
import '../tokens.dart';
import 'crumb_bar.dart';
import 'file_item.dart';

/// Bytes in one kilobyte, step or megabyte.
const _kilo = 1024;

/// A file's size in short form: `812 B`, `4.2 KB`, `1.3 MB`.
String _formatSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  if (bytes < _kilo) return '$bytes B';
  var value = bytes / _kilo;
  var unit = 1;
  while (value >= _kilo && unit < units.length - 1) {
    value /= _kilo;
    unit++;
  }
  return '${value.toStringAsFixed(1)} ${units[unit]}';
}

/// A folder's contents to browse with a mouse, keys or a finger.
///
/// The top row is the [CrumbBar] for [crumbs], with one filter field below it
/// that narrows [items] by name as the person types, ignoring case. Rows are
/// [ListRow]s in the order given: folders with a folder icon and no size,
/// files with a file icon and their [FileItem.size] at the end. A hidden item
/// uses the quiet text colour. The list is lazy, so a large folder scrolls.
///
/// Up and Down move the active row, Enter runs [open] for it and Backspace in
/// an empty filter or Alt+Up runs [up]. Changing [crumbs] empties the filter,
/// returns the active row and scrolls to the top; changing only [items]
/// keeps both. With [up], an Up button stands before the crumbs and is
/// disabled at the top. [loading] keeps the old rows and shows a [Spinner] in
/// the filter row, or in the middle before any rows are there. [message] takes
/// the list's place, for an error or an empty folder; [partial] adds a quiet
/// line at the end.
///
/// Only one row is marked. The [selected] item is marked while the filter
/// field has not been typed in or moved with the keys since the folder opened;
/// after that the active row is marked while the field has the focus. The
/// first Up or Down starts from [selected] when there is one, and Enter
/// without having typed or moved opens [selected], or the first row when
/// nothing is selected.
class FileBrowser extends StatefulWidget {
  /// Creates a file browser for one folder.
  const FileBrowser({
    super.key,
    required this.crumbs,
    required this.items,
    required this.open,
    this.up,
    this.selected,
    this.loading = false,
    this.message,
    this.partial = false,
    this.autofocus = false,
  });

  /// The folder's path, ending in the current place.
  final List<Crumb> crumbs;

  /// The folder's contents, in the order they are shown.
  final List<FileItem> items;

  /// The Intent a row opens with a tap or Enter.
  final Intent Function(FileItem) open;

  /// The Intent for Backspace in an empty filter and Alt+Up, or null for
  /// neither.
  final Intent? up;

  /// The name of the selected item, if there is one.
  final String? selected;

  /// Whether the folder is loading. Old rows stay visible and a [Spinner]
  /// shows in the filter row; with no rows yet the spinner is in the middle.
  final bool loading;

  /// A message shown in place of the list, such as an error or an empty
  /// folder's words, or null.
  final String? message;

  /// Whether a quiet line says that more files are not shown.
  final bool partial;

  /// Whether the filter field takes the focus when the browser opens.
  final bool autofocus;

  @override
  State<FileBrowser> createState() => _FileBrowserState();
}

class _FileBrowserState extends State<FileBrowser> {
  final _reveal = ListReveal();
  final _filter = TextEditingController();
  late final _focus = FocusNode(onKeyEvent: _onKey);
  bool _keysUsed = false;
  late final ListSearch<FileItem> _search = ListSearch<FileItem>(
    find: _find,
    idOf: (item) => item,
  );

  String get _folder =>
      widget.crumbs.map((crumb) => crumb.label).join('\u0000');

  List<FileItem> _find(String query) {
    final wanted = query.toLowerCase();
    return [
      for (final item in widget.items)
        if (wanted.isEmpty || item.name.toLowerCase().contains(wanted)) item,
    ];
  }

  @override
  void initState() {
    super.initState();
    _search.search('');
    _syncSelected();
    _search.addListener(_changed);
    _focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(FileBrowser old) {
    super.didUpdateWidget(old);
    final moved =
        _folder != old.crumbs.map((crumb) => crumb.label).join('\u0000');
    if (moved) {
      _filter.clear();
      _keysUsed = false;
      _search.search('');
      _syncSelected();
      _reveal.top();
    } else {
      _search.refresh();
      if (!_keysUsed) _syncSelected();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _focus.dispose();
    _filter.dispose();
    _search.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _syncSelected() {
    final selected = widget.selected;
    final at = selected == null
        ? -1
        : _search.items.indexWhere((item) => item.name == selected);
    _search.activate(at < 0 ? 0 : at);
  }

  void _typed(String query) {
    _keysUsed = true;
    _search.search(query);
  }

  void _open(FileItem item) {
    intentHandler(context, widget.open(item))?.call();
  }

  void _up() {
    final up = widget.up;
    if (up == null) return;
    intentHandler(context, up)?.call();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final pressed = event is KeyDownEvent;
    final key = event.logicalKey;
    if (widget.up != null &&
        key == LogicalKeyboardKey.arrowUp &&
        HardwareKeyboard.instance.isAltPressed) {
      if (pressed) _up();
      return KeyEventResult.handled;
    }
    if (widget.up != null &&
        key == LogicalKeyboardKey.backspace &&
        _filter.text.isEmpty) {
      if (pressed) _up();
      return KeyEventResult.handled;
    }
    final moving =
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown;
    if (pressed && moving && !_keysUsed) {
      _keysUsed = true;
      setState(() {});
    }
    return _search.onKey(
      event,
      onPick: _open,
      editing: _filter.value,
      reveal: _reveal,
    );
  }

  Widget _body(BuildContext context) {
    final c = context.colors;
    final ty = context.type;
    final items = _search.items;
    if (widget.loading && widget.items.isEmpty) {
      return const Center(child: Spinner());
    }
    final message = widget.message;
    if (message != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: ts(ty.ui, c.textSecondary, weight: Weight.regular),
          ),
        ),
      );
    }
    if (items.isEmpty && _search.query.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.lg),
          child: Text(
            'No matches',
            textAlign: TextAlign.center,
            style: ts(ty.ui, c.textSecondary, weight: Weight.regular),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _reveal.scroll,
      padding: const EdgeInsets.all(Space.xs),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        final size = item.folder ? null : item.size;
        final sizeText = size == null ? null : _formatSize(size);
        final marked = _keysUsed && _focus.hasFocus
            ? i == _search.active
            : item.name == widget.selected;
        return RevealRow(
          reveal: _reveal,
          index: i,
          child: ListRow(
            label: item.name,
            intent: widget.open(item),
            icon: item.folder ? Ico.folder : Ico.page,
            quiet: item.hidden,
            selected: marked,
            semanticLabel: item.folder
                ? '${item.name}, folder'
                : sizeText == null
                ? item.name
                : '${item.name}, $sizeText',
            trailing: sizeText == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: Blocks.patchWidth),
                    child: Text(
                      sizeText,
                      maxLines: 1,
                      style: ts(ty.uiSmall, c.textTertiary),
                    ),
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final up = widget.up;
    final crumbs = CrumbBar(crumbs: widget.crumbs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (up == null)
          crumbs
        else
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: Space.xs),
                child: Button.icon(
                  Ico.arrowUp,
                  key: const ValueKey('file-up'),
                  semanticLabel: 'Up',
                  tooltip: 'Up',
                  intent: widget.crumbs.length <= 1 ? const Run(null) : up,
                ),
              ),
              Expanded(child: crumbs),
            ],
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.md,
            Space.sm,
            Space.md,
            Space.sm,
          ),
          child: Field(
            controller: _filter,
            focusNode: _focus,
            placeholder: 'Filter',
            autofocus: widget.autofocus,
            onChanged: _typed,
            trailing: widget.loading ? const Spinner() : null,
          ),
        ),
        Expanded(child: _body(context)),
        if (widget.partial)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.md,
              Space.xs,
              Space.md,
              Space.sm,
            ),
            child: Text(
              'More files not shown',
              style: ts(
                context.type.uiSmall,
                context.colors.textTertiary,
                weight: Weight.regular,
              ),
            ),
          ),
      ],
    );
  }
}
