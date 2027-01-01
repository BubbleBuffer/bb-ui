// The transitions a route comes and goes by. Where the controller's whole way
// is known, the browser plays it by itself; a value set by hand, as by a drag,
// is written as it comes.
import 'animation.dart';
import 'events_vm.dart' if (dart.library.js_interop) 'events_web.dart';
import 'framework.dart';
import 'gestures.dart' show domOf;
import 'node.dart';
import 'painting.dart';
import 'route_dom_vm.dart'
    if (dart.library.js_interop) 'route_dom_web.dart'
    as dom;
import 'ui.dart';

class FadeTransition extends StatelessWidget {
  const FadeTransition({
    super.key,
    required this.opacity,
    this.alwaysIncludeSemantics = false,
    this.child,
  });
  final Animation<double> opacity;
  final bool alwaysIncludeSemantics;
  final Widget? child;
  @override
  Widget build(BuildContext context) => _Moving<double>(
    animation: opacity,
    css: (value) => {'opacity': cssNum(value)},
    rest: 1,
    child: child,
  );
}

/// [child] moved by shares of its own size.
class FractionalTranslation extends StatelessWidget {
  const FractionalTranslation({
    super.key,
    required this.translation,
    this.transformHitTests = true,
    this.child,
  });
  final Offset translation;
  final bool transformHitTests;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Merge(
    css: translation == Offset.zero
        ? const {}
        : {
            'translate':
                '${cssNum(translation.dx * 100)}% ${cssNum(translation.dy * 100)}%',
          },
    child: child ?? const Dom(),
  );
}

class SlideTransition extends StatelessWidget {
  const SlideTransition({
    super.key,
    required this.position,
    this.textDirection,
    this.transformHitTests = true,
    this.child,
  });
  final Animation<Offset> position;
  final TextDirection? textDirection;
  final bool transformHitTests;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final side = textDirection == TextDirection.rtl ? -100 : 100;
    return _Moving<Offset>(
      animation: position,
      // By the box's own size, as in Flutter; apart from `transform`, which
      // the child may use itself.
      css: (value) => {
        'translate': '${cssNum(value.dx * side)}% ${cssNum(value.dy * 100)}%',
      },
      rest: Offset.zero,
      child: child,
    );
  }
}

class ScaleTransition extends StatelessWidget {
  const ScaleTransition({
    super.key,
    required this.scale,
    this.alignment = Alignment.center,
    this.child,
  });
  final Animation<double> scale;
  final Alignment alignment;
  final Widget? child;
  @override
  Widget build(BuildContext context) => _Moving<double>(
    animation: scale,
    css: (value) => {
      'scale': cssNum(value),
      'transform-origin':
          '${cssNum((alignment.x + 1) * 50)}% '
          '${cssNum((alignment.y + 1) * 50)}%',
    },
    rest: 1,
    child: child,
  );
}

/// How many steps of a run the browser is given.
const _steps = 30;

class _Moving<T> extends StatefulWidget {
  const _Moving({
    required this.animation,
    required this.css,
    required this.rest,
    this.child,
  });
  final Animation<T> animation;
  final Css Function(T value) css;

  /// The value that changes nothing, and so is not written.
  final T rest;
  final Widget? child;
  @override
  State<_Moving<T>> createState() => _MovingState<T>();
}

class _MovingState<T> extends State<_Moving<T>> {
  /// The run the browser plays now, and what stops it.
  AnimationRun? _run;
  Object? _playing;

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_moved);
    widget.animation.addStatusListener(_turned);
  }

  @override
  void didUpdateWidget(_Moving<T> old) {
    super.didUpdateWidget(old);
    if (old.animation == widget.animation) return;
    old.animation
      ..removeListener(_moved)
      ..removeStatusListener(_turned);
    widget.animation
      ..addListener(_moved)
      ..addStatusListener(_turned);
  }

  @override
  void dispose() {
    widget.animation
      ..removeListener(_moved)
      ..removeStatusListener(_turned);
    _stop();
    super.dispose();
  }

  void _moved() {
    final run = widget.animation.source?.run;
    if (run == null || !identical(run, _run)) setState(() {});
  }

  void _turned(AnimationStatus status) => setState(() {});

  void _stop() {
    if (_playing case final playing?) dom.stopPlaying(playing);
    _playing = _run = null;
  }

  /// Runs once the page shows what was just built.
  void _settle(Duration _) {
    if (!mounted) return;
    final animation = widget.animation;
    final run = animation.source?.run;
    if (identical(run, _run)) return;
    final element = domOf?.call(context);
    _stop();
    if (run == null || element == null) return;
    _run = run;
    final every = run.every;
    // One that never ends moves nothing while motion is turned off.
    if (every != null && reducedMotion()) return;
    final length = every ?? run.lasts;
    _playing = dom.play(
      element,
      [
        for (var i = 0; i <= _steps; i++)
          widget.css(animation.sample(run.at(length * i / _steps))),
      ],
      length,
      run.elapsed,
      forever: every != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.animation.value;
    if (!identical(widget.animation.source?.run, _run))
      SchedulerBinding.instance.addPostFrameCallback(_settle);
    return Merge(
      css: value == widget.rest ? const {} : widget.css(value),
      child: widget.child ?? const Dom(),
    );
  }
}
