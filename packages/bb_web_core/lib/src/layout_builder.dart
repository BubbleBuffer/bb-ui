// A LayoutBuilder in the written page is tried at many widths. Where the
// outcome changes, the difference becomes a container query, so the browser
// lays out without Dart; where it changes is written into the page, so that
// the script need not try widths.
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'passes.dart';
import 'tight.dart';
import 'ui.dart';
import 'widgets.dart';

/// Whether widths are tried: only in the pass the styles are taken from.
bool layingOut = false;
bool _probing = false;

/// Whether a tree built now is one of the widths being tried.
bool get probingWidths => _probing;

/// Set for a page its script takes over as a whole.
bool wholePage = false;

/// The width of the written page's own tree: what a wide window gives a demo's
/// box. A drawing in it is made for this width, so a narrower box crops it and
/// only a wider one shows where it ends. Below the usual widths a card changes
/// its shape at, so that a phone mostly gets the elements it needs too.
const referenceWidth = 472.0;
const _narrowest = 80, _widest = 1600, _stride = 80;
const _queries = 40, _step = 40;

/// The width whose tree a page tried in steps says at [width]: its step's
/// start. A part of the width among its lengths says the same as that tree to
/// within a pixel.
double writtenFor(double width) =>
    (_narrowest +
            ((width - _narrowest).clamp(0, _widest - _narrowest) ~/ _step) *
                _step)
        .toDouble();

/// The box a LayoutBuilder is. Where its width matters, [container] makes it
/// one that takes the width it is offered; [limits] are where the outcome
/// changes.
VNode layoutNode(VNode child, {Css? container, List<int>? limits}) =>
    VNode(
        'div',
        css: container == null
            ? {'display': 'contents'}
            : {...container, 'width': '100%'},
        attrs: {
          if (container == null) 'data-through': '',
          if (limits != null) 'data-widths': limits.join(' '),
        },
        children: [child],
      )
      ..fixed = true
      ..fill = container != null;

/// What a LayoutBuilder is told: the width it is offered, and a height that a
/// box above holds it to.
BoxConstraints offered(double width, double? height) => BoxConstraints(
  maxWidth: width,
  minHeight: height ?? 0,
  maxHeight: height ?? double.infinity,
);

/// The same for a box whose width is measured when it is first asked for.
class Unmeasured extends BoxConstraints {
  Unmeasured(this.element, double? height)
    : super(minHeight: height ?? 0, maxHeight: height ?? double.infinity);
  final Element element;
  @override
  double get maxWidth => element.measure?.call() ?? element.width!;
}

final _length = RegExp(r'-?\d+(?:\.\d+)?px');

/// The widest a phone's box starts a straight line at: one that only starts
/// further out stays in steps.
const _phone = 320;

/// Writes a length that grows with the box's width in a straight line, to
/// within a pixel (as one worked out with `floor` does), as a part of that
/// width, in [base] and the [trees] it is that for; [widths] are what each was
/// built for. Where the line starts later, the narrower keep their steps.
/// Whether any was written so: the box then has to be what widths are of.
bool _lines(VNode base, List<int> widths, List<VNode> trees) {
  // What is in a box of its own measures that one.
  if (base.css.containsKey('container') ||
      base.css.containsKey('container-type'))
    return false;
  if (trees.any(
    (t) => t.tag != base.tag || t.children.length != base.children.length,
  ))
    return false;
  var wrote = false;
  for (final node in [base, ...trees]) {
    node.plain ??= {};
  }
  for (final key in base.fixed ? const <String>[] : [...base.css.keys]) {
    final values = [for (final t in trees) t.css[key]];
    if (values.any((v) => v == null) || values.every((v) => v == base.css[key]))
      continue;
    final form = values.last!.replaceAll(_length, '#');
    if (values.any((v) => v!.replaceAll(_length, '#') != form)) continue;
    final numbers = [
      for (final v in values)
        [
          for (final m in _length.allMatches(v!))
            double.parse(m[0]!.substring(0, m[0]!.length - 2)),
        ],
    ];
    var from = 0;
    final lines = <(double, double)>[];
    for (var i = 0; i < numbers.last.length; i++) {
      (double, double)? line;
      for (
        var start = 0;
        line == null && start < widths.length - 3 && widths[start] <= _phone;
        start++
      ) {
        final slope =
            (numbers.last[i] - numbers[start][i]) /
            (widths.last - widths[start]);
        var shift = 0.0;
        for (var at = start; at < widths.length; at++) {
          shift += numbers[at][i] - slope * widths[at];
        }
        shift /= widths.length - start;
        var holds = true;
        for (var at = start; at < widths.length; at++) {
          holds =
              holds && (numbers[at][i] - slope * widths[at] - shift).abs() <= 1;
        }
        if (holds) {
          line = (slope, shift);
          if (start > from) from = start;
        }
      }
      if (line == null) break;
      lines.add(line);
    }
    if (lines.length != numbers.last.length) continue;
    var i = 0;
    final written = values.last!.replaceAllMapped(_length, (m) {
      final (slope, shift) = lines[i++];
      // One that stays put is written as it is.
      if (slope.abs() < 1e-4) return px(shift.roundToDouble());
      // A calc adds no bare 0 to a length.
      final share = '${cssNum(slope * 100)}cqw';
      return px(shift) == '0' ? share : 'calc($share + ${px(shift)})';
    });
    wrote = true;
    for (final node in [base, ...trees.skip(from)]) {
      node
        ..plain![key] = node.css[key]!
        ..css[key] = written;
    }
  }
  for (var i = 0; i < base.children.length; i++) {
    wrote =
        _lines(base.children[i], widths, [
          for (final t in trees) t.children[i],
        ]) ||
        wrote;
  }
  return wrote;
}

VNode renderLayout(
  Element element,
  Widget Function(BuildContext, BoxConstraints) builder,
) {
  final height = boxAbove(element).height;
  VNode at(double width) {
    element.width = width;
    final node = element.child(
      Builder(builder: (context) => builder(context, offered(width, height))),
    );
    settle(node);
    return node;
  }

  VNode box(VNode child) {
    final name = element.query;
    return layoutNode(
      child,
      container: name == null ? null : {'container': '$name/inline-size'},
      limits: element.limits,
    );
  }

  final base = at(referenceWidth);
  if (!layingOut || _probing) return box(base);
  element
    ..query = null
    ..limits = null;

  _probing = true;
  final seen = <int, (String, VNode)>{};
  (String, VNode) look(int width) => seen[width] ??= () {
    final node = at(width.toDouble());
    final text = StringBuffer();
    signature(node, text);
    return (text.toString(), node);
  }();
  var changes = 0;
  void split(int low, int high) {
    if (changes > _queries || look(low).$1 == look(high).$1) return;
    if (high - low <= 1) {
      changes++;
      return;
    }
    final middle = (low + high) ~/ 2;
    split(low, middle);
    split(middle, high);
  }

  for (var w = _narrowest; w < _widest; w += _stride) {
    split(w, w + _stride);
  }
  // Too many to write each: the page is laid out in steps, each for the width
  // it starts at, so that nothing overflows, and the script measures.
  final smooth = changes > _queries;
  if (smooth) {
    seen.clear();
    for (var w = _narrowest; w <= _widest; w += _step) {
      look(w);
    }
  }
  _probing = false;
  var parts = false;
  if (smooth) {
    final at = seen.keys.toList()..sort();
    parts = _lines(base, at, [for (final w in at) seen[w]!.$2]);
    for (final w in at) {
      final text = StringBuffer();
      signature(seen[w]!.$2, text);
      seen[w] = (text.toString(), seen[w]!.$2);
    }
  }

  final own = StringBuffer();
  signature(base, own);
  final widths = seen.keys.toList()..sort();
  // The ranges of equal outcome: where each starts, and one tree of it.
  final ranges = <(int, String, VNode)>[];
  for (final w in widths) {
    final (text, node) = seen[w]!;
    if (ranges.isEmpty || ranges.last.$2 != text) ranges.add((w, text, node));
  }
  if (!parts && ranges.every((r) => r.$2 == own.toString())) return box(base);

  final name = element.query =
      'c${hash([for (final r in ranges) '${r.$1}${r.$2}'].join())}';
  element.limits = smooth ? const [] : [for (final r in ranges) r.$1];
  final inside = wholePage || element.owner != null;
  final queries = [
    for (var i = 0; i < ranges.length; i++)
      '@container $name ${[if (i > 0) '(min-width:${ranges[i].$1}px)', if (i + 1 < ranges.length) '(max-width:${ranges[i + 1].$1 - .02}px)'].join(' and ')}',
  ];
  for (var i = 0; i < ranges.length; i++) {
    final (_, text, node) = ranges[i];
    if (text != own.toString())
      merge(
        base,
        node,
        containerLayer,
        queries[i],
        partial: true,
        inside: inside,
      );
  }
  // Outside an island no script runs, and merging has refused such a tree.
  if (inside) _both(base, [for (final r in ranges) r.$3], queries);
  return box(base);
}

/// Where the [trees], one for each of the [queries], have other elements than
/// [base], writes those beside its own, and lets the queries show one. What is
/// not shown is neither read out nor reached by the keyboard.
void _both(VNode base, List<VNode> trees, List<String> queries) {
  // Each of base's elements that differs, and the others by their elements.
  final differ = Map<VNode, Map<String, (VNode, List<int>)>>.identity();
  void walk(VNode own, VNode other, int at) {
    if (own.tag == other.tag &&
        own.text == other.text &&
        own.children.length == other.children.length) {
      for (var i = 0; i < own.children.length; i++) {
        walk(own.children[i], other.children[i], at);
      }
      return;
    }
    final (first, ranges) = (differ[own] ??= {}).putIfAbsent(
      _elements(other),
      () => (other, []),
    );
    ranges.add(at);
    if (!identical(first, other))
      merge(
        first,
        other,
        containerLayer,
        queries[at],
        partial: true,
        inside: true,
      );
  }

  for (var i = 0; i < trees.length; i++) {
    walk(base, trees[i], i);
  }
  void hide(VNode node, Iterable<int> at) {
    for (final i in at) {
      (node.rules[(containerLayer, queries[i], '')] ??= {})['display'] = 'none';
    }
  }

  differ.forEach((own, others) {
    own.attrs['data-alt'] = '0';
    hide(own, [for (final (_, ranges) in others.values) ...ranges]);
    for (final (i, (other, ranges)) in others.values.indexed) {
      other.attrs['data-alt'] = '${i + 1}';
      hide(other, [
        for (var at = 0; at < queries.length; at++)
          if (!ranges.contains(at)) at,
      ]);
      (own.also ??= []).add(other);
    }
  });
}

/// The elements and words of a tree, without their styles.
String _elements(VNode node) =>
    '<${node.tag}${node.text ?? ''}${node.children.map(_elements).join()}>';
