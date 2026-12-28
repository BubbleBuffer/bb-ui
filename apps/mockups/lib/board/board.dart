// What board.json says: screens, versions, and per version a shell and
// content for each screen. Reading it never fails: what is wrong is left out
// and noted as a [Mistake], and the rest is drawn.

import 'dart:convert';

import 'package:bb_ui/bb_ui.dart' show Ico;
import 'package:bb_ui/surface_model.dart';

typedef Json = Map<String, Object?>;

/// Something wrong in a board, and where.
class Mistake {
  const Mistake(this.where, this.what);

  /// The place, as in `versions/calm/home/children/2`.
  final String where;
  final String what;

  @override
  String toString() => '$where: $what';
}

/// A row of the board: one screen of the app, in every version.
class ScreenRow {
  const ScreenRow(this.id, this.title);
  final String id, title;
}

/// A column of the board.
class Version {
  const Version(this.id, this.name, this.screens);
  final String id, name;
  final Map<String, Screen> screens;
}

/// What stands around a screen's content.
enum ShellType { plain, sidebar, tabs }

/// A place in a sidebar or a tab strip.
class NavItem {
  const NavItem({required this.id, required this.label, this.icon, this.count});
  final String id, label;
  final Ico? icon;
  final int? count;
}

class Shell {
  const Shell({
    this.type = ShellType.plain,
    this.title = '',
    this.name,
    this.back = false,
    this.selected,
    this.items = const [],
    this.actions = const [],
  });

  final ShellType type;

  /// The screen's title, above the content.
  final String title;

  /// The app's name, above a sidebar's items.
  final String? name;
  final bool back;

  /// The id of the item that is open.
  final String? selected;
  final List<NavItem> items;
  final List<ButtonNode> actions;
}

/// A part of a screen's content, with its place in the file.
sealed class Piece {
  const Piece(this.path);

  /// `/children/2`, or `/children/2/children/0` inside a section or a card.
  final String path;
}

/// A node the kit draws, as it stands in the file. A section is its heading
/// only: its children are pieces of their own.
class KitPiece extends Piece {
  const KitPiece(super.path, this.json);
  final Json json;
}

/// Something the kit has no part for.
class BoxPiece extends Piece {
  const BoxPiece(
    super.path,
    this.label, {
    this.height,
    this.picture,
    this.round = false,
  });
  final String label;
  final double? height;

  /// A picture of it: a file in the board's folder.
  final String? picture;
  final bool round;
}

/// A widget of the app the board is for, by its name in this build.
class PartPiece extends Piece {
  const PartPiece(super.path, this.name, {this.data = const {}, this.height});
  final String name;
  final Json data;
  final double? height;
}

/// A card with a box in it, which [SurfaceView] cannot draw.
class CardPiece extends Piece {
  const CardPiece(super.path, this.pieces, {this.title, this.detail});
  final List<Piece> pieces;
  final String? title, detail;
}

/// Groups side by side, or below each other in a narrow window.
class ColumnsPiece extends Piece {
  const ColumnsPiece(super.path, this.groups);
  final List<List<Piece>> groups;
}

class Screen {
  const Screen({
    this.shell = const Shell(),
    this.pieces = const [],
    this.go = const {},
    this.ids = const {},
  });

  final Shell shell;
  final List<Piece> pieces;

  /// From the id of a control or an item to the id of a screen.
  final Map<String, String> go;

  /// Every id a person can point at on this screen.
  final Set<String> ids;

  /// Its boxes, those inside cards and columns too.
  Iterable<BoxPiece> get boxes => _boxes(pieces);
}

Iterable<BoxPiece> _boxes(List<Piece> pieces) sync* {
  for (final piece in pieces) {
    switch (piece) {
      case KitPiece() || PartPiece():
        break;
      case BoxPiece():
        yield piece;
      case CardPiece(:final pieces):
        yield* _boxes(pieces);
      case ColumnsPiece(:final groups):
        yield* groups.expand(_boxes);
    }
  }
}

/// The id [Screen.go] and comments use for the shell's back button.
const backId = 'back';

/// A box the kit has no part for, and where it stands.
class Missing {
  const Missing(this.label, this.places);
  final String label;
  final List<String> places;
}

class Board {
  const Board({
    this.title = '',
    this.screens = const [],
    this.versions = const [],
    this.mistakes = const [],
  });

  /// Reads the text of a board.json.
  factory Board.parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (e) {
      final at = e.offset;
      final line = at == null
          ? ''
          : ' in line ${'\n'.allMatches(text.substring(0, at)).length + 1}';
      return Board(
        mistakes: [Mistake('board.json', 'Not valid JSON$line: ${e.message}')],
      );
    }
    return _Reader().board(json);
  }

  final String title;
  final List<ScreenRow> screens;
  final List<Version> versions;
  final List<Mistake> mistakes;

  Version? version(String? id) => versions.where((v) => v.id == id).firstOrNull;

  /// This board, with what else turned out to be wrong.
  Board withMistakes(List<Mistake> more) => Board(
    title: title,
    screens: screens,
    versions: versions,
    mistakes: [...mistakes, ...more],
  );

  /// The boxes of every version, each label once.
  List<Missing> get missing {
    final places = <String, Set<String>>{};
    for (final version in versions) {
      for (final row in screens) {
        for (final box in version.screens[row.id]?.boxes ?? <BoxPiece>[]) {
          (places[box.label] ??= {}).add('${version.name}, ${row.title}');
        }
      }
    }
    return [
      for (final MapEntry(:key, :value) in places.entries)
        Missing(key, value.toList()),
    ];
  }
}

const _formatVersion = 1;

/// What a node cannot do without, to say which of it is missing.
const _required = {
  'section': ['title'],
  'row': ['label'],
  'card': <String>[],
  'grid': ['children'],
  'split': ['main', 'side'],
  'stat': ['label', 'value'],
  'tile': ['id', 'title'],
  'list': ['items'],
  'facts': ['items'],
  'table': ['columns', 'rows'],
  'checklist': ['items'],
  'text': ['text'],
  'notice': ['title'],
  'empty': ['title'],
  'progress': <String>[],
  'chart': ['values'],
  'actions': ['children'],
  'toggle': ['id', 'value'],
  'choice': ['id', 'options'],
  'field': ['id', 'value'],
  'button': ['id', 'label'],
  'status': ['text'],
};

/// Fields of a node that hold one node.
const _single = ['action', 'trailing', 'empty', 'status'];

/// Fields of a node or an item that hold nodes.
const _several = ['children', 'actions', 'main', 'side'];

/// The groups that fit side by side.
const _mostGroups = 3;

/// What a box can show.
const _pictures = ['.png', '.jpg', '.jpeg', '.webp'];

/// Whether a box or a part stands in [node] or in a part of it that can hold one.
bool _holdsBox(Object? node) => switch (node) {
  {'type': 'box' || 'part'} => true,
  {'type': 'card' || 'section', 'children': final List<Object?> children} =>
    children.any(_holdsBox),
  _ => false,
};

class _Reader {
  final _mistakes = <Mistake>[];
  Set<String> _screenIds = const {};

  void _note(String where, String what) => _mistakes.add(Mistake(where, what));

  Board board(Object? json) {
    if (json is! Json) {
      return const Board(
        mistakes: [Mistake('board.json', 'It has to be an object: { … }')],
      );
    }
    if (json['v'] != _formatVersion) {
      _note('v', 'This tool reads version $_formatVersion of the format.');
    }
    final screens = [
      for (final (at, row) in _objects(json, 'screens', ''))
        if (_text(row, 'id', at) case final id?)
          ScreenRow(id, _text(row, 'title', at) ?? id),
    ];
    _screenIds = _unique(screens.map((s) => s.id), 'screens');
    final versions = [
      for (final (at, version) in _objects(json, 'versions', ''))
        if (_text(version, 'id', at) case final id?)
          Version(
            id,
            _text(version, 'name', at) ?? id,
            _screens(version, 'versions/$id'),
          ),
    ];
    _unique(versions.map((v) => v.id), 'versions');
    return Board(
      title: _text(json, 'title', '') ?? 'Untitled',
      screens: _firstOfEach(screens, (s) => s.id),
      versions: _firstOfEach(versions, (v) => v.id),
      mistakes: _mistakes,
    );
  }

  Map<String, Screen> _screens(Json version, String where) {
    final json = version['screens'];
    if (json is! Json) {
      _note('$where/screens', 'It has to be an object of screens.');
      return const {};
    }
    final out = <String, Screen>{};
    for (final MapEntry(:key, :value) in json.entries) {
      final at = '$where/$key';
      if (!_screenIds.contains(key)) {
        _note(at, 'There is no screen "$key" in "screens".');
      } else if (value is! Json) {
        _note(at, 'A screen has to be an object.');
      } else {
        out[key] = _screen(value, at);
      }
    }
    return out;
  }

  Screen _screen(Json json, String at) {
    final ids = <String>{};
    final shell = _shell(json['shell'], '$at/shell', ids);
    final pieces = <Piece>[];
    _pieces(json, at, '', pieces, ids);
    final go = <String, String>{};
    final links = json['go'];
    if (links is Json) {
      for (final MapEntry(:key, :value) in links.entries) {
        if (value is! String || !_screenIds.contains(value)) {
          _note('$at/go/$key', 'There is no screen "$value".');
        } else if (!ids.contains(key)) {
          _note('$at/go/$key', 'Nothing on this screen has the id "$key".');
        } else {
          go[key] = value;
        }
      }
    } else if (links != null) {
      _note('$at/go', 'It has to be an object: {"id": "screen"}.');
    }
    return Screen(shell: shell, pieces: pieces, go: go, ids: ids);
  }

  Shell _shell(Object? json, String at, Set<String> ids) {
    if (json == null) return const Shell();
    if (json is! Json) {
      _note(at, 'It has to be an object.');
      return const Shell();
    }
    final word = json['type'] ?? ShellType.plain.name;
    final type = ShellType.values.asNameMap()[word];
    if (type == null) {
      _note(at, 'There is no shell "$word", only plain, sidebar and tabs.');
    }
    final items = <NavItem>[];
    if (json.containsKey('items')) {
      for (final (where, item) in _objects(json, 'items', at)) {
        final id = _text(item, 'id', where);
        final label = _text(item, 'label', where);
        if (id == null || label == null) continue;
        final count = item['count'];
        if (!ids.add(id)) _note(where, 'The id "$id" is used twice.');
        items.add(
          NavItem(
            id: id,
            label: label,
            icon: _icon(item, where),
            count: count is int ? count : null,
          ),
        );
      }
    }
    final selected = json['selected'];
    if (selected != null && !items.any((item) => item.id == selected)) {
      _note('$at/selected', 'There is no item "$selected".');
    }
    final actions = <ButtonNode>[];
    if (json.containsKey('actions')) {
      for (final (where, action) in _objects(json, 'actions', at)) {
        final node = SurfaceNode.fromJson({'type': 'button', ...action});
        _check({'type': 'button', ...action}, where, ids);
        if (node is ButtonNode) actions.add(node);
      }
    }
    final back = json['back'] == true;
    if (back) ids.add(backId);
    return Shell(
      type: type ?? ShellType.plain,
      title: _optional(json, 'title') ?? '',
      name: _optional(json, 'name'),
      back: back,
      selected: selected is String ? selected : null,
      items: items,
      actions: actions,
    );
  }

  // Splits the content at its sections and columns, and at the cards with a box
  // in them, so a box can stand among the nodes and a comment finds the node it
  // is about.
  void _pieces(
    Json json,
    String at,
    String path,
    List<Piece> out,
    Set<String> ids, {
    bool columns = true,
  }) {
    final children = json['children'];
    if (children == null) return;
    if (children is! List) {
      _note('$at/children', 'It has to be a list.');
      return;
    }
    for (final (i, node) in children.indexed) {
      final where = '$at/children/$i';
      final here = '$path/children/$i';
      if (node is! Json) {
        _note(where, 'A part has to be an object.');
        continue;
      }
      if (node['type'] == 'box') {
        out.add(_box(node, where, here));
      } else if (node['type'] == 'part') {
        if (_part(node, where, here) case final part?) out.add(part);
      } else if (node['type'] == 'columns' && columns) {
        final groups = node['children'];
        if (groups is! List ||
            groups.length < 2 ||
            groups.length > _mostGroups) {
          _note(where, 'Columns need two or three groups in "children".');
          continue;
        }
        out.add(
          ColumnsPiece(here, [
            for (final (at, group) in _objects(node, 'children', where))
              _group(group, at, '$here${at.substring(where.length)}', ids),
          ]),
        );
      } else if (node['type'] == 'card' && _holdsBox(node)) {
        _check({...node, 'children': const <Object?>[]}, where, ids);
        final inside = <Piece>[];
        _pieces(node, where, here, inside, ids, columns: false);
        out.add(
          CardPiece(
            here,
            inside,
            title: _optional(node, 'title'),
            detail: _optional(node, 'detail'),
          ),
        );
      } else if (node['type'] == 'section') {
        // Its children are parts of their own.
        final heading = {...node, 'children': const <Object?>[]};
        _check(heading, where, ids);
        out.add(KitPiece(here, heading));
        _pieces(node, where, here, out, ids, columns: columns);
      } else {
        _check(node, where, ids);
        out.add(KitPiece(here, node));
      }
    }
  }

  List<Piece> _group(Json json, String at, String path, Set<String> ids) {
    final out = <Piece>[];
    if (json['children'] == null) _note(at, 'A group needs "children".');
    _pieces(json, at, path, out, ids, columns: false);
    return out;
  }

  double? _height(Json json) => switch (json['height']) {
    final num height when height > 0 => height.toDouble(),
    _ => null,
  };

  PartPiece? _part(Json json, String at, String path) {
    final name = _text(json, 'name', at);
    final data = json['data'];
    if (data != null && data is! Json) _note(at, '"data" has to be an object.');
    if (name == null) return null;
    return PartPiece(
      path,
      name,
      data: data is Json ? data : const {},
      height: _height(json),
    );
  }

  BoxPiece _box(Json json, String at, String path) {
    final shape = json['shape'];
    if (shape != null && shape != 'plain' && shape != 'round') {
      _note(at, 'There is no shape "$shape", only plain and round.');
    }
    var picture = json['picture'];
    if (picture != null &&
        (picture is! String ||
            !_pictures.any(picture.toLowerCase().endsWith) ||
            picture
                .split(RegExp(r'[/\\]'))
                .any((p) => p.isEmpty || p == '..'))) {
      _note(
        at,
        'A picture is a PNG, JPEG or WebP file in the board\'s folder, '
        'not "$picture".',
      );
      picture = null;
    }
    return BoxPiece(
      path,
      _text(json, 'label', at) ?? '?',
      height: _height(json),
      picture: picture as String?,
      round: shape == 'round',
    );
  }

  // Notes what the kit will not draw of a node, and collects its ids.
  void _check(Json node, String at, Set<String> ids) {
    final type = node['type'];
    if (type == 'box' || type == 'part') {
      _note(
        at,
        'A $type stands between other parts, in a section or in a card, '
        'not here.',
      );
      return;
    }
    if (type == 'columns') {
      _note(at, 'Columns stand between other parts or in a section, not here.');
      return;
    }
    final required = _required[type];
    if (required == null) {
      _note(at, type == null ? '"type" is missing.' : 'No part "$type".');
      return;
    }
    final parsed = SurfaceNode.fromJson(node);
    if (parsed is UnknownNode) {
      final missing = required.where((name) => node[name] == null);
      _note(
        at,
        missing.isEmpty
            ? 'A field of this $type has a wrong value.'
            : 'This $type needs ${missing.map((m) => '"$m"').join(' and ')}.',
      );
      return;
    }
    if (node['id'] case final String id) ids.add(id);
    _icon(node, at);
    for (final name in _single) {
      final child = node[name];
      if (child is Json) _check(child, '$at/$name', ids);
    }
    for (final name in _several) {
      final children = node[name];
      if (children is! List) continue;
      for (final (i, child) in children.indexed) {
        if (child is Json) {
          _check(child, '$at/$name/$i', ids);
        } else {
          _note('$at/$name/$i', 'A part has to be an object.');
        }
      }
    }
    _items(node, parsed, at, ids);
  }

  void _items(Json node, SurfaceNode parsed, String at, Set<String> ids) {
    final (name, kept) = switch (parsed) {
      ListNode(:final items) => ('items', items.length),
      FactsNode(:final items) => ('items', items.length),
      ChecklistNode(:final items) => ('items', items.length),
      ChoiceNode(:final options) => ('options', options.length),
      _ => ('', 0),
    };
    final items = node[name];
    if (items is! List) return;
    if (items.length != kept) {
      _note(
        '$at/$name',
        '${items.length - kept} of ${items.length} left out: '
            'something is missing in it, or its id is used twice.',
      );
    }
    for (final (i, item) in items.indexed) {
      if (item is! Json) continue;
      final where = '$at/$name/$i';
      if (item['id'] case final String id) ids.add(id);
      _icon(item, where);
      if (item['status'] case final Json status) {
        _check(status, '$where/status', ids);
      }
      if (item['actions'] case final List<Object?> actions) {
        for (final (j, action) in actions.indexed) {
          if (action is Json) {
            _check(action, '$where/actions/$j', ids);
          }
        }
      }
    }
  }

  Ico? _icon(Json json, String at) {
    final name = json['icon'];
    if (name == null) return null;
    final icon = Ico.values.asNameMap()[name];
    if (icon == null) _note(at, 'The kit has no icon "$name".');
    return icon;
  }

  Iterable<(String, Json)> _objects(Json json, String name, String at) sync* {
    final where = at.isEmpty ? name : '$at/$name';
    final list = json[name];
    if (list is! List) {
      _note(where, 'It has to be a list.');
      return;
    }
    for (final (i, item) in list.indexed) {
      if (item is Json) {
        yield ('$where/$i', item);
      } else {
        _note('$where/$i', 'It has to be an object.');
      }
    }
  }

  String? _optional(Json json, String name) => switch (json[name]) {
    final String text => text,
    _ => null,
  };

  String? _text(Json json, String name, String at) {
    final text = _optional(json, name);
    if (text == null || text.isEmpty) {
      _note(at.isEmpty ? name : at, '"$name" is missing.');
      return null;
    }
    return text;
  }

  Set<String> _unique(Iterable<String> ids, String where) {
    final seen = <String>{};
    for (final id in ids) {
      if (!seen.add(id)) _note(where, 'The id "$id" is used twice.');
    }
    return seen;
  }

  List<T> _firstOfEach<T>(List<T> items, String Function(T) id) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (seen.add(id(item))) item,
    ];
  }
}

/// [node] with what the person has set on the board in place of its values.
Json withValues(Json node, Map<String, Object?> set) {
  Object? walk(Object? json) {
    if (json is List) return [for (final item in json) walk(item)];
    if (json is! Json) return json;
    final out = {
      for (final MapEntry(:key, :value) in json.entries) key: walk(value),
    };
    final type = json['type'];
    final id = json['id'];
    if (type == 'checklist') {
      for (final item in out['items'] as List<Object?>? ?? const []) {
        if (item is Json && set[item['id']] is bool) {
          item['checked'] = set[item['id']];
        }
      }
    } else if (id is String && set.containsKey(id)) {
      final value = set[id];
      if (type == 'toggle' && value is bool ||
          (type == 'choice' || type == 'field') && value is String) {
        out['value'] = value;
      }
    }
    return out;
  }

  return set.isEmpty ? node : walk(node)! as Json;
}
