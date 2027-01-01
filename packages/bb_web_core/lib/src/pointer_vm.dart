import 'gestures.dart';
import 'ui.dart';

/// Follows the pointer that went down, telling [drag].
void follow(Drag drag, Object event) {}

void pressHeld(
  Object event, {
  required Duration wait,
  void Function()? held,
  void Function()? released,
  void Function()? cancelled,
}) {}

/// Tells [route] of every pointer until what is returned is called.
void Function() everyPointer(void Function(PointerEvent event) route) => () {};

Size boxSize(Object element) => Size.zero;
Offset boxLocal(Object element, Offset point) => point;
Offset boxGlobal(Object element, Offset point) => point;
bool boxSeen(Object element) => false;
bool boxClipped(Object element) => false;
void onSight(void Function() run) {}
void readAgain() {}
double boxScale(Object element) => 1;
double get pixelRatio => 1;
void Function() everyKey(void Function(Object event) handler) => () {};
void Function() onHidden(void Function(bool hidden) run) => () {};
bool focusVisible(Object? event) => false;
List<Rect> rectsNamed(String identifier) => const [];

/// The pointer an event is of.
PointerEvent pointerOf(Object? event) => const PointerEvent();

/// Whether a click came from a pointer rather than a key.
bool pointed(Object? event) => false;

/// Whether the event's focus stays inside the element it left or came to.
bool within(Object? event) => false;

KeyEvent? keyOf(Object? event) => null;
var shiftHeld = false, controlHeld = false, altHeld = false, metaHeld = false;
bool typing(Object? event) => false;
void keyKept(Object? event) {}
bool keyStopped(Object? event) => false;
void keyHeld(Object? event) {}
void onLeft(void Function() run) {}
void dragsPressNothing() {}
void keysToScope() {}
void forgetFocus(Object element) {}
bool composing(Object? event) => false;

/// Keeps a handled key from the page and from the widgets around.
void keyTaken(Object? event) {}
