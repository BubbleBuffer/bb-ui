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

enum AnimationStatus {
  dismissed,
  forward,
  reverse,
  completed;

  bool get isDismissed => this == dismissed;
  bool get isCompleted => this == completed;
  bool get isAnimating => this == forward || this == reverse;
}

typedef AnimationStatusListener = void Function(AnimationStatus status);

/// A run under way, whose whole way is known, so that a browser can play it
/// without a frame of ours. Times are in seconds.
class AnimationRun {
  AnimationRun(this.at, this.done, [this._length, this.every]);

  /// How long until it begins over, if it never ends.
  final double? every;
  final double Function(double seconds) at;
  final bool Function(double seconds) done;
  final double? _length;

  /// How long it takes; looked for, up to ten seconds, where it is not said.
  late final double lasts = _length ?? _find();
  double _find() {
    var taken = 0.0;
    while (!done(taken) && taken < 10) {
      taken += 1 / 60;
    }
    return taken;
  }

  /// How long it has been going.
  double elapsed = 0;
}

abstract class Animation<T> extends Listenable {
  const Animation();
  T get value;
  AnimationStatus get status => AnimationStatus.completed;
  bool get isCompleted => status == AnimationStatus.completed;
  bool get isDismissed => status == AnimationStatus.dismissed;

  /// The controller this follows, if one.
  AnimationController? get source => null;

  /// The value this has while [source] is at [at].
  T sample(double at) => value;

  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
  void addStatusListener(AnimationStatusListener listener) {}
  void removeStatusListener(AnimationStatusListener listener) {}
}

extension DriveAnimation on Animation<double> {
  Animation<U> drive<U>(Animatable<U> child) => _Driven(this, child);
}

/// An animation that follows another one.
abstract class _Following<T> extends Animation<T> {
  const _Following(this.parent);
  final Animation<double> parent;
  T _of(double t);
  @override
  T get value => _of(parent.value);
  @override
  AnimationStatus get status => parent.status;
  @override
  AnimationController? get source => parent.source;
  @override
  T sample(double at) => _of(parent.sample(at));
  @override
  void addListener(VoidCallback listener) => parent.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => parent.removeListener(listener);
  @override
  void addStatusListener(AnimationStatusListener listener) =>
      parent.addStatusListener(listener);
  @override
  void removeStatusListener(AnimationStatusListener listener) =>
      parent.removeStatusListener(listener);
}

class _Driven<T> extends _Following<T> {
  const _Driven(super.parent, this.how);
  final Animatable<T> how;
  @override
  T _of(double t) => how.transform(t);
}

class CurvedAnimation extends _Following<double> {
  CurvedAnimation({
    required Animation<double> parent,
    required this.curve,
    this.reverseCurve,
  }) : super(parent);
  final Curve curve;
  final Curve? reverseCurve;
  @override
  double _of(double t) {
    final along = status == AnimationStatus.reverse
        ? reverseCurve ?? curve
        : curve;
    return t == 0 || t == 1 ? t : along.transform(t);
  }

  void dispose() {}
}

class AlwaysStoppedAnimation<T> extends Animation<T> {
  const AlwaysStoppedAnimation(this.value);
  @override
  final T value;
  @override
  AnimationStatus get status => AnimationStatus.forward;
}

class _Settled extends Animation<double> {
  const _Settled(this.value, this.status);
  @override
  final double value;
  @override
  final AnimationStatus status;
}

const Animation<double> kAlwaysCompleteAnimation = _Settled(
  1,
  AnimationStatus.completed,
);
const Animation<double> kAlwaysDismissedAnimation = _Settled(
  0,
  AnimationStatus.dismissed,
);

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
      atOnce(
        () => _tick(Duration(microseconds: ((now - from!) * 1000).round())),
      );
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
    this.reverseDuration,
    this.lowerBound = 0,
    this.upperBound = 1,
    required TickerProvider vsync,
  }) : _value = value ?? lowerBound;

  AnimationController.unbounded({
    double value = 0,
    this.duration,
    this.reverseDuration,
    required TickerProvider vsync,
  }) : _value = value,
       lowerBound = double.negativeInfinity,
       upperBound = double.infinity;

  Duration? duration, reverseDuration;
  final double lowerBound, upperBound;
  double _value;

  /// Counts the runs, so that a new one or a new value ends the one before.
  int _run = 0;
  Completer<void>? _done;

  /// The run under way, if one is.
  AnimationRun? get run => _way;
  AnimationRun? _way;

  @override
  AnimationController get source => this;
  @override
  double sample(double at) => at;

  /// The way the last run went, and whether one has ended since a value was
  /// set.
  var _towards = AnimationStatus.forward;
  var _ended = false;

  @override
  AnimationStatus get status => _way != null
      ? _towards
      : _value == upperBound
      ? AnimationStatus.completed
      : _value == lowerBound
      ? AnimationStatus.dismissed
      : !_ended
      ? _towards
      : _towards == AnimationStatus.reverse
      ? AnimationStatus.dismissed
      : AnimationStatus.completed;

  // What follows the status is reached through [_moved] alone, which is set by
  // the first that listens: a page with none of them carries none of it.
  void Function()? _moved;
  List<AnimationStatusListener>? _listening;
  AnimationStatus? _told;

  @override
  void addStatusListener(AnimationStatusListener listener) {
    (_listening ??= []).add(listener);
    _told ??= status;
    _moved = _tell;
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) =>
      _listening?.remove(listener);

  void _tell() {
    final next = status;
    if (next == _told) return;
    _told = next;
    for (final listener in [...?_listening]) {
      listener(next);
    }
  }

  @override
  double get value => _value;

  set value(double next) {
    stop();
    _towards = AnimationStatus.forward;
    _ended = false;
    _set(next);
    _moved?.call();
  }

  void _set(double next) {
    final to = next.clamp(lowerBound, upperBound).toDouble();
    if (to == _value) return;
    _value = to;
    notifyListeners();
  }

  bool get isAnimating => _done != null;

  Duration? get lastElapsedDuration => _way == null
      ? null
      : Duration(microseconds: (_way!.elapsed * 1000000).round());

  /// How fast the run under way changes the value, each second.
  double get velocity {
    final way = _way;
    if (way == null) return 0;
    const step = .001;
    return (way.at(way.elapsed + step) - way.at(way.elapsed)) / step;
  }

  void stop() {
    _run++;
    _way = null;
    final done = _done;
    _done = null;
    done?.complete();
  }

  void reset() => value = lowerBound;

  Future<void> forward({double? from}) {
    if (from != null) value = from;
    return _ease(upperBound, null, Curves.linear, AnimationStatus.forward);
  }

  Future<void> reverse({double? from}) {
    if (from != null) value = from;
    return _ease(lowerBound, null, Curves.linear, AnimationStatus.reverse);
  }

  Future<void> animateTo(
    double target, {
    Duration? duration,
    Curve curve = Curves.linear,
  }) => _ease(target, duration, curve, AnimationStatus.forward);

  Future<void> animateBack(
    double target, {
    Duration? duration,
    Curve curve = Curves.linear,
  }) => _ease(target, duration, curve, AnimationStatus.reverse);

  Future<void> _ease(
    double target,
    Duration? duration,
    Curve curve,
    AnimationStatus towards,
  ) {
    final from = _value;
    final whole = towards == AnimationStatus.reverse
        ? reverseDuration ?? this.duration
        : this.duration;
    // With motion turned off Flutter runs a twentieth of the time.
    final time =
        (duration ??
                whole! * ((target - from).abs() / (upperBound - lowerBound)))
            .inMicroseconds /
        1000000 *
        (reducedMotion() ? .05 : 1);
    return _play(
      AnimationRun(
        (at) => at >= time
            ? target
            : from + (target - from) * curve.transform(at / time),
        (at) => at >= time,
        time,
      ),
      towards,
    );
  }

  /// Over and over between [min] and [max], from where the value is, as in
  /// Flutter.
  Future<void> repeat({
    double? min,
    double? max,
    bool reverse = false,
    Duration? period,
  }) {
    final low = min ?? lowerBound, high = max ?? upperBound;
    final time = (period ?? duration!).inMicroseconds / 1000000;
    final began = high == low
        ? 0.0
        : ((_value - low) / (high - low)).clamp(0, 1) * time;
    return _play(
      AnimationRun(
        (at) {
          final whole = (at + began) / time;
          final part = whole - whole.floor();
          final back = reverse && whole.floor().isOdd;
          return low + (high - low) * (back ? 1 - part : part);
        },
        (at) => false,
        double.infinity,
        reverse ? time * 2 : time,
      )..elapsed = 0,
      AnimationStatus.forward,
    );
  }

  Future<void> animateWith(Simulation simulation) => _play(
    AnimationRun(simulation.x, simulation.isDone),
    AnimationStatus.forward,
  );

  Future<void> _play(AnimationRun way, AnimationStatus towards) {
    stop();
    final done = _done = Completer<void>();
    final run = _run;
    _towards = towards;
    _ended = false;
    _way = way;
    _moved?.call();
    double? start;
    void tick(double now) {
      if (run != _run) return;
      start ??= now;
      final time = way.elapsed = (now - start!) / 1000;
      final last = way.done(time);
      // Before the value, so that who hears of it knows the run is over.
      if (last) _way = null;
      atOnce(() => _set(way.at(time)));
      frameDrawn();
      if (run != _run) return;
      if (!last) {
        nextFrame(tick);
      } else {
        _done = null;
        _ended = true;
        _moved?.call();
        done.complete();
      }
    }

    nextFrame(tick);
    return done.future;
  }

  @override
  void dispose() {
    stop();
    _listening?.clear();
    super.dispose();
  }
}

enum AppLifecycleState { detached, resumed, inactive, hidden, paused }

mixin WidgetsBindingObserver {
  void didChangeAppLifecycleState(AppLifecycleState state) {}
}

/// Above zero while what changes is to be drawn before this frame.
int drawNow = 0;

void atOnce(void Function() change) {
  drawNow++;
  try {
    change();
  } finally {
    drawNow--;
  }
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

  /// Only a build is told apart: it is when no widget may be marked anew.
  SchedulerPhase get schedulerPhase => building == null
      ? SchedulerPhase.idle
      : SchedulerPhase.persistentCallbacks;

  void addPostFrameCallback(void Function(Duration time) run) {
    _after.add(run);
    if (!_watching) {
      _watching = true;
      onViewChange(frameDrawn);
      onSight(frameDrawn);
    }
    if (!_running) frameDrawn();
  }

  void scheduleFrame() => frameDrawn();

  /// Has what waits for a frame run, though nothing else moves the page.
  void ensureVisualUpdate() => frameDrawn();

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

enum SchedulerPhase {
  idle,
  transientCallbacks,
  midFrameMicrotasks,
  persistentCallbacks,
  postFrameCallbacks,
}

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
