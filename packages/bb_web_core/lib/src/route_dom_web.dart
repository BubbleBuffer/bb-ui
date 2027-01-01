// What routes ask of the browser: dialogs and popovers, the focus, the Back
// button and animations it plays itself.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

extension type _Element(JSObject _) implements JSObject {
  external bool get open;
  external bool get isConnected;
  external _Element? get parentElement;
  external _Element? get firstElementChild;
  external int get offsetWidth;
  external int get offsetHeight;
  external double scrollTop;
  external double scrollLeft;
  external double get clientWidth;
  external double get clientHeight;
  external JSString? getAttribute(String name);
  external void setAttribute(String name, String value);
  external bool matches(String selectors);
  external bool contains(_Element other);
  external _Element? closest(String selectors);
  external _Element? querySelector(String selectors);
  external _Elements querySelectorAll(String selectors);
  external _Elements get childNodes;
  external int get nodeType;
  external String? get nodeValue;
  external void appendChild(_Element child);
  external void showModal();
  external void showPopover();
  external void close();
  external void hidePopover();
  external void focus(JSObject options);
  external void blur();
  external JSObject animate(JSArray<JSObject> frames, JSObject options);
}

extension type _Elements(JSObject _) implements JSObject {
  external int get length;
  external _Element item(int index);
}

extension type _Event(JSObject _) implements JSObject {
  external _Element get target;
  external String? get key;
  external bool? get shiftKey;
  external double? get offsetX;
  external double? get offsetY;
  external bool get defaultPrevented;
  external void preventDefault();
}

@JS('document.activeElement')
external _Element? get _focused;

@JS('document.body')
external _Element get _body;

@JS('document.querySelector')
external _Element? _find(String selectors);

@JS('getComputedStyle')
external _Style _style(_Element element);

extension type _Style(JSObject _) implements JSObject {
  external String get backgroundColor;
  external String get backgroundImage;
  external String get boxShadow;
  external String get borderTopWidth;
  external String get borderLeftWidth;
  external String get visibility;
}

const _takes =
    'button:not(:disabled),a[href],input:not(:disabled),'
    'textarea:not(:disabled),select:not(:disabled),[tabindex]';

/// What a press on lands inside a route rather than beside it, whatever it
/// looks like.
const _solid =
    'button,a[href],input,textarea,select,label,svg,canvas,img,video,'
    '[contenteditable],[role]:not([role=presentation],[role=dialog])';

JSObject _object(Map<String, String> entries) {
  final object = JSObject();
  entries.forEach((key, value) => object.setProperty(key.toJS, value.toJS));
  return object;
}

/// Focuses without moving what scrolls under it.
void _focus(_Element element) =>
    element.focus(JSObject()..setProperty('preventScroll'.toJS, true.toJS));

void openModal(Object element) {
  final host = element as _Element;
  if (!host.isConnected || host.open) return;
  host.showModal();
  // The browser gives the focus to the first control. Flutter gives it to
  // none, unless one asks.
  if (host.querySelector('[autofocus]') == null) _focus(host);
  if (host.querySelector('[data-names]')?.getAttribute('aria-label')
      case final name?) {
    host.setAttribute('aria-label', name.toDart);
  }
}

void openPopover(Object element) {
  final host = element as _Element;
  if (!host.isConnected || host.matches(':popover-open')) return;
  host.showPopover();
  if (host.getAttribute('data-keep') != null) return;
  _focus(host.querySelector('[autofocus]') ?? host);
}

void closeHost(Object element) {
  final host = element as _Element;
  if (!host.isConnected) return;
  if (host.matches('dialog')) {
    host.close();
  } else if (host.matches(':popover-open')) {
    host.hidePopover();
  }
}

/// Ends the modality of the dialog of a route on its way out, which keeps the
/// rest of the page out of reach for as long as it is there. It stays above all,
/// as a popover.
void release(Object element) {
  final host = element as _Element;
  if (!host.isConnected || !host.matches(':modal')) return;
  // Hidden for a moment, what scrolls in it would start again from the top.
  final all = host.querySelectorAll('*');
  final scrolled = [
    for (var i = 0; i < all.length; i++)
      if (all.item(i) case final one
          when one.scrollTop != 0 || one.scrollLeft != 0)
        (one, one.scrollTop, one.scrollLeft),
  ];
  host.close();
  host.setAttribute('popover', 'manual');
  host.showPopover();
  for (final (one, top, left) in scrolled) {
    one.scrollTop = top;
    one.scrollLeft = left;
  }
  // The focus leaves with the pop, as in Flutter, not once the route is gone.
  if (_focused case final at? when host.contains(at)) at.blur();
}

Object? focusedElement() {
  final at = _focused;
  return at == null || at == _body ? null : at;
}

/// Whether the focus is lost, or in [element]: then it may be given away.
bool focusFree(Object element) {
  final at = _focused;
  return at == null ||
      at == _body ||
      !at.isConnected ||
      (element as _Element).contains(at);
}

bool usable(Object element) {
  final at = element as _Element;
  return at.isConnected &&
      at.closest('[inert]') == null &&
      _style(at).visibility != 'hidden';
}

void focusOn(Object element) => _focus(element as _Element);

/// Gives the focus to the stop in [app] after [from], or before it. From a box
/// around a control (`data-around`), the next one is that control.
void moveFocus(Object from, Object app, {required bool forward}) {
  final at = from as _Element;
  final found = (app as _Element).querySelectorAll(_takes);
  final stops = [
    for (var i = 0; i < found.length; i++)
      if (found.item(i) case final one
          when one.getAttribute('tabindex')?.toDart != '-1' && usable(one))
        one,
  ];
  if (stops.isEmpty) return;
  final around = at.getAttribute('data-around') != null;
  var i = stops.indexWhere((one) => at.contains(one));
  if (i < 0) return;
  if (!(around && forward)) i = (i + (forward ? 1 : -1)) % stops.length;
  _focus(stops[i]);
}

/// Gives the element of [mark] the focus, unless its scope has one.
void autofocusMark(String mark) {
  final under = _find('[data-focus~="$mark"]');
  if (under == null || !under.matches(_takes)) return;
  final at = _focused;
  if (at == null ||
      at == _body ||
      at.matches('[data-route],[data-scope]') && at.contains(under))
    _focus(under);
}

/// Keeps Tab going round within [host], as it does within a route.
void trapTab(Object? event, Object host) {
  final e = event as _Event;
  if (e.key != 'Tab') return;
  final found = (host as _Element).querySelectorAll(_takes);
  final stops = [
    for (var i = 0; i < found.length; i++)
      if (found.item(i) case final one
          when one.getAttribute('tabindex')?.toDart != '-1' &&
              usable(one) &&
              (one.offsetWidth > 0 || one.offsetHeight > 0))
        one,
  ];
  final back = e.shiftKey ?? false;
  final at = _focused;
  if (stops.isEmpty) {
    e.preventDefault();
  } else if (back && (at == stops.first || at == host)) {
    e.preventDefault();
    _focus(stops.last);
  } else if (!back && at == stops.last) {
    e.preventDefault();
    _focus(stops.first);
  }
}

/// Whether [event] happened in [host] itself, not in a route or a floating
/// layer that stands in it.
bool own(Object host, Object? event) =>
    (event as _Event).target.closest('[data-route]') == host;

/// Whether a press fell beside what the route of [host] shows: on nothing
/// that is drawn or that takes a press.
bool outside(Object? event, Object host) {
  final e = event as _Event;
  var at = e.target;
  final inside = (host as _Element).querySelector(':scope>[data-content]')!;
  if (!inside.contains(at)) return true;
  // On a scrollbar.
  if (at.clientWidth > 0 &&
      ((e.offsetX ?? 0) > at.clientWidth || (e.offsetY ?? 0) > at.clientHeight))
    return false;
  while (at != inside) {
    if (at.matches(_solid)) return false;
    final style = _style(at);
    if (style.backgroundColor != 'rgba(0, 0, 0, 0)' ||
        style.backgroundImage != 'none' ||
        style.boxShadow != 'none' ||
        style.borderTopWidth != '0px' ||
        style.borderLeftWidth != '0px')
      return false;
    final nodes = at.childNodes;
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes.item(i);
      if (node.nodeType == 3 && (node.nodeValue?.trim().isNotEmpty ?? false))
        return false;
    }
    at = at.parentElement!;
  }
  return true;
}

/// Whether [element] holds where [event] happened.
bool under(Object element, Object? event) =>
    (element as _Element).contains((event as _Event).target);

bool cancelled(Object? event) => (event as _Event).defaultPrevented;
void cancel(Object? event) => (event as _Event).preventDefault();

(double, double) childSize(Object element) {
  final child = (element as _Element).firstElementChild;
  return child == null
      ? (0, 0)
      : (child.offsetWidth.toDouble(), child.offsetHeight.toDouble());
}

Object? firstChild(Object element) => (element as _Element).firstElementChild;

void moveInto(Object element, Object parent) =>
    (parent as _Element).appendChild(element as _Element);

Object? parentOf(Object element) => (element as _Element).parentElement;

/// Has the browser play [frames] over [length] seconds, from [at] of them on.
Object? play(
  Object element,
  List<Map<String, String>> frames,
  double length,
  double at, {
  bool forever = false,
}) {
  final playing = (element as _Element).animate(
    [for (final frame in frames) _object(frame)].toJS,
    JSObject()
      ..setProperty('duration'.toJS, (length * 1000).toJS)
      // Until the script writes the end itself.
      ..setProperty('fill'.toJS, 'both'.toJS)
      ..setProperty('iterations'.toJS, (forever ? double.infinity : 1).toJS),
  );
  playing.setProperty('currentTime'.toJS, (at * 1000).toJS);
  return playing;
}

void stopPlaying(Object playing) =>
    (playing as JSObject).callMethod('cancel'.toJS);

@JS('history.state')
external JSObject? get _state;

@JS('history.pushState')
external void _pushState(JSObject state, String unused);

@JS('history.go')
external void historyGo(int by);

@JS('addEventListener')
external void _onWindow(String type, JSFunction listener);

/// How many routes deep the entry of the history is that the page shows.
int historyDepth() =>
    _state?.getProperty<JSNumber?>('bbRoute'.toJS)?.toDartInt ?? 0;

void historyPush(int depth) =>
    _pushState(JSObject()..setProperty('bbRoute'.toJS, depth.toJS), '');

void onHistory(void Function(int depth) heard) =>
    _onWindow('popstate', ((JSObject _) => heard(historyDepth())).toJS);
