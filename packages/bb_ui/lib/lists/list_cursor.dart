// The keyboard side of a list: which row is active, the keys that move it and
// the scrolling that keeps it in view. Focus stays where it is, usually in a
// text field above the list; the list draws the active row.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The rows Page Up and Page Down move by.
const _page = 8;

/// The active row of a list of [T].
///
/// Give it the rows with [items], its [onKey] the keys of the field above,
/// and draw the row at [active] as active. The first row is active until the
/// user moves; after that the active row stays the same one when the rows
/// around it change.
class ListCursor<T> extends ChangeNotifier {
  /// Creates a cursor over [items]. [idOf] says when two rows are the same
  /// one; by default when they are equal.
  ListCursor({this._items = const [], this.idOf});

  /// What identifies a row across updates.
  final Object? Function(T item)? idOf;

  List<T> _items;
  int _active = 0;

  /// The rows in the order they are drawn, without headers.
  List<T> get items => _items;
  set items(List<T> value) => setItems(value);

  /// The place of the active row in [items], or -1 in an empty list.
  int get active => _items.isEmpty ? -1 : _active;

  /// The active row, or null in an empty list.
  T? get activeItem => _items.isEmpty ? null : _items[_active];

  Object? _id(T item) => idOf == null ? item : idOf!(item);

  /// Replaces the rows. [reset] makes the first one active again.
  void setItems(List<T> value, {bool reset = false}) {
    var next = 0;
    if (!reset && _active > 0 && _items.isNotEmpty && value.isNotEmpty) {
      final id = _id(_items[_active]);
      next = value.indexWhere((item) => _id(item) == id);
      if (next < 0) next = _active.clamp(0, value.length - 1);
    }
    _items = value;
    _active = next;
    notifyListeners();
  }

  /// Makes the row at [index] active, as a hovering mouse does.
  void activate(int index) {
    if (_items.isEmpty) return;
    final next = index.clamp(0, _items.length - 1);
    if (next == _active) return;
    _active = next;
    notifyListeners();
  }

  /// Moves by [step] rows. At an end it stops, or with [wrap] goes on at the
  /// other end.
  void move(int step, {bool wrap = false}) {
    if (_items.isEmpty) return;
    final to = _active + step;
    activate(wrap ? to % _items.length : to);
  }

  /// Handles a key pressed in the field above the list.
  ///
  /// Up and Down move, and go round at an end unless the key is held. Page Up
  /// and Page Down move further. Enter calls [onPick] with the active row, and
  /// so does Tab with [tabPicks]. Escape calls [onClose]. While an input
  /// method is composing in [editing] every key is its own, and Shift+Enter is
  /// left to the field. A move scrolls the row into view with [reveal].
  KeyEventResult onKey(
    KeyEvent event, {
    required ValueChanged<T> onPick,
    VoidCallback? onClose,
    TextEditingValue? editing,
    ListReveal? reveal,
    bool tabPicks = false,
  }) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (editing != null &&
        editing.composing.isValid &&
        !editing.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final pressed = event is KeyDownEvent;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && onClose != null) {
      if (pressed) onClose();
      return KeyEventResult.handled;
    }
    if (_items.isEmpty) return KeyEventResult.ignored;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (enter && !HardwareKeyboard.instance.isShiftPressed ||
        tabPicks && key == LogicalKeyboardKey.tab) {
      if (pressed) onPick(_items[_active]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      move(1, wrap: pressed);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      move(-1, wrap: pressed);
    } else if (key == LogicalKeyboardKey.pageDown) {
      move(_page);
    } else if (key == LogicalKeyboardKey.pageUp) {
      move(-_page);
    } else {
      return KeyEventResult.ignored;
    }
    reveal?.show(_active, _items.length);
    return KeyEventResult.handled;
  }
}

/// Scrolls a list so that a row is in view, also one a lazy list has not
/// built yet. Rows may differ in height. Wrap each row in a [RevealRow].
class ListReveal {
  /// The controller to give the list.
  final ScrollController scroll = ScrollController();
  final Map<int, BuildContext> _rows = {};
  int _target = -1;

  /// Brings row [index] of [count] into view after the next frame.
  void show(int index, int count) {
    if (index < 0 || index >= count) return;
    _target = index;
    _afterFrame(index, count, count);
  }

  void _afterFrame(int index, int count, int tries) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _step(index, count, tries))
      ..scheduleFrame();
  }

  void _step(int index, int count, int tries) {
    // A later call replaces an earlier one still on its way.
    if (index != _target || !scroll.hasClients) return;
    final at = scroll.position;
    final row = _rows[index]?.findRenderObject();
    if (row == null || !row.attached) {
      if (_rows.isEmpty || tries <= 0) return;
      final down = index > _rows.keys.reduce((a, b) => a > b ? a : b);
      final to = switch (index) {
        0 => at.minScrollExtent,
        _ when index == count - 1 => at.maxScrollExtent,
        _ => at.pixels + (down ? 1 : -1) * at.viewportDimension,
      };
      at.jumpTo(to.clamp(at.minScrollExtent, at.maxScrollExtent));
      _afterFrame(index, count, tries - 1);
      return;
    }
    // The ends show the list's padding and the first header too.
    if (index == 0) {
      at.jumpTo(at.minScrollExtent);
    } else if (index == count - 1) {
      at.jumpTo(at.maxScrollExtent);
    } else {
      at
        ..ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        )
        ..ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
    }
  }

  /// Goes back to the top, for a new list of results.
  void top() {
    _target = -1;
    if (scroll.hasClients) scroll.jumpTo(scroll.position.minScrollExtent);
  }

  /// Releases the scroll controller.
  void dispose() {
    _target = -1;
    scroll.dispose();
  }
}

/// Tells [reveal] where row [index] is while it is built.
class RevealRow extends StatefulWidget {
  /// Wraps the row [child].
  const RevealRow({
    super.key,
    required this.reveal,
    required this.index,
    required this.child,
  });

  /// The list's reveal.
  final ListReveal reveal;

  /// The row's place among the rows, without headers.
  final int index;

  /// The row.
  final Widget child;

  @override
  State<RevealRow> createState() => _RevealRowState();
}

class _RevealRowState extends State<RevealRow> {
  @override
  void initState() {
    super.initState();
    widget.reveal._rows[widget.index] = context;
  }

  @override
  void didUpdateWidget(RevealRow old) {
    super.didUpdateWidget(old);
    _leave(old);
    widget.reveal._rows[widget.index] = context;
  }

  @override
  void dispose() {
    _leave(widget);
    super.dispose();
  }

  void _leave(RevealRow from) {
    final rows = from.reveal._rows;
    if (rows[from.index] == context) rows.remove(from.index);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
