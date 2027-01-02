// A note as plain data, as it arrives in JSON. Reading is lenient: unknown
// fields are ignored, a missing or wrong value has its default, and nothing in
// a note makes reading it fail.

import 'package:bb_tokens/bb_tokens.dart' show ContentColor;
import 'package:flutter/foundation.dart';

/// A note: its title, what is filled in above it, and its blocks.
@immutable
class Note {
  const Note({
    this.title = '',
    this.icon,
    this.properties = const [],
    this.blocks = const [],
  });

  factory Note.fromJson(Object? json) {
    final map = _map(json);
    return Note(
      title: _text(map['title']),
      icon: _optional(map['icon']),
      properties: _objects(map['properties'], NoteProperty.fromJson),
      blocks: _blocks(map['blocks']),
    );
  }

  final String title;

  /// An emoji.
  final String? icon;
  final List<NoteProperty> properties;
  final List<NoteBlock> blocks;
}

/// One name and value above a note.
@immutable
class NoteProperty {
  const NoteProperty(this.name, this.value);

  factory NoteProperty.fromJson(Object? json) {
    final map = _map(json);
    return NoteProperty(_text(map['name']), _text(map['value']));
  }

  final String name, value;
}

/// Where a note was shared from, and that place's address if it has one to
/// show.
@immutable
class NoteFrom {
  const NoteFrom(this.label, {this.url, this.icon});

  /// [icon] is the address of the app's picture, which a request gives with
  /// the page.
  static NoteFrom? fromJson(Object? json, {Object? icon}) {
    final map = _map(json);
    final label = _text(map['label']);
    return label.isEmpty
        ? null
        : NoteFrom(label, url: _optional(map['url']), icon: _optional(icon));
  }

  final String label;
  final String? url;
  final String? icon;
}

/// What a [NoteBlock] is. The names are those in JSON; any other is read as
/// [paragraph].
enum NoteBlockKind {
  paragraph,
  heading1,
  heading2,
  heading3,
  bulleted,
  numbered,
  todo,
  toggle,
  toggleheading1,
  toggleheading2,
  toggleheading3,
  quote,
  callout,
  divider,
  code,
  image,
  file,
  bookmark,
  page,
  table,
  database,
  columns,
  column,
  toc;

  /// 1, 2 or 3 for a heading, folding or not; null for anything else.
  int? get headingLevel => switch (this) {
    heading1 || toggleheading1 => _first,
    heading2 || toggleheading2 => _second,
    heading3 || toggleheading3 => _third,
    _ => null,
  };

  /// Whether its [NoteBlock.children] fold away.
  bool get folds => switch (this) {
    toggle || toggleheading1 || toggleheading2 || toggleheading3 => true,
    _ => false,
  };
}

/// A colour a block or some words were given: on the words, or behind them.
@immutable
class NoteColor {
  const NoteColor(this.color, {this.fill = false});

  /// `red` or `red_background`; null for any other name.
  static NoteColor? fromJson(Object? json) {
    if (json is! String) return null;
    const suffix = '_background';
    final fill = json.endsWith(suffix);
    final name = fill ? json.substring(0, json.length - suffix.length) : json;
    final color = ContentColor.values.asNameMap()[name];
    return color == null ? null : NoteColor(color, fill: fill);
  }

  final ContentColor color;
  final bool fill;

  @override
  bool operator ==(Object other) =>
      other is NoteColor && other.color == color && other.fill == fill;

  @override
  int get hashCode => Object.hash(color, fill);
}

/// Words in one style. Spans do not overlap; a line break is a `\n` in [text].
@immutable
class NoteSpan {
  const NoteSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.strike = false,
    this.code = false,
    this.underline = false,
    this.color,
    this.url,
    this.page = false,
    this.icon,
    this.date = false,
  });

  factory NoteSpan.fromJson(Object? json) {
    final map = _map(json);
    return NoteSpan(
      _text(map['text']),
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      strike: map['strike'] == true,
      code: map['code'] == true,
      underline: map['underline'] == true,
      color: NoteColor.fromJson(map['color']),
      url: _optional(map['url']),
      page: map['page'] == true,
      icon: _optional(map['icon']),
      date: map['date'] == true,
    );
  }

  final String text;
  final bool bold, italic, strike, code, underline;
  final NoteColor? color;
  final String? url;

  /// A mention of another note; without a [url] it is plain words.
  final bool page;

  /// The mentioned note's emoji.
  final String? icon;

  /// A date.
  final bool date;
}

/// How a table's column sets its cells.
enum NoteAlign { start, center, end }

/// One cell: words in their styles.
typedef NoteCell = List<NoteSpan>;

/// The rows of a table or a database.
@immutable
class NoteTable {
  const NoteTable({
    this.head = const [],
    this.rows = const [],
    this.align = const [],
    this.total,
  });

  factory NoteTable.fromJson(Object? json) {
    final map = _map(json);
    return NoteTable(
      head: _all(map['head'], _spans),
      rows: _all(map['rows'], (row) => _all(row, _spans)),
      align: _all(
        map['align'],
        (a) => NoteAlign.values.asNameMap()[a] ?? NoteAlign.start,
      ),
      total: _int(map['total']),
    );
  }

  final List<NoteCell> head;
  final List<List<NoteCell>> rows;
  final List<NoteAlign> align;

  /// All of a database's rows, when more than [rows] are shown.
  final int? total;

  /// How many columns it has: those of its widest row.
  int get columns =>
      rows.fold(head.length, (n, row) => row.length > n ? row.length : n);
}

/// One block of a note, with the blocks below it.
@immutable
class NoteBlock {
  const NoteBlock({
    this.kind = NoteBlockKind.paragraph,
    this.spans = const [],
    this.children = const [],
    this.color,
    this.start,
    this.checked = false,
    this.icon,
    this.text = '',
    this.language,
    this.url,
    this.width,
    this.name = '',
    this.size,
    this.title = '',
    this.table,
  });

  factory NoteBlock.fromJson(Object? json) {
    final map = _map(json);
    final kind =
        NoteBlockKind.values.asNameMap()[map['kind']] ??
        NoteBlockKind.paragraph;
    return NoteBlock(
      kind: kind,
      spans: _spans(map['spans']),
      children: _blocks(map['children']),
      color: NoteColor.fromJson(map['color']),
      start: _int(map['start']),
      checked: map['checked'] == true,
      icon: _optional(map['icon']),
      text: _text(map['text']),
      language: _optional(map['language']),
      url: _optional(map['url']),
      width: _int(map['width'])?.clamp(1, _wholeColumn),
      name: _text(map['name']),
      size: _int(map['size']),
      title: _text(map['title']),
      table: kind == NoteBlockKind.table || kind == NoteBlockKind.database
          ? NoteTable.fromJson(map)
          : null,
    );
  }

  final NoteBlockKind kind;
  final List<NoteSpan> spans;
  final List<NoteBlock> children;
  final NoteColor? color;

  /// The number of a numbered item that starts a run.
  final int? start;

  /// A to-do done.
  final bool checked;

  /// The emoji of a callout or of a linked note.
  final String? icon;

  /// A code block's text, exactly.
  final String text;
  final String? language;

  /// The address of an image, a file, a bookmark or a linked note.
  final String? url;

  /// An image's width, in percent of the column.
  final int? width;

  /// A file's name and size in bytes.
  final String name;
  final int? size;

  /// The title of a bookmark, a linked note or a database.
  final String title;

  /// The rows of a table or a database.
  final NoteTable? table;
}

const _first = 1, _second = 2, _third = 3;

/// An image as wide as its column, in percent.
const _wholeColumn = 100;

/// The halves of a surrogate pair, and what stands for one that is alone.
const _surrogateLow = 0xD800, _surrogateHigh = 0xDFFF, _replacement = 0xFFFD;

List<NoteSpan> _spans(Object? json) => _objects(json, NoteSpan.fromJson);

List<NoteBlock> _blocks(Object? json) => _objects(json, NoteBlock.fromJson);

/// The entries of [json] that are objects, read by [read]: only they are
/// blocks, spans or properties.
List<T> _objects<T>(Object? json, T Function(Object? entry) read) => [
  if (json is List)
    for (final entry in json)
      if (entry is Map) read(entry),
];

/// The entries of [json] read by [read]; what is no list has none.
List<T> _all<T>(Object? json, T Function(Object? entry) read) => [
  if (json is List)
    for (final entry in json) read(entry),
];

Map<Object?, Object?> _map(Object? json) => json is Map ? json : const {};

int? _int(Object? json) => json is num && json.isFinite ? json.toInt() : null;

String? _optional(Object? json) {
  final text = _text(json);
  return text.isEmpty ? null : text;
}

/// [json] as text that can be drawn: half of a surrogate pair, which Flutter
/// throws on, is replaced.
String _text(Object? json) {
  final text = switch (json) {
    String() => json,
    num() => '$json',
    _ => '',
  };
  bool lone(int rune) => rune >= _surrogateLow && rune <= _surrogateHigh;
  if (!text.runes.any(lone)) return text;
  return String.fromCharCodes([
    for (final rune in text.runes) lone(rune) ? _replacement : rune,
  ]);
}
