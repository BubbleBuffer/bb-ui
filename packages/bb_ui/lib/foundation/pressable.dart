// Pressable: the one base for controls the person taps or presses.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icon_motion.dart';
import '../icons/icons.dart';
import 'hover.dart';
import 'motion_values.dart';
import '../tokens.dart';
import '../menus/tooltip.dart';
import 'touch_area.dart';

/// The state a [Pressable] hands its builder.
class PressableState {
  const PressableState({
    required this.enabled,
    required this.hovered,
    required this.selected,
    required this.busy,
  });

  /// Whether an enabled Action answers the intent and the control is not
  /// busy.
  final bool enabled;

  /// Whether a pointer is over the control.
  final bool hovered;

  /// Whether the control is selected.
  final bool selected;

  /// Whether the control is busy: told so, or still running its [Run].
  final bool busy;
}

/// The one base for a control the person taps or presses. It resolves [intent]
/// through `Actions`, owns disabled and busy state, the [Hover] surface, the
/// [ControlMark] tools read, the optional [AppTooltip], the single button
/// [Semantics] node and, on touch, the [TouchArea] target size. Its [builder]
/// receives the resolved [PressableState] and only decides the look.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.intent,
    required this.control,
    required this.builder,
    this.controlKey,
    this.label,
    this.semanticLabel,
    this.tooltip,
    this.shortcut,
    this.command,
    this.icon,
    this.isValue = false,
    this.selected = false,
    this.selectable = false,
    this.expanded,
    this.toggled,
    this.busy = false,
    this.touchTarget = true,
    this.enabled = true,
    this.wrapHandler,
    this.radius = Radii.md,
    this.borderRadius,
    this.padding = EdgeInsets.zero,
    this.selectedColor,
    this.hoverColor,
    this.background,
    this.hoverBackground,
    this.pressedBackground,
    this.border,
    this.depth = 0,
    this.held = false,
    this.patch,
    this.shadow,
    this.hoverShadow,
    this.lift = 1,
    this.focusNode,
    this.onLongPress,
    this.onSecondaryTap,
  });

  /// What a tap does. Null is read-only: never enabled, and plain content to
  /// a screen reader. A [Run] whose function returns a future makes the
  /// control busy until that is done.
  final Intent? intent;

  /// The public widget drawing this control, for [ControlMark].
  final Type control;

  /// Builds the look from the resolved [PressableState].
  final Widget Function(BuildContext, PressableState) builder;

  /// Forwarded to [ControlMark] as the control's key.
  final Key? controlKey;

  /// Visible label, for [ControlMark].
  final String? label;

  /// Replaces the child's semantics when set.
  final String? semanticLabel;

  /// Tooltip text.
  final String? tooltip;

  /// Shortcut hint shown in the tooltip.
  final String? shortcut;

  /// The registered command the control runs; the tooltip shows its shortcut.
  final String? command;

  /// The glyph for [ControlMark].
  final Ico? icon;

  /// Whether the control shows a value, for [ControlMark].
  final bool isValue;

  /// Whether the control is selected.
  final bool selected;

  /// Whether the control is one of several to choose from, so a screen reader
  /// also hears that it is not [selected].
  final bool selectable;

  /// For a control that opens and closes something: whether it is open now,
  /// for semantics.
  final bool? expanded;

  /// For a control that switches something on and off: whether it is on now,
  /// for semantics.
  final bool? toggled;

  /// Whether the control is busy; a busy control is disabled.
  final bool busy;

  /// Whether touch density gives the control a target-sized hit area. False
  /// for rows that are already tall.
  final bool touchTarget;

  /// Whether the control is enabled. When false the control is disabled even
  /// if an Action answers [intent]. For the kit's own wrappers.
  final bool enabled;

  /// Turns the resolved handler into the one a tap runs. For the kit's own
  /// wrappers: `MenuItem.closesMenu` closes the menu around the action.
  final VoidCallback Function(VoidCallback handler)? wrapHandler;

  final double radius;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;
  final Color? selectedColor,
      hoverColor,
      background,
      hoverBackground,
      pressedBackground;
  final BoxBorder? border;

  /// See [Hover.depth], [Hover.held] and [Hover.patch].
  final double depth;
  final bool held;
  final Color? patch;
  final List<BoxShadow>? shadow, hoverShadow;
  final double lift;
  final FocusNode? focusNode;
  final VoidCallback? onLongPress, onSecondaryTap;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  final _presses = ValueNotifier(0);
  final _failures = ValueNotifier(0);
  bool _running = false;

  void _run(Run intent) {
    final FutureOr<void> work;
    try {
      work = intent.run!();
    } catch (_) {
      _failures.value++;
      rethrow;
    }
    if (work is! Future<void> || !mounted) return;
    setState(() => _running = true);
    void done() {
      if (mounted) setState(() => _running = false);
    }

    work.then(
      (_) => done(),
      onError: (Object error, StackTrace stack) {
        done();
        if (mounted) _failures.value++;
        // An error goes on to the zone, as from any async handler.
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  @override
  void dispose() {
    _presses.dispose();
    _failures.dispose();
    super.dispose();
  }

  void _setHovered(bool hovered) {
    if (hovered == _hovered) return;
    setState(() => _hovered = hovered);
  }

  @override
  Widget build(BuildContext context) {
    final intent = widget.intent;
    final lookup = switch (intent) {
      _ when !widget.enabled => null,
      Run(run: _?) => () => _run(intent),
      _ => intentHandler(context, intent),
    };
    final busy = widget.busy || _running;
    final wrapped = lookup == null
        ? null
        : widget.wrapHandler?.call(lookup) ?? lookup;
    final handler = wrapped == null
        ? null
        : () {
            _presses.value++;
            wrapped();
          };
    final enabled = handler != null && !busy;
    final tip = widget.tooltip;
    // ControlMark's identifier already introduces the button's node when it
    // has an id; a second container here would split the button into two.
    final marked = ControlMark.identifierOf(widget.controlKey, intent) != null;
    Widget surface({bool failed = false}) => Semantics(
      container: !marked,
      value: failed ? 'Failed' : null,
      // Read-only content is not a disabled button.
      button: widget.intent != null,
      enabled: widget.intent != null ? enabled : null,
      selected: widget.selected || widget.selectable ? widget.selected : null,
      expanded: widget.expanded,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      // Hover already supplies the tap action when child semantics are kept;
      // a second one would conflict and split the button into two nodes.
      onTap: enabled && widget.semanticLabel != null ? handler : null,
      child: Hover(
        onTap: enabled ? handler : null,
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        selected: widget.selected,
        onHoverChanged: _setHovered,
        radius: widget.radius,
        borderRadius: widget.borderRadius,
        padding: widget.padding,
        selectedColor: widget.selectedColor,
        hoverColor: widget.hoverColor,
        background: widget.background,
        hoverBackground: widget.hoverBackground,
        pressedBackground: widget.pressedBackground,
        border: widget.border,
        depth: widget.depth,
        held: widget.held || _running,
        patch: widget.patch,
        shadow: widget.shadow,
        hoverShadow: widget.hoverShadow,
        lift: widget.lift,
        focusNode: widget.focusNode,
        onLongPress: enabled ? widget.onLongPress : null,
        onSecondaryTap: enabled ? widget.onSecondaryTap : null,
        child: PressCue(
          presses: _presses,
          child: widget.builder(
            context,
            PressableState(
              enabled: enabled,
              hovered: _hovered,
              selected: widget.selected,
              busy: busy,
            ),
          ),
        ),
      ),
    );
    final shown = intent is Run
        ? _FailCue(
            failures: _failures,
            borderRadius:
                widget.borderRadius ?? BorderRadius.circular(widget.radius),
            builder: (failed) => surface(failed: failed),
          )
        : surface();
    final target = context.metrics.target.height;
    final hit = widget.touchTarget && context.touch
        ? TouchArea(minHeight: target, minWidth: target, child: shown)
        : shown;
    final tipped = tip != null && Overlay.maybeOf(context) != null
        ? AppTooltip(
            label: tip,
            shortcut: widget.shortcut,
            command: widget.command,
            child: hit,
          )
        : hit;
    return ControlMark(
      intent: widget.intent,
      control: widget.control,
      controlKey: widget.controlKey,
      isValue: widget.isValue,
      enabled: enabled,
      label: widget.label,
      tooltip: widget.tooltip,
      semanticLabel: widget.semanticLabel,
      icon: widget.icon,
      child: tipped,
    );
  }
}

/// Says that a [Run] failed: the control shakes and wears a danger outline for
/// a moment. With reduced motion it only wears the outline.
class _FailCue extends StatefulWidget {
  const _FailCue({
    required this.failures,
    required this.borderRadius,
    required this.builder,
  });
  final ValueNotifier<int> failures;
  final BorderRadius borderRadius;
  final Widget Function(bool failed) builder;

  @override
  State<_FailCue> createState() => _FailCueState();
}

class _FailCueState extends State<_FailCue>
    with SingleTickerProviderStateMixin {
  static const _outline = 0, _shake = 1;
  late final MotionValues _values = MotionValues(this, [0, 0])
    ..addListener(_moved);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.failures.addListener(_play);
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
