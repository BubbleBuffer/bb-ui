import 'dart:js_interop';

extension type _Event(JSObject _) implements JSObject {
  external _Element get target;
  external String? get key;
  external bool? get shiftKey;
  external bool? get altKey;
  external bool? get isComposing;
  external String? get pointerType;
  external void preventDefault();
}

extension type _Element(JSObject _) implements JSObject {
  external String get value;
  external String get tagName;
  external String? get type;
  external bool get isContentEditable;
  external void blur();
  external double get scrollTop;
  external int get clientHeight;
  external _Children get children;
}

extension type _Children(JSObject _) implements JSObject {
  external int get length;
  external _Row item(int index);
}

extension type _Row(JSObject _) implements JSObject {
  external int get offsetTop;
  external int get offsetHeight;
}

/// The value of the field an event came from.
String? eventValue(Object? event) => (event as _Event).target.value;

/// Whether a key press submits its field: Enter alone, outside a composition.
/// It then does nothing else.
bool submits(Object? event) {
  final e = event as _Event;
  if (e.key != 'Enter' || (e.shiftKey ?? false) || (e.isComposing ?? false))
    return false;
  e.preventDefault();
  return true;
}

/// Leaves the focus where it is when a control is pressed.
void keepFocus(Object? event) => (event as _Event).preventDefault();

/// The key of a key press and whether Shift or Alt was held with it.
({String key, bool shift, bool alt})? keyPressed(Object? event) {
  final e = event as _Event;
  return e.key == null
      ? null
      : (key: e.key!, shift: e.shiftKey ?? false, alt: e.altKey ?? false);
}

/// A press gives a control the focus, but not away from a field being typed
/// into, whose keyboard stays open.
void keepTyping(Object? event) {
  final at = _focused;
  if (at != null &&
      (at.tagName == 'TEXTAREA' ||
          at.isContentEditable ||
          at.tagName == 'INPUT' &&
              !const [
                'button',
                'checkbox',
                'radio',
                'range',
                'submit',
              ].contains(at.type))) {
    keepFocus(event);
  }
}

@JS('document.activeElement')
external _Element? get _focused;

bool? _touched;
var _listening = false;

/// Whether the last input was a finger, null before any. As in Flutter, a key
/// or a mouse since turns the keyboard's marks on.
bool? byTouch() {
  if (!_listening) {
    _listening = true;
    _listen('keydown', ((JSObject _) => _touched = false).toJS, true.toJS);
    _listen(
      'pointerdown',
      ((JSObject e) => _touched = (e as _Event).pointerType == 'touch').toJS,
      true.toJS,
    );
  }
  return _touched;
}

/// Takes the focus from the element an event came from.
void leave(Object? event) => (event as _Event).target.blur();

/// The first and last child of a scrolling element that are in view. The
/// element must be positioned, so its children measure from it.
(int, int)? inView(Object? event) {
  final list = (event as _Event).target;
  final rows = list.children;
  if (rows.length == 0) return null;
  // The first row that ends below [y], or the last one.
  int at(double y) {
    var low = 0, high = rows.length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      final row = rows.item(middle);
      row.offsetTop + row.offsetHeight > y ? high = middle : low = middle + 1;
    }
    return low;
  }

  return (at(list.scrollTop), at(list.scrollTop + list.clientHeight - 1));
}

extension type _Part(JSObject _) implements JSObject {
  external _Bounds getBoundingClientRect();
  external void setAttribute(String name, String value);
  external void scrollIntoView(JSObject options);
  external void focus(JSObject options);
}

extension type _Bounds(JSObject _) implements JSObject {
  external double get top;
}

extension type _Root(JSObject _) implements JSObject {
  external double get scrollTop;
  external double get scrollHeight;
  external double get clientHeight;
}

@JS('document.getElementById')
external _Part? _byId(String id);

@JS('document.documentElement')
external _Root get _rootElement;

@JS('addEventListener')
external void _listen(String type, JSFunction listener, JSAny options);

@JS('removeEventListener')
external void _unlisten(String type, JSFunction listener, JSAny options);

@JS('requestAnimationFrame')
external void _frame(JSFunction run);

@JS('matchMedia')
external _Matches _media(String query);

extension type _Matches(JSObject _) implements JSObject {
  external bool get matches;
}

/// Tells [current] which of the parts [ids] is being read, as the page scrolls:
/// the last whose top has passed [line], or the last of all at the page's end.
/// What it returns stops it.
void Function() watchReading(
  List<String> ids,
  double line,
  void Function(int index) current,
) {
  var waiting = false, stopped = false;
  void measure() {
    waiting = false;
    if (stopped) return;
    var active = 0;
    for (var i = 0; i < ids.length; i++) {
      final part = _byId(ids[i]);
      if (part != null && part.getBoundingClientRect().top <= line) active = i;
    }
    final root = _rootElement;
    if (root.scrollTop >= root.scrollHeight - root.clientHeight - 1)
      active = ids.length - 1;
    current(active);
  }

  void look() {
    if (waiting) return;
    waiting = true;
    _frame(((JSAny _) => measure()).toJS);
  }

  final listener = ((JSAny _) => look()).toJS;
  final options = {'capture': true, 'passive': true}.jsify()!;
  _listen('scroll', listener, options);
  _listen('resize', listener, options);
  look();
  return () {
    stopped = true;
    _unlisten('scroll', listener, options);
    _unlisten('resize', listener, options);
  };
}

/// Scrolls to the part [id] of the page and gives it the focus.
void goToPart(String id) {
  final part = _byId(id);
  if (part == null) return;
  final still = _media('(prefers-reduced-motion:reduce)').matches;
  part.setAttribute('tabindex', '-1');
  part.scrollIntoView(
    {'behavior': still ? 'auto' : 'smooth'}.jsify()! as JSObject,
  );
  part.focus({'preventScroll': true}.jsify()! as JSObject);
}

void nextFrame(void Function(double milliseconds) run) =>
    _frame(((JSNumber time) => run(time.toDartDouble)).toJS);

/// Tells [run] whenever what the window shows changes without the page's doing.
void onViewChange(void Function() run) {
  final heard = ((JSAny _) => run()).toJS;
  final options = {'capture': true, 'passive': true}.jsify()!;
  for (final type in const ['scroll', 'resize', 'visibilitychange']) {
    _listen(type, heard, options);
  }
}

bool reducedMotion() => _media('(prefers-reduced-motion:reduce)').matches;

extension type _Voice(JSObject _) implements JSObject {
  external set textContent(String words);
  external set className(String name);
  external void setAttribute(String name, String value);
}

@JS('document.createElement')
external _Voice _create(String tag);

@JS('document.body.appendChild')
external void _append(JSObject element);

_Voice? _voice;

/// Has a screen reader say [message].
void announce(String message) {
  var voice = _voice;
  if (voice == null) {
    voice = _voice = _create('div')
      ..className = 'said'
      ..setAttribute('aria-live', 'polite');
    _append(voice);
  }
  voice.textContent = message;
}

@JS('document.querySelectorAll')
external _Found _all(String selectors);

extension type _Found(JSObject _) implements JSObject {
  external int get length;
  external _Scroller item(int index);
}

extension type _Scroller(JSObject _) implements JSObject {
  external double get scrollTop;
  external set scrollTop(double value);
  external int get clientHeight;
  external int get scrollHeight;
  external _Box getBoundingClientRect();
  external _Scroller get parentElement;
}

extension type _Box(JSObject _) implements JSObject {
  external double get top;
  external double get bottom;
}

/// The scroll views in the page that a controller marked [mark] has.
List<Object> scrollers(String mark) {
  final found = _all('[data-scroller="$mark"]');
  return [for (var i = 0; i < found.length; i++) found.item(i)];
}

/// How far it is scrolled, how high its room is and how far it goes.
(double, double, double) scrollAt(Object element) {
  final at = element as _Scroller;
  return (
    at.scrollTop,
    // Its room's height: at rest it reaches a little past it (`data-scroll`).
    at.parentElement.clientHeight.toDouble(),
    (at.scrollHeight - at.clientHeight).toDouble(),
  );
}

void scrollTo(Object element, double offset) =>
    (element as _Scroller).scrollTop = offset;

/// Scrolls as little as shows what is from [top] to [bottom] of the window.
void scrollIntoBox(Object element, double top, double bottom) {
  final at = element as _Scroller;
  final box = at.parentElement.getBoundingClientRect();
  if (top < box.top) {
    at.scrollTop += top - box.top;
  } else if (bottom > box.bottom) {
    at.scrollTop += bottom - box.bottom;
  }
}
