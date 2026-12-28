// Intents and Actions: how a control says what it does. A command control
// (a button, a menu row) takes an `Intent`; a value control (a toggle, a
// segmented bar) takes a function from the new value to an `Intent`. The
// control looks the Intent up through `Actions`: with an enabled Action it
// runs it on a tap, without one it draws itself disabled. A [Run] carries its
// own function and needs no Action.
//
// This file also holds the behaviours a component can carry itself: an app
// turns one on by placing the matching wrapper, not by writing the Action.

import 'dart:async' show FutureOr;

import 'package:flutter/foundation.dart'
    show
        DiagnosticPropertiesBuilder,
        DiagnosticsProperty,
        IterableProperty,
        listEquals;
import 'package:flutter/widgets.dart';

import 'icons/icons.dart';

const _defaultMinZoom = 0.1;
const _defaultMaxZoom = 16.0;
const _defaultZoomStep = 1.25;
const _defaultZoomReset = 1.0;
const _zoomEpsilon = 1e-6;

/// The callback that runs [intent] through the nearest enabled Action above
/// [context], or null when there is no [intent] or no such Action. Controls
/// call it in `build` and draw themselves disabled on null.
///
/// Inside a route that carries a [RouteOpener] (bb_ui's popover, modal panel
/// and sheet routes), an Action placed inside the route for the Intent is the
/// answer, enabled or not: a disabled one disables the control. An Intent
/// that no Action inside the route answers (Actions above the navigator do not
/// count as inside) is looked up again from the context that opened the route.
/// A [PickIntent] that nothing inside the route answers pops a popover with
/// the value, ahead of the opener lookup.
///
/// A [Run] answers itself: the callback is its own function.
VoidCallback? intentHandler(BuildContext context, Intent? intent) =>
    switch (intent) {
      null => null,
      Run(:final run) => run,
      _ => _handler(context, intent, pick: true),
    };

VoidCallback? _handler(
  BuildContext context,
  Intent intent, {
  required bool pick,
}) {
  final route = RouteOpener.maybeOf(context);
  // Registers the dependency on the nearest Actions either way.
  final own = Actions.handler<Intent>(context, intent);
  if (route == null) return own;
  final inRoute = _actionInRoute(context, intent);
  if (inRoute != null) {
    return (inRoute is ContextAction<Intent>
            ? inRoute.isEnabled(intent, context)
            : inRoute.isEnabled(intent))
        ? own
        : null;
  }
  if (pick && route.answersPick && intent is PickIntent<Object?>) {
    return () => Navigator.of(context).pop(intent.value);
  }
  final opener = route.opener;
  // With the opener gone, only an Action above the navigator can answer.
  if (!opener.mounted) return own;
  final fromOpener = _handler(opener, intent, pick: false);
  if (fromOpener == null) return null;
  // The opener can go without this route rebuilding, so ask again on the tap.
  return () => opener.mounted ? fromOpener() : own?.call();
}

/// Like [intentHandler], but the callback keeps working after [context] is
/// gone, and no longer asks whether the Action is enabled. For what has to be
/// finished once it has begun, such as letting go of a held key. For the kit's
/// own controls.
VoidCallback? lastingHandler(BuildContext context, Intent? intent) {
  if (intent == null) return null;
  if (intent is Run) return intent.run;
  final route = RouteOpener.maybeOf(context);
  final inRoute = route == null ? null : _actionInRoute(context, intent);
  if (inRoute == null && route != null && route.opener.mounted) {
    return lastingHandler(route.opener, intent);
  }
  final action = inRoute ?? Actions.maybeFind<Intent>(context, intent: intent);
  if (action == null) return null;
  return () => const ActionDispatcher().invokeAction(action, intent);
}

// The Action for [intent]'s type that an Actions widget between [context] and
// the nearest RouteOpener holds: one the route itself placed.
Action<Intent>? _actionInRoute(BuildContext context, Intent intent) {
  Action<Intent>? found;
  context.visitAncestorElements((e) {
    final w = e.widget;
    if (w is RouteOpener) return false;
    if (w is Actions) {
      found = w.actions[intent.runtimeType];
      return found == null;
    }
    return true;
  });
  return found;
}

/// The callback a value control calls with a new value: it builds the Intent
/// for that value with [intent] and runs it. Null (disabled) when there is no
/// [intent] or no enabled Action for the Intent built from [probe], the value
/// the control currently shows or would produce next.
ValueChanged<T>? valueHandler<T>(
  BuildContext context,
  Intent Function(T value)? intent,
  T probe,
) {
  if (intent == null || intentHandler(context, intent(probe)) == null) {
    return null;
  }
  return (value) => intentHandler(context, intent(value))?.call();
}

/// How a control tells tools what it does: a pass-through widget a control
/// that takes an `intent` places around what it builds. It adds nothing to
/// layout or painting; `bb_ui_testing`'s control inventory reads it. For
/// semantics it sets the node's `identifier` (see below) and nothing else.
///
/// The identifier is [controlKey] when that is a `ValueKey<String>`, else the
/// type name of [intent] (a [Run] has none, so give its control a key); tools such as `bb_agent` use it as the stable id of
/// the control.
///
/// [intent] is the Intent a tap runs (null for a read-only control, which the
/// inventory skips). A value control ([isValue]) passes the Intent built from
/// the value it shows or would produce next. [control] and
/// [controlKey] name the widget that placed the mark.
class ControlMark extends InheritedWidget {
  ControlMark({
    super.key,
    required this.intent,
    required this.control,
    this.controlKey,
    this.isValue = false,
    this.enabled = true,
    this.label,
    this.tooltip,
    this.semanticLabel,
    this.icon,
    required Widget child,
  }) : super(child: _identified(child, controlKey, intent));

  // The Semantics identifier is the agent-facing id of the control: its
  // `ValueKey<String>` when it has one, else the Intent's type name. It adds
  // no node of its own; it merges into the control's semantics node.
  static Widget _identified(Widget child, Key? key, Intent? intent) {
    final id = identifierOf(key, intent);
    return id == null ? child : Semantics(identifier: id, child: child);
  }

  /// The identifier a control with this key and Intent gets, or null: every
  /// [Run] is of one type, which names nothing.
  static String? identifierOf(Key? key, Intent? intent) => switch (key) {
    ValueKey<String>(:final value) => value,
    _ => intent is Run ? null : intent?.runtimeType.toString(),
  };

  final Intent? intent;
  final Type control;
  final Key? controlKey;
  final bool isValue, enabled;
  final String? label, tooltip, semanticLabel;
  final Ico? icon;

  @override
  bool updateShouldNotify(ControlMark oldWidget) => false;
}

/// An Intent with value equality: two of the same runtime type are `==` when
/// their [props] are. Extend it and list the fields, instead of writing
/// `==` and `hashCode` by hand:
///
/// ```dart
/// class OpenFileIntent extends ValueIntent {
///   const OpenFileIntent(this.path);
///   final String path;
///   @override
///   List<Object?> get props => [path];
/// }
/// ```
///
/// Equal Intents are one action to tools such as the control inventory, so
/// `OpenFileIntent('a')` on two controls is a duplicate and `OpenFileIntent('b')`
/// is another action.
abstract class ValueIntent extends Intent {
  const ValueIntent();

  /// The values that make two Intents of one type equal.
  List<Object?> get props;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ValueIntent &&
          other.runtimeType == runtimeType &&
          listEquals(props, other.props);

  @override
  int get hashCode => Object.hash(runtimeType, Object.hashAll(props));

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(IterableProperty<Object?>('props', props));
  }
}

/// Runs a function, for a control whose action nothing else needs to name:
///
/// ```dart
/// Button.primary(label: 'Save', intent: Run(save))
/// Toggle(value: on, intent: (value) => Run(() => setOn(value)))
/// ```
///
/// It needs no Action above the control. A null [run] draws the control
/// disabled. While a [run] that returns a future is at work, the control shows
/// busy and ignores taps; if it fails, the control says so.
///
/// Two of them are equal when their functions are. A function written in
/// `build` is a new one each time, so give the action an [id] where it matters
/// that it is still the same one: a control that shows another item after a
/// rebuild, or two controls for one action.
///
/// ```dart
/// Button(label: 'Download', intent: Run(() => download(file), id: file.path))
/// ```
///
/// With an [id] two are equal when the ids are, whatever the function, and a
/// tap runs the newest function. A control whose id changed while the old
/// action was at work is free again. In a toggle or a select, put the value in
/// the id: `(value) => Run(() => setOn(value), id: ('wifi', value))`.
///
/// Write an Intent of your own instead when a shortcut or the command palette
/// runs the same action, or when something above the control decides whether
/// it can run.
class Run extends Intent {
  const Run(this.run, {this.id}) : waits = true;

  /// Opens a panel, a dialog or a menu, whose future is done only when it
  /// closes again. The control does not show busy and keeps taking taps, but it
  /// still says so when [run] fails, and the error still reaches the app.
  ///
  /// ```dart
  /// Button.secondary(label: 'Rename', intent: Run.open(() => showRename(context)))
  /// ```
  const Run.open(this.run, {this.id}) : waits = false;

  final FutureOr<void> Function()? run;

  /// Whether the control is busy until the future of [run] is done.
  final bool waits;

  /// Names the action, so it stays the same one across rebuilds.
  final Object? id;

  @override
  bool operator ==(Object other) =>
      other is Run &&
      other.waits == waits &&
      other.id == id &&
      (id != null || other.run == run);

  @override
  int get hashCode => Object.hash(Run, waits, id ?? run);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    if (id != null) properties.add(DiagnosticsProperty<Object>('id', id));
  }
}

/// Goes to [uri]: a link's Intent. The app answers it with an Action, usually
/// one that hands the address to the system.
class OpenLinkIntent extends ValueIntent {
  const OpenLinkIntent(this.uri);
  final Uri uri;

  @override
  List<Object?> get props => [uri];
}

/// Picks [value]. Inside a popover opened with `showPopover`, a control whose
/// Intent is a `PickIntent` closes the popover with [value] as its result, so
/// `MenuItem(intent: PickIntent(color))` needs no Action of the app's. An
/// Action for the Intent inside the route answers instead.
class PickIntent<T> extends ValueIntent {
  const PickIntent(this.value);
  final T value;

  @override
  List<Object?> get props => [value];
}

/// Marks the content of a route as opened from [opener]. bb_ui's popover,
/// modal panel and sheet routes place it; an Intent that nothing inside the
/// route answers is then looked up at the [opener], so a control in the route
/// finds the Actions the opener sees. An [opener] that is no longer mounted
/// answers nothing (the control is disabled). Place it in your own route for
/// the same.
class RouteOpener extends InheritedWidget {
  const RouteOpener({
    super.key,
    required this.opener,
    this.answersPick = false,
    required super.child,
  });

  /// The context that opened the route.
  final BuildContext opener;

  /// Whether the route pops with the value of a [PickIntent] that nothing
  /// else answers.
  final bool answersPick;

  /// The nearest marker above [context], or null.
  static RouteOpener? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RouteOpener>();

  @override
  bool updateShouldNotify(RouteOpener oldWidget) => false;
}

/// An Action that runs a closure with the Intent and the context that invoked
/// it, so a local command needs no Action class of its own:
///
/// ```dart
/// Actions(
///   actions: {
///     RenameIntent: IntentAction<RenameIntent>(
///       (intent, context) => rename(intent.id),
///       enabled: (intent) => canRename(intent.id),
///     ),
///   },
///   child: ...
/// )
/// ```
///
/// A control sending an Intent this Action answers draws disabled while
/// [enabled] returns false. The guard is asked again whenever the controls
/// below rebuild with the Action (an Action made in `build` is a new one on
/// each rebuild). Without [enabled] the Action is always enabled.
class IntentAction<T extends Intent> extends ContextAction<T> {
  IntentAction(this.run, {this.enabled});

  /// What the Action does, given the Intent and the context it was invoked
  /// from.
  final void Function(T intent, BuildContext context) run;

  /// Whether the Action is enabled for an Intent.
  final bool Function(T intent)? enabled;

  @override
  bool isEnabled(T intent, [BuildContext? context]) =>
      enabled?.call(intent) ?? true;

  @override
  Object? invoke(T intent, [BuildContext? context]) {
    if (context != null) run(intent, context);
    return null;
  }
}

/// Makes Flutter's [DismissIntent] close the route [child] is in. bb_ui's
/// modal, sheet, popover and palette routes place it, so a close button
/// (`Button.icon(Ico.close, intent: DismissIntent())`) inside them works as is.
class RouteDismissActions extends StatelessWidget {
  const RouteDismissActions({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      DismissIntent: CallbackAction<DismissIntent>(
        onInvoke: (_) => Navigator.of(context).maybePop(),
      ),
    },
    child: child,
  );
}

/// Hides [child] when a [DismissIntent] reaches it, for a message the person
/// can close. Give the `NoticeBanner` inside `intent: DismissIntent()`; its
/// close button then hides it, and [onDismissed] tells the app.
class DismissScope extends StatefulWidget {
  const DismissScope({super.key, required this.child, this.onDismissed});
  final Widget child;

  /// Called once the child is hidden.
  final VoidCallback? onDismissed;

  @override
  State<DismissScope> createState() => _DismissScopeState();
}

class _DismissScopeState extends State<DismissScope> {
  bool _dismissed = false;

  late final Map<Type, Action<Intent>> _actions = {
    DismissIntent: CallbackAction<DismissIntent>(
      onInvoke: (_) {
        setState(() => _dismissed = true);
        widget.onDismissed?.call();
        return null;
      },
    ),
  };

  @override
  Widget build(BuildContext context) => Actions(
    actions: _actions,
    child: _dismissed ? const SizedBox.shrink() : widget.child,
  );
}

/// Zooms in by one step. See [ZoomActions].
class ZoomInIntent extends Intent {
  const ZoomInIntent();
}

/// Zooms out by one step. See [ZoomActions].
class ZoomOutIntent extends Intent {
  const ZoomOutIntent();
}

/// Sets the zoom back to its reset value. See [ZoomActions].
class ZoomResetIntent extends Intent {
  const ZoomResetIntent();
}

/// Sets the zoom to the value that fits the content. See [ZoomActions].
class ZoomFitIntent extends Intent {
  const ZoomFitIntent();
}

/// Answers [ZoomInIntent], [ZoomOutIntent] and [ZoomResetIntent] (and
/// [ZoomFitIntent] when [fit] is set) by changing [zoom], so a `ZoomControl`
/// below it works with no further code. Zooming in and out is multiplicative
/// by [step] and stops at [min] and [max]; those Actions are disabled there.
class ZoomActions extends StatelessWidget {
  const ZoomActions({
    super.key,
    required this.zoom,
    required this.child,
    this.min = _defaultMinZoom,
    this.max = _defaultMaxZoom,
    this.step = _defaultZoomStep,
    this.reset = _defaultZoomReset,
    this.fit,
  }) : assert(min < max),
       assert(step > 1);

  /// The zoom factor the app shows; `1.0` is 100%.
  final ValueNotifier<double> zoom;
  final double min, max;

  /// The factor one zoom-in step multiplies by (zoom-out divides by it).
  final double step;

  /// The zoom [ZoomResetIntent] sets.
  final double reset;

  /// The zoom that fits the content, asked for when [ZoomFitIntent] runs.
  /// Without it there is no Action for [ZoomFitIntent].
  final double Function()? fit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final fitTo = fit;
    return Actions(
      actions: {
        ZoomInIntent: _ZoomAction<ZoomInIntent>(
          zoom,
          min,
          max,
          (v) => v * step,
          movesOnly: true,
        ),
        ZoomOutIntent: _ZoomAction<ZoomOutIntent>(
          zoom,
          min,
          max,
          (v) => v / step,
          movesOnly: true,
        ),
        ZoomResetIntent: _ZoomAction<ZoomResetIntent>(
          zoom,
          min,
          max,
          (_) => reset,
        ),
        if (fitTo != null)
          ZoomFitIntent: _ZoomAction<ZoomFitIntent>(
            zoom,
            min,
            max,
            (_) => fitTo(),
          ),
      },
      child: child,
    );
  }
}

class _ZoomAction<T extends Intent> extends Action<T> {
  _ZoomAction(
    this.zoom,
    this.min,
    this.max,
    this.target, {
    this.movesOnly = false,
  });
  final ValueNotifier<double> zoom;
  final double min, max;
  final double Function(double current) target;

  /// Enabled only while it would change the zoom (not at [min] or [max]).
  final bool movesOnly;

  double get _next => target(zoom.value).clamp(min, max).toDouble();

  @override
  bool isEnabled(T intent, [BuildContext? context]) =>
      !movesOnly || (_next - zoom.value).abs() > _zoomEpsilon;

  @override
  Object? invoke(T intent) {
    zoom.value = _next;
    return null;
  }
}
