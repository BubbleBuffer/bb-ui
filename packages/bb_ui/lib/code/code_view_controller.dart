// What an app can ask of a CodeView, and what it can read from it.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'code_mark.dart';

/// What a [CodeViewController] needs from the view it is attached to.
abstract interface class CodeViewHost {
  /// Scrolls until [place] can be seen.
  void reveal(CodePosition place);

  /// Opens the bar for a search or a line number.
  void openBar({required bool line, bool replace = false});

  /// The lines from [start] up to [end] became [count] others.
  void linesReplaced(int start, int end, int count);

  /// The whole text is another one.
  void linesChanged();
}

/// Drives a `CodeView`: its search, its selection and where it stands.
class CodeViewController extends ChangeNotifier {
  CodeViewHost? _host;
  List<String> _lines = const [''];
  CodeSelection _selection = const CodeSelection.at(CodePosition(0, 0));

  /// Called by the view.
  void attach(CodeViewHost host) => _host = host;

  /// The lines of a text, whatever they end in.
  static List<String> split(String code) => [
    for (final line in code.split('\n'))
      line.endsWith('\r') ? line.substring(0, line.length - 1) : line,
  ];

  /// Called by the view, or by the text's owner.
  void setLines(List<String> lines) {
    _lines = lines;
    _selection = CodeSelection(
      _within(_selection.base),
      _within(_selection.extent),
    );
    _find();
    _host?.linesChanged();
  }

  /// Replaces the lines from [start] up to [end] in place, and selects.
  @protected
  void changeLines(
    int start,
    int end,
    List<String> lines,
    CodeSelection selection,
  ) {
    var count = lines.length;
    // A line that only moves down keeps its mark.
    var last = end;
    if (count > 1 && last > start && lines.last == _lines[last - 1]) {
      last--;
      count--;
    }
    final by = lines.length - (end - start);
    _lines.replaceRange(start, end, lines);
    _selection = selection;
    if (_query.isNotEmpty) {
      final at = _found.indexWhere((place) => place.start.line >= start);
      _found = [
        for (final place in _found)
          if (place.start.line < start) place,
        ..._foundIn(start, start + lines.length),
        for (final place in _found)
          if (place.start.line >= end) by == 0 ? place : place.moved(by),
      ];
      if (at >= 0 && _current >= at) _current = -1;
    }
    _host?.linesReplaced(start, last, count);
  }

  @protected
  void openBar({required bool line, bool replace = false}) =>
      _host?.openBar(line: line, replace: replace);

  @protected
  void reveal() => _host?.reveal(_selection.extent);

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
  String get selectedText => textIn(_selection);

  String textIn(CodeSelection place) {
    final CodeSelection(:start, :end) = place;
    if (start.line == end.line) {
      return _lines[start.line].substring(start.column, end.column);
    }
    return [
      _lines[start.line].substring(start.column),
      ..._lines.getRange(start.line + 1, end.line),
      _lines[end.line].substring(0, end.column),
    ].join('\n');
  }

  /// The place one character before or after [at], whatever that is made of.
  CodePosition step(CodePosition at, int by) {
    final line = _lines[at.line];
    if (by > 0) {
      if (at.column < line.length) {
        final next = line.substring(at.column).characters.first.length;
        return CodePosition(at.line, at.column + next);
      }
      return at.line + 1 < _lines.length ? CodePosition(at.line + 1, 0) : at;
    }
    if (at.column > 0) {
      final before = line.substring(0, at.column).characters.last.length;
      return CodePosition(at.line, at.column - before);
    }
    return at.line > 0
        ? CodePosition(at.line - 1, _lines[at.line - 1].length)
        : at;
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
    _found = _foundIn(0, _lines.length);
  }

  List<CodeSelection> _foundIn(int start, int end) {
    final pattern = RegExp(RegExp.escape(_query), caseSensitive: _matchCase);
    final found = <CodeSelection>[];
    for (var i = start; i < end && found.length < mostFound; i++) {
      for (final match in pattern.allMatches(_lines[i])) {
        found.add(
          CodeSelection(
            CodePosition(i, match.start),
            CodePosition(i, match.end),
          ),
        );
      }
    }
    return found;
  }

  void findNext() => _step(1);
  void findPrevious() => _step(-1);

  void _step(int by) {
    if (_found.isEmpty) return;
    if (_current >= 0) {
      _current = (_current + by) % _found.length;
    } else {
      final CodeSelection(:start, :end) = _selection;
      _current = by > 0
          ? _found.indexWhere((place) => !(place.start < end))
          : _found.lastIndexWhere((place) => place.start < start);
      if (_current < 0) _current = by > 0 ? 0 : _found.length - 1;
    }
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
