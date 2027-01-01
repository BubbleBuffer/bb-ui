// The hands on a mascot: what a pointer does on it that is a tap, a hold or a
// stroke.

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import 'mascot_model.dart';

/// Tells what a pointer does on [child]. Only a hand that came down where
/// [onCat] says it is on the cat holds or strokes it; [onTap] also hears of a
/// press beside it.
class MascotHands extends StatelessWidget {
  const MascotHands({
    super.key,
    required this.onCat,
    required this.onTap,
    required this.onHold,
    required this.onStroke,
    required this.onLetGo,
    required this.child,
  });

  /// Whether the pointer that just came down is on the cat. The artwork is told
  /// of it before the hands are, so this is of it.
  final bool Function() onCat;
  final VoidCallback onTap, onHold, onStroke, onLetGo;
  final Widget child;

  /// A hand that already stays may still begin to stroke.
  void _moved(LongPressMoveUpdateDetails move) {
    // Which kind of hand it is is not told here; a finger's slop fits both.
    if (move.offsetFromOrigin.distance > MascotModel.strokeSlop(mouse: false)) {
      onStroke();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onTap: onTap,
    onLongPressStart: (_) => onHold(),
    onLongPressMoveUpdate: _moved,
    onLongPressEnd: (_) => onLetGo(),
    onLongPressCancel: onLetGo,
    child: RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        _Stroke: GestureRecognizerFactoryWithHandlers<_Stroke>(
          _Stroke.new,
          (stroke) => stroke
            ..onCat = onCat
            ..onStart = onStroke
            ..onEnd = onLetGo,
        ),
      },
      child: child,
    ),
  );
}

/// A hand that moves on the cat. It takes the pointer only when it came down on
/// the cat, and sooner than a scroll view around it does.
class _Stroke extends OneSequenceGestureRecognizer {
  _Stroke()
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  late bool Function() onCat;
  late VoidCallback onStart, onEnd;

  int? _pointer;
  Offset _from = Offset.zero;
  bool _stroking = false;

  // The artwork is told of the pointer before this is, so [onCat] is of it.
  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null && onCat() && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _from = event.position;
    _stroking = false;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent &&
        !_stroking &&
        (event.position - _from).distance >
            MascotModel.strokeSlop(
              mouse: event.kind == PointerDeviceKind.mouse,
            )) {
      _stroking = true;
      resolve(GestureDisposition.accepted);
      // Unless something else had the pointer already.
      if (_stroking) onStart();
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer != _pointer) return;
    _stroking = false;
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    if (!_stroking) return resolve(GestureDisposition.rejected);
    _stroking = false;
    onEnd();
  }

  @override
  String get debugDescription => 'stroke';
}
