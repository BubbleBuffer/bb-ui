import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// One node of the agent's view of the UI, built from the semantics tree.
class AgentNode {
  AgentNode({
    required this.id,
    required this.role,
    required this.rect,
    this.label = '',
    this.value = '',
    this.hint = '',
    this.identifier = '',
    this.tooltip = '',
    this.flags = const [],
    this.actions = const [],
    this.children = const [],
  });

  final int id;
  final String role;
  final String label, value, hint, identifier, tooltip;

  /// Global bounds in logical pixels: left, top, width, height.
  final Rect rect;
  final List<String> flags;
  final List<String> actions;
  List<AgentNode> children;

  /// Set from a bb_ui `ControlMark` when one wraps this node.
  String? control;
  String? intent;
  bool? markEnabled;

  bool get hasContent =>
      label.isNotEmpty ||
      value.isNotEmpty ||
      hint.isNotEmpty ||
      identifier.isNotEmpty ||
      tooltip.isNotEmpty ||
      flags.isNotEmpty ||
      actions.isNotEmpty ||
      intent != null;

  Map<String, Object?> toJson() => {
    'id': id,
    'role': role,
    if (label.isNotEmpty) 'label': label,
    if (value.isNotEmpty) 'value': value,
    if (hint.isNotEmpty) 'hint': hint,
    if (identifier.isNotEmpty) 'identifier': identifier,
    if (tooltip.isNotEmpty) 'tooltip': tooltip,
    'rect': [
      rect.left.round(),
      rect.top.round(),
      rect.width.round(),
      rect.height.round(),
    ],
    if (flags.isNotEmpty) 'flags': flags,
    if (actions.isNotEmpty) 'actions': actions,
    if (control != null) 'control': control,
    if (intent != null) 'intent': intent,
    if (markEnabled != null) 'intentEnabled': markEnabled,
    if (children.isNotEmpty) 'children': [for (final c in children) c.toJson()],
  };

  void visit(void Function(AgentNode) f) {
    f(this);
    for (final c in children) {
      c.visit(f);
    }
  }
}

// Flags that say something an agent cares about; the rest is noise.
const _keepFlags = {
  'isButton',
  'isTextField',
  'isLink',
  'isHeader',
  'isImage',
  'isSlider',
  'isReadOnly',
  'isObscured',
  'isMultiline',
  'isInMutuallyExclusiveGroup',
  'hasToggledState',
  'isToggled',
  'hasCheckedState',
  'isChecked',
  'hasSelectedState',
  'isSelected',
  'hasEnabledState',
  'isEnabled',
  'isFocused',
  'isFocusable',
  'isHidden',
  'isExpanded',
  'scopesRoute',
  'namesRoute',
};

String _roleOf(Set<String> f, Set<String> actions) {
  if (f.contains('isTextField')) return 'textfield';
  if (f.contains('isSlider')) return 'slider';
  if (f.contains('isLink')) return 'link';
  if (f.contains('isButton')) return 'button';
  if (f.contains('hasCheckedState') || f.contains('hasToggledState')) {
    return f.contains('isInMutuallyExclusiveGroup') ? 'radio' : 'checkbox';
  }
  if (f.contains('isHeader')) return 'header';
  if (f.contains('isImage')) return 'image';
  if (actions.contains('scrollUp') ||
      actions.contains('scrollDown') ||
      actions.contains('scrollLeft') ||
      actions.contains('scrollRight')) {
    return 'scrollable';
  }
  if (actions.contains('tap')) return 'clickable';
  return 'group';
}

/// Parses the strings dart:ui gives for flags, e.g. `isButton`, `isEnabled:
/// true`, into plain names; a flag set false is dropped except for enabled and
/// checked/toggled/selected, which keep their `=false` form.
List<String> _normalizeFlags(Iterable<String> raw) {
  final out = <String>[];
  for (final s in raw) {
    final i = s.indexOf(':');
    final name = (i < 0 ? s : s.substring(0, i)).trim();
    final val = i < 0 ? 'true' : s.substring(i + 1).trim();
    if (!_keepFlags.contains(name)) continue;
    if (val == 'true' || val == 'isTrue') {
      out.add(name);
    } else if (val == 'false' || val == 'isFalse') {
      out.add('$name=false');
    }
  }
  return out;
}

/// The view (first), its semantics root, and its devicePixelRatio.
({SemanticsNode root, double dpr})? _semanticsRoot() {
  final views = RendererBinding.instance.renderViews;
  if (views.isEmpty) return null;
  final view = views.first;
  final owner = view.owner?.semanticsOwner;
  final root = owner?.rootSemanticsNode;
  if (root == null) return null;
  return (root: root, dpr: view.flutterView.devicePixelRatio);
}

/// The kit-independent snapshot: all nodes, flat map by id, plus the compact
/// tree. Rebuilt on every call; the semantics owner is the source of truth.
class AgentSnapshot {
  AgentSnapshot(this.root, this.byId, this.dpr);
  final AgentNode root;
  final Map<int, AgentNode> byId;
  final double dpr;

  static AgentSnapshot? take({bool compact = true}) {
    final r = _semanticsRoot();
    if (r == null) return null;
    final byId = <int, AgentNode>{};
    final root = _build(r.root, Matrix4.identity(), r.dpr, byId)!;
    _applyMarks(byId, r.dpr);
    final tree = compact ? _compact(root, byId) ?? root : root;
    return AgentSnapshot(tree, byId, r.dpr);
  }
}

AgentNode? _build(
  SemanticsNode n,
  Matrix4 parentToGlobal,
  double dpr,
  Map<int, AgentNode> byId,
) {
  final toGlobal = parentToGlobal.clone();
  final t = n.transform;
  if (t != null) toGlobal.multiply(t);
  final data = n.getSemanticsData();
  // The root's transform already holds the pixel-ratio scale, so one division
  // brings every rect to logical pixels.
  final physical = MatrixUtils.transformRect(toGlobal, n.rect);
  final rect = Rect.fromLTWH(
    physical.left / dpr,
    physical.top / dpr,
    physical.width / dpr,
    physical.height / dpr,
  );
  final flags = _normalizeFlags(data.flagsCollection.toStrings());
  final actions =
      <String>[
        for (final a in ui.SemanticsAction.values)
          if (data.hasAction(a)) a.name,
      ]..removeWhere(
        (a) => const {
          'didGainAccessibilityFocus',
          'didLoseAccessibilityFocus',
          'focus',
        }.contains(a),
      );
  final hidden = flags.contains('isHidden');
  final children = <AgentNode>[];
  n.visitChildren((c) {
    final built = _build(c, toGlobal, dpr, byId);
    if (built != null) children.add(built);
    return true;
  });
  if (hidden) return null;
  final node = AgentNode(
    id: n.id,
    role: _roleOf(flags.toSet(), actions.toSet()),
    rect: rect,
    label: data.label,
    value: data.value,
    hint: data.hint,
    identifier: data.identifier,
    tooltip: data.tooltip,
    flags: flags,
    actions: actions,
    children: children,
  );
  byId[n.id] = node;
  return node;
}

/// Drops nodes with no content and no children, and replaces a contentless
/// wrapper that has exactly one child by that child. Returns null for a node
/// that disappears entirely.
AgentNode? _compact(AgentNode n, Map<int, AgentNode> byId) {
  final kids = <AgentNode>[];
  for (final c in n.children) {
    final k = _compact(c, byId);
    if (k != null) kids.add(k);
  }
  n.children = kids;
  if (!n.hasContent) {
    if (kids.isEmpty) return null;
    if (kids.length == 1) return kids.single;
  }
  return n;
}

/// Finds bb_ui `ControlMark` widgets (by type name, so bb_agent needs no
/// dependency on bb_ui) and attaches the control's Intent type and enabled
/// state to the semantics node of the control.
void _applyMarks(Map<int, AgentNode> byId, double dpr) {
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  void walk(Element e) {
    if (e.widget.runtimeType.toString() == 'ControlMark') {
      final node = _nodeFor(e, byId);
      if (node != null && node.intent == null) {
        final w = e.widget as dynamic;
        try {
          final Object? intent = w.intent;
          node.intent = intent?.runtimeType.toString();
          node.control = w.control.toString();
          node.markEnabled = w.enabled as bool;
        } catch (_) {}
      }
    }
    e.visitChildren(walk);
  }

  walk(root);
}

SemanticsNode? _debugSemantics(Element e) {
  final ro = e.renderObject;
  return ro?.debugSemantics;
}

AgentNode? _nodeFor(Element mark, Map<int, AgentNode> byId) {
  // Prefer the first descendant that owns a semantics node, else the closest
  // ancestor render object that does.
  SemanticsNode? found;
  void down(Element e) {
    if (found != null) return;
    final s = _debugSemantics(e);
    if (s != null) {
      found = s;
      return;
    }
    e.visitChildren(down);
  }

  mark.visitChildren(down);
  if (found == null) {
    RenderObject? ro = mark.renderObject;
    while (ro != null && found == null) {
      found = ro.debugSemantics;
      ro = ro.parent;
    }
  }
  var s = found;
  // A node merged into its parent is not in the tree under its own id.
  while (s != null && !byId.containsKey(s.id)) {
    s = s.parent;
  }
  return s == null ? null : byId[s.id];
}

/// Renders the compact tree as indented text, one node per line.
String renderText(AgentNode root) {
  final b = StringBuffer();
  void w(AgentNode n, int d) {
    final pad = '  ' * d;
    final parts = <String>[
      '$pad[${n.id}] ${n.role}${n.identifier.isEmpty ? '' : ' #${n.identifier}'}',
    ];
    if (n.label.isNotEmpty) parts.add('"${n.label.replaceAll('\n', ' ')}"');
    if (n.value.isNotEmpty) parts.add('value="${n.value}"');
    if (n.hint.isNotEmpty) parts.add('hint="${n.hint}"');
    if (n.tooltip.isNotEmpty) parts.add('tooltip="${n.tooltip}"');
    final r = n.rect;
    parts.add(
      '@${r.left.round()},${r.top.round()} ${r.width.round()}x${r.height.round()}',
    );
    if (n.flags.isNotEmpty) parts.add(n.flags.join(','));
    if (n.intent != null) {
      parts.add(
        'intent=${n.intent}${n.markEnabled == false ? '(disabled)' : ''}',
      );
    }
    if (n.actions.isNotEmpty) parts.add('{${n.actions.join(',')}}');
    b.writeln(parts.join(' '));
    for (final c in n.children) {
      w(c, d + 1);
    }
  }

  w(root, 0);
  return b.toString();
}
