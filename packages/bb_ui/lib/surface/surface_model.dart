// A page described as plain data: finished strings and values, with no
// expressions. The owner computes a new description when something changes.

const _surfaceVersion = 1;
const _maxDepth = 8;
const _maxNodes = 2000;
const _minProgress = 0.0;
const _maxProgress = 1.0;
const _maxChartValues = 500;
const _maxTableColumns = 8;
const _maxTableRows = 200;
const _defaultSave = 'Save';

/// A page sent by an app or extension to be drawn by the kit.
class Surface {
  const Surface({this.title, this.children = const []});

  factory Surface.fromJson(Object? json) => _SurfaceParser().surface(json);

  final String? title;
  final List<SurfaceNode> children;

  Map<String, Object?> toJson() => {
    'v': _surfaceVersion,
    if (title != null) 'title': title,
    'children': [for (final child in children) child.toJson()],
  };
}

/// One part of a [Surface].
sealed class SurfaceNode {
  const SurfaceNode();

  factory SurfaceNode.fromJson(Object? json) => _SurfaceParser().single(json);

  Map<String, Object?> toJson();
}

/// What text a [TextNode] means.
enum TextTone { normal, muted, danger }

/// What a [NoticeNode] says, before mapping to `NoticeBanner`'s kinds.
enum SurfaceNoticeTone { info, warning, danger }

/// What a [StatusNode] reports, before mapping to `StatusPill`'s kinds.
enum StatusTone { neutral, good, warning, danger }

/// The button presets a [ButtonNode] can ask for.
enum ButtonKind { primary, secondary, quiet, danger }

/// How a [ChoiceNode] is shown.
enum ChoiceStyle { segmented, menu }

/// How a [ChartNode] draws its values.
enum ChartStyle { line, bars }

/// Which edge a [TableColumn]'s text aligns to.
enum TableAlign { start, end }

/// The colour of a [CardNode], [StatNode] or [TileNode], the kit's `Tone`s by
/// name. It tells parts apart and says nothing by itself.
enum SurfaceTone { neutral, apricot, sun, moss, sky, lilac, paw }

/// A titled group of nodes.
class SectionNode extends SurfaceNode {
  const SectionNode({
    required this.title,
    this.action,
    this.children = const [],
  });

  final String title;
  final ButtonNode? action;
  final List<SurfaceNode> children;

  @override
  Map<String, Object?> toJson() => {
    'type': 'section',
    'title': title,
    if (action != null) 'action': action!.toJson(),
    'children': [for (final child in children) child.toJson()],
  };
}

/// One setting: a label, optional description and trailing node.
class RowNode extends SurfaceNode {
  const RowNode({
    required this.label,
    this.description,
    this.stacked = false,
    this.trailing,
  });

  final String label;
  final String? description;
  final bool stacked;
  final SurfaceNode? trailing;

  @override
  Map<String, Object?> toJson() => {
    'type': 'row',
    'label': label,
    if (description != null) 'description': description,
    if (stacked) 'stacked': true,
    if (trailing != null) 'trailing': trailing!.toJson(),
  };
}

/// A bordered card with an optional heading and children.
class CardNode extends SurfaceNode {
  const CardNode({
    this.title,
    this.detail,
    this.children = const [],
    this.tone = SurfaceTone.neutral,
    this.wide = false,
  });

  final String? title;
  final String? detail;
  final List<SurfaceNode> children;
  final SurfaceTone tone;

  /// Whether it has a row of a [GridNode] to itself.
  final bool wide;

  @override
  Map<String, Object?> toJson() => {
    'type': 'card',
    if (title != null) 'title': title,
    if (detail != null) 'detail': detail,
    'children': [for (final child in children) child.toJson()],
    if (tone != SurfaceTone.neutral) 'tone': tone.name,
    if (wide) 'wide': true,
  };
}

/// Nodes in rows, as many side by side as there is room for.
class GridNode extends SurfaceNode {
  const GridNode({this.children = const []});

  final List<SurfaceNode> children;

  @override
  Map<String, Object?> toJson() => {
    'type': 'grid',
    'children': [for (final child in children) child.toJson()],
  };
}

/// Two groups that belong together, such as a form and its summary: side by
/// side where both fit, else [main] above [side].
class SplitNode extends SurfaceNode {
  const SplitNode({this.main = const [], this.side = const []});

  final List<SurfaceNode> main;
  final List<SurfaceNode> side;

  @override
  Map<String, Object?> toJson() => {
    'type': 'split',
    'main': [for (final child in main) child.toJson()],
    'side': [for (final child in side) child.toJson()],
  };
}

/// One number or short value with its label.
class StatNode extends SurfaceNode {
  const StatNode({
    required this.label,
    required this.value,
    this.detail,
    this.status,
    this.tone = SurfaceTone.neutral,
  });

  final String label;
  final String value;
  final String? detail;
  final StatusNode? status;
  final SurfaceTone tone;

  @override
  Map<String, Object?> toJson() => {
    'type': 'stat',
    'label': label,
    'value': value,
    if (detail != null) 'detail': detail,
    if (status != null) 'status': status!.toJson(),
    if (tone != SurfaceTone.neutral) 'tone': tone.name,
  };
}

/// A card that stands for one thing and, when [tappable], opens it.
class TileNode extends SurfaceNode {
  const TileNode({
    required this.id,
    required this.title,
    this.detail,
    this.icon,
    this.status,
    this.tappable = false,
    this.selected = false,
    this.tone = SurfaceTone.neutral,
    this.wide = false,
  });

  final String id;
  final String title;
  final String? detail;
  final String? icon;
  final StatusNode? status;
  final bool tappable;
  final bool selected;
  final SurfaceTone tone;

  /// Whether it has a row of a [GridNode] to itself.
  final bool wide;

  @override
  Map<String, Object?> toJson() => {
    'type': 'tile',
    'id': id,
    'title': title,
    if (detail != null) 'detail': detail,
    if (icon != null) 'icon': icon,
    if (status != null) 'status': status!.toJson(),
    if (tappable) 'tappable': true,
    if (selected) 'selected': true,
    if (tone != SurfaceTone.neutral) 'tone': tone.name,
    if (wide) 'wide': true,
  };
}

/// A bordered list of rows, with an optional empty node.
class ListNode extends SurfaceNode {
  const ListNode({this.items = const [], this.empty});

  final List<ListItem> items;
  final EmptyNode? empty;

  @override
  Map<String, Object?> toJson() => {
    'type': 'list',
    'items': [for (final item in items) item.toJson()],
    if (empty != null) 'empty': empty!.toJson(),
  };
}

/// A group of label/value pairs.
class FactsNode extends SurfaceNode {
  const FactsNode({this.items = const []});

  final List<FactItem> items;

  @override
  Map<String, Object?> toJson() => {
    'type': 'facts',
    'items': [for (final item in items) item.toJson()],
  };
}

/// A column of a [TableNode].
class TableColumn {
  const TableColumn({
    required this.label,
    this.align = TableAlign.start,
    this.mono = false,
  });

  final String label;
  final TableAlign align;
  final bool mono;

  Map<String, Object?> toJson() => {
    'label': label,
    if (align != TableAlign.start) 'align': align.name,
    if (mono) 'mono': true,
  };
}

/// A bordered table of finished text cells.
class TableNode extends SurfaceNode {
  const TableNode({required this.columns, required this.rows});

  final List<TableColumn> columns;
  final List<List<String>> rows;

  @override
  Map<String, Object?> toJson() => {
    'type': 'table',
    'columns': [for (final column in columns) column.toJson()],
    'rows': [
      for (final row in rows) [...row],
    ],
  };
}

/// One item in a [ChecklistNode].
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.label,
    this.detail,
    this.checked = false,
    this.enabled = true,
  });

  final String id;
  final String label;
  final String? detail;
  final bool checked;
  final bool enabled;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    if (detail != null) 'detail': detail,
    if (checked) 'checked': true,
    if (!enabled) 'enabled': false,
  };
}

/// A bordered list of checkable items.
class ChecklistNode extends SurfaceNode {
  const ChecklistNode({this.items = const []});

  final List<ChecklistItem> items;

  @override
  Map<String, Object?> toJson() => {
    'type': 'checklist',
    'items': [for (final item in items) item.toJson()],
  };
}

/// One line of finished text.
class TextNode extends SurfaceNode {
  const TextNode({
    required this.text,
    this.tone = TextTone.normal,
    this.mono = false,
  });

  final String text;
  final TextTone tone;
  final bool mono;

  @override
  Map<String, Object?> toJson() => {
    'type': 'text',
    'text': text,
    'tone': tone.name,
    if (mono) 'mono': true,
  };
}

/// An inline notice.
class NoticeNode extends SurfaceNode {
  const NoticeNode({
    required this.tone,
    required this.title,
    this.message,
    this.action,
  });

  final SurfaceNoticeTone tone;
  final String title;
  final String? message;
  final ButtonNode? action;

  @override
  Map<String, Object?> toJson() => {
    'type': 'notice',
    'tone': tone.name,
    'title': title,
    if (message != null) 'message': message,
    if (action != null) 'action': action!.toJson(),
  };
}

/// An empty state with an optional icon and action.
class EmptyNode extends SurfaceNode {
  const EmptyNode({required this.title, this.message, this.icon, this.action});

  final String title;
  final String? message;
  final String? icon;
  final ButtonNode? action;

  @override
  Map<String, Object?> toJson() => {
    'type': 'empty',
    'title': title,
    if (message != null) 'message': message,
    if (icon != null) 'icon': icon,
    if (action != null) 'action': action!.toJson(),
  };
}

/// A progress bar, determinate when [value] is given and busy when null.
class ProgressNode extends SurfaceNode {
  const ProgressNode({this.value, this.label});

  final double? value;
  final String? label;

  @override
  Map<String, Object?> toJson() => {
    'type': 'progress',
    if (value != null) 'value': value,
    if (label != null) 'label': label,
  };
}

/// A sparkline of finished numbers with an optional label and current value.
class ChartNode extends SurfaceNode {
  const ChartNode({
    required this.values,
    this.label,
    this.value,
    this.style = ChartStyle.line,
  });

  final List<double> values;
  final String? label;
  final String? value;
  final ChartStyle style;

  @override
  Map<String, Object?> toJson() => {
    'type': 'chart',
    'values': [for (final value in values) value],
    if (label != null) 'label': label,
    if (value != null) 'value': value,
    if (style != ChartStyle.line) 'style': style.name,
  };
}

/// A row of buttons in a wrap.
class ActionsNode extends SurfaceNode {
  const ActionsNode({this.children = const []});

  final List<ButtonNode> children;

  @override
  Map<String, Object?> toJson() => {
    'type': 'actions',
    'children': [for (final child in children) child.toJson()],
  };
}

/// A switch and its labels.
class ToggleNode extends SurfaceNode {
  const ToggleNode({
    required this.id,
    required this.value,
    this.label,
    this.name,
    this.enabled = true,
    this.pending = false,
  });

  final String id;
  final bool value;
  final String? label;
  final String? name;
  final bool enabled;
  final bool pending;

  @override
  Map<String, Object?> toJson() => {
    'type': 'toggle',
    'id': id,
    'value': value,
    if (label != null) 'label': label,
    if (name != null) 'name': name,
    if (!enabled) 'enabled': false,
    if (pending) 'pending': true,
  };
}

/// One option of a [ChoiceNode].
class ChoiceOption {
  const ChoiceOption({required this.value, required this.label});

  final Object? value;
  final String label;

  Map<String, Object?> toJson() => {'value': value, 'label': label};
}

/// A choice shown as segments or as a menu button.
class ChoiceNode extends SurfaceNode {
  const ChoiceNode({
    required this.id,
    this.value,
    this.options = const [],
    this.style = ChoiceStyle.segmented,
    this.enabled = true,
  });

  final String id;
  final Object? value;
  final List<ChoiceOption> options;
  final ChoiceStyle style;
  final bool enabled;

  @override
  Map<String, Object?> toJson() => {
    'type': 'choice',
    'id': id,
    if (value != null) 'value': value,
    'options': [for (final option in options) option.toJson()],
    'style': style.name,
    if (!enabled) 'enabled': false,
  };
}

/// A text field whose draft is edited in the view and saved back as an
/// intent.
class FieldNode extends SurfaceNode {
  const FieldNode({
    required this.id,
    required this.value,
    this.label,
    this.placeholder,
    this.mono = false,
    this.error,
    this.required,
    this.save = _defaultSave,
    this.enabled = true,
  });

  final String id;
  final String value;

  /// The field's name, drawn above it.
  final String? label;
  final String? placeholder;
  final bool mono;
  final String? error;
  final String? required;
  final String save;
  final bool enabled;

  @override
  Map<String, Object?> toJson() => {
    'type': 'field',
    'id': id,
    'value': value,
    if (label != null) 'label': label,
    if (placeholder != null) 'placeholder': placeholder,
    if (mono) 'mono': true,
    if (error != null) 'error': error,
    if (required != null) 'required': required,
    if (save != _defaultSave) 'save': save,
    if (!enabled) 'enabled': false,
  };
}

/// The confirmation a [ButtonNode] asks for before sending its intent.
class ConfirmSpec {
  const ConfirmSpec({
    required this.title,
    required this.confirmLabel,
    this.message,
    this.danger = false,
  });

  final String title;
  final String confirmLabel;
  final String? message;
  final bool danger;

  Map<String, Object?> toJson() => {
    'title': title,
    'message': message,
    'confirmLabel': confirmLabel,
    'danger': danger,
  };
}

/// A button preset and the value its intent carries.
class ButtonNode extends SurfaceNode {
  const ButtonNode({
    required this.id,
    required this.label,
    this.kind = ButtonKind.secondary,
    this.icon,
    this.value,
    this.enabled = true,
    this.busy = false,
    this.confirm,
  });

  final String id;
  final String label;
  final ButtonKind kind;
  final String? icon;
  final Object? value;
  final bool enabled;
  final bool busy;
  final ConfirmSpec? confirm;

  @override
  Map<String, Object?> toJson() => {
    'type': 'button',
    'id': id,
    'label': label,
    'kind': kind.name,
    if (icon != null) 'icon': icon,
    if (value != null) 'value': value,
    if (!enabled) 'enabled': false,
    if (busy) 'busy': true,
    if (confirm != null) 'confirm': confirm!.toJson(),
  };
}

/// A short status pill.
class StatusNode extends SurfaceNode {
  const StatusNode({required this.text, required this.tone});

  final String text;
  final StatusTone tone;

  @override
  Map<String, Object?> toJson() => {
    'type': 'status',
    'text': text,
    'tone': tone.name,
  };
}

/// A node this version of the kit does not know.
class UnknownNode extends SurfaceNode {
  const UnknownNode({this.fallback}) : _originalType = null;
  const UnknownNode._(this.fallback, this._originalType);

  final String? fallback;
  final String? _originalType;

  @override
  Map<String, Object?> toJson() => {
    'type': _originalType ?? 'unknown',
    if (fallback != null) 'fallback': fallback,
  };
}

/// One row in a [ListNode].
class ListItem {
  const ListItem({
    required this.id,
    required this.title,
    this.detail,
    this.meta,
    this.icon,
    this.status,
    this.actions = const [],
    this.selected = false,
    this.tappable = false,
  });

  final String id;
  final String title;
  final String? detail;
  final String? meta;
  final String? icon;
  final StatusNode? status;
  final List<ButtonNode> actions;
  final bool selected;
  final bool tappable;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    if (detail != null) 'detail': detail,
    if (meta != null) 'meta': meta,
    if (icon != null) 'icon': icon,
    if (status != null) 'status': status!.toJson(),
    'actions': [for (final action in actions) action.toJson()],
    if (selected) 'selected': true,
    if (tappable) 'tappable': true,
  };
}

/// One label/value pair in a [FactsNode].
class FactItem {
  const FactItem({required this.label, required this.value, this.copy = false});

  final String label;
  final String value;
  final bool copy;

  Map<String, Object?> toJson() => {
    'label': label,
    'value': value,
    if (copy) 'copy': true,
  };
}

class _SurfaceParser {
  int _nodes = 0;

  // Drafts are kept per field id, so two fields cannot share one.
  final _fieldIds = <String>{};

  Surface surface(Object? json) {
    try {
      if (json is! Map) return const Surface();
      final title = _string(json['title']);
      final rawChildren = json['children'];
      final children = <SurfaceNode>[];
      if (rawChildren is List) {
        for (final raw in rawChildren) {
          final child = _child(raw, 1);
          if (child == null) break;
          children.add(child);
        }
      }
      return Surface(title: title, children: children);
    } catch (_) {
      return const Surface();
    }
  }

  SurfaceNode single(Object? json) {
    try {
      return _child(json, 1) ?? const UnknownNode();
    } catch (_) {
      return const UnknownNode();
    }
  }

  /// Counts one more part or item; false once the page is full.
  bool _room() {
    if (_nodes >= _maxNodes) return false;
    _nodes++;
    return true;
  }

  SurfaceNode? _child(Object? json, int depth) {
    if (!_room()) return null;
    if (depth > _maxDepth) return const UnknownNode();
    try {
      return _node(json, depth);
    } catch (_) {
      return const UnknownNode();
    }
  }

  SurfaceNode _node(Object? json, int depth) {
    if (json is! Map) return const UnknownNode();
    final type = json['type'];
    final fallback = _string(json['fallback']);
    if (type is! String) return UnknownNode(fallback: fallback);
    final parsed = switch (type) {
      'section' => _section(json, depth),
      'row' => _row(json, depth),
      'card' => _card(json, depth),
      'grid' => _grid(json, depth),
      'split' => _split(json, depth),
      'stat' => _stat(json, depth),
      'tile' => _tile(json, depth),
      'list' => _list(json, depth),
      'facts' => _facts(json),
      'text' => _text(json),
      'notice' => _notice(json, depth),
      'empty' => _empty(json, depth),
      'progress' => _progress(json),
      'chart' => _chart(json),
      'table' => _table(json),
      'checklist' => _checklist(json),
      'actions' => _actions(json, depth),
      'toggle' => _toggle(json),
      'choice' => _choice(json),
      'field' => _field(json),
      'button' => _button(json, depth),
      'status' => _status(json),
      _ => null,
    };
    if (parsed != null) return parsed;
    if (_knownTypes.contains(type)) {
      return UnknownNode(fallback: fallback);
    }
    return UnknownNode._(fallback, type);
  }

  static const _knownTypes = {
    'section',
    'row',
    'card',
    'grid',
    'split',
    'stat',
    'tile',
    'list',
    'facts',
    'text',
    'notice',
    'empty',
    'progress',
    'chart',
    'table',
    'checklist',
    'actions',
    'toggle',
    'choice',
    'field',
    'button',
    'status',
  };

  SectionNode? _section(Map json, int depth) {
    final title = _string(json['title']);
    final children = _nodesList(json['children'], depth + 1);
    if (title == null || children == null) return null;
    ButtonNode? action;
    final raw = json['action'];
    if (raw is Map) {
      final parsed = _child(raw, depth + 1);
      if (parsed is ButtonNode) action = parsed;
    }
    return SectionNode(title: title, action: action, children: children);
  }

  RowNode? _row(Map json, int depth) {
    final label = _string(json['label']);
    if (label == null) return null;
    SurfaceNode? trailing;
    final raw = json['trailing'];
    if (raw is Map) trailing = _child(raw, depth + 1);
    return RowNode(
      label: label,
      description: _string(json['description']),
      stacked: json['stacked'] == true,
      trailing: trailing,
    );
  }

  CardNode? _card(Map json, int depth) {
    final children = _nodesList(json['children'], depth + 1);
    if (children == null) return null;
    return CardNode(
      title: _string(json['title']),
      detail: _string(json['detail']),
      children: children,
      tone: _tone(json['tone']),
      wide: json['wide'] == true,
    );
  }

  GridNode? _grid(Map json, int depth) {
    final children = _nodesList(json['children'], depth + 1);
    return children == null ? null : GridNode(children: children);
  }

  SplitNode? _split(Map json, int depth) {
    final main = _nodesList(json['main'], depth + 1);
    final side = _nodesList(json['side'], depth + 1);
    if (main == null || side == null) return null;
    return SplitNode(main: main, side: side);
  }

  StatNode? _stat(Map json, int depth) {
    final label = _string(json['label']);
    final value = _textOrNumber(json['value']);
    if (label == null || value == null) return null;
    return StatNode(
      label: label,
      value: value,
      detail: _string(json['detail']),
      status: _optionalStatus(json['status'], depth + 1),
      tone: _tone(json['tone']),
    );
  }

  TileNode? _tile(Map json, int depth) {
    final id = _string(json['id']);
    final title = _string(json['title']);
    if (id == null || title == null) return null;
    return TileNode(
      id: id,
      title: title,
      detail: _string(json['detail']),
      icon: _string(json['icon']),
      status: _optionalStatus(json['status'], depth + 1),
      tappable: json['tappable'] == true,
      selected: json['selected'] == true,
      tone: _tone(json['tone']),
      wide: json['wide'] == true,
    );
  }

  static SurfaceTone _tone(Object? name) =>
      SurfaceTone.values.asNameMap()[name] ?? SurfaceTone.neutral;

  ListNode? _list(Map json, int depth) {
    final rawItems = json['items'];
    if (rawItems is! List) return null;
    final items = <ListItem>[];
    final ids = <String>{};
    for (final raw in rawItems) {
      if (!_room()) break;
      // One bad or repeated item is left out; the rest of the list stays.
      final item = _listItem(raw, depth);
      if (item != null && ids.add(item.id)) items.add(item);
    }
    EmptyNode? empty;
    final rawEmpty = json['empty'];
    if (rawEmpty is Map) {
      final parsed = _child(rawEmpty, depth + 1);
      if (parsed is EmptyNode) empty = parsed;
    }
    return ListNode(items: items, empty: empty);
  }

  ListItem? _listItem(Object? raw, int depth) {
    if (raw is! Map) return null;
    final id = _string(raw['id']);
    final title = _string(raw['title']);
    final rawActions = raw['actions'];
    final actions = rawActions == null
        ? const <ButtonNode>[]
        : _buttons(rawActions, depth + 1);
    if (id == null || title == null || actions == null) return null;
    return ListItem(
      id: id,
      title: title,
      detail: _string(raw['detail']),
      meta: _string(raw['meta']),
      icon: _string(raw['icon']),
      status: _optionalStatus(raw['status'], depth + 1),
      actions: actions,
      selected: raw['selected'] == true,
      tappable: raw['tappable'] == true,
    );
  }

  FactsNode? _facts(Map json) {
    final rawItems = json['items'];
    if (rawItems is! List) return null;
    final items = <FactItem>[];
    for (final raw in rawItems) {
      if (!_room()) break;
      if (raw is! Map) return null;
      final label = _string(raw['label']);
      final value = _textOrNumber(raw['value']);
      if (label == null || value == null) return null;
      items.add(
        FactItem(label: label, value: value, copy: raw['copy'] == true),
      );
    }
    return FactsNode(items: items);
  }

  TextNode? _text(Map json) {
    final text = _string(json['text']);
    final tone = switch (json['tone']) {
      'muted' => TextTone.muted,
      'danger' => TextTone.danger,
      _ => TextTone.normal,
    };
    if (text == null) return null;
    return TextNode(text: text, tone: tone, mono: json['mono'] == true);
  }

  NoticeNode? _notice(Map json, int depth) {
    final tone = switch (json['tone']) {
      'warning' => SurfaceNoticeTone.warning,
      'danger' => SurfaceNoticeTone.danger,
      _ => SurfaceNoticeTone.info,
    };
    final title = _string(json['title']);
    if (title == null) return null;
    return NoticeNode(
      tone: tone,
      title: title,
      message: _string(json['message']),
      action: _optionalButton(json['action'], depth + 1),
    );
  }

  EmptyNode? _empty(Map json, int depth) {
    final title = _string(json['title']);
    if (title == null) return null;
    return EmptyNode(
      title: title,
      message: _string(json['message']),
      icon: _string(json['icon']),
      action: _optionalButton(json['action'], depth + 1),
    );
  }

  ProgressNode? _progress(Map json) {
    double? value;
    final raw = json['value'];
    if (raw is num) {
      final d = raw.toDouble();
      if (d.isFinite && d >= _minProgress && d <= _maxProgress) value = d;
    }
    return ProgressNode(value: value, label: _string(json['label']));
  }

  ChartNode? _chart(Map json) {
    final rawValues = json['values'];
    if (rawValues is! List) return null;
    final values = <double>[];
    for (final raw in rawValues) {
      if (raw is! num) return null;
      final value = raw.toDouble();
      if (!value.isFinite) return null;
      values.add(value);
    }
    final style = switch (json['style']) {
      'bars' || 'bar' => ChartStyle.bars,
      _ => ChartStyle.line,
    };
    return ChartNode(
      values: values.length > _maxChartValues
          ? values.sublist(values.length - _maxChartValues)
          : values,
      label: _string(json['label']),
      value: _string(json['value']),
      style: style,
    );
  }

  TableNode? _table(Map json) {
    final rawColumns = json['columns'];
    final rawRows = json['rows'];
    if (rawColumns is! List || rawRows is! List) return null;
    if (rawColumns.isEmpty || rawColumns.length > _maxTableColumns) {
      return null;
    }
    final columns = <TableColumn>[];
    for (final raw in rawColumns) {
      if (raw is! Map) return null;
      final label = _string(raw['label']);
      final align = switch (raw['align']) {
        'end' || 'right' => TableAlign.end,
        _ => TableAlign.start,
      };
      if (label == null) return null;
      columns.add(
        TableColumn(label: label, align: align, mono: raw['mono'] == true),
      );
    }
    if (rawRows.length > _maxTableRows) return null;
    final rows = <List<String>>[];
    for (final raw in rawRows) {
      if (raw is! List || raw.length != columns.length) return null;
      final row = <String>[];
      for (final cell in raw) {
        final text = _textOrNumber(cell);
        if (text == null) return null;
        row.add(text);
      }
      rows.add(row);
    }
    return TableNode(columns: columns, rows: rows);
  }

  ChecklistNode? _checklist(Map json) {
    final rawItems = json['items'];
    if (rawItems is! List) return null;
    final items = <ChecklistItem>[];
    final ids = <String>{};
    for (final raw in rawItems) {
      if (!_room()) break;
      // One bad or repeated item is left out; the rest of the list stays.
      if (raw is! Map) continue;
      final id = _string(raw['id']);
      final label = _string(raw['label']);
      if (id == null || label == null || !ids.add(id)) continue;
      items.add(
        ChecklistItem(
          id: id,
          label: label,
          detail: _string(raw['detail']),
          checked: raw['checked'] == true,
          enabled: raw['enabled'] != false,
        ),
      );
    }
    return ChecklistNode(items: items);
  }

  ActionsNode? _actions(Map json, int depth) {
    final children = _buttons(json['children'], depth + 1);
    if (children == null) return null;
    return ActionsNode(children: children);
  }

  ToggleNode? _toggle(Map json) {
    final id = _string(json['id']);
    final value = json['value'];
    if (id == null || value is! bool) return null;
    return ToggleNode(
      id: id,
      value: value,
      label: _string(json['label']),
      name: _string(json['name']),
      enabled: json['enabled'] != false,
      pending: json['pending'] == true,
    );
  }

  ChoiceNode? _choice(Map json) {
    final id = _string(json['id']);
    final style = switch (json['style']) {
      'menu' => ChoiceStyle.menu,
      _ => ChoiceStyle.segmented,
    };
    final rawOptions = json['options'];
    if (id == null || rawOptions is! List) return null;
    final options = <ChoiceOption>[];
    for (final raw in rawOptions) {
      if (!_room()) break;
      if (raw is! Map) return null;
      final label = _string(raw['label']);
      if (label == null || !raw.containsKey('value') || raw['value'] == null) {
        return null;
      }
      options.add(ChoiceOption(value: raw['value'], label: label));
    }
    return ChoiceNode(
      id: id,
      value: json['value'],
      options: options,
      style: style,
      enabled: json['enabled'] != false,
    );
  }

  FieldNode? _field(Map json) {
    final id = _string(json['id']);
    final value = _textOrNumber(json['value']);
    if (id == null || value == null || !_fieldIds.add(id)) return null;
    final save = _string(json['save']);
    return FieldNode(
      id: id,
      value: value,
      label: _string(json['label']),
      placeholder: _string(json['placeholder']),
      mono: json['mono'] == true,
      error: _string(json['error']),
      required: _string(json['required']),
      save: save ?? _defaultSave,
      enabled: json['enabled'] != false,
    );
  }

  ButtonNode? _button(Map json, int depth) {
    final id = _string(json['id']);
    final label = _string(json['label']);
    final kind = switch (json['kind']) {
      'primary' => ButtonKind.primary,
      'quiet' => ButtonKind.quiet,
      'danger' => ButtonKind.danger,
      _ => ButtonKind.secondary,
    };
    if (id == null || label == null) return null;
    ConfirmSpec? confirm;
    final rawConfirm = json['confirm'];
    // A button that should ask first never runs without asking.
    if (rawConfirm != null) {
      if (rawConfirm is! Map) return null;
      final title = _string(rawConfirm['title']);
      final confirmLabel = _string(rawConfirm['confirmLabel']);
      if (title == null || confirmLabel == null) return null;
      confirm = ConfirmSpec(
        title: title,
        message: _string(rawConfirm['message']),
        confirmLabel: confirmLabel,
        danger: rawConfirm['danger'] == true,
      );
    }
    return ButtonNode(
      id: id,
      label: label,
      kind: kind,
      icon: _string(json['icon']),
      value: json['value'],
      enabled: json['enabled'] != false,
      busy: json['busy'] == true,
      confirm: confirm,
    );
  }

  StatusNode? _status(Map json) {
    final text = _string(json['text']);
    final tone = switch (json['tone']) {
      'good' => StatusTone.good,
      'warning' => StatusTone.warning,
      'danger' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
    if (text == null) return null;
    return StatusNode(text: text, tone: tone);
  }

  ButtonNode? _optionalButton(Object? raw, int depth) {
    if (raw is! Map) return null;
    final parsed = _child(raw, depth);
    return parsed is ButtonNode ? parsed : null;
  }

  StatusNode? _optionalStatus(Object? raw, int depth) {
    if (raw is! Map) return null;
    final parsed = _child(raw, depth);
    return parsed is StatusNode ? parsed : null;
  }

  List<SurfaceNode>? _nodesList(Object? raw, int depth) {
    if (raw is! List) return null;
    final out = <SurfaceNode>[];
    for (final item in raw) {
      final node = _child(item, depth);
      if (node == null) break;
      out.add(node);
    }
    return out;
  }

  List<ButtonNode>? _buttons(Object? raw, int depth) {
    if (raw is! List) return null;
    final out = <ButtonNode>[];
    for (final item in raw) {
      final node = _child(item, depth);
      if (node == null) break;
      if (node is! ButtonNode) return null;
      out.add(node);
    }
    return out;
  }

  static String? _string(Object? value) => value is String ? value : null;

  // A number written where text belongs reads as that text.
  static String? _textOrNumber(Object? value) =>
      value is num ? '$value' : _string(value);
}
