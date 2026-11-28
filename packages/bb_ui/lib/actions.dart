// Intents and Actions: how a control says what it does. A command control
// (a button, a menu row) takes an `Intent`; a value control (a toggle, a
// segmented bar) takes a function from the new value to an `Intent`. The
// control looks the Intent up through `Actions`: with an enabled Action it
// runs it on a tap, without one it draws itself disabled.
//
// This file also holds the behaviours a component can carry itself: an app
// turns one on by placing the matching wrapper, not by writing the Action.

import 'package:flutter/widgets.dart';

import 'icons.dart';
import 'palette/palette_command.dart';
import 'palette/show_command_palette.dart';

const _defaultMinZoom = 0.1;
const _defaultMaxZoom = 16.0;
const _defaultZoomStep = 1.25;
const _defaultZoomReset = 1.0;
const _zoomEpsilon = 1e-6;

/// The callback that runs [intent] through the nearest enabled Action above
/// [context], or null when there is no [intent] or no such Action. Controls
/// call it in `build` and draw themselves disabled on null.
VoidCallback? intentHandler(BuildContext context, Intent? intent) =>
    intent == null ? null : Actions.handler<Intent>(context, intent);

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
/// layout, painting or semantics; `bb_ui_testing`'s control inventory reads it.
///
/// [intent] is the Intent a tap runs (null for a read-only control, which the
/// inventory skips). A value control ([isValue]) passes the Intent built from
/// the value it shows or would produce next. [control] and
/// [controlKey] name the widget that placed the mark.
class ControlMark extends InheritedWidget {
  const ControlMark({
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
    required super.child,
  });

  final Intent? intent;
  final Type control;
  final Key? controlKey;
  final bool isValue, enabled;
  final String? label, tooltip, semanticLabel;
  final Ico? icon;

  @override
  bool updateShouldNotify(ControlMark oldWidget) => false;
}

/// Makes Flutter's [DismissIntent] close the route [child] is in. bb_ui's
/// modal, sheet, popover and palette routes place it, so a close button
/// (`IconBtn(intent: DismissIntent())`) inside them works as is.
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

/// Opens the command palette over [CommandPaletteActions]' `commands`.
class OpenCommandPaletteIntent extends Intent {
  const OpenCommandPaletteIntent();
}

/// Answers [OpenCommandPaletteIntent] by showing the command palette for
/// [commands] and, when the person runs one, invoking its
/// [PaletteCommand.intent] from where the open was asked for. Bind a key to
/// the Intent with `Shortcuts`; closing needs nothing (Escape, or
/// `DismissIntent`).
class CommandPaletteActions extends StatelessWidget {
  const CommandPaletteActions({
    super.key,
    required this.commands,
    required this.child,
  });
  final List<PaletteCommand> commands;
  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {OpenCommandPaletteIntent: _OpenPalette(commands, context)},
    child: child,
  );
}

class _OpenPalette extends ContextAction<OpenCommandPaletteIntent> {
  _OpenPalette(this.commands, this.home);
  final List<PaletteCommand> commands;
  final BuildContext home;

  @override
  Object? invoke(OpenCommandPaletteIntent intent, [BuildContext? context]) =>
      _open(context ?? home);

  Future<void> _open(BuildContext from) async {
    final picked = await showCommandPalette(from, commands: commands);
    if (picked != null && from.mounted) picked.invoke(from);
  }
}
