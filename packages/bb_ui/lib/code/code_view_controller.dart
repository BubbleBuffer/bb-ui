// What an app can ask of a CodeView, and what it can read from it.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'code_mark.dart';

/// What a [CodeViewController] needs from the view it is attached to.
abstract interface class CodeViewHost {
  /// Scrolls until [place] can be seen.
  void reveal(CodePosition place);

  /// Opens the bar for a search or a line number.
  void openBar({required bool line});
}

/// Drives a `CodeView`: its search, its selection and where it stands.
class CodeViewController extends ChangeNotifier {
  CodeViewHost? _host;
  List<String> _lines = const [''];
  CodeSelection _selection = const CodeSelection.at(CodePosition(0, 0));

  /// Called by the view.
  void attach(CodeViewHost host, List<String> lines) {
    _host = host;
    if (identical(lines, _lines)) return;
    _lines = lines;
    _selection = CodeSelection(
      _within(_selection.base),
      _within(_selection.extent),
    );
    _find();
  }

  /// Called by the view.
  void detach(CodeViewHost host) {
    if (identical(_host, host)) _host = null;
  }

  List<String> get lines => _lines;

  CodePosition _within(CodePosition place) {
    if (place.line >= _lines.length) {
      return CodePosition(_lines.length - 1, _lines.last.length);
    }
    final length = _lines[place.line].length;
    return place.column <= length ? place : CodePosition(place.line, length);
  }

  // --- The selection.

  CodeSelection get selection => _selection;
  set selection(CodeSelection value) {
    if (value == _selection) return;
    _selection = CodeSelection(_within(value.base), _within(value.extent));
    notifyListeners();
  }

  void selectAll() => selection = CodeSelection(
    const CodePosition(0, 0),
    CodePosition(_lines.length - 1, _lines.last.length),
  );

  /// The selected code, without line numbers.
  String get selectedText {
    final CodeSelection(:start, :end) = _selection;
    if (start.line == end.line) {
      return _lines[start.line].substring(start.column, end.column);
    }
    return [
      _lines[start.line].substring(start.column),
      ..._lines.getRange(start.line + 1, end.line),
      _lines[end.line].substring(0, end.column),
    ].join('\n');
  }

  /// Copies the selected code.
  Future<void> copy() async {
    if (_selection.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: selectedText));
  }

  // --- The search.

  String _query = '';
  bool _matchCase = false;
  List<CodeSelection> _found = const [];
  int _current = -1;

  /// More places than this are not collected.
  static const mostFound = 10000;

  String get query => _query;
  bool get matchCase => _matchCase;

  /// The places where [query] stands, from top to bottom.
  List<CodeSelection> get found => _found;

  /// Which of [found] the search stands at, or -1.
  int get current => _current;

  /// Searches for [query] and goes to the first place from the selection on.
  void find(String query, {bool? matchCase}) {
    _query = query;
    _matchCase = matchCase ?? _matchCase;
    _find();
    final from = _selection.start;
    _current = _found.indexWhere((at) => !(at.start < from));
    if (_current < 0 && _found.isNotEmpty) _current = 0;
    _show();
  }

  void _find() {
    _current = -1;
    if (_query.isEmpty) {
      _found = const [];
      return;
    }
    final pattern = RegExp(RegExp.escape(_query), caseSensitive: _matchCase);
    final found = <CodeSelection>[];
    for (var i = 0; i < _lines.length && found.length < mostFound; i++) {
      for (final match in pattern.allMatches(_lines[i])) {
        found.add(
          CodeSelection(
            CodePosition(i, match.start),
            CodePosition(i, match.end),
          ),
        );
      }
    }
    _found = found;
  }

  void findNext() => _step(1);
  void findPrevious() => _step(-1);

  void _step(int by) {
    if (_found.isEmpty) return;
    _current = _current < 0
        ? (by > 0 ? 0 : _found.length - 1)
        : (_current + by) % _found.length;
    _show();
  }

  void _show() {
    if (_current >= 0) {
      _selection = _found[_current];
      _host?.reveal(_selection.extent);
    }
    notifyListeners();
  }

  /// Ends the search. The place it stood at stays selected.
  void endFind() {
    _query = '';
    _find();
    notifyListeners();
  }

  /// Opens the search bar.
  void openFind() => _host?.openBar(line: false);

  // --- Places.

  /// Goes to the line with this number, and selects it; the first is 1.
  void goToLine(int number) {
    final line = (number - 1).clamp(0, _lines.length - 1);
    _selection = CodeSelection(
      CodePosition(line, 0),
      CodePosition(line, _lines[line].length),
    );
    _host?.reveal(_selection.base);
    notifyListeners();
  }

  /// Opens the bar for a line number.
  void openGoToLine() => _host?.openBar(line: true);
}
