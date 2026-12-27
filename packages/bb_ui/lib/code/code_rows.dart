// Which rows a text takes. Every row is one line of text high, so a list can
// find any of them without laying out the ones before it. Widths are counted
// in cells of the code font and not measured: a text of twenty thousand lines
// is counted in a few milliseconds.

import 'dart:math' as math;
import 'dart:typed_data';

/// A row: the characters from [start] up to [end] of a line, or of the message
/// below it.
class CodeRow {
  const CodeRow(
    this.line,
    this.start,
    this.end, {
    this.message = false,
    this.first = true,
    this.last = true,
  });

  final int line, start, end;

  /// Whether this is a piece of the line's message.
  final bool message;

  /// Whether the line, or the message, starts and ends here.
  final bool first, last;
}

class CodeRows {
  /// With [columns] the rows end there, at a space where there is one. Without
  /// it only very long lines are cut. A [messages] text goes below its line,
  /// in rows of [messageColumns].
  CodeRows(
    this.lines, {
    this.columns,
    this.messages = const {},
    this.messageColumns = longestRow,
  }) : _first = Int32List(lines.length + 1) {
    var row = 0;
    for (var i = 0; i < lines.length; i++) {
      _first[i] = row;
      row += _count(i);
      if (messages[i] case final message?) {
        row += _split(message, messageColumns).length;
      }
    }
    _first[lines.length] = row;
  }

  CodeRows._(this.lines, CodeRows old, this.messages, this._first, this._wide)
    : columns = old.columns,
      messageColumns = old.messageColumns;

  /// The rows after [lines] itself was changed: those from [start] up to [end]
  /// became [count] others. The rest is not counted again. [messages] are the
  /// old ones, moved along with their lines.
  CodeRows replaced(int start, int end, int count, Map<int, String> messages) {
    final by = count - (end - start);
    final first = Int32List(lines.length + 1);
    final wide = _wide == null || _wide!.$1 >= start && _wide!.$1 < end
        ? null
        : (_wide!.$1 >= end ? _wide!.$1 + by : _wide!.$1, _wide!.$2);
    final rows = CodeRows._(lines, this, messages, first, wide);
    first.setRange(0, start, _first);
    var row = _first[start];
    for (var i = start; i < start + count; i++) {
      first[i] = row;
      row += rows._count(i);
      if (messages[i] case final message?) {
        row += _split(message, messageColumns).length;
      }
      if (columns == null) rows._widen(i);
    }
    final down = row - _first[end];
    for (var i = start + count; i <= lines.length; i++) {
      first[i] = _first[i - by] + down;
    }
    return rows;
  }

  final List<String> lines;
  final int? columns;
  final Map<int, String> messages;
  final int messageColumns;

  /// The first row of each line, and the number of all rows.
  final Int32List _first;

  /// Laying out a row costs what its characters cost, so none is longer.
  static const longestRow = 2000;

  /// A tab goes on to the next multiple of this.
  static const tab = 4;

  /// The widest line, in cells. Without [columns] only.
  int get widest {
    if (_wide == null) {
      _wide = (0, 0);
      for (var i = 0; i < lines.length; i++) {
        _widen(i);
      }
    }
    return _wide!.$2;
  }

  /// The widest line and its width, once it is known.
  (int, int)? _wide;

  void _widen(int at) {
    final line = lines[at];
    final most = _wide?.$2;
    // Even all wide characters would not make it the widest.
    if (most == null || line.length * tab <= most) return;
    var width = 0;
    for (final (start, end) in _pieces(line)) {
      width = math.max(width, cells(line, start, end));
    }
    if (width > most) _wide = (at, width);
  }

  int get length => _first[lines.length];

  int _count(int line) {
    final text = lines[line];
    final limit = columns ?? longestRow;
    // Each unit takes at most as many cells as a tab.
    if (columns != null && text.length * tab <= limit) return 1;
    return _pieces(text).length;
  }

  final _made = <int, List<(int, int)>>{};
  static const _keep = 500;

  List<(int, int)> _pieces(String text) =>
      columns == null && text.length <= longestRow
      ? [(0, text.length)]
      : _split(text, columns ?? longestRow);

  List<(int, int)> _piecesOf(int line) {
    if (_made[line] case final made?) return made;
    if (_made.length > _keep) _made.clear();
    return _made[line] = _pieces(lines[line]);
  }

  CodeRow operator [](int row) {
    final line = lineAt(row);
    var at = row - _first[line];
    final pieces = _piecesOf(line);
    if (at < pieces.length) {
      final (start, end) = pieces[at];
      return CodeRow(
        line,
        start,
        end,
        first: at == 0,
        last: at == pieces.length - 1,
      );
    }
    at -= pieces.length;
    final parts = _split(messages[line]!, messageColumns);
    final (start, end) = parts[at];
    return CodeRow(
      line,
      start,
      end,
      message: true,
      first: at == 0,
      last: at == parts.length - 1,
    );
  }

  int lineAt(int row) {
    var low = 0, high = lines.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_first[middle] <= row) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The row that shows [column] of [line].
  int rowOf(int line, int column) {
    final pieces = _piecesOf(line);
    var at = pieces.length - 1;
    while (at > 0 && pieces[at].$1 > column) {
      at--;
    }
    return _first[line] + at;
  }

  /// [text] as it is drawn: spaces up to the next stop in place of each tab.
  /// It starts in the cell [from] of its row.
  static String spaced(String text, [int from = 0]) {
    if (!text.contains('\t')) return text;
    final drawn = StringBuffer();
    var n = from;
    for (final (i, part) in text.split('\t').indexed) {
      if (i > 0) {
        final spaces = tab - n % tab;
        drawn.write(' ' * spaces);
        n += spaces;
      }
      drawn.write(part);
      n += cells(part);
    }
    return drawn.toString();
  }

  /// How many cells the characters from [start] up to [end] take.
  static int cells(String text, [int start = 0, int? end]) {
    var n = 0;
    for (var i = start; i < (end ?? text.length); i++) {
      n += _cell(text.codeUnitAt(i), n);
    }
    return n;
  }

  /// Letters of the code font are one cell wide. What another font has to draw
  /// is taken as wide, so that a row can come out short but never too long.
  static int _cell(int unit, int before) {
    if (unit == _tabUnit) return tab - before % tab;
    return unit < _otherFonts ? 1 : _twoCells;
  }

  static const _twoCells = 2;
  static const _tabUnit = 9, _otherFonts = 0x530, _space = 0x20;

  static List<(int, int)> _split(String text, int limit) {
    final pieces = <(int, int)>[];
    var start = 0, n = 0, space = 0;
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      final cell = _cell(unit, n);
      if (n + cell > limit && i > start && !_joins(text, i)) {
        final cut = space > start ? space : i;
        pieces.add((start, cut));
        start = cut;
        n = cells(text, start, i);
      }
      n += _cell(unit, n);
      if (unit == _space || unit == _tabUnit) space = i + 1;
    }
    pieces.add((start, text.length));
    return pieces;
  }

  /// Whether the unit at [i] belongs to the character before it.
  static bool _joins(String text, int i) {
    final unit = text.codeUnitAt(i);
    return unit & _half == _low ||
        unit == _joiner ||
        text.codeUnitAt(i - 1) == _joiner ||
        unit >= _marks && unit < _afterMarks ||
        unit >= _variants && unit < _afterVariants;
  }

  static const _joiner = 0x200d, _half = 0xfc00, _low = 0xdc00;
  static const _marks = 0x300, _afterMarks = 0x370;
  static const _variants = 0xfe00, _afterVariants = 0xfe10;
}
