import 'dart:js_interop';
import 'dart:js_interop_unsafe';

extension type _Event(JSObject _) implements JSObject {
  external _Element get target;
  external String? get key;
  external bool? get shiftKey;
  external bool? get altKey;
  external bool? get isComposing;
  external int? get keyCode;
  external String? get pointerType;
  external void preventDefault();
}

extension type _Element(JSObject _) implements JSObject {
  external String get value;
  external String get tagName;
  external String? get type;
  external bool get isContentEditable;
  external void blur();
}

/// The value of the field an event came from.
String? eventValue(Object? event) => (event as _Event).target.value;

/// Whether a key press submits its field: Enter alone, outside a composition.
/// It then does nothing else.
bool submits(Object? event) {
  final e = event as _Event;
  if (e.key != 'Enter' ||
      (e.shiftKey ?? false) ||
      (e.isComposing ?? false) ||
      e.keyCode == 229)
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

extension type _Scroller(JSObject _) implements JSObject {
  external double get scrollTop;
  external set scrollTop(double value);
  external int get clientHeight;
  external int get scrollHeight;
  external double get scrollLeft;
  external set scrollLeft(double value);
  external int get clientWidth;
  external int get scrollWidth;
  external String? getAttribute(String name);

  /// A view that scrolls sideways; its offset goes along the width.
  bool get sideways => getAttribute('data-scroll') == 'x';
  double get offset => sideways ? scrollLeft : scrollTop;
  set offset(double value) => sideways ? scrollLeft = value : scrollTop = value;
  external _Box getBoundingClientRect();
  external _Scroller get parentElement;
  external bool hasAttribute(String name);
  external void scrollTo(JSObject options);
  external void scrollIntoView(JSObject options);
  external _Scroller? get firstElementChild;
  external _Scroller? get nextElementSibling;
  @JS('bbSet')
  external double? get made;
  @JS('bbSet')
  external set made(double? top);
}

extension type _Box(JSObject _) implements JSObject {
  external double get top;
  external double get bottom;
}

/// The scroll view in [element], which stands for it: a list that is its own
/// room is that, and in a room it is the box inside.
Object scrollerIn(Object element) {
  final at = element as _Scroller;
  return at.hasAttribute('data-room') ? at.firstElementChild! : at;
}

/// What of a scroll view changes the sizes it tells of: itself and what is in
/// it.
List<Object> sizedIn(Object element) {
  final found = <Object>[element];
  for (
    var child = (element as _Scroller).firstElementChild;
    child != null;
    child = child.nextElementSibling
  ) {
    found.add(child);
  }
  return found;
}

/// Scrolls [element] for the code, and notes where to: the `scroll` event that
/// follows is then known not to be the person's.
void setScroll(Object element, double top) {
  final at = element as _Scroller;
  at.offset = top;
  at.made = at.offset;
}

/// Where the code put [element] since this was last asked.
double? takeSet(Object element) {
  final at = element as _Scroller;
  final made = at.made;
  if (made != null) at.made = null;
  return made;
}

/// A scroll view's room, which it reaches a little past (`data-scroll`); a
/// list that is its own room is that.
_Scroller _room(_Scroller at) =>
    at.hasAttribute('data-scroll') ? at.parentElement : at;

/// How far it is scrolled, how high its room is and how far it goes.
(double, double, double) scrollAt(Object element) {
  final at = element as _Scroller;
  return (
    at.offset,
    (at.sideways ? _room(at).clientWidth : _room(at).clientHeight).toDouble(),
    (at.sideways
            ? at.scrollWidth - at.clientWidth
            : at.scrollHeight - at.clientHeight)
        .toDouble(),
  );
}

void scrollTo(Object element, double offset, {bool smooth = false}) {
  final at = element as _Scroller;
  if (!smooth || reducedMotion()) {
    setScroll(at, offset);
    return;
  }
  final way = at.sideways ? 'left' : 'top';
  at.scrollTo({way: offset, 'behavior': 'smooth'}.jsify()! as JSObject);
}

/// Has the browser bring [element] to [block] of what scrolls around it.
void intoView(Object element, String block, {required bool smooth}) =>
    (element as _Scroller).scrollIntoView(
      {
            'block': block,
            'inline': 'nearest',
            'behavior': smooth ? 'smooth' : 'auto',
          }.jsify()!
          as JSObject,
    );

/// Scrolls as little as shows what is from [top] to [bottom] of the window.
void scrollIntoBox(Object element, double top, double bottom) {
  final at = element as _Scroller;
  final box = _room(at).getBoundingClientRect();
  if (top < box.top) {
    setScroll(at, at.scrollTop + top - box.top);
  } else if (bottom > box.bottom) {
    setScroll(at, at.scrollTop + bottom - box.bottom);
  }
}

@JS('navigator.clipboard')
external _Clipboard? get _clipboard;

extension type _Clipboard(JSObject _) implements JSObject {
  external JSPromise writeText(String text);
  external JSPromise<JSString> readText();
}

@JS('navigator')
external JSObject get _navigator;

/// A page that is not served over HTTPS has no clipboard to write to.
Future<void> writeClipboard(String text) async {
  await _clipboard?.writeText(text).toDart;
}

Future<String?> readClipboard() async {
  try {
    return (await _clipboard?.readText().toDart)?.toDart;
  } catch (_) {
    return null;
  }
}

void vibrate(int milliseconds) {
  // Before a first touch of the page a browser only logs that it would not.
  if (_navigator.has('vibrate'))
    _navigator.callMethod('vibrate'.toJS, milliseconds.toJS);
}

/// Moves what [element] shows [by] pixels along, as a drag of it does.
void scrollSideways(Object element, double by) =>
    (element as _Scroller).scrollLeft -= by;

/// The element [event] is heard on, for a press of a mouse; null for a
/// finger, which the browser scrolls by itself.
Object? mousePressed(Object? event) {
  final press = event as _Press;
  return press.pointerType == 'mouse' ? press.currentTarget : null;
}

extension type _Press(JSObject _) implements JSObject {
  external String get pointerType;
  external JSObject get currentTarget;
}
