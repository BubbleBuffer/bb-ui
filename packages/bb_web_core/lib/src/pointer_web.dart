// A press is taken where it lands and then followed on the window, so that a
// pointer that leaves the widget, or a part of it that is rebuilt, still tells.
// Moves are told once a frame.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'gestures.dart';
import 'ui.dart';
import 'widgets.dart' show Axis;

extension type _Event(JSObject _) implements JSObject {
  external int get button;
  external int get buttons;
  external int get detail;
  external int get pointerId;
  external String? get pointerType;
  external double get clientX;
  external double get clientY;
  external double get timeStamp;
  external String get key;
  external String get type;
  external bool get repeat;
  external _Element? get currentTarget;
  external _Element? get relatedTarget;
  external void preventDefault();
  external void stopPropagation();
  external bool? get shiftKey;
  external bool? get isComposing;
}

extension type _Element(JSObject _) implements JSObject {
  external int get offsetWidth;
  external int get offsetHeight;
  external bool get isConnected;
  external _Element? get firstElementChild;
  external _Rect getBoundingClientRect();
  external bool contains(JSObject? other);
  external String? getAttribute(String name);
  external _Read? bbRead;
  external _Element? bbShows;
  external bool? bbSeen;
}

/// What was last read of an element's box, and when.
extension type _Read._(JSObject _) implements JSObject {
  external factory _Read({
    int writes,
    double time,
    _Element at,
    _Rect rect,
    int width,
    int height,
  });
  external int get writes;
  external double get time;
  external _Element get at;
  external _Rect get rect;
  external int get width;
  external int get height;
}

@JS('IntersectionObserver')
extension type _Sight._(JSObject _) implements JSObject {
  external _Sight(JSFunction changed);
  external void observe(JSObject element);
}

extension type _Seen(JSObject _) implements JSObject {
  external bool get isIntersecting;
  external _Element get target;
}

extension type _Rect(JSObject _) implements JSObject {
  external double get left;
  external double get top;
  external double get width;
  external double get height;
}

@JS('addEventListener')
external void _on(String type, JSFunction listener, [bool capture]);
@JS('removeEventListener')
external void _off(String type, JSFunction listener, [bool capture]);
@JS('requestAnimationFrame')
external void _frame(JSFunction run);
@JS('document.timeline.currentTime')
external double get _time;
@JS('innerWidth')
external double get _windowWidth;
@JS('innerHeight')
external double get _windowHeight;
@JS('setTimeout')
external void _later(JSFunction run, int milliseconds);

/// A box is read once a frame, which the page's clock tells apart, and again
/// once the page is written, scrolled or sized.
var _writes = 0;

/// Says the boxes may have changed.
void readAgain() => _writes++;

var _watching = false;

/// The box of [element], read from the page once a frame however often asked.
_Read _read(_Element element) {
  final last = element.bbRead;
  final time = _time;
  if (last != null &&
      last.writes == _writes &&
      last.time == time &&
      last.at.isConnected)
    return last;
  if (!_watching) {
    _watching = true;
    final moved = ((JSAny _) => readAgain()).toJS;
    _on('scroll', moved, true);
    _on('resize', moved, true);
  }
  // One with no box of its own is as large as what it holds.
  var at = element;
  var rect = at.getBoundingClientRect();
  while (rect.width == 0 && at.firstElementChild != null) {
    at = at.firstElementChild!;
    rect = at.getBoundingClientRect();
  }
  return element.bbRead = _Read(
    writes: _writes,
    time: time,
    at: at,
    rect: rect,
    width: at.offsetWidth,
    height: at.offsetHeight,
  );
}

/// The two numbers an element says in the attribute [name].
(double, double)? _said(_Element element, String name) {
  if (element.getAttribute(name)?.split(' ') case [final x, final y])
    return (double.parse(x), double.parse(y));
  return null;
}

/// The element's box in the window and the scale it is shown at.
(double, double, double) _box(_Element? element) {
  // The window itself has none.
  if (element == null || !(element as JSObject).has('getBoundingClientRect'))
    return (0, 0, 1);
  final read = _read(element);
  final at = read.at, rect = read.rect, own = read.width;
  final scale = own == 0 || rect.width == 0 ? 1.0 : rect.width / own;
  // A drawing scaled into the box is measured in its own units.
  if (_said(at, 'data-fit') case (final wide, final high)) {
    final fit = math.min(rect.width / wide, rect.height / high);
    return (
      rect.left + (rect.width - wide * fit) / 2,
      rect.top + (rect.height - high * fit) / 2,
      fit,
    );
  }
  // Moving what a box shows does not move the box.
  final (x, y) = _said(at, 'data-shift') ?? (0, 0);
  return (rect.left - x * scale, rect.top - y * scale, scale);
}

Size boxSize(Object element) {
  final read = _read(_Element(element as JSObject));
  if (_said(read.at, 'data-fit') case (final wide, final high))
    return Size(wide, high);
  return Size(read.width.toDouble(), read.height.toDouble());
}

double boxScale(Object element) => _box(_Element(element as JSObject)).$3;

@JS('devicePixelRatio')
external double get pixelRatio;

/// Tells [handler] of every key until what is returned is called.
void Function() everyKey(void Function(Object event) handler) {
  final heard = ((_Event e) => handler(e as JSObject)).toJS;
  _on('keydown', heard, true);
  _on('keyup', heard, true);
  return () {
    _off('keydown', heard, true);
    _off('keyup', heard, true);
  };
}

/// Tells [run] each time the page is hidden or shown again.
void Function() onHidden(void Function(bool hidden) run) {
  final heard = ((JSAny _) => run(_hidden)).toJS;
  _on('visibilitychange', heard, true);
  return () => _off('visibilitychange', heard, true);
}

@JS('document.hidden')
external bool get _hidden;

/// Whether the focus this event brought is one to show, as after a key.
bool focusVisible(Object? event) =>
    _Target(event! as JSObject).target.matches(':focus-visible');

extension type _Target(JSObject _) implements JSObject {
  external _Matching get target;
}

extension type _Matching(JSObject _) implements JSObject {
  external bool matches(String selector);
}

Offset boxLocal(Object element, Offset point) {
  final (left, top, scale) = _box(_Element(element as JSObject));
  return Offset((point.dx - left) / scale, (point.dy - top) / scale);
}

Offset boxGlobal(Object element, Offset point) {
  final (left, top, scale) = _box(_Element(element as JSObject));
  return Offset(left + point.dx * scale, top + point.dy * scale);
}

@JS('document.querySelectorAll')
external _Found _all(String selector);

extension type _Found(JSObject _) implements JSObject {
  external int get length;
  external _Element item(int i);
}

/// The boxes, on the screen, of what Semantics named [identifier].
List<Rect> rectsNamed(String identifier) {
  final found = _all('[data-id="$identifier"]');
  return [
    for (var i = 0; i < found.length; i++)
      if (found.item(i).getBoundingClientRect() case final at)
        Rect.fromLTWH(at.left, at.top, at.width, at.height),
  ];
}

void Function()? _came;

/// Tells [run] when an element asked about with [boxSeen] comes into the window.
void onSight(void Function() run) => _came = run;

/// One observer for all that was asked about: the browser says what is in the
/// window without the page being read.
final _sight = _Sight(
  ((JSArray<_Seen> entries, JSAny _) {
    var came = false;
    for (final entry in entries.toDart) {
      came = came || entry.isIntersecting && entry.target.bbSeen == false;
      entry.target.bbSeen = entry.isIntersecting;
    }
    if (came) _came?.call();
  }).toJS,
);

bool boxSeen(Object element) {
  final own = _Element(element as JSObject);
  if (!own.isConnected) return false;
  final shows = own.bbShows;
  if (shows != null && shows.isConnected) return shows.bbSeen!;
  // Asked the first time, before the browser has said: read once.
  final read = _read(own);
  final at = own.bbShows = read.at, rect = read.rect;
  _sight.observe(at);
  return at.bbSeen ??=
      rect.width > 0 &&
      rect.height > 0 &&
      rect.left < _windowWidth &&
      rect.left + rect.width > 0 &&
      rect.top < _windowHeight &&
      rect.top + rect.height > 0;
}

void Function() everyPointer(void Function(PointerEvent event) route) {
  final tell = ((JSObject event) => route(pointerOf(event))).toJS;
  const types = ['pointerdown', 'pointermove', 'pointerup', 'pointercancel'];
  for (final type in types) {
    _on(type, tell, true);
  }
  return () {
    for (final type in types) {
      _off(type, tell, true);
    }
  };
}

PointerDeviceKind _kind(String? type) => switch (type) {
  'touch' => PointerDeviceKind.touch,
  'pen' => PointerDeviceKind.stylus,
  _ => PointerDeviceKind.mouse,
};

PointerEvent pointerOf(Object? event) {
  final e = _Event(event! as JSObject);
  final (left, top, scale) = _box(e.currentTarget);
  final at = Offset(e.clientX, e.clientY);
  final local = Offset((e.clientX - left) / scale, (e.clientY - top) / scale);
  final kind = _kind(e.pointerType), pointer = e.pointerId, buttons = e.buttons;
  return switch (e.type) {
    'pointerdown' => PointerDownEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
      buttons: buttons,
    ),
    'pointerup' => PointerUpEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
    ),
    'pointercancel' => PointerCancelEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
    ),
    'pointerenter' => PointerEnterEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
    ),
    'pointerleave' => PointerExitEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
    ),
    _ when buttons == 0 => PointerHoverEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
    ),
    _ => PointerMoveEvent(
      kind: kind,
      position: at,
      localPosition: local,
      pointer: pointer,
      buttons: buttons,
    ),
  };
}

bool pointed(Object? event) => _Event(event! as JSObject).detail != 0;

bool within(Object? event) {
  final e = _Event(event! as JSObject);
  return e.currentTarget?.contains(e.relatedTarget) ?? false;
}

/// The click that follows a press which dragged is no tap.
void _noTap() {
  late final JSFunction stop, done;
  var over = false;
  void end() {
    if (over) return;
    over = true;
    _off('click', stop, true);
    _off('pointerdown', done, true);
  }

  stop = ((_Event click) {
    click
      ..preventDefault()
      ..stopPropagation();
    end();
  }).toJS;
  // Run by the timer too, which tells it nothing.
  done = (([JSAny? _]) => end()).toJS;
  _on('click', stop, true);
  _on('pointerdown', done, true);
  _later(done, 400);
}

void follow(Drag drag, Object event) {
  final down = _Event(event as JSObject);
  // A press that a widget inside has taken is not taken again.
  if (drag.busy || down.button != 0 || (down as JSObject).has('bbTaken'))
    return;
  (down as JSObject)['bbTaken'] = true.toJS;
  drag.busy = true;
  final element = down.currentTarget,
      id = down.pointerId,
      kind = _kind(down.pointerType);
  final finger =
      kind == PointerDeviceKind.touch || kind == PointerDeviceKind.stylus;
  // Flutter's slop: a drag along one way takes less than one any way.
  final slop =
      (finger ? drag.touchSlop ?? 18 : 1) * (drag.axis == null ? 2 : 1);
  var from = Offset(down.clientX, down.clientY),
      last = from,
      moved = Offset.zero;
  var scale = 1.0, taken = false, queued = false;
  final trail = <(double, Offset)>[];

  Offset local(Offset at) {
    final (left, top, by) = _box(element);
    scale = by;
    return Offset((at.dx - left) / by, (at.dy - top) / by);
  }

  drag.onDown?.call(
    DragDownDetails(globalPosition: from, localPosition: local(from)),
  );

  void flush() {
    queued = false;
    if (moved == Offset.zero) return;
    final to = local(last);
    var delta = moved / scale;
    moved = Offset.zero;
    final primary = switch (drag.axis) {
      Axis.horizontal => delta.dx,
      Axis.vertical => delta.dy,
      null => null,
    };
    if (drag.axis == Axis.horizontal) delta = Offset(delta.dx, 0);
    if (drag.axis == Axis.vertical) delta = Offset(0, delta.dy);
    drag.onUpdate?.call(
      DragUpdateDetails(
        globalPosition: last,
        localPosition: to,
        delta: delta,
        primaryDelta: primary,
      ),
    );
  }

  late final JSFunction move, up;
  move = ((_Event e) {
    if (e.pointerId != id) return;
    final at = Offset(e.clientX, e.clientY);
    trail.add((e.timeStamp, at));
    if (trail.length > 8) trail.removeAt(0);
    if (!taken) {
      final way = at - from;
      final far = switch (drag.axis) {
        Axis.horizontal => way.dx.abs(),
        Axis.vertical => way.dy.abs(),
        null => way.distance,
      };
      if (far <= slop) return;
      // Where it starts, the way to there dropped, as in Flutter.
      taken = true;
      last = at;
      drag.onStart?.call(
        DragStartDetails(
          globalPosition: at,
          localPosition: local(at),
          kind: kind,
        ),
      );
      return;
    }
    moved += at - last;
    last = at;
    if (queued) return;
    queued = true;
    _frame(((JSAny _) => flush()).toJS);
  }).toJS;
  up = ((_Event e) {
    if (e.pointerId != id) return;
    _off('pointermove', move);
    _off('pointerup', up);
    _off('pointercancel', up);
    drag.busy = false;
    flush();
    if (!taken) {
      drag.onCancel?.call();
      return;
    }
    var velocity = Offset.zero;
    final recent = [
      for (final one in trail)
        if (e.timeStamp - one.$1 < 100) one,
    ];
    if (recent.length > 1) {
      final seconds = math.max(recent.last.$1 - recent.first.$1, 1) / 1000;
      velocity = (recent.last.$2 - recent.first.$2) / seconds / scale;
    }
    drag.onEnd?.call(
      DragEndDetails(
        velocity: Velocity(pixelsPerSecond: velocity),
        primaryVelocity: switch (drag.axis) {
          Axis.horizontal => velocity.dx,
          Axis.vertical => velocity.dy,
          null => null,
        },
        globalPosition: last,
      ),
    );
    if (e.type == 'pointerup') _noTap();
  }).toJS;
  _on('pointermove', move);
  _on('pointerup', up);
  _on('pointercancel', up);
}

/// Whether Shift was held at the last key asked about.
var shiftHeld = false;

bool composing(Object? event) =>
    _Event(event! as JSObject).isComposing ?? false;

KeyEvent? keyOf(Object? event) {
  final e = _Event(event! as JSObject);
  shiftHeld = e.shiftKey ?? false;
  final name = e.key;
  final key = LogicalKeyboardKey(name.length == 1 ? name.toLowerCase() : name);
  final character = name.length == 1 ? name : null;
  if (e.type == 'keyup') return KeyUpEvent(key, character);
  return e.repeat
      ? KeyRepeatEvent(key, character)
      : KeyDownEvent(key, character);
}

void keyTaken(Object? event) => _Event(event! as JSObject)
  ..preventDefault()
  ..stopPropagation();
