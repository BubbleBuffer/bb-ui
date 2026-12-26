// Building blocks of the settings screens:
// section titles with a divider, rows with a label, a description and a
// control on the right, a toggle, a select button, a segmented control, a
// bordered text field and a secondary button. Built from the UI kit's tokens
// and parts.

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../dialogs/sheet.dart';
import '../foundation/hover.dart';
import '../foundation/local_intent.dart';
import '../foundation/motion_values.dart';
import '../foundation/sliding_mark.dart';
import '../foundation/touch_area.dart';
import '../icons/icons.dart';
import '../layout/layout.dart';
import '../menus/menu.dart';
import '../menus/tooltip.dart';
import '../status/spinner.dart';
import '../tokens.dart';

/// Switch: a 30x18 pill, accent when on. A [label] is drawn after it (an
/// "On" or "Off", or the setting's name); [pending] holds the switch while the
/// new state is being applied.
class Toggle extends StatelessWidget {
  const Toggle({
    super.key,
    required this.value,
    required this.intent,
    this.semanticLabel,
    this.label,
    this.pending = false,
  });
  final bool value;

  /// Text after the switch, in the quiet label style. It names the switch for
  /// screen readers unless [semanticLabel] is given.
  final String? label;

  /// The new state is on its way: the thumb shows a spinner and a tap does
  /// nothing until it arrives. The switch keeps showing [value].
  final bool pending;

  /// What the switch is for, read by a screen reader ("Wi-Fi"). Without it
  /// the switch reads only as on or off.
  final String? semanticLabel;

  /// The Intent for the new state; with no enabled Action for it the switch
  /// is inert and drawn disabled (half strength, on or off still readable).
  final Intent Function(bool value) intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final answered = valueHandler<bool>(context, intent, !value);
    final change = pending ? null : answered;
    final off = c.palette.switchOff;
    final clear = c.bgHover.withValues(alpha: 0);
    final label = this.label;
    final switchBox = AnimatedContainer(
      duration: Motion.of(context).fast,
      width: Sizes.switchWidth,
      height: Sizes.switchHeight,
      padding: const EdgeInsets.all(Space.hair - Stroke.regular),
      decoration: BlockDecoration(
        color: value ? c.accent : off,
        borderRadius: Radii.pill,
        border: Border.all(color: c.edge, width: Stroke.regular),
      ),
      child: _Thumb(
        on: value,
        child: Container(
          width: Sizes.switchThumb,
          height: Sizes.switchThumb,
          decoration: BlockDecoration(
            color: c.palette.knob,
            shape: BoxShape.circle,
            border: Border.all(color: c.edge, width: Stroke.regular),
          ),
          child: pending
              ? Spinner(size: IconSize.xs, color: c.iconTertiary)
              : null,
        ),
      ),
    );
    final face = ControlMark(
      intent: intent(!value),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      child: Semantics(
        toggled: value,
        button: true,
        enabled: change != null,
        label: semanticLabel ?? label,
        excludeSemantics: label != null,
        onTap: label == null || change == null ? null : () => change(!value),
        child: Opacity(
          opacity: answered == null ? Alpha.muted : 1,
          child: Hover(
            onTap: change == null ? null : () => change(!value),
            borderRadius: Radii.pill,
            // The switch moves its thumb; nothing lights up behind it.
            hoverColor: clear,
            pressedBackground: clear,
            lift: 0,
            child: label == null
                ? switchBox
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      switchBox,
                      const Gap(Space.sm),
                      Text(
                        label,
                        style: ts(
                          context.type.uiSmall,
                          c.textSecondary,
                          weight: Weight.strong,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
    if (!context.touch) return face;
    // No wider than the switch, so it stays in line with the controls above and
    // below it; in a SettingsRow the whole row takes the tap.
    return TouchArea(minHeight: context.metrics.target.height, child: face);
  }
}

/// Throws a switch's thumb to its side; it flattens against the end.
class _Thumb extends StatefulWidget {
  const _Thumb({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> with SingleTickerProviderStateMixin {
  late final MotionValues _at = MotionValues(this, [widget.on ? 1 : 0]);

  @override
  void didUpdateWidget(_Thumb old) {
    super.didUpdateWidget(old);
    if (old.on == widget.on) return;
    final target = widget.on ? 1.0 : 0.0;
    if (Motion.of(context).reduced) {
      _at.jump(0, target);
    } else {
      _at.to(0, target, const Move.spring(Blocks.spring));
    }
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _at,
    builder: (context, child) {
      final at = _at[0].clamp(0.0, 1.0);
      final past = (_at[0] - at).abs() * Blocks.squash;
      final side = Alignment(at * 2 - 1, 0);
      return Align(
        alignment: side,
        child: Transform.scale(
          scaleX: 1 - past,
          scaleY: 1 + past / 2,
          alignment: side,
          child: child,
        ),
      );
    },
    child: widget.child,
  );
}

/// A value with a chevron that opens a menu of [options] (a popover, or a
/// sheet on a compact screen). Without a [value] it shows [placeholder] in the
/// quiet colour, and no option is marked.
class SelectButton<T> extends StatelessWidget {
  const SelectButton({
    super.key,
    this.value,
    required this.options,
    required this.labelOf,
    required this.intent,
    this.title,
    this.placeholder = '',
    this.menuHeader,
    this.detailOf,
  });

  /// The chosen option; null while nothing is chosen.
  final T? value;

  /// What shows while [value] is null.
  final String placeholder;
  final List<T> options;
  final String Function(T) labelOf;

  /// The Intent for a picked option; with no enabled Action for it the
  /// button is disabled.
  final Intent Function(T value) intent;
  final String? title;

  /// A quiet line above the options in the popover. On a compact screen the
  /// sheet shows it in place of [title].
  final String? menuHeader;

  /// A second, quieter line under an option's label; null or empty for none.
  final String? Function(T option)? detailOf;

  String? _detail(T option) {
    final d = detailOf?.call(option);
    return d == null || d.isEmpty ? null : d;
  }

  Future<void> _open(BuildContext context, ValueChanged<T> change) async {
    T? picked;
    // A sheet on a phone-sized window, even from inside a narrow pane or
    // dialog; a popover elsewhere.
    if (context.windowSizeClass.isCompact) {
      picked = await showSheet<T>(
        context,
        (ctx) => LocalActions(
          child: SheetSurface(
            children: [
              if ((menuHeader ?? title) != null)
                SheetHeader((menuHeader ?? title)!),
              for (final o in options)
                SheetItem(
                  key: ValueKey('option-${labelOf(o)}'),
                  label: labelOf(o),
                  detail: _detail(o),
                  selected: o == value,
                  intent: LocalIntent(() => Navigator.of(ctx).pop(o)),
                ),
            ],
          ),
        ),
      );
    } else {
      picked = await showPopover<T>(
        context,
        globalRectOf(context),
        (ctx) => LocalActions(
          child: MenuList(
            width: Widths.popover,
            header: menuHeader,
            children: [
              for (final o in options)
                MenuItem(
                  key: ValueKey('option-${labelOf(o)}'),
                  label: labelOf(o),
                  detail: _detail(o),
                  intent: LocalIntent(() => Navigator.of(ctx).pop(o)),
                  trailing: o == value
                      ? Icon20(
                          Ico.check,
                          size: IconSize.sm,
                          color: ctx.colors.iconPrimary,
                        )
                      : null,
                ),
            ],
          ),
        ),
      );
    }
    if (picked != null && picked != value && context.mounted) change(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = value;
    // Which option the Intent is asked about while nothing is chosen.
    final probe = current ?? (options.isEmpty ? null : options.first);
    final change = probe == null
        ? null
        : valueHandler<T>(context, intent, probe);
    final text = current == null ? placeholder : labelOf(current);
    return ControlMark(
      intent: probe == null ? null : intent(probe),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      enabled: change != null,
      label: text,
      child: Semantics(
        button: true,
        enabled: change != null,
        child: Builder(
          builder: (b) => Hover(
            onTap: change == null ? null : () => _open(b, change),
            radius: Radii.md,
            background: c.bgElevated,
            border: Border.all(
              color: change == null ? c.borderStrong : c.edge,
              width: Stroke.regular,
            ),
            depth: Space.hair,
            held: change == null,
            padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.xs, 0),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight:
                    ControlSize.sm.height - Space.hair - Stroke.regular * 2,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        context.type.ui,
                        change == null
                            ? c.textDisabled
                            : current == null
                            ? c.textTertiary
                            : c.textSecondary,
                        weight: Weight.regular,
                      ),
                    ),
                  ),
                  const Gap(Space.xs),
                  Icon20(
                    Ico.chevronDown,
                    size: IconSize.xs,
                    color: change == null ? c.textDisabled : c.iconTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One option in a [Segmented] control. At least one of [label] or [icon]
/// must be provided.
class SegmentOption<T> {
  const SegmentOption({
    required this.value,
    this.label,
    this.icon,
    this.tooltip,
    this.semanticLabel,
    this.key,
  }) : assert(label != null || icon != null);

  /// The value represented by this segment.
  final T value;

  /// Optional text label shown inside the segment.
  final String? label;

  /// Optional icon shown before [label], or alone for icon-only segments.
  final Ico? icon;

  /// Optional tooltip shown on hover, focus, or long-press.
  final String? tooltip;

  /// Accessible label for screen readers; defaults to [label], [tooltip], or
  /// the icon name.
  final String? semanticLabel;

  /// Optional key placed on the segment's interactive surface.
  final Key? key;
}

/// A row of mutually exclusive segments, lifted from Scratch's segmented
/// control and styled with `bb_tokens`.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    this.value,
    required this.options,
    required this.intent,
    this.expand = false,
    this.reselect = false,
  });

  /// Currently selected value; null when nothing is selected (a value that is
  /// not known yet). Every segment then answers a tap.
  final T? value;

  /// Ordered options rendered left to right.
  final List<SegmentOption<T>> options;

  /// The Intent for an unselected segment that is activated; with no
  /// enabled Action for it every segment is disabled.
  final Intent Function(T value) intent;

  /// When true, segments share the available width equally.
  final bool expand;

  /// When true the selected segment answers a tap too (it sends its own
  /// Intent again), for a choice that opens something each time.
  final bool reselect;

  KeyEventResult _handleKey(ValueChanged<T>? change, KeyEvent event) {
    if (change == null || options.length < 2) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final index = options.indexWhere((o) => o.value == value);
    final right = key == LogicalKeyboardKey.arrowRight;
    // With nothing selected the arrows start at an end.
    final next = index < 0
        ? (right ? 0 : options.length - 1)
        : right
        ? (index + 1) % options.length
        : (index - 1 + options.length) % options.length;
    change(options[next].value);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final change = options.isEmpty
        ? null
        : valueHandler<T>(context, intent, value ?? options.first.value);
    final enabled = change != null;
    final iconSize = context.touch ? IconSize.md : IconSize.sm;
    final padY = context.touch ? Space.sm : Space.xs;

    Widget buildOption(SegmentOption<T> option, Key place) {
      final selected = option.value == value;
      final fg = !enabled
          ? c.textDisabled
          : selected
          ? c.textPrimary
          : c.textSecondary;
      final tip = option.tooltip;
      final label =
          option.semanticLabel ?? option.label ?? tip ?? option.icon?.name;
      final textWidget = option.label == null
          ? null
          : Text(
              option.label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(
                context.type.uiSmall,
                fg,
                weight: selected ? Weight.strong : Weight.regular,
              ),
            );

      Widget segment = Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: enabled && (reselect || !selected)
            ? () => change(option.value)
            : null,
        child: Hover(
          key: option.key,
          onTap: enabled && (reselect || !selected)
              ? () => change(option.value)
              : null,
          borderRadius: context.shape.ctl,
          lift: 0,
          // Room for the mark's outline, which slides behind the segments.
          border: Border.all(color: kTransparent, width: Stroke.regular),
          padding: EdgeInsets.symmetric(
            horizontal: option.label == null ? Space.sm : Space.md,
            vertical: padY,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (option.icon != null)
                Icon20(option.icon!, size: iconSize, color: fg),
              if (option.icon != null && textWidget != null)
                const Gap(Space.xs),
              if (textWidget != null)
                expand ? Flexible(child: textWidget) : textWidget,
            ],
          ),
        ),
      );

      if (tip != null) {
        segment = AppTooltip(label: tip, child: segment);
      }
      segment = ControlMark(
        intent: intent(option.value),
        control: runtimeType,
        controlKey: option.key,
        isValue: true,
        enabled: enabled && (reselect || !selected),
        label: option.label,
        tooltip: tip,
        semanticLabel: option.semanticLabel,
        icon: option.icon,
        child: segment,
      );
      segment = KeyedSubtree(key: place, child: segment);
      return expand ? Expanded(child: segment) : segment;
    }

    final track = Focus(
      skipTraversal: true,
      onKeyEvent: (node, event) => _handleKey(change, event),
      child: Container(
        padding: const EdgeInsets.all(Space.hair),
        decoration: BlockDecoration(
          color: c.bgSecondary,
          borderRadius: context.shape.ctl,
          border: Border.all(color: enabled ? c.borderStrong : c.border),
        ),
        child: SlidingMark(
          index: options.indexWhere((o) => o.value == value),
          count: options.length,
          decoration: BlockDecoration(
            color: c.bgPrimary,
            borderRadius: context.shape.ctl,
            border: Border.all(
              color: enabled ? c.edge : c.borderStrong,
              width: Stroke.regular,
            ),
          ),
          builder: (context, places) => Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (final (i, option) in options.indexed)
                buildOption(option, places[i]),
            ],
          ),
        ),
      ),
    );
    if (!context.touch) return track;
    return TouchArea(
      minHeight: context.metrics.target.height,
      // The track's padding and border, and a segment's outline.
      inset: Space.hair + Stroke.hair + Stroke.regular,
      child: track,
    );
  }
}
