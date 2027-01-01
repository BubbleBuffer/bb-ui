// Pressable: the one base for controls the person taps or presses.

import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icon_motion.dart';
import '../icons/icons.dart';
import 'hover.dart';
import 'run_tracker.dart';
import '../tokens.dart';
import '../menus/tooltip.dart';
import 'touch_area.dart';

/// The state a [Pressable] hands its builder.
class PressableState {
  const PressableState({
    required this.enabled,
    required this.hovered,
    required this.focused,
    required this.selected,
    required this.busy,
  });

  /// Whether an enabled Action answers the intent and the control is not
  /// busy.
  final bool enabled;

  /// Whether a pointer is over the control.
  final bool hovered;

  /// Whether the keyboard focus is shown on the control.
  final bool focused;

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
    this.link = false,
    this.selectable = false,
    this.expanded,
    this.toggled,
    this.checked,
    this.oneOfMany = false,
    this.linkUrl,
    this.busy = false,
    this.touchTarget = true,
    this.wideTarget = true,
    this.reachTarget = false,
    this.enabled = true,
    this.wrapHandler,
    this.choose,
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

  /// Whether the control is a link that acts here, with no address.
  /// [linkUrl] is where a link leads.
  final bool link;

  /// Whether the control is one of several to choose from, so a screen reader
  /// also hears that it is not [selected].
  final bool selectable;

  /// For a control that opens and closes something: whether it is open now,
  /// for semantics.
  final bool? expanded;

  /// For a control that switches something on and off: whether it is on now,
  /// for semantics.
  final bool? toggled;

  /// For a box that is checked or not: whether it is checked now. The control
  /// is then a checkbox to a screen reader, not a button.
  final bool? checked;

  /// Whether checking this one unchecks the others in its group: a radio button
  /// to a screen reader. Needs [checked].
  final bool oneOfMany;

  /// Where the control leads, when it is a link and not a button.
  final Uri? linkUrl;

  /// Whether the control is busy; a busy control is disabled, and keeps the
  /// keyboard focus.
  final bool busy;

  /// Whether touch density gives the control a target-sized hit area. False
  /// for rows that are already tall.
  final bool touchTarget;

  /// Whether that hit area has a minimum width too. False for a control that
  /// stays in line with the ones above and below it.
  final bool wideTarget;

  /// Whether that hit area takes no room and reaches past the layout box. For a
  /// control without a frame, which has to line up with the text around it.
  final bool reachTarget;

  /// Whether the control is enabled. When false the control is disabled even
  /// if an Action answers [intent]. For the kit's own wrappers.
  final bool enabled;

  /// Turns the resolved handler into the one a tap runs. For the kit's own
  /// wrappers: `MenuItem.closesMenu` closes the menu around the action.
  final VoidCallback Function(VoidCallback handler)? wrapHandler;

  /// For a control that asks first: a tap calls this with the surface's
  /// context and runs the Intent it answers with. [intent] then only says
  /// whether the control is enabled.
  final Future<Intent?> Function(BuildContext surface)? choose;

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

  /// Presses the first control below [context], as a tap on it does. Nothing
  /// happens while that is busy or disabled.
  static void pressIn(BuildContext context) {
    _PressableState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element case StatefulElement(:final _PressableState state)) {
        found = state;
      } else {
        element.visitChildElements(visit);
      }
    }

    context.visitChildElements(visit);
    found?._press?.call();
  }

  /// Does what a press on the name of a control does. [control] is a focus node
  /// around that control. A button, a switch or a checkbox is pressed. A slider,
  /// a field and a control of several parts get the focus.
  static void pressName(FocusNode control) {
    final parts = control.traversalDescendants.toList();
    if (parts.isEmpty) return;
    final only = parts.length == 1 ? parts.single.context : null;
    final pressed = only?.findAncestorStateOfType<_PressableState>();
    if (pressed != null) {
      final around = Focus.maybeOf(pressed.context, createDependency: false);
      if (around == control || (around?.ancestors.contains(control) ?? false)) {
        return pressed._press?.call();
      }
    }
    parts.first.requestFocus();
  }

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _focused = false;
  bool _hasFocus = false;
  final _presses = ValueNotifier(0);
  late final _runs = RunTracker()..addListener(_changed);

  /// The surface, for the menu [Pressable.choose] opens beside it.
  final _surface = GlobalKey();
  VoidCallback? _press;

  void _changed() => setState(() {});

  Future<void> _choose() async {
    final picked = await widget.choose!(_surface.currentContext!);
    if (picked != null && mounted) _runs.handler(context, picked)?.call();
  }

  @override
  void dispose() {
    _presses.dispose();
    _runs.dispose();
    super.dispose();
  }

  void _setHovered(bool hovered) {
    if (hovered == _hovered) return;
    setState(() => _hovered = hovered);
  }

  void _setFocused(bool focused) {
    if (focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final intent = widget.intent;
    // One action, or one for each value the control can take.
    _runs.current = widget.isValue ? null : intent;
    final answered = widget.enabled ? _runs.handler(context, intent) : null;
    final lookup = answered == null || widget.choose == null
        ? answered
        : _choose;
    final running = _runs.runs(_runs.current);
    final busy = widget.busy || running;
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
    _press = enabled ? handler : null;
    final tip = widget.tooltip;
    // ControlMark's identifier already introduces the button's node when it
    // has an id; a second container here would split the button into two.
    final marked = ControlMark.identifierOf(widget.controlKey, intent) != null;
    Widget surface({bool failed = false}) => Semantics(
      container: !marked,
      value: failed ? 'Failed' : null,
      // Read-only content is not a disabled button.
      button:
          widget.intent != null &&
          widget.checked == null &&
          widget.linkUrl == null &&
          !widget.link,
      link: widget.linkUrl != null || widget.link ? true : null,
      linkUrl: widget.linkUrl,
      inMutuallyExclusiveGroup: widget.oneOfMany ? true : null,
      enabled: widget.intent != null ? enabled : null,
      selected: widget.selected || widget.selectable ? widget.selected : null,
      expanded: widget.expanded,
      toggled: widget.toggled,
      checked: widget.checked,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      // With its own label the surface's node for focus is left out with the
      // rest below it, so the focus is said here.
      focusable: widget.semanticLabel != null
          ? enabled || (busy && handler != null)
          : null,
      focused: widget.semanticLabel != null ? _hasFocus : null,
      // Hover already supplies the tap action when child semantics are kept;
      // a second one would conflict and split the button into two nodes.
      onTap: enabled && widget.semanticLabel != null ? handler : null,
      child: Hover(
        key: widget.choose == null ? null : _surface,
        onTap: enabled ? handler : null,
        keepFocus: busy && handler != null,
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        selected: widget.selected,
        onHoverChanged: _setHovered,
        onFocusHighlightChanged: _setFocused,
        onFocusChanged: widget.semanticLabel == null
            ? null
            : (focus) => setState(() => _hasFocus = focus),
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
        held: widget.held || running,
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
              focused: _focused,
              selected: widget.selected,
              busy: busy,
            ),
          ),
        ),
      ),
    );
    final shown = intent is Run
        ? FailCue(
            failures: _runs.failures,
            action: _runs.current,
            borderRadius: pressCorners(
              context,
              widget.radius,
              widget.borderRadius,
            ),
            builder: (failed) => surface(failed: failed),
          )
        : surface();
    final target = context.metrics.target.height;
    final hit = widget.touchTarget && context.touch
        ? TouchArea(
            minHeight: target,
            minWidth: widget.wideTarget ? target : 0,
            reach: widget.reachTarget,
            child: shown,
          )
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
      // A value control is told apart by its value: two switches may both read
      // "On".
      semanticLabel: widget.isValue ? null : widget.semanticLabel,
      icon: widget.icon,
      child: tipped,
    );
  }
}
