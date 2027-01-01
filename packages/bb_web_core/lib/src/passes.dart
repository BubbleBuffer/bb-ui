// Comparing the trees two passes yield, and writing what they differ in as
// CSS: media queries for the device, container queries for the width, pseudo
// classes for the states of a control.
import 'node.dart';
import 'ui.dart' show px;

/// Layers, so a rule added later never wins over one that must beat it.
const layers = ['r', 'b', 'm', 'c', 's', 't'];
const baseLayer = 1,
    mediaLayer = 2,
    containerLayer = 3,
    stateLayer = 4,
    statedLayer = 5;

/// Lets a box that takes the offered width do so where its parent would not
/// stretch it. Safe to run twice.
void settle(VNode node, [bool column = false]) {
  // What fills is the width, which in a column says nothing of the height.
  if (node.filled case final more? when !column && node.fills) {
    node.css.addAll(more);
  }
  final down = node.css['flex-direction'] == 'column';
  for (final child in node.children) {
    settle(child, down);
    if (node.loose && child.fills) {
      _given(child, 'width', '100%');
      // Or only as much as a bound inside it lets it take, so that it can
      // still be aligned.
      if (child.widest case final most?) _given(child, 'max-width', px(most));
      // One of a share of the width is only that wide in Flutter here, so this
      // parent places what is in it.
      if (child.attrs.containsKey('data-share') &&
          node.css['flex-direction'] != 'row')
        child.css['align-items'] = 'inherit';
    }
    // Beside others, growing would take their width.
    if (child.talls && node.css['flex-direction'] != 'row')
      _given(child, 'flex-grow', '1');
  }
}

/// What a parent gives a [node] it gives it in every state: else the rule of a
/// state would take it away again.
void _given(VNode node, String key, String value) {
  node.css.putIfAbsent(key, () => value);
  node.states?.forEach((_, css) => css.putIfAbsent(key, () => value));
}

Css _difference(Css from, Css to) => {
  for (final MapEntry(:key, :value) in to.entries)
    if (from[key] != value) key: value,
  for (final key in from.keys)
    if (!to.containsKey(key)) key: key.endsWith('|content') ? 'none' : 'unset',
};

Css _styleOf(VNode node, String state) => node.states?[state] ?? node.css;

Never _shape(VNode a, VNode b, String why) => throw UnsupportedError(
  '${a.from ?? a.tag}: its $why differs in structure or text '
  '(<${a.tag}> ${a.children.length} "${a.text ?? ''}" against <${b.tag}> ${b.children.length} "${b.text ?? ''}")',
);

/// Records on [base] what [other], the same tree under [at], does otherwise.
///
/// With [partial], where the two have other elements inside an island is left
/// out: no rule can say that, the island's script builds them, and the rest is
/// still said. Outside an island no script runs, so there it is an error.
void merge(
  VNode base,
  VNode other,
  int layer,
  String at, {
  bool partial = false,
  bool inside = false,
}) {
  if (identical(base, other)) return;
  inside = inside || base.island != null;
  var alike = base.children.length == other.children.length;
  if (base.tag != other.tag || !alike || base.text != other.text) {
    if (!partial || !inside) _shape(base, other, at);
    if (base.tag != other.tag) return;
  }
  // A drawing that differs on a dark device is written twice, and CSS chooses.
  if (at.contains('prefers-color-scheme:dark') && other.markup != base.markup)
    base.darkMarkup ??= other.markup;
  if (!base.fixed) {
    for (final state in {'', ...?base.states?.keys, ...?other.states?.keys}) {
      final diff = _difference(_styleOf(base, state), _styleOf(other, state));
      // A pass that does not try widths has the plain number where the base has
      // a part of its width: that is no difference.
      if (other.plain == null)
        diff.removeWhere((key, value) => base.plain?[key] == value);
      if (diff.isEmpty) continue;
      final rank = state.isEmpty ? layer : statedLayer;
      (base.rules[(rank, at, state)] ??= {}).addAll(diff);
    }
  }
  for (var i = 0; alike && i < base.children.length; i++) {
    merge(
      base.children[i],
      other.children[i],
      layer,
      at,
      partial: partial,
      inside: inside,
    );
  }
}

/// Records on [base] how [other] looks in the state chosen by [selector].
bool fold(VNode base, VNode other, String selector) {
  if (base.tag != other.tag || base.children.length != other.children.length) {
    _shape(base, other, selector);
  }
  var any =
      _difference(base.css, other.css).isNotEmpty || base.text != other.text;
  if (base.text != other.text) _shape(base, other, selector);
  if (any) (base.states ??= {})[selector] = other.css;
  for (var i = 0; i < base.children.length; i++) {
    if (fold(base.children[i], other.children[i], selector)) any = true;
  }
  return any;
}

/// All that a tree looks like, to tell one width's outcome from another's.
void signature(VNode node, StringBuffer out) {
  out
    ..write('<')
    ..write(node.tag)
    ..write(node.text ?? '');
  if (!node.fixed) {
    node.css.forEach((k, v) => out.write('$k:${node.plain?[k] ?? v};'));
    node.states?.forEach((state, css) => out.write('$state$css'));
  }
  for (final child in node.children) {
    signature(child, out);
  }
  out.write('>');
}

/// A short name for [text], the same in the VM and in the browser.
String hash(String text) {
  var a = 0x811c9dc5, b = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    a = ((a ^ c) * 403 + ((a << 24) & 0xffffffff)) % 0x100000000;
    b = (b * 31 + c) % 0x1000000;
  }
  return '${a.toRadixString(36)}${(b % 1296).toRadixString(36)}';
}

/// The rules of a finished tree, one a line, and each node's class.
class Sheet {
  Sheet([this.added]);

  /// Told each rule that is new, and the layer and at-rule it is in.
  final void Function(String layer, String at, String rule)? added;
  final rules = <String>{};

  /// The class of each set of styles named so far, and where its rules stand,
  /// so that a rebuild writes no rule out again only to find it there.
  final _named = <String, (String, Set<String>)>{};

  /// A rule of [PageRules], in no layer but what it says itself.
  void page(String rule) {
    if (rules.add(rule)) added?.call('', '', rule);
  }

  void add(VNode node, [String? scope]) {
    node.pageRules?.forEach(page);
    if (node.control) scope = node.scope = scopeOf(node);
    node.name = name(
      node.css,
      node.states,
      control: node.control,
      scope: scope,
      more: node.rules,
    );
    for (final child in node.children) {
      add(child, scope);
    }
  }

  /// The class the states of the nodes of a control are chosen by.
  String scopeOf(VNode control) {
    final all = StringBuffer();
    _states(control, all);
    return 's${hash(all.toString())}';
  }

  /// The class of a node with these styles, and the rules for it.
  String? name(
    Css css,
    Map<String, Css>? states, {
    required bool control,
    String? scope,
    Map<(int, String, String), Css> more = const {},
  }) {
    if (css.isEmpty && states == null && more.isEmpty) return null;
    final key = StringBuffer();
    css.forEach((k, v) => key.write('$k:$v;'));
    states?.forEach((s, css) => key.write('$s$css'));
    more.forEach((k, v) => key.write('$k$v'));
    final text = key.toString();
    final (name, written) = _named[text] ??= ('w${hash(text)}', <String>{});
    if (!written.add(control ? '+' : scope ?? '')) return name;
    String select(String state) => state.isEmpty
        ? '.$name'
        : control
        ? '.$name$state'
        : '.$scope$state .$name';
    _rule(baseLayer, '', select(''), css);
    states?.forEach((state, at) {
      // Being pressed also undoes what hovering changed.
      final changed = {
        ..._difference(css, at).keys,
        if (state == ':active')
          ..._difference(css, states[':hover'] ?? css).keys,
      };
      // A touch leaves a hover behind, so only a pointer that can hover does.
      _rule(
        stateLayer,
        state == ':hover' ? '@media (hover:hover)' : '',
        select(state),
        {for (final key in changed) key: at[key] ?? 'unset'},
      );
    });
    more.forEach((k, css) => _rule(k.$1, k.$2, select(k.$3), css));
    return name;
  }

  /// Only what differs from the look at rest: a value that moves, the same in
  /// each state, does not make it another class.
  static void _states(VNode node, StringBuffer out) {
    node.states?.forEach(
      (s, css) => out.write('$s${_difference(node.css, css)}'),
    );
    for (final child in node.children) {
      _states(child, out);
    }
  }

  void _rule(int layer, String at, String selector, Css css) {
    if (css.isEmpty) return;
    // Pseudo elements are rules of their own.
    final groups = <String, StringBuffer>{};
    css.forEach((key, value) {
      final bar = key.indexOf('|');
      final pseudo = bar < 0 ? '' : key.substring(0, bar);
      (groups[pseudo] ??= StringBuffer()).write(
        '${key.substring(bar + 1)}:$value;',
      );
    });
    groups.forEach((pseudo, body) {
      final rule = '$selector$pseudo{$body}';
      final line =
          '@layer ${layers[layer]}{${at.isEmpty ? rule : '$at{$rule}'}}';
      if (rules.add(line)) added?.call(layers[layer], at, rule);
    });
  }
}
