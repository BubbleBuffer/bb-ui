/// The value of the field an event came from.
String? eventValue(Object? event) => null;

/// Whether a key press submits its field: Enter alone, outside a composition.
/// It then does nothing else.
bool submits(Object? event) => false;

/// Leaves the focus where it is when a control is pressed.
void keepFocus(Object? event) {}

/// The key of a key press and whether Shift or Alt was held with it.
({String key, bool shift, bool alt})? keyPressed(Object? event) => null;

/// A press gives a control the focus, but not away from a field being typed
/// into, whose keyboard stays open.
void keepTyping(Object? event) {}

/// Takes the focus from the element an event came from.
void leave(Object? event) {}

void Function() watchReading(
  List<String> ids,
  double line,
  void Function(int index) current,
) => () {};

void goToPart(String id) {}

/// The written page has no frames: what is built is its first one.
void nextFrame(void Function(double milliseconds) run) {
  framesAsked++;
}

/// How often a frame was asked for, which tells what moves by itself.
int framesAsked = 0;
void onViewChange(void Function() run) {}

bool reducedMotion() => false;

void announce(String message) {}

// The scroll views of a controller, and moving them.
Object scrollerIn(Object element) => element;
List<Object> sizedIn(Object element) => const [];
void setScroll(Object element, double top) {}
double? takeSet(Object element) => null;
(double, double, double) scrollAt(Object element) => (0, 0, 0);
void scrollTo(Object element, double offset, {bool smooth = false}) {}
void intoView(Object element, String block, {required bool smooth}) {}
void scrollIntoBox(Object element, double top, double bottom) {}

bool? byTouch() => null;

Future<void> writeClipboard(String text) async {}
Future<String?> readClipboard() async => null;
void vibrate(int milliseconds) {}
void scrollSideways(Object element, double by) {}
Object? mousePressed(Object? event) => null;
