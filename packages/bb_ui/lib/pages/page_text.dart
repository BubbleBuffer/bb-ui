// A page's Markdown cut into the parts a template lays out: sections, their
// text and their pictures.

/// The level of a section heading; the page's title is level 1.
const sectionHeadingLevel = 2;

/// The level of a heading below a section.
const subHeadingLevel = 3;

/// A heading and what is below it, up to the next one. What stands before the
/// first heading is a section without one.
class PageTextSection {
  PageTextSection(this.heading, {this.level = sectionHeadingLevel, this.id});
  final String? heading;

  /// The name of [heading] as a part of the page: its [pageSlug], numbered
  /// where an earlier heading has the same.
  final String? id;
  final int level;
  final List<PagePart> parts = [];
}

/// Text or pictures, in the order they were written.
sealed class PagePart {}

/// A piece of Markdown.
class PageWords extends PagePart {
  PageWords(this.text);
  final String text;
}

/// Pictures with nothing between them.
class PagePictures extends PagePart {
  /// Each with its place, as the text names it, and what it shows.
  final List<({String src, String alt})> all = [];
}

/// How a table's column lines up its cells.
enum PageColumnAlign { start, center, end }

/// A Markdown pipe table: its header, its rows and how its columns line up.
class PageTable extends PagePart {
  PageTable({required this.header, required this.rows, required this.align});
  final List<String> header;
  final List<List<String>> rows;
  final List<PageColumnAlign> align;
}

final _picture = RegExp(r'^!\[([^\]]*)\]\(([^)\s]+)\)\s*$');
final _fence = RegExp(r'^\s*(```|~~~)');
final _separator = RegExp(r'^:?-+:?$');

/// The name a heading has in a link such as `#resizing`, by GitHub's rules:
/// lower case, without punctuation, a hyphen for each space.
String pageSlug(String heading) => heading
    // Of a link only its words are read.
    .replaceAll(_target, '')
    .toLowerCase()
    .replaceAll(_punctuation, '')
    .replaceAll(' ', '-');

final _target = RegExp(r'\]\([^)]*\)');
final _punctuation = RegExp(r'[^\p{L}\p{M}\p{N}\p{Pc} -]', unicode: true);

/// [markdown] cut at its second-level headings, and at pictures that have a
/// line of their own. Third-level headings are sections of their own too, and
/// pipe tables come out as [PageTable] parts.
List<PageTextSection> pageSections(String markdown) {
  final out = [PageTextSection(null)];
  var lines = <String>[];
  var fence = '';
  final taken = <String>{};
  PageTextSection titled(String heading, int level) {
    final slug = pageSlug(heading);
    var id = slug;
    for (var i = 1; !taken.add(id); i++) {
      id = '$slug-$i';
    }
    return PageTextSection(heading, level: level, id: id);
  }

  void end() {
    final text = lines.join('\n').trim();
    if (text.isNotEmpty) out.last.parts.add(PageWords(text));
    lines = [];
  }

  final source = markdown.replaceAll('\r\n', '\n').split('\n');
  var i = 0;
  while (i < source.length) {
    final line = source[i];
    final marker = _fence.firstMatch(line)?.group(1);
    if (marker != null) {
      if (fence.isEmpty) {
        fence = marker;
      } else if (line.trimLeft().startsWith(fence[0] * fence.length)) {
        fence = '';
      }
      lines.add(line);
      i++;
      continue;
    }
    if (fence.isNotEmpty) {
      lines.add(line);
      i++;
      continue;
    }
    if (line.startsWith('## ')) {
      end();
      final heading = line.substring('## '.length).trim();
      out.add(titled(heading, sectionHeadingLevel));
      i++;
      continue;
    }
    if (line.startsWith('### ')) {
      end();
      final heading = line.substring('### '.length).trim();
      out.add(titled(heading, subHeadingLevel));
      i++;
      continue;
    }
    if (_picture.firstMatch(line) case final found?) {
      end();
      final parts = out.last.parts;
      if (parts.lastOrNull is! PagePictures) parts.add(PagePictures());
      (parts.last as PagePictures).all.add((src: found[2]!, alt: found[1]!));
      i++;
      continue;
    }
    if (_table(source, i) case (final table, final next)?) {
      end();
      out.last.parts.add(table);
      i = next;
      continue;
    }
    lines.add(line);
    i++;
  }
  end();
  return [
    for (final section in out)
      if (section.heading != null || section.parts.isNotEmpty) section,
  ];
}

List<String> _cells(String line) {
  final out = <String>[];
  final buffer = StringBuffer();
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '\\' && i + 1 < line.length && line[i + 1] == '|') {
      buffer.write('|');
      i++;
    } else if (ch == '|') {
      out.add(buffer.toString().trim());
      buffer.clear();
    } else {
      buffer.write(ch);
    }
  }
  out.add(buffer.toString().trim());
  if (out.isNotEmpty && out.first.isEmpty && line.trimLeft().startsWith('|')) {
    out.removeAt(0);
  }
  if (out.isNotEmpty && out.last.isEmpty && line.trimRight().endsWith('|')) {
    out.removeLast();
  }
  return out;
}

bool _isSeparator(String line) {
  if (!line.contains('-')) return false;
  final cells = _cells(line);
  return cells.isNotEmpty && cells.every((cell) => _separator.hasMatch(cell));
}

PageColumnAlign _align(String cell) {
  final left = cell.startsWith(':'), right = cell.endsWith(':');
  if (left && right) return PageColumnAlign.center;
  if (right) return PageColumnAlign.end;
  return PageColumnAlign.start;
}

(PageTable, int)? _table(List<String> lines, int start) {
  if (start + 1 >= lines.length) return null;
  final header = lines[start], separator = lines[start + 1];
  if (!header.contains('|') || !separator.contains('|')) return null;
  if (!_isSeparator(separator)) return null;
  final columns = _cells(header);
  final marks = _cells(separator);
  if (columns.isEmpty || columns.length != marks.length) return null;
  final align = [for (final mark in marks) _align(mark)];
  final rows = <List<String>>[];
  var i = start + 2;
  while (i < lines.length) {
    final line = lines[i];
    if (line.trim().isEmpty || !line.contains('|')) break;
    if (_fence.hasMatch(line)) break;
    final cells = _cells(line);
    rows.add([
      for (var c = 0; c < columns.length; c++) c < cells.length ? cells[c] : '',
    ]);
    i++;
  }
  return (PageTable(header: columns, rows: rows, align: align), i);
}
