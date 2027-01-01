// Gestures a widget names by their recognizer. Only the long press is here.
import 'framework.dart';
import 'gestures.dart';
import 'env.dart';
import 'node.dart';
import 'pointer.dart';
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'widgets.dart';

abstract class GestureRecognizer {}

class LongPressEndDetails {
  const LongPressEndDetails();
}

class LongPressGestureRecognizer extends GestureRecognizer {
  LongPressGestureRecognizer({Object? debugOwner, this.supportedDevices});

  /// Null takes every kind.
  final Set<PointerDeviceKind>? supportedDevices;
  void Function()? onLongPress;
  void Function(LongPressEndDetails details)? onLongPressEnd;
}

class GestureRecognizerFactoryWithHandlers<T extends GestureRecognizer>
    extends GestureRecognizerFactory<T> {
  const GestureRecognizerFactoryWithHandlers(this._make, this._fill);
  final T Function() _make;
  final void Function(T instance) _fill;
  @override
  T constructor() => _make();
  @override
  void initializer(T instance) => _fill(instance);
}

abstract class GestureRecognizerFactory<T extends GestureRecognizer> {
  const GestureRecognizerFactory();
  T constructor();
  void initializer(T instance);
}

class RawGestureDetector extends StatefulWidget {
  const RawGestureDetector({
    super.key,
    this.child,
    this.gestures = const {},
    this.behavior,
  });
  final Widget? child;
  final Map<Type, GestureRecognizerFactory> gestures;
  final HitTestBehavior? behavior;

  @override
  State<RawGestureDetector> createState() => _RawState();
}

class _RawState extends State<RawGestureDetector> {
  final _made = <Type, GestureRecognizer>{};

  @override
  Widget build(BuildContext context) {
    LongPressGestureRecognizer? press;
    for (final MapEntry(:key, :value) in widget.gestures.entries) {
      final one = _made[key] ??= value.constructor();
      value.initializer(one);
      if (one is! LongPressGestureRecognizer) {
        throw UnsupportedError('RawGestureDetector: $key');
      }
      press = one;
    }
    final inner = widget.child ?? const Dom();
    if (press == null) return inner;
    final long = press;
    bool takes(PointerDeviceKind kind) =>
        long.supportedDevices?.contains(kind) ?? true;
    final finger = takes(PointerDeviceKind.touch);
    return Merge(
      css: {
        if (finger && currentEnv.touch) ...{
          'user-select': 'none',
          '-webkit-user-select': 'none',
          '-webkit-touch-callout': 'none',
        },
      },
      on: {
        // A finger held down is this press, not the browser's menu.
        'contextmenu': (event) {
          if (finger && byTouch() == true) keepFocus(event);
        },
        'pointerdown': (event) {
          if (!takes(pointerOf(event).kind)) return;
          pressHeld(
            event!,
            wait: kLongPressTimeout,
            held: () => long.onLongPress?.call(),
            released: () =>
                long.onLongPressEnd?.call(const LongPressEndDetails()),
          );
        },
      },
      child: inner,
    );
  }
}
