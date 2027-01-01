// Where the page is written there is no browser to ask: nothing opens, has the
// focus, moves or goes back.
void openModal(Object element) {}
void openPopover(Object element) {}
void closeHost(Object element) {}
void release(Object element) {}
Object? focusedElement() => null;
bool focusFree(Object element) => false;
bool usable(Object element) => false;
void focusOn(Object element) {}
void moveFocus(Object from, Object app, {required bool forward}) {}
void autofocusMark(String mark) {}
void trapTab(Object? event, Object host) {}
bool outside(Object? event, Object content) => false;
bool under(Object element, Object? event) => false;
bool cancelled(Object? event) => false;
void cancel(Object? event) {}
(double, double) childSize(Object element) => (0, 0);
bool own(Object host, Object? event) => false;
void moveInto(Object element, Object parent) {}
Object? firstChild(Object element) => null;
Object? parentOf(Object element) => null;
Object? play(
  Object element,
  List<Map<String, String>> frames,
  double length,
  double at, {
  bool forever = false,
}) => null;
void stopPlaying(Object playing) {}
int historyDepth() => 0;
void historyPush(int depth) {}
void historyGo(int by) {}
void onHistory(void Function(int depth) heard) {}
