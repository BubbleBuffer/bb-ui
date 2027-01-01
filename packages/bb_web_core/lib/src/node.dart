// The HTML a pass yields, with each node's style still as declarations.
import 'framework.dart';
import 'pointer.dart';
import 'widgets.dart' show KeyedSubtree, Semantics;

typedef Css = Map<String, String>;
typedef Handler = void Function(Object? event);

/// What fills a node's element by itself, such as a canvas: the script leaves
/// what is in the element alone and hands it over.
abstract class Shows {
  void show(Object element);
}

bool sameCss(Css? a, Css? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null || a.length != b.length) return false;
  for (final MapEntry(:key, :value) in a.entries) {
    if (b[key] != value) return false;
  }
  return true;
}

/// Whether the two are heard for the same events.
bool sameTypes(Map<String, Handler>? a, Map<String, Handler>? b) {
  if (a == null || b == null) return a == null && b == null;
  if (a.length != b.length) return false;
  for (final type in b.keys) {
    if (!a.containsKey(type)) return false;
  }
  return true;
}

class VNode {
  VNode(
    this.tag, {
    Css? css,
    Map<String, String>? attrs,
    this.on,
    List<VNode>? children,
    this.text,
  }) : css = css ?? {},
       attrs = attrs ?? {},
       children = children ?? [];

  String tag;

  /// Declarations at rest. `::before|content` styles a pseudo element.
  Css css;

  /// The whole declarations of each state, by selector, e.g. `:hover`.
  Map<String, Css>? states;

  /// Extra rules: (layer, at-rule, state) to declarations.
  final rules = <(int, String, String), Css>{};

  final Map<String, String> attrs;
  Map<String, Handler>? on;
  final List<VNode> children;
  String? text;

  /// What a field shows: written over what it holds only when they differ.
  String? value;

  /// CSS rules the page is to hold once, as [PageRules] asks.
  List<String>? pageRules;

  /// The child of a list this is, to be found again wherever it moves to.
  Object? key;

  /// The element still to build what goes here; the page's own stands.
  Element? later;

  /// A control built only at rest: the element to build its states from.
  Element? stateless;

  /// The element of the page that shows this node, set by the browser.
  Object? shown;

  /// The node this is a decorated copy of.
  VNode? origin;

  /// Its element went to another place; and for what is built there, the node
  /// it showed before. Both only for the frame in which it moved.
  bool carried = false;
  VNode? moved;

  /// The class that the states of the nodes below are chosen by.
  String? scope;
  String? name;

  /// Takes the width it is offered, as far as its parent lets it.
  bool fill = false;

  /// Takes its width from a child that fills.
  bool passes = true;

  /// Its children do not stretch across it.
  bool loose = false;

  /// Styles taken on when the box holds something that takes the offered width.
  Css? filled;

  /// The element of a control: its states are chosen on it.
  bool control = false;

  /// Takes all the height it is offered, as a painting with no child does.
  bool tall = false;

  /// Asked once the subtree is settled, and then kept until something below
  /// it is replaced.
  bool get talls => _talls ??=
      // What is placed takes no room of its parent, so none is asked for it.
      css['position'] != 'absolute' &&
      (tall ||
          _placedOnly ||
          !css.containsKey('height') &&
              !css.containsKey('aspect-ratio') &&
              children.any((c) => c.talls));
  bool get fills =>
      _fills ??= fill || _placedOnly || passes && children.any((c) => c.fills);

  /// A stack of nothing but placed children is as large as it may be, whatever
  /// widgets stand between it and their places.
  bool get _placedOnly =>
      attrs.containsKey('data-stack') &&
      children.isNotEmpty &&
      children.every((c) => c.css['position'] == 'absolute');

  /// The most a box that fills can be, in pixels, where a bound inside it says
  /// so: the bound and the padding around it. Null where nothing bounds it.
  num? get widest {
    final own = css['max-width'];
    if (own != null) return _pixels(own);
    if (fill || !passes || css['flex-direction'] == 'row') return null;
    VNode? only;
    for (final child in children) {
      // What is placed takes no room.
      if (child.css['position'] == 'absolute') continue;
      if (only != null) return null;
      only = child;
    }
    final inner = only?.widest;
    if (inner == null) return null;
    // `padding` as CSS has it: all; or upright and across; or top, across,
    // bottom; or top, right, bottom, left.
    final sides = css['padding']?.split(' ');
    if (sides == null) return inner;
    final right = _pixels(sides[sides.length > 1 ? 1 : 0]);
    final left = sides.length > 3 ? _pixels(sides[3]) : right;
    return right == null || left == null ? null : inner + left + right;
  }

  static num? _pixels(String length) => length == '0'
      ? 0
      : length.endsWith('px')
      ? num.tryParse(length.substring(0, length.length - 2))
      : null;
  bool? _talls, _fills;
  void forget() => _talls = _fills = null;

  /// What the written page holds after this one, each shown at the widths
  /// that have other elements here.
  List<VNode>? also;

  /// The island whose root this is, in the written page.
  Object? island;

  /// A script the written page runs for this node, once however many have it.
  String? script;

  /// Left alone when two passes are compared.
  bool fixed = false;

  /// What the browser fills the element with, and what the written page holds
  /// in it, on a light and on a dark device where the two differ.
  Shows? own;
  String? markup, darkMarkup;

  /// Set where the written page tried this box at many widths: what [css] said
  /// there before a length was written as a part of the width.
  Css? plain;

  /// The widget it came from, for errors.
  Type? from;

  /// Whether the next build may yield this node again: nothing was written on
  /// it after it was made that a new one would not have.
  bool get stays =>
      states == null &&
      rules.isEmpty &&
      value == null &&
      later == null &&
      !(control && stateless == null);

  /// A node of its own to decorate, sharing what is below.
  VNode copy([List<VNode>? under]) =>
      VNode(
          tag,
          css: {...css},
          attrs: {...attrs},
          on: on == null ? null : {...on!},
          children: under ?? children,
          text: text,
        )
        ..origin = this
        ..states = states
        ..value = value
        ..key = key
        ..control = control
        ..fill = fill
        ..passes = passes
        ..loose = loose
        ..filled = filled
        ..tall = tall
        ..from = from
        ..island = island
        ..script = script
        ..stateless = stateless
        ..pageRules = pageRules
        ..own = own
        ..markup = markup
        ..darkMarkup = darkMarkup
        ..later = later;
}

/// CSS rules the page holds once, however many ask for them, and keeps. A
/// style element for each would make every change of any rule style the whole
/// page again and load its fonts anew. Each of [rules] is one whole rule.
class PageRules extends NodeWidget {
  const PageRules(this.rules, {super.key});
  final List<String> rules;

  @override
  VNode render(Element element) => VNode('template')..pageRules = rules;
}

/// An element with its style, attributes and events.
class Dom extends NodeWidget {
  const Dom({
    super.key,
    this.tag = 'div',
    this.css = const {},
    this.attrs = const {},
    this.on,
    this.children = const [],
    this.text,
    this.value,
    this.fill = false,
    this.passes = true,
    this.loose = false,
    this.filled,
    this.tall = false,
    this.script,
  });

  final String tag;
  final Css css;
  final Map<String, String> attrs;
  final Map<String, Handler>? on;
  final List<Widget> children;
  final String? text, value;
  final bool fill, passes, loose;
  final Css? filled;
  final bool tall;
  final String? script;

  @override
  VNode render(Element element) {
    final last = retained && forced == 0 ? element.node : null;
    var same = last != null && last.children.length == children.length;
    final below = <VNode>[];
    var live = 0;
    for (var i = 0; i < children.length; i++) {
      var c = children[i];
      // A live region stays the one element it was, whatever comes to stand
      // before it, as in Flutter: what a new one says is often not read out.
      if (c.key == null && c is Semantics && (c.liveRegion ?? false))
        c = KeyedSubtree(key: ValueKey(('live', live++)), child: c);
      // All but the first of several may wait for the next slice.
      final node = (i == 0 ? element.child(c, i) : element.due(c, i))
        ..key = c.key;
      if (same && !identical(node, last!.children[i])) same = false;
      below.add(node);
    }
    // The page's node stays where it would be made the same again.
    if (last != null &&
        same &&
        last.stays &&
        last.tag == tag &&
        last.text == text &&
        value == null &&
        last.fill == fill &&
        last.passes == passes &&
        last.loose == loose &&
        last.tall == tall &&
        last.script == script &&
        sameCss(last.css, css) &&
        sameCss(last.filled, filled) &&
        sameCss(last.attrs, attrs) &&
        sameTypes(last.on, on)) {
      if (on != null) last.on = {...on!};
      return last;
    }
    return VNode(
        tag,
        css: {...css},
        attrs: {...attrs},
        on: on == null ? null : {...on!},
        text: text,
        children: below,
      )
      ..value = value
      ..fill = fill
      ..passes = passes
      ..loose = loose
      ..filled = filled
      ..tall = tall
      ..script = script
      ..from = element.parent?.widget.runtimeType;
  }
}

/// Puts attributes, events and a tag on the element [child] yields, without
/// one of its own.
class Merge extends NodeWidget {
  const Merge({
    super.key,
    this.tag,
    this.attrs = const {},
    this.on,
    this.css = const {},
    required this.child,
  });
  final String? tag;
  final Map<String, String> attrs;
  final Map<String, Handler>? on;
  final Css css;
  final Widget child;

  @override
  VNode render(Element element) {
    final node = element.child(child);
    if (!retained) return decorate(node);
    final last = element.node;
    if (forced == 0 &&
        last != null &&
        identical(last.origin, node) &&
        _still(last, node)) {
      if (node.on != null || on != null)
        last.on = _heard(node.on == null ? null : {...node.on!});
      return last;
    }
    // A retained node below may be reused by itself, so it is not changed.
    return decorate(node.copy());
  }

  /// What this writes over [node]'s attributes and style.
  (Map<String, String>, Css) over(VNode node) => (attrs, css);

  /// Whether [last], made from [node] before, is what decorating it now gives.
  bool _still(VNode last, VNode node) {
    final (attrs, css) = over(node);
    return last.stays &&
        (css.isEmpty || node.states == null) &&
        identical(last.states, node.states) &&
        last.stateless == node.stateless &&
        last.control == node.control &&
        last.tag == (tag != null && node.tag == 'div' ? tag : node.tag) &&
        last.text == node.text &&
        _written(last.attrs, node.attrs, attrs) &&
        _written(last.css, node.css, css) &&
        sameTypes(last.on, on == null ? node.on : {...?node.on, ...on!});
  }

  /// Whether [last] is [under] with [over] written over it.
  static bool _written(
    Map<String, String> last,
    Map<String, String> under,
    Map<String, String> over,
  ) {
    var length = under.length;
    for (final MapEntry(:key, :value) in over.entries) {
      if (last[key] != value) return false;
      if (!under.containsKey(key)) length++;
    }
    if (last.length != length) return false;
    for (final MapEntry(:key, :value) in under.entries) {
      if (!over.containsKey(key) && last[key] != value) return false;
    }
    return true;
  }

  /// The events heard by both [heard] and this.
  Map<String, Handler>? _heard(Map<String, Handler>? heard) {
    if (on == null) return heard;
    heard ??= {};
    for (final MapEntry(key: type, value: more) in on!.entries) {
      final first = heard[type];
      heard[type] = first == null
          ? more
          : (event) {
              first(event);
              if (!type.startsWith('key') || !keyStopped(event)) more(event);
            };
    }
    return heard;
  }

  VNode decorate(VNode node) {
    final (attrs, css) = over(node);
    if (tag != null && node.tag == 'div') node.tag = tag!;
    node.attrs.addAll(attrs);
    node.css.addAll(css);
    // Its states have them too, or each would take them back.
    if (css.isNotEmpty) {
      if (node.states case final states?) {
        node.states = {
          for (final MapEntry(:key, :value) in states.entries)
            key: {...value, ...css},
        };
      }
    }
    if (on != null) node.on = _heard(node.on);
    return node;
  }
}

/// Gives [value] to the widgets below, as an inherited widget would.
class Provide extends NodeWidget {
  const Provide({super.key, required this.value, required this.child});
  final InheritedWidget value;
  final Widget child;

  @override
  VNode render(Element element) {
    element.provide(value);
    return element.child(child);
  }
}
