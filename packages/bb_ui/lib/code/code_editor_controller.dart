// The text of a CodeEditor and what can be done to it. Every change goes
// through `_put`, which touches only the lines it replaces.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'code_language.dart';
import 'code_mark.dart';
import 'code_view_controller.dart';

/// What a change was. Changes of one kind in a row are undone together.
enum CodeChange {
  typing,
  deleting,

  /// By an input method that is still at work on its text.
  composing,

  /// A paste, a replacement, an indent: always a step of its own.
  other,
}

class _Edit {
  _Edit(this.start, this.removed, this.inserted);
  final CodePosition start;
  final String removed;
  String inserted;
}

class _Step {
  _Step(this.kind, this.before);
  final CodeChange kind;
  final CodeSelection before;
  late CodeSelection after;
  final edits = <_Edit>[];
}

/// Holds the text of a `CodeEditor`, and changes it.
///
/// It tells its listeners about every change of the text and the selection.
/// [text] puts a long text together anew after a change, so read it when it is
/// needed, for example to save it.
class CodeEditorController extends CodeViewController {
  CodeEditorController({String text = ''}) {
    _take(text);
  }

  // --- The text.

  String? _text;
  bool _returns = false;

  /// Counts the changes of the text.
  int get version => _version;
  int _version = 0;

  /// What the last change was.
  CodeChange get lastChange => _lastChange;
  CodeChange _lastChange = CodeChange.other;

  /// All of the text. Setting it starts anew, without steps to undo.
  String get text => _text ??= lines.join(_returns ? '\r\n' : '\n');
  set text(String value) {
    if (value == text) return;
    _undo.clear();
    _redo.clear();
    _closed.clear();
    composing = null;
    _version++;
    _lastChange = CodeChange.other;
    _take(value);
    notifyListeners();
  }

  void _take(String value) {
    _returns = value.contains('\r\n');
    _text = null;
    final lines = CodeViewController.split(value);
    _unit = _unitOf(lines);
    setLines(lines);
  }

  /// What one step of indentation is: as in the text, or two spaces.
  String get indentUnit => _unit;
  late String _unit;

  static String _unitOf(List<String> lines) {
    var least = 0, tabs = 0, spaced = 0;
    for (final line in lines.take(_linesRead)) {
      if (line.startsWith('\t')) tabs++;
      final spaces = _indentOf(line).length;
      // One space more is a comment's second line.
      if (spaces < 2 || spaces == line.length || line.startsWith('\t')) {
        continue;
      }
      spaced++;
      if (least == 0 || spaces < least) least = spaces;
    }
    if (tabs > spaced) return '\t';
    return ' ' * (least == 0 || least > _widestUnit ? _usualUnit : least);
  }

  static const _linesRead = 1000, _widestUnit = 8, _usualUnit = 2;

  static String _indentOf(String line) => _indent.stringMatch(line)!;
  static final _indent = RegExp('^[ \t]*');

  // --- What the view gives.

  /// How the language is typed.
  CodeTyping typing = const CodeTyping();

  /// The runs of a line. Brackets in texts and comments don't count.
  List<CodeRun> Function(int line)? runsOf;

  // --- Changing it.

  final _undo = <_Step>[], _redo = <_Step>[];
  static const _mostSteps = 1000;

  /// Whether the next change starts a step of its own.
  bool _sealed = true;

  @override
  set selection(CodeSelection value) {
    if (value != selection) {
      _sealed = true;
      composing = null;
    }
    super.selection = value;
  }

  /// What an input method is still working on.
  CodeSelection? composing;

  /// Called by the view. A word is one step to undo, also when an input method
  /// writes it.
  void compose(CodeSelection? value) {
    if (value == composing) return;
    composing = value;
    if (value == null) _sealed = true;
    notifyListeners();
  }

  /// Puts [text] in the place of [start] up to [end], and gives what was there.
  String _put(
    CodePosition start,
    CodePosition end,
    String text,
    CodeSelection? after,
  ) {
    final removed = textIn(CodeSelection(start, end));
    final parts = text.split('\n');
    final before = lines[start.line].substring(0, start.column);
    final behind = lines[end.line].substring(end.column);
    parts.first = before + parts.first;
    final to = CodePosition(start.line + parts.length - 1, parts.last.length);
    parts.last += behind;
    changeLines(start.line, end.line + 1, parts, after ?? CodeSelection.at(to));
    _text = null;
    _version++;
    return removed;
  }

  static CodePosition _endOf(CodePosition start, String text) {
    final last = text.lastIndexOf('\n');
    return last < 0
        ? CodePosition(start.line, start.column + text.length)
        : CodePosition(
            start.line + '\n'.allMatches(text).length,
            text.length - last - 1,
          );
  }

  /// Puts [text] in [place]. The caret goes behind it, or to [select].
  void edit(
    CodeSelection place,
    String text, {
    CodeChange change = CodeChange.other,
    CodeSelection? select,
  }) {
    final into = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (place.isEmpty && into.isEmpty) return;
    final open = _undo.lastOrNull;
    final same = open != null && !_sealed && open.kind == change;
    final last = same ? open.edits.last : null;
    final joins =
        same &&
        switch (change) {
          CodeChange.other => false,
          CodeChange.composing => true,
          CodeChange.deleting => !textIn(place).contains('\n'),
          // A word and the space behind it are one step.
          CodeChange.typing =>
            place.isEmpty &&
                !into.contains('\n') &&
                !(last!.inserted.endsWith(' ') && !into.startsWith(' ')),
        };
    final step = joins ? open : _Step(change, selection);
    if (!joins) {
      _undo.add(step);
      if (_undo.length > _mostSteps) _undo.removeAt(0);
    }
    _redo.clear();
    final start = place.start;
    final removed = _put(start, place.end, into, select);
    if (joins &&
        removed.isEmpty &&
        _endOf(last!.start, last.inserted) == start) {
      last.inserted += into;
    } else {
      step.edits.add(_Edit(start, removed, into));
    }
    step.after = selection;
    _sealed = change == CodeChange.other;
    _lastChange = change;
    notifyListeners();
    reveal();
  }

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void undo() {
    if (_undo.isEmpty) return;
    final step = _undo.removeLast();
    for (final edit in step.edits.reversed) {
      _put(edit.start, _endOf(edit.start, edit.inserted), edit.removed, null);
    }
    _redo.add(step);
    _stepped(step.before);
  }

  void redo() {
    if (_redo.isEmpty) return;
    final step = _redo.removeLast();
    for (final edit in step.edits) {
      _put(edit.start, _endOf(edit.start, edit.removed), edit.inserted, null);
    }
    _undo.add(step);
    _stepped(step.after);
  }

  void _stepped(CodeSelection to) {
    composing = null;
    _closed.clear();
    _lastChange = CodeChange.other;
    super.selection = to;
    _sealed = true;
    notifyListeners();
    reveal();
  }

  // --- Typing.

  static const _pairs = {'(': ')', '[': ']', '{': '}'};

  /// The closing signs that came by themselves: typing one goes over it. Each
  /// is kept by its distance from the end of its line, which typing before it
  /// leaves as it is.
  final _closed = <(int, int, String)>[];

  bool _isClosed(CodePosition at) =>
      at.column < lines[at.line].length &&
      _closed.contains((
        at.line,
        lines[at.line].length - at.column,
        lines[at.line][at.column],
      ));

  /// Whether [at] is behind a character of a text or a comment.
  bool inText(CodePosition at, {CodeToken? only}) {
    final runs = runsOf?.call(at.line) ?? const <CodeRun>[];
    for (final run in runs) {
      if (at.column > run.start && at.column <= run.end) {
        return only == null
            ? run.token == CodeToken.string || run.token == CodeToken.comment
            : run.token == only;
      }
    }
    return false;
  }

  static final _letter = RegExp(r'[\w$\u0080-\uffff]');
  static final _beforeClosing = RegExp(r'[\s)\]}>,;:]');

  /// Types [text] at the caret, or in the place of the selection: one character
  /// as a person does, with the brackets and indents an editor adds.
  void type(String text) {
    if (text == '\n') return newLine();
    composing = null;
    final CodeSelection(:start, :end, :isEmpty) = selection;
    final line = lines[start.line];
    final next = end.column < lines[end.line].length
        ? lines[end.line][end.column]
        : '';
    _closed.removeWhere((sign) => sign.$1 != start.line);
    if (isEmpty && next == text && _isClosed(start)) {
      _closed.remove((start.line, line.length - start.column, text));
      super.selection = CodeSelection.at(step(start, 1));
      return;
    }
    final quote = text.isNotEmpty && typing.quotes.contains(text);
    final closing = quote ? text : _pairs[text];
    if (closing != null && !isEmpty) {
      final CodeSelection(:base, :extent) = selection;
      CodePosition moved(CodePosition at) =>
          at.line == start.line ? CodePosition(at.line, at.column + 1) : at;
      edit(
        selection,
        '$text$selectedText$closing',
        select: CodeSelection(moved(base), moved(extent)),
      );
      return;
    }
    final before = start.column > 0 ? line[start.column - 1] : '';
    if (closing != null &&
        (next.isEmpty || _beforeClosing.hasMatch(next)) &&
        !(quote &&
            (_letter.hasMatch(before) || before == text || inText(start)))) {
      final inside = CodePosition(start.line, start.column + 1);
      edit(
        selection,
        '$text$closing',
        change: CodeChange.typing,
        select: CodeSelection.at(inside),
      );
      _closed.add((
        start.line,
        lines[start.line].length - inside.column,
        closing,
      ));
      return;
    }
    // A closing bracket at the start of a line goes below its opening one.
    if (isEmpty &&
        _pairs.containsValue(text) &&
        start.column > 0 &&
        line.substring(0, start.column).trim().isEmpty) {
      final open = _opening(start, text);
      if (open != null) {
        edit(
          CodeSelection(CodePosition(start.line, 0), start),
          _indentOf(lines[open.line]) + text,
          change: CodeChange.typing,
        );
        return;
      }
    }
    edit(selection, text, change: CodeChange.typing);
  }

  /// A new line with the indent of this one, or one more after an open bracket.
  void newLine() {
    composing = null;
    final CodeSelection(:start, :end) = selection;
    final before = lines[start.line].substring(0, start.column);
    final behind = lines[end.line].substring(end.column);
    var indent = _indentOf(before);
    final ended = before.trimRight();
    final open = ended.isEmpty ? null : _pairs[ended[ended.length - 1]];
    final deeper =
        open != null ||
        ended.isNotEmpty &&
            typing.indentAfter != null &&
            RegExp(typing.indentAfter!).hasMatch(ended);
    final apart = open != null && behind.trimLeft().startsWith(open);
    final close = apart ? '\n$indent' : '';
    if (deeper) indent += _unit;
    // Spaces before the caret's old place would double the indent.
    final skipped = CodePosition(
      end.line,
      end.column + _indentOf(behind).length,
    );
    edit(
      CodeSelection(start, skipped),
      '\n$indent$close',
      change: CodeChange.typing,
      select: CodeSelection.at(CodePosition(start.line + 1, indent.length)),
    );
  }

  void backspace() {
    final CodeSelection(:start, :isEmpty) = selection;
    if (!isEmpty) return delete(selection);
    final line = lines[start.line];
    final before = line.substring(0, start.column);
    if (_isClosed(start) &&
        before.isNotEmpty &&
        (_pairs[before[before.length - 1]] ?? before[before.length - 1]) ==
            line[start.column]) {
      _closed.remove((
        start.line,
        line.length - start.column,
        line[start.column],
      ));
      return delete(
        CodeSelection(
          CodePosition(start.line, start.column - 1),
          CodePosition(start.line, start.column + 1),
        ),
      );
    }
    // In an indent of spaces it goes back one step.
    if (_unit != '\t' && before.isNotEmpty && before.trim().isEmpty) {
      if (!before.contains('\t')) {
        final by = (before.length - 1) % _unit.length + 1;
        return delete(
          CodeSelection(CodePosition(start.line, start.column - by), start),
        );
      }
    }
    delete(CodeSelection(step(start, -1), start));
  }

  /// Takes [place] away.
  void delete(CodeSelection place) {
    composing = null;
    edit(
      place,
      '',
      change: selection.isEmpty ? CodeChange.deleting : CodeChange.other,
    );
  }

  // --- Whole lines.

  (int, int) get _selectedLines {
    final CodeSelection(:start, :end) = selection;
    final last = end.line > start.line && end.column == 0
        ? end.line - 1
        : end.line;
    return (start.line, last);
  }

  /// Puts other [texts] in the place of the lines from [first] on. The
  /// selection stays at the same characters.
  void _rewrite(int first, List<String> texts) {
    final last = first + texts.length - 1;
    CodePosition moved(CodePosition at, {required bool start}) {
      if (at.line < first || at.line > last) return at;
      final old = lines[at.line], now = texts[at.line - first];
      var same = 0;
      while (same < old.length && same < now.length && old[same] == now[same]) {
        same++;
      }
      if (at.column < same || at.column == same && start) return at;
      return CodePosition(
        at.line,
        math.max(same, at.column + now.length - old.length),
      );
    }

    final CodeSelection(:base, :extent, :isEmpty) = selection;
    final to = CodeSelection(
      moved(base, start: !isEmpty && base < extent),
      moved(extent, start: !isEmpty && extent < base),
    );
    final place = CodeSelection(
      CodePosition(first, 0),
      CodePosition(last, lines[last].length),
    );
    final text = texts.join('\n');
    if (text != textIn(place)) edit(place, text, select: to);
  }

  /// Moves the selected lines one step in. Without selected lines it puts the
  /// step at the caret.
  void indent() {
    composing = null;
    final CodeSelection(:start, :end) = selection;
    if (start.line == end.line) {
      final by = _unit == '\t'
          ? _unit
          : ' ' * (_unit.length - start.column % _unit.length);
      return edit(selection, by, change: CodeChange.typing);
    }
    final (first, last) = _selectedLines;
    _rewrite(first, [
      for (var i = first; i <= last; i++)
        lines[i].isEmpty ? '' : '$_unit${lines[i]}',
    ]);
  }

  /// Moves the selected lines, or the one with the caret, one step out.
  void outdent() {
    composing = null;
    final (first, last) = _selectedLines;
    _rewrite(first, [
      for (var i = first; i <= last; i++)
        lines[i].startsWith('\t')
            ? lines[i].substring(1)
            : lines[i].substring(
                math.min(
                  _indentOf(lines[i]).replaceAll('\t', '').length,
                  math.max(_unit.length, _unit == '\t' ? _spacesForTab : 0),
                ),
              ),
    ]);
  }

  static const _spacesForTab = 4;

  /// Makes the selected lines comments, or code again when all of them are.
  void toggleComment() {
    final sign = typing.comment;
    if (sign == null) return;
    composing = null;
    final end = typing.commentEnd;
    final (first, last) = _selectedLines;
    final all = lines.sublist(first, last + 1);
    final full = [
      for (final line in all)
        if (line.trim().isNotEmpty) line,
    ];
    if (full.isEmpty) return;
    if (full.every(
      (line) => line.trimLeft().startsWith(sign) && line.trim().endsWith(end),
    )) {
      _rewrite(first, [
        for (final line in all)
          line.trim().isEmpty ? line : _withoutComment(line, sign, end),
      ]);
      return;
    }
    final column = full.map((line) => _indentOf(line).length).reduce(math.min);
    _rewrite(first, [
      for (final line in all)
        if (line.trim().isEmpty)
          line
        else
          '${line.substring(0, column)}$sign ${line.substring(column)}'
              '${end.isEmpty ? '' : ' $end'}',
    ]);
  }

  static String _withoutComment(String line, String sign, String end) {
    final indent = _indentOf(line);
    var rest = line.substring(indent.length + sign.length);
    if (rest.startsWith(' ')) rest = rest.substring(1);
    if (end.isNotEmpty) {
      rest = rest.trimRight();
      rest = rest.substring(0, math.max(0, rest.length - end.length));
      if (rest.endsWith(' ')) rest = rest.substring(0, rest.length - 1);
    }
    return indent + rest;
  }

  // --- The clipboard.

  Future<void> cut() async {
    if (selection.isEmpty) return;
    final copied = copy();
    composing = null;
    edit(selection, '');
    await copied;
  }

  Future<void> paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    composing = null;
    edit(selection, text);
  }

  // --- Replacing.

  /// Opens the search bar with the field for a new text.
  void openReplace() => openBar(line: false, replace: true);

  /// Replaces the place the search stands at with [text], and goes on.
  void replaceFound(String text) {
    if (current >= 0 && found[current] == selection) {
      composing = null;
      edit(selection, text);
    }
    findNext();
  }

  /// Replaces every place of the search with [text], in one step.
  void replaceAll(String text) {
    if (query.isEmpty || found.isEmpty) return;
    final pattern = RegExp(RegExp.escape(query), caseSensitive: matchCase);
    final first = found.first.start.line;
    var last = first;
    final texts = <String>[];
    for (var i = first; i < lines.length; i++) {
      final line = lines[i].replaceAll(pattern, text);
      if (line != lines[i]) last = i;
      texts.add(line);
    }
    composing = null;
    edit(
      CodeSelection(
        CodePosition(first, 0),
        CodePosition(last, lines[last].length),
      ),
      texts.take(last - first + 1).join('\n'),
      select: CodeSelection.at(CodePosition(first, 0)),
    );
  }

  // --- Words and brackets.

  static final _words = RegExp(
    r'\s*(?:[\w$\u0080-\uffff]+|[^\w\s$\u0080-\uffff]+|$)',
  );
  static final _wordsBack = RegExp(
    r'(?:[\w$\u0080-\uffff]+|[^\w\s$\u0080-\uffff]+|^)\s*$',
  );

  /// The end of the word behind [at], or the start of the one before it.
  CodePosition wordFrom(CodePosition at, int by) {
    final line = lines[at.line];
    if (by > 0) {
      if (at.column == line.length) return step(at, 1);
      return CodePosition(at.line, _words.matchAsPrefix(line, at.column)!.end);
    }
    if (at.column == 0) return step(at, -1);
    // Far from the start of a long line only the last part is looked at.
    final from = math.max(0, at.column - _longestWord);
    final before = line.substring(from, at.column);
    return CodePosition(at.line, from + _wordsBack.firstMatch(before)!.start);
  }

  static const _longestWord = 200;

  /// The word that ends at the caret: what a suggestion goes on with.
  String get wordBefore {
    final CodePosition(:line, :column) = selection.extent;
    final from = math.max(0, column - _longestWord);
    return _lastWord.stringMatch(lines[line].substring(from, column)) ?? '';
  }

  static final _lastWord = RegExp(r'[\w$\u0080-\uffff]+$');

  /// The bracket at the caret and the one that belongs to it.
  (CodePosition, CodePosition)? get brackets {
    if (!selection.isEmpty) return null;
    final CodePosition(:line, :column) = selection.extent;
    for (final at in [column, column - 1]) {
      if (at < 0 || at >= lines[line].length) continue;
      final sign = lines[line][at];
      final here = CodePosition(line, at);
      final opens = _pairs.containsKey(sign);
      if (!opens && !_pairs.containsValue(sign)) continue;
      if (inText(CodePosition(line, at + 1))) continue;
      final other = opens
          ? _closing(CodePosition(line, at + 1), sign)
          : _opening(here, sign);
      if (other != null) return (here, other);
    }
    return null;
  }

  /// Looks no further than this many lines, and at the colours of no more than
  /// this many lines with such a bracket.
  static const _farthest = 5000, _mostRead = 200;

  CodePosition? _opening(CodePosition at, String close) => _other(
    at,
    close,
    _pairs.entries.firstWhere((pair) => pair.value == close).key,
    -1,
  );

  CodePosition? _closing(CodePosition at, String open) =>
      _other(at, open, _pairs[open]!, 1);

  CodePosition? _other(CodePosition from, String own, String other, int by) {
    final a = own.codeUnitAt(0), b = other.codeUnitAt(0);
    var depth = 0, read = 0;
    for (
      var i = from.line, n = 0;
      i >= 0 && i < lines.length && n < _farthest;
      i += by, n++
    ) {
      final line = lines[i];
      if (line.length > _longestLine) return null;
      var at = i == from.line
          ? (by > 0 ? from.column : from.column - 1)
          : (by > 0 ? 0 : line.length - 1);
      var counted = false;
      for (; at >= 0 && at < line.length; at += by) {
        final unit = line.codeUnitAt(at);
        if (unit != a && unit != b) continue;
        if (!counted && ++read > _mostRead) return null;
        counted = true;
        if (inText(CodePosition(i, at + 1))) continue;
        if (unit == a) {
          depth++;
        } else if (depth-- == 0) {
          return CodePosition(i, at);
        }
      }
    }
    return null;
  }

  static const _longestLine = 10000;
}
