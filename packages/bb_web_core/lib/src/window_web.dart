// What a windowed list reads from the page, and what it writes.
import 'dart:js_interop';

import 'animation.dart' show atOnce;
import 'events_web.dart' show setScroll;

extension type _Element(JSObject _) implements JSObject {
  external double get scrollTop;
  external set scrollTop(double top);
  external int get scrollHeight;
  external int get clientHeight;
  external int get clientTop;
  external int get offsetHeight;
  external _Rect getBoundingClientRect();
  external _Element? get firstElementChild;
  external _Element? get nextElementSibling;
  external bool hasAttribute(String name);
  external bool matches(String selectors);
  external _Element? querySelector(String selectors);
  external bool contains(JSAny? node);
  external _Style get style;
}

extension type _Style(JSObject _) implements JSObject {
  external String get height;
  external set height(String height);
}

extension type _Rect(JSObject _) implements JSObject {
  external double get top;
  external double get height;
}

extension type _Event(JSObject _) implements JSObject {
  external _Element get target;
}

extension type _Selection(JSObject _) implements JSObject {
  external bool get isCollapsed;
  external bool containsNode(JSObject node, bool partly);
}

@JS('getSelection')
external _Selection? _selection();

@JS('document.activeElement')
external _Element? get _focused;

@JS('parseFloat')
external double _number(String value);

@JS('requestAnimationFrame')
external void _frame(JSFunction run);

@JS('ResizeObserver')
extension type _Resizes._(JSObject _) implements JSObject {
  external _Resizes(JSFunction changed);
  external void observe(JSObject element);
  external void unobserve(JSObject element);
  external void disconnect();
}

/// How far the list is scrolled, how high it is, how far its content goes and
/// where it stands in the window.
typedef View = ({double top, double height, double content, double screen});

/// The rows, where each is in the scrolled content, and the empty boxes.
class Parts {
  Parts(this.rows, this.gaps, this.elements);
  final List<({double top, double height})> rows;
  final List<Object> gaps;

  /// The rows' elements.
  final List<Object> elements;

  /// Whether row [index] holds the focus or a part of the selection.
  bool held(int index) {
    final row = elements[index] as _Element;
    if (_focused case final focused? when row.contains(focused)) return true;
    final selection = _selection();
    return selection != null &&
        !selection.isCollapsed &&
        selection.containsNode(row, true);
  }
}

Object? scrollerOf(Object? event) => (event as _Event).target;

void afterFrame(void Function() run) => _frame(((JSAny _) => run()).toJS);

/// Null while it is not shown.
View? viewOf(Object scroller) {
  final at = scroller as _Element;
  final height = at.clientHeight;
  if (height == 0) return null;
  return (
    top: at.scrollTop,
    height: height.toDouble(),
    content: at.scrollHeight.toDouble(),
    screen: at.getBoundingClientRect().top,
  );
}

Parts? partsOf(Object scroller, String mark) {
  final at = scroller as _Element;
  final inside = '[data-rows="$mark"]';
  final box = at.matches(inside) ? at : at.querySelector(inside);
  if (box == null || at.offsetHeight == 0) return null;
  final frame = at.getBoundingClientRect();
  // A box shown scaled, as while a dialog opens, measures as it is laid out.
  final scale = frame.height / at.offsetHeight;
  if (scale == 0) return null;
  final from = at.scrollTop - at.clientTop;
  final rows = <({double top, double height})>[];
  final gaps = <Object>[], elements = <Object>[];
  for (
    var child = box.firstElementChild;
    child != null;
    child = child.nextElementSibling
  ) {
    if (child.hasAttribute('data-space')) {
      gaps.add(child);
      continue;
    }
    final rect = child.getBoundingClientRect();
    rows.add((
      top: (rect.top - frame.top) / scale + from,
      height: rect.height / scale,
    ));
    elements.add(child);
  }
  return Parts(rows, gaps, elements);
}

double heightSet(Object gap) {
  final height = _number((gap as _Element).style.height);
  return height.isNaN ? 0 : height;
}

void setHeight(Object gap, double height) {
  final style = (gap as _Element).style;
  final value = '${height < 0 ? 0 : height}px';
  if (style.height != value) style.height = value;
}

void setTop(Object scroller, double top) => setScroll(scroller, top);

/// Tells of rows and lists that change their size by themselves.
class SizeWatch {
  _Resizes? _resizes;
  var _watched = <Object>[];
  void Function()? _changed;

  void watch(List<Object> elements, void Function() changed) {
    _changed = changed;
    final resizes = _resizes ??= _Resizes(
      ((JSAny _, JSAny _) => atOnce(() => _changed?.call())).toJS,
    );
    for (final element in _watched) {
      if (!elements.contains(element)) resizes.unobserve(element as JSObject);
    }
    for (final element in elements) {
      if (!_watched.contains(element)) resizes.observe(element as JSObject);
    }
    _watched = elements;
  }

  void stop() {
    _resizes?.disconnect();
    _watched = [];
    _changed = null;
  }
}
