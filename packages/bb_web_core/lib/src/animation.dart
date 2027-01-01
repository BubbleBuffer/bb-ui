// Animations run by the browser's frames, for what CSS cannot say: a controller
// that code listens to and awaits. The written page holds its first value.
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'foundation.dart';
import 'framework.dart';
import 'gestures.dart' show RenderBox;
import 'painting.dart';
import 'pointer.dart' show onHidden, onSight;

import 'dart:async';

abstract class Animatable<T> {
  const Animatable();
  T transform(double t);
}

class CurveTween extends Animatable<double> {
  CurveTween({required this.curve});
  final Curve curve;
  @override
  double transform(double t) => t == 0 || t == 1 ? t : curve.transform(t);
}

class Interval extends Curve {
  const Interval(this.begin, this.end, {this.curve = Curves.linear});
  final double begin, end;
  final Curve curve;
  @override
  double transform(double t) {
    final at = ((t - begin) / (end - begin)).clamp(0.0, 1.0);
    return at == 0 || at == 1 ? at : curve.transform(at);
  }
}

abstract class Animation<T> extends Listenable {
  const Animation();
  T get value;

  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

extension DriveAnimation on Animation<double> {
  Animation<U> drive<U>(Animatable<U> child) => _Driven(this, child);
}

class _Driven<T> extends Animation<T> {
  const _Driven(this.parent, this.how);
  final Animation<double> parent;
  final Animatable<T> how;
  @override
  T get value => how.transform(parent.value);
  @override
  void addListener(VoidCallback listener) => parent.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => parent.removeListener(listener);
}

class AlwaysStoppedAnimation<T> extends Animation<T> {
  const AlwaysStoppedAnimation(this.value);
  @override
  final T value;
}

typedef TickerCallback = void Function(Duration elapsed);

/// Calls once a frame, from the first frame after [start] until [stop]. A
/// State's ticker rests while that State is out of sight, so that nothing goes
/// on computing where nobody looks.
class Ticker {
  Ticker(this._tick);
  final TickerCallback _tick;
  int _run = 0;
  bool Function()? _seen;
  bool _active = false;
  bool get isActive => _active;
  bool get isTicking => _active;

  /// Completes when it is stopped.
  Completer<void>? _ended;

  Future<void> start() {
    _ended?.complete();
    final ended = _ended = Completer<void>();
    _active = true;
    final run = ++_run;
    double? from;
    void frame(double now) {
      if (run != _run) return;
      if (_seen?.call() == false) {
        // Looked at again when something moves the page.
        void rest() => SchedulerBinding.instance.addPostFrameCallback((_) {
          if (run != _run) return;
          _seen!() ? nextFrame(frame) : rest();
        });
        return rest();
      }
      from ??= now;
      _tick(Duration(microseconds: ((now - from!) * 1000).round()));
      frameDrawn();
      if (run == _run) nextFrame(frame);
    }

    nextFrame(frame);
    return ended.future;
  }

  void stop({bool canceled = false}) {
    _run++;
    _active = false;
    _ended?.complete();
    _ended = null;
  }

  void dispose() => stop();
}

abstract class TickerProvider {
  Ticker createTicker(TickerCallback onTick);
}

/// Whether any of what [state] shows is in the window; what has no box of its
/// own counts as seen.
bool _inSight(State state) {
  if (!state.mounted) return true;
  final box = state.context.findRenderObject();
  return box is! RenderBox || !box.hasSize || box.size.isEmpty || box.onScreen;
}

mixin SingleTickerProviderStateMixin<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) =>
      Ticker(onTick).._seen = () => _inSight(this);
}

mixin TickerProviderStateMixin<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) =>
      Ticker(onTick).._seen = () => _inSight(this);
}

class AnimationController extends Animation<double> with ChangeNotifier {
  AnimationController({
    double? value,
    this.duration,
    this.lowerBound = 0,
    this.upperBound = 1,
    required TickerProvider vsync,
  }) : _value = value ?? lowerBound;

  Duration? duration;
  final double lowerBound, upperBound;
  double _value;

  /// Counts the runs, so that a new one or a new value ends the one before.
  int _run = 0;
  Completer<void>? _done;

  @override
  double get value => _value;

  set value(double next) {
    stop();
    _set(next);
  }

  void _set(double next) {
    final to = next.clamp(lowerBound, upperBound).toDouble();
    if (to == _value) return;
    _value = to;
    notifyListeners();
  }

  bool get isAnimating => _done != null;

  void stop() {
    _run++;
    final done = _done;
    _done = null;
    done?.complete();
  }

  Future<void> forward({double? from}) {
    if (from != null) value = from;
    return animateTo(upperBound);
  }

  Future<void> reverse({double? from}) {
    if (from != null) value = from;
    return animateTo(lowerBound);
  }

  Future<void> animateTo(
    double target, {
    Duration? duration,
    Curve curve = Curves.linear,
  }) {
    stop();
    final from = _value;
    // With motion turned off Flutter runs a twentieth of the time.
    final time =
        (duration ??
                this.duration! *
                    ((target - from).abs() / (upperBound - lowerBound)))
            .inMicroseconds /
        1000 *
        (reducedMotion() ? .05 : 1);
    final done = _done = Completer<void>();
    final run = _run;
    double? start;
    void tick(double now) {
      if (run != _run) return;
      start ??= now;
      final t = time <= 0 ? 1.0 : ((now - start!) / time).clamp(0.0, 1.0);
      _set(from + (target - from) * (t == 1 ? 1 : curve.transform(t)));
      frameDrawn();
      if (run != _run) return;
      if (t < 1) {
        nextFrame(tick);
      } else {
        _done = null;
        done.complete();
      }
    }

    nextFrame(tick);
    return done.future;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

enum AppLifecycleState { detached, resumed, inactive, hidden, paused }

mixin WidgetsBindingObserver {
  void didChangeAppLifecycleState(AppLifecycleState state) {}
}

final _after = <void Function(Duration time)>[];
var _due = false, _running = false, _watching = false;
final _observers = <WidgetsBindingObserver, void Function()>{};

/// Says the page changed, so that what waits for a frame is run.
void frameDrawn() {
  if (_due || _after.isEmpty) return;
  _due = true;
  nextFrame(
    (_) => nextFrame((milliseconds) {
      _due = false;
      final run = [..._after];
      _after.clear();
      _running = true;
      for (final one in run) {
        one(Duration(microseconds: (milliseconds * 1000).round()));
      }
      _running = false;
    }),
  );
}

/// What runs after the frame in which the page took over a change. As in
/// Flutter, asking again from such a callback asks for no frame of its own: it
/// waits for the next thing that moves the page, so a watch that asks again
/// costs nothing while the page is still.
class SchedulerBinding {
  const SchedulerBinding._();
  static const instance = SchedulerBinding._();

  void addPostFrameCallback(void Function(Duration time) run) {
    _after.add(run);
    if (!_watching) {
      _watching = true;
      onViewChange(frameDrawn);
      onSight(frameDrawn);
    }
    if (!_running) frameDrawn();
  }

  void addObserver(WidgetsBindingObserver observer) =>
      _observers[observer] ??= onHidden(
        (hidden) => observer.didChangeAppLifecycleState(
          hidden ? AppLifecycleState.hidden : AppLifecycleState.resumed,
        ),
      );
  void removeObserver(WidgetsBindingObserver observer) =>
      _observers.remove(observer)?.call();
}

typedef WidgetsBinding = SchedulerBinding;

class AnimatedBuilder extends StatefulWidget {
  const AnimatedBuilder({
    super.key,
    required this.animation,
    required this.builder,
    this.child,
  });
  final Listenable animation;
  final Widget Function(BuildContext context, Widget? child) builder;
  final Widget? child;
  @override
  State<AnimatedBuilder> createState() => _AnimatedBuilderState();
}

class _AnimatedBuilderState extends State<AnimatedBuilder> {
  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_changed);
  }

  @override
  void didUpdateWidget(AnimatedBuilder old) {
    super.didUpdateWidget(old);
    if (old.animation == widget.animation) return;
    old.animation.removeListener(_changed);
    widget.animation.addListener(_changed);
  }

  @override
  void dispose() {
    widget.animation.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.child);
}

class ListenableBuilder extends AnimatedBuilder {
  const ListenableBuilder({
    super.key,
    required Listenable listenable,
    required super.builder,
    super.child,
  }) : super(animation: listenable);
}

class ValueListenableBuilder<T> extends StatelessWidget {
  const ValueListenableBuilder({
    super.key,
    required this.valueListenable,
    required this.builder,
    this.child,
  });
  final ValueListenable<T> valueListenable;
  final Widget Function(BuildContext context, T value, Widget? child) builder;
  final Widget? child;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: valueListenable,
    builder: (context, child) => builder(context, valueListenable.value, child),
    child: child,
  );
}
