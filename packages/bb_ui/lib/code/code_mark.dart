// What the code widgets say about places in the code: positions, a selection
// and marks on lines.

/// How bad a [CodeMark] is, or that its line is new.
enum CodeMarkKind { error, warning, changed }

/// A mark on a line, with what is wrong there.
class CodeMark {
  const CodeMark(this.line, this.kind, [this.message]);
  const CodeMark.error(this.line, [this.message]) : kind = CodeMarkKind.error;
  const CodeMark.warning(this.line, [this.message])
    : kind = CodeMarkKind.warning;
  const CodeMark.changed(this.line, [this.message])
    : kind = CodeMarkKind.changed;

  /// The line's number, as the person sees it: the first is 1.
  final int line;
  final CodeMarkKind kind;

  /// Stands below the line.
  final String? message;

  /// The same mark [by] lines further down.
  CodeMark moved(int by) => CodeMark(line + by, kind, message);

  @override
  bool operator ==(Object other) =>
      other is CodeMark &&
      line == other.line &&
      kind == other.kind &&
      message == other.message;

  @override
  int get hashCode => Object.hash(line, kind, message);
}

/// A place between two characters. [line] and [column] both start at 0, and
/// the column counts UTF-16 units as `String` does.
class CodePosition implements Comparable<CodePosition> {
  const CodePosition(this.line, this.column);

  final int line, column;

  @override
  int compareTo(CodePosition other) => line == other.line
      ? column.compareTo(other.column)
      : line.compareTo(other.line);

  bool operator <(CodePosition other) => compareTo(other) < 0;

  @override
  bool operator ==(Object other) =>
      other is CodePosition && line == other.line && column == other.column;

  @override
  int get hashCode => Object.hash(line, column);

  @override
  String toString() => '$line:$column';
}

/// The code between two places, drawn from [base] to [extent].
class CodeSelection {
  const CodeSelection(this.base, this.extent);
  const CodeSelection.at(CodePosition place) : base = place, extent = place;

  final CodePosition base, extent;

  CodePosition get start => extent < base ? extent : base;
  CodePosition get end => extent < base ? base : extent;
  bool get isEmpty => base == extent;

  /// The same places [by] lines further down.
  CodeSelection moved(int by) => CodeSelection(
    CodePosition(base.line + by, base.column),
    CodePosition(extent.line + by, extent.column),
  );

  @override
  bool operator ==(Object other) =>
      other is CodeSelection && base == other.base && extent == other.extent;

  @override
  int get hashCode => Object.hash(base, extent);

  @override
  String toString() => '$base–$extent';
}
