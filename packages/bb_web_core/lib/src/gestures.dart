// Pointers and keys, as a widget is told of them. Positions are in the window
// (`position`, `globalPosition`) and in the widget's own box (`local…`).
import 'painting.dart' show Matrix4;
import 'pointer.dart';
import 'ui.dart';
import 'widgets.dart' show Axis;

enum PointerDeviceKind {
  touch,
  mouse,
  stylus,
  invertedStylus,
  trackpad,
  unknown,
}

/// How far a finger may slip before it drags.
class DeviceGestureSettings {
  const DeviceGestureSettings({this.touchSlop});
  final double? touchSlop;
}

class PointerEvent {
  const PointerEvent({
    this.kind = PointerDeviceKind.mouse,
    this.position = Offset.zero,
    Offset? localPosition,
    this.delta = Offset.zero,
    this.pointer = 0,
    this.buttons = 0,
  }) : localPosition = localPosition ?? position;
  final PointerDeviceKind kind;
  final Offset position, localPosition, delta;
  final int pointer, buttons;
}

class PointerDownEvent extends PointerEvent {
  const PointerDownEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerMoveEvent extends PointerEvent {
  const PointerMoveEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerUpEvent extends PointerEvent {
  const PointerUpEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerHoverEvent extends PointerEvent {
  const PointerHoverEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerCancelEvent extends PointerEvent {
  const PointerCancelEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerEnterEvent extends PointerEvent {
  const PointerEnterEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class PointerExitEvent extends PointerEvent {
  const PointerExitEvent({
    super.kind,
    super.position,
    super.localPosition,
    super.delta,
    super.pointer,
    super.buttons,
  });
}

class Velocity {
  const Velocity({required this.pixelsPerSecond});
  static const zero = Velocity(pixelsPerSecond: Offset.zero);
  final Offset pixelsPerSecond;
}

class TapDownDetails {
  const TapDownDetails({
    this.globalPosition = Offset.zero,
    Offset? localPosition,
    this.kind,
  }) : localPosition = localPosition ?? globalPosition;
  final Offset globalPosition, localPosition;
  final PointerDeviceKind? kind;
}

class TapUpDetails {
  const TapUpDetails({
    this.kind = PointerDeviceKind.mouse,
    this.globalPosition = Offset.zero,
    Offset? localPosition,
  }) : localPosition = localPosition ?? globalPosition;
  final Offset globalPosition, localPosition;
  final PointerDeviceKind kind;
}

class DragDownDetails {
  const DragDownDetails({
    this.globalPosition = Offset.zero,
    Offset? localPosition,
  }) : localPosition = localPosition ?? globalPosition;
  final Offset globalPosition, localPosition;
}

class DragStartDetails {
  const DragStartDetails({
    this.globalPosition = Offset.zero,
    Offset? localPosition,
    this.kind,
  }) : localPosition = localPosition ?? globalPosition;
  final Offset globalPosition, localPosition;
  final PointerDeviceKind? kind;
}

class DragUpdateDetails {
  const DragUpdateDetails({
    this.globalPosition = Offset.zero,
    Offset? localPosition,
    this.delta = Offset.zero,
    this.primaryDelta,
  }) : localPosition = localPosition ?? globalPosition;
  final Offset globalPosition, localPosition, delta;
  final double? primaryDelta;
}

typedef GestureDragUpdateCallback = void Function(DragUpdateDetails details);
typedef GestureDragEndCallback = void Function(DragEndDetails details);

class DragEndDetails {
  const DragEndDetails({
    this.velocity = Velocity.zero,
    this.primaryVelocity,
    this.globalPosition = Offset.zero,
  });
  final Velocity velocity;
  final double? primaryVelocity;
  final Offset globalPosition;
}

/// What one widget does with a drag, along [axis] or any way.
class Drag {
  Axis? axis;
  double? touchSlop;
  void Function(DragDownDetails details)? onDown;
  void Function(DragStartDetails details)? onStart;
  void Function(DragUpdateDetails details)? onUpdate;
  void Function(DragEndDetails details)? onEnd;
  VoidCallback? onCancel;

  /// Set while a pointer is being followed.
  bool busy = false;

  /// Takes the press [event] and follows its pointer.
  void down(Object? event) => follow(this, event!);
}

const kPrimaryButton = 1;
const kLongPressTimeout = Duration(milliseconds: 500);

/// Every pointer on the page, whatever it is over.
class GestureBinding {
  GestureBinding._();
  static final instance = GestureBinding._();
  final pointerRouter = PointerRouter();
}

class PointerRouter {
  final _routes = <void Function(PointerEvent event), void Function()>{};
  void addGlobalRoute(void Function(PointerEvent event) route) =>
      _routes[route] = everyPointer(route);
  void removeGlobalRoute(void Function(PointerEvent event) route) =>
      _routes.remove(route)?.call();
}

/// The browser's element that shows an element of the tree, told by the
/// script that attaches it.
Object? Function(Object element)? domOf;

class RenderObject {
  RenderObject(this._element);
  final Object _element;
  Object? get _dom => domOf?.call(_element);
  bool get attached => _dom != null;
}

/// The box an element of the tree has on the page, as far as it is asked.
class RenderBox extends RenderObject {
  RenderBox(super.element);
  bool get hasSize => attached;
  Size get size => _dom == null ? Size.zero : boxSize(_dom!);
  Offset globalToLocal(Offset point) =>
      _dom == null ? point : boxLocal(_dom!, point);

  /// Where in the window it is painted, and at what scale: what turned the box
  /// is in [localToGlobal].
  Matrix4 getTransformTo(RenderObject? ancestor) {
    final at = _dom;
    if (at == null) return Matrix4.identity();
    final corner = boxGlobal(at, Offset.zero);
    return Matrix4.scaled(boxScale(at))
      ..x = corner.dx
      ..y = corner.dy;
  }

  Offset localToGlobal(Offset point) =>
      _dom == null ? point : boxGlobal(_dom!, point);

  /// Whether any of it is in the window.
  bool get onScreen => _dom != null && boxSeen(_dom!);
}

class LogicalKeyboardKey {
  const LogicalKeyboardKey(this.keyLabel);

  /// The browser's name of the key, letters in lower case.
  final String keyLabel;

  static const arrowLeft = LogicalKeyboardKey('ArrowLeft');
  static const arrowRight = LogicalKeyboardKey('ArrowRight');
  static const arrowUp = LogicalKeyboardKey('ArrowUp');
  static const arrowDown = LogicalKeyboardKey('ArrowDown');
  static const enter = LogicalKeyboardKey('Enter');
  static const numpadEnter = LogicalKeyboardKey('NumpadEnter');
  static const space = LogicalKeyboardKey(' ');
  static const escape = LogicalKeyboardKey('Escape');
  static const tab = LogicalKeyboardKey('Tab');
  static const f6 = LogicalKeyboardKey('F6');
  static const backspace = LogicalKeyboardKey('Backspace');
  static const delete = LogicalKeyboardKey('Delete');
  static const home = LogicalKeyboardKey('Home');
  static const end = LogicalKeyboardKey('End');
  static const pageUp = LogicalKeyboardKey('PageUp');
  static const pageDown = LogicalKeyboardKey('PageDown');
  static const keyA = LogicalKeyboardKey('a');
  static const keyC = LogicalKeyboardKey('c');
  static const keyD = LogicalKeyboardKey('d');
  static const keyR = LogicalKeyboardKey('r');
  static const keyS = LogicalKeyboardKey('s');
  static const keyV = LogicalKeyboardKey('v');
  static const keyX = LogicalKeyboardKey('x');
  static const keyY = LogicalKeyboardKey('y');
  static const keyZ = LogicalKeyboardKey('z');

  @override
  bool operator ==(Object other) =>
      other is LogicalKeyboardKey && other.keyLabel == keyLabel;
  @override
  int get hashCode => keyLabel.hashCode;
}

abstract class KeyEvent {
  const KeyEvent(this.logicalKey, this.character);
  final LogicalKeyboardKey logicalKey;
  final String? character;
}

class KeyDownEvent extends KeyEvent {
  const KeyDownEvent(super.logicalKey, super.character);
}

class KeyRepeatEvent extends KeyEvent {
  const KeyRepeatEvent(super.logicalKey, super.character);
}

class KeyUpEvent extends KeyEvent {
  const KeyUpEvent(super.logicalKey, super.character);
}

enum KeyEventResult { handled, ignored, skipRemainingHandlers }
