// What a control needs while its action is at work: which Run is running,
// and the look of one that failed.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../tokens.dart';
import 'motion_values.dart';

/// Runs a control's actions and knows which are still at work. A control owns
/// one, rebuilds when it notifies, and shows [failures] with a [FailCue].
class RunTracker extends ChangeNotifier {
  final _working = <Run>[];

  /// What the control does now: another action's failure does not count. Null
  /// for a control with one action per value, which shows them all.
  Intent? current;

  /// Counts the actions that failed.
  final failures = ValueNotifier<int>(0);
  bool _disposed = false;

  /// Whether any action is still at work.
  bool get running => _working.isNotEmpty;

  /// Whether the action of [intent] is still at work. A [Run] with another
  /// [Run.id] is another action; without ids the control has only one.
  bool runs(Intent? intent) => _working.any((run) => sameRun(run, intent));

  /// The callback a tap calls for [intent], or null when it is disabled. A
  /// [Run] is followed until its future is done; one that does not wait counts
  /// as at work never, and only its failure shows.
  VoidCallback? handler(BuildContext context, Intent? intent) =>
      intent is Run && intent.run != null
      ? () => _start(intent)
      : intentHandler(context, intent);

  void _start(Run intent) {
    final FutureOr<void> work;
    try {
      work = intent.run!();
    } catch (_) {
      if (!_disposed) failures.value++;
      rethrow;
    }
    if (work is! Future<void> || _disposed) return;
    if (intent.waits) {
      _working.add(intent);
      notifyListeners();
    }
    void done() {
      if (_disposed || !intent.waits) return;
      _working.removeWhere((run) => identical(run, intent));
      notifyListeners();
    }

    work.then(
      (_) => done(),
      onError: (Object error, StackTrace stack) {
        done();
        if (!_disposed && sameRun(intent, current)) failures.value++;
        // An error goes on to the zone, as from any async handler.
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  @override
  void dispose() {
    _disposed = true;
    failures.dispose();
    super.dispose();
  }
}

/// Whether [a] and [b] can be one action: they are not when both are a [Run]
/// with an id and the ids differ.
bool sameRun(Intent? a, Intent? b) =>
    a is! Run || b is! Run || a.id == null || b.id == null || a.id == b.id;

/// Says that a [Run] failed: the control shakes and wears a danger outline for
/// a moment. With reduced motion it only wears the outline.
class FailCue extends StatefulWidget {
  const FailCue({
    super.key,
    required this.failures,
    this.action,
    required this.borderRadius,
    required this.builder,
  });
  final ValueNotifier<int> failures;

  /// What the control does now; the cue of another action's failure ends.
  final Intent? action;
  final BorderRadius borderRadius;
  final Widget Function(bool failed) builder;

  @override
  State<FailCue> createState() => _FailCueState();
}

class _FailCueState extends State<FailCue> with SingleTickerProviderStateMixin {
  static const _outline = 0, _shake = 1;
  late final MotionValues _values = MotionValues(this, [0, 0])
    ..addListener(_moved);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.failures.addListener(_play);
  }

  @override
  void didUpdateWidget(FailCue old) {
    super.didUpdateWidget(old);
    if (!_failed || sameRun(old.action, widget.action)) return;
    _values.removeListener(_moved);
    _values
      ..jump(_outline, 0)
      ..jump(_shake, 0)
      ..addListener(_moved);
    _failed = false;
  }

  void _moved() {
    final failed = _values[_outline] > 0;
    if (failed != _failed) setState(() => _failed = failed);
  }

  void _play() {
    _values
      ..jump(_outline, 1)
      ..to(
        _outline,
        0,
        const Move.ease(Motion.standard, Motion.ease),
        delay: Motion.failure,
      );
    if (MediaQuery.disableAnimationsOf(context)) return;
    _values
      ..jump(_shake, 1)
      ..to(_shake, 0, const Move.spring(Blocks.failSpring));
  }

  @override
  void dispose() {
    widget.failures.removeListener(_play);
    _values.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _values,
    child: widget.builder(_failed),
    builder: (context, child) {
      final shown = _values[_outline];
      return Transform.translate(
        offset: Offset(_values[_shake] * Blocks.failShift, 0),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BlockDecoration(
            borderRadius: widget.borderRadius,
            border: shown > 0
                ? Border.all(
                    color: context.colors.palette.dangerInk.withValues(
                      alpha: shown.clamp(0, 1),
                    ),
                    width: Stroke.bold,
                  )
                : null,
          ),
          child: child,
        ),
      );
    },
  );
}
