// Building blocks of the settings screens:
// section titles with a divider, rows with a label, a description and a
// control on the right, a toggle, a select button, a segmented control, a
// bordered text field and a secondary button. Built from the UI kit's tokens
// and parts.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../dialogs/sheet.dart';
import '../foundation/hover.dart';
import '../foundation/motion_values.dart';
import '../foundation/pressable.dart';
import '../foundation/run_tracker.dart';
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
  /// nothing until it arrives. The switch keeps showing [value]. An [intent]
  /// that is a [Run] with a future does this by itself.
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
    final off = c.palette.switchOff;
    final clear = c.bgHover.withValues(alpha: 0);
    final label = this.label;
    Widget switchBox({required bool busy}) => AnimatedContainer(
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
          child: busy
              ? Spinner(size: IconSize.xs, color: c.iconTertiary)
              : null,
        ),
      ),
    );
    return Pressable(
      intent: intent(!value),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      toggled: value,
      busy: pending,
      semanticLabel: semanticLabel ?? label,
      // No wider than the switch, so it stays in line with the controls above
      // and below it; in a SettingsRow the whole row takes the tap.
      wideTarget: false,
      borderRadius: Radii.pill,
      // The switch moves its thumb; nothing lights up behind it.
      hoverColor: clear,
      pressedBackground: clear,
      lift: 0,
      builder: (context, state) => Opacity(
        opacity: state.enabled || state.busy ? 1 : Alpha.muted,
        child: label == null
            ? switchBox(busy: state.busy)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  switchBox(busy: state.busy),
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
    );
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
///
/// By touch it takes up the theme's target height (44 px) in the layout, more
/// than it draws, so a row around it needs no padding of its own for that.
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
    this.size,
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

  /// The height, as on a `Button`; null is `ControlSize.sm`. `context.blockSize`
  /// makes it as tall as a `Field` or a filled button beside it.
  final ControlSize? size;

  String? _detail(T option) {
    final d = detailOf?.call(option);
    return d == null || d.isEmpty ? null : d;
  }

  Future<Intent?> _open(BuildContext context) async {
    T? picked;
    // A sheet on a phone-sized window, even from inside a narrow pane or
    // dialog; a popover elsewhere.
    if (context.windowSizeClass.isCompact) {
      picked = await showSheet<T>(
        context,
        (ctx) => SheetSurface(
          children: [
            if ((menuHeader ?? title) != null)
              SheetHeader((menuHeader ?? title)!),
            for (final o in options)
              SheetItem(
                key: ValueKey('option-${labelOf(o)}'),
                label: labelOf(o),
                detail: _detail(o),
                selected: o == value,
                intent: Run(() => Navigator.of(ctx).pop(o)),
              ),
          ],
        ),
      );
    } else {
      picked = await showPopover<T>(
        context,
        globalRectOf(context),
        (ctx) => MenuList(
          width: Widths.popover,
          header: menuHeader,
          children: [
            for (final o in options)
              MenuItem(
                key: ValueKey('option-${labelOf(o)}'),
                label: labelOf(o),
                detail: _detail(o),
                intent: Run(() => Navigator.of(ctx).pop(o)),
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
      );
    }
    return picked == null || picked == value ? null : intent(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final current = value;
    // Which option the Intent is asked about while nothing is chosen.
    final probe = current ?? (options.isEmpty ? null : options.first);
    final can = probe != null && intentHandler(context, intent(probe)) != null;
    final text = current == null ? placeholder : labelOf(current);
    final height = (size ?? ControlSize.sm).height;
    return Pressable(
      intent: probe == null ? const Run(null) : intent(probe),
      control: runtimeType,
      controlKey: key,
      isValue: true,
      label: text,
      choose: _open,
      wideTarget: false,
      radius: Radii.md,
      background: c.bgElevated,
      border: Border.all(
        color: can ? c.edge : c.borderStrong,
        width: Stroke.regular,
      ),
      depth: Space.hair,
      held: !can,
      // A tall one has the inset of the button it stands beside.
      padding: height < ControlSize.lg.height
          ? const EdgeInsets.fromLTRB(Space.sm, 0, Space.xs, 0)
          : const EdgeInsets.symmetric(horizontal: Space.md),
      builder: (context, state) => ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: height - Space.hair - Stroke.regular * 2,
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
                  !can
                      ? c.textDisabled
                      : current == null
                      ? c.textTertiary
                      : c.textSecondary,
                  weight: Weight.regular,
                ),
              ),
            ),
            const Gap(Space.xs),
            state.busy
                ? Spinner(size: IconSize.xs, color: c.iconTertiary)
                : Icon20(
                    Ico.chevronDown,
                    size: IconSize.xs,
                    color: can ? c.iconTertiary : c.textDisabled,
                  ),
          ],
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
class Segmented<T> extends StatefulWidget {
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

  @override
  State<Segmented<T>> createState() => _SegmentedState<T>();
}

class _SegmentedState<T> extends State<Segmented<T>> {
  late final _runs = RunTracker()..addListener(() => setState(() {}));
  final _layout = GlobalKey();

  /// The segment pressed last: the one that shows the spinner.
  T? _picked;

  @override
  void dispose() {
    _runs.dispose();
    super.dispose();
  }

  void _change(T value) {
    _picked = value;
    _runs.handler(context, widget.intent(value))?.call();
  }

  KeyEventResult _handleKey(ValueChanged<T>? change, KeyEvent event) {
    final Segmented(:options, :value) = widget;
    if (change == null || options.length < 2) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final horizontal =
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight;
    final vertical =
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
    if (!horizontal && !(vertical && _stacked)) {
      return KeyEventResult.ignored;
    }
    final index = options.indexWhere((o) => o.value == value);
    final forward =
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowDown;
    // With nothing selected the arrows start at an end.
    final next = index < 0
        ? (forward ? 0 : options.length - 1)
        : forward
        ? (index + 1) % options.length
        : (index - 1 + options.length) % options.length;
    change(options[next].value);
    return KeyEventResult.handled;
  }

  bool get _stacked =>
      (_layout.currentContext?.findRenderObject() as _RenderSegmentedLayout?)
          ?.stacked ??
      false;

  @override
  Widget build(BuildContext context) {
    final Segmented(:options, :value, :intent, :expand, :reselect) = widget;
    final c = context.colors;
    // Whether an Action answers, and whether a tap does something now.
    final enabled =
        options.isNotEmpty &&
        intentHandler(context, intent(value ?? options.first.value)) != null;
    final busy = _runs.running;
    final change = enabled && !busy ? _change : null;
    final iconSize = context.touch ? IconSize.md : IconSize.sm;
    final padY = context.touch ? Space.sm : Space.xs;

    Widget buildOption(SegmentOption<T> option, Key place, bool failed) {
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
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              textWidthBasis: TextWidthBasis.longestLine,
              style: ts(
                context.type.uiSmall,
                fg,
                weight: selected ? Weight.strong : Weight.regular,
              ),
            );

      final press = change != null && (reselect || !selected)
          ? () => change(option.value)
          : null;
      final picked = option.value == _picked;
      Widget content = Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (option.icon != null)
            Icon20(option.icon!, size: iconSize, color: fg),
          if (option.icon != null && textWidget != null) const Gap(Space.xs),
          if (textWidget != null) Flexible(child: textWidget),
        ],
      );
      if (busy && picked) {
        // In place of the label, at the label's width.
        content = Stack(
          alignment: Alignment.center,
          children: [
            Opacity(opacity: 0, child: content),
            Spinner(size: IconSize.xs, color: fg),
          ],
        );
      }

      Widget segment = Semantics(
        button: true,
        selected: selected,
        enabled: change != null,
        label: label,
        value: failed && picked ? 'Failed' : null,
        excludeSemantics: true,
        onTap: press,
        child: Hover(
          key: option.key,
          onTap: press,
          // The chosen segment too, so the arrow keys go on from it.
          keepFocus: enabled && (busy || selected),
          borderRadius: context.shape.ctl,
          lift: 0,
          // Room for the mark's outline, which slides behind the segments.
          border: Border.all(color: kTransparent, width: Stroke.regular),
          padding: EdgeInsets.symmetric(
            horizontal: option.label == null ? Space.sm : Space.md,
            vertical: padY,
          ),
          child: content,
        ),
      );

      if (tip != null) {
        segment = AppTooltip(label: tip, child: segment);
      }
      segment = ControlMark(
        intent: intent(option.value),
        control: widget.runtimeType,
        controlKey: option.key,
        isValue: true,
        enabled: press != null,
        label: option.label,
        tooltip: tip,
        semanticLabel: option.semanticLabel,
        icon: option.icon,
        child: segment,
      );
      segment = KeyedSubtree(key: place, child: segment);
      return segment;
    }

    Widget track({required bool failed}) => Focus(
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
          builder: (context, places) => _SegmentLayout(
            key: _layout,
            expand: expand,
            children: [
              for (final (i, option) in options.indexed)
                buildOption(option, places[i], failed),
            ],
          ),
        ),
      ),
    );
    final shown = FailCue(
      failures: _runs.failures,
      borderRadius: context.shape.ctl,
      builder: (failed) => track(failed: failed),
    );
    if (!context.touch) return shown;
    return TouchArea(
      minHeight: context.metrics.target.height,
      // The track's padding and border, and a segment's outline.
      inset: Space.hair + Stroke.hair + Stroke.regular,
      child: shown,
    );
  }
}

class _SegmentLayout extends MultiChildRenderObjectWidget {
  const _SegmentLayout({
    super.key,
    required super.children,
    required this.expand,
  });

  final bool expand;

  @override
  _RenderSegmentedLayout createRenderObject(BuildContext context) =>
      _RenderSegmentedLayout(
        expand: expand,
        direction: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSegmentedLayout renderObject,
  ) {
    renderObject
      ..expand = expand
      ..direction = Directionality.of(context);
  }
}

class _SegmentPlace extends ContainerBoxParentData<RenderBox> {}

/// Lays the segments in one row while all labels fit unshortened, otherwise
/// under each other at the full width. It decides from its own constraints,
/// not from a window, and reports the row width as its intrinsic width.
class _RenderSegmentedLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SegmentPlace>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SegmentPlace> {
  _RenderSegmentedLayout({required this._expand, required this._direction});

  bool _expand;
  TextDirection _direction;
  bool _stacked = false;

  /// Whether the last layout put the segments under each other.
  bool get stacked => _stacked;

  set expand(bool value) {
    if (value == _expand) return;
    _expand = value;
    markNeedsLayout();
  }

  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  List<RenderBox> get _all => getChildrenAsList();

  static double _natural(RenderBox child) =>
      child.getMaxIntrinsicWidth(double.infinity);

  double _rowWidth(List<RenderBox> all) {
    if (all.isEmpty) return 0.0;
    final widths = [for (final child in all) _natural(child)];
    if (_expand) return widths.reduce(math.max) * all.length;
    return widths.fold(0.0, (sum, width) => sum + width);
  }

  bool _fits(List<RenderBox> all, double width) =>
      _rowWidth(all) <= width + precisionErrorTolerance;

  List<double> _rowWidths(List<RenderBox> all, double width) {
    if (all.isEmpty) return const [];
    if (!_expand) return [for (final child in all) _natural(child)];
    if (!width.isFinite) return [for (final child in all) _natural(child)];
    final each = width / all.length;
    return [for (final _ in all) each];
  }

  double _widthIn(BoxConstraints constraints) =>
      constraints.hasBoundedWidth ? constraints.maxWidth : _rowWidth(_all);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SegmentPlace) child.parentData = _SegmentPlace();
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final all = _all;
    if (all.isEmpty) return 0.0;
    var widest = 0.0;
    for (final child in all) {
      widest = math.max(widest, child.getMinIntrinsicWidth(height));
    }
    return widest;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final all = _all;
    if (all.isEmpty) return 0.0;
    var widest = 0.0;
    var sum = 0.0;
    for (final child in all) {
      final width = child.getMaxIntrinsicWidth(height);
      widest = math.max(widest, width);
      sum += width;
    }
    return _expand ? widest * all.length : sum;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, w) => child.getMaxIntrinsicHeight(w));

  double _height(
    double width,
    double Function(RenderBox child, double width) heightOf,
  ) {
    final all = _all;
    if (all.isEmpty) return 0.0;
    if (_fits(all, width)) {
      final widths = _rowWidths(all, width);
      var height = 0.0;
      for (final (i, child) in all.indexed) {
        height = math.max(height, heightOf(child, widths[i]));
      }
      return height;
    }
    var height = 0.0;
    for (final child in all) {
      height += heightOf(child, width);
    }
    return height;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final all = _all;
    final width = _widthIn(constraints);
    if (all.isEmpty) return constraints.constrain(Size(width, 0));
    if (_fits(all, width)) {
      final widths = _rowWidths(all, width);
      var height = 0.0;
      for (final (i, child) in all.indexed) {
        final dry = child.getDryLayout(
          BoxConstraints.tightFor(width: widths[i]),
        );
        height = math.max(height, dry.height);
      }
      final total = _expand ? width : widths.fold(0.0, (sum, w) => sum + w);
      return constraints.constrain(Size(total, height));
    }
    var height = 0.0;
    for (final child in all) {
      final dry = child.getDryLayout(BoxConstraints.tightFor(width: width));
      height += dry.height;
    }
    return constraints.constrain(Size(width, height));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final all = _all;
    if (all.isEmpty) return null;
    final width = _widthIn(constraints);
    if (!_fits(all, width)) {
      return all.first.getDryBaseline(
        BoxConstraints.tightFor(width: width),
        baseline,
      );
    }
    final widths = _rowWidths(all, width);
    final places = [
      for (final width in widths) BoxConstraints.tightFor(width: width),
    ];
    final heights = [
      for (final (i, child) in all.indexed)
        child.getDryLayout(places[i]).height,
    ];
    final height = heights.reduce(math.max);
    double? highest;
    for (final (i, child) in all.indexed) {
      final own = child.getDryBaseline(places[i], baseline);
      if (own == null) continue;
      final down = (height - heights[i]) / 2 + own;
      highest = highest == null ? down : math.min(highest, down);
    }
    return highest;
  }

  @override
  void performLayout() {
    final all = _all;
    final width = _widthIn(constraints);
    if (all.isEmpty) {
      _stacked = false;
      size = constraints.constrain(Size(width, 0));
      return;
    }
    final fits = _fits(all, width);
    _stacked = !fits;
    if (fits) {
      final widths = _rowWidths(all, width);
      var height = 0.0;
      final sizes = <Size>[];
      for (final (i, child) in all.indexed) {
        child.layout(
          BoxConstraints.tightFor(width: widths[i]),
          parentUsesSize: true,
        );
        sizes.add(child.size);
        height = math.max(height, child.size.height);
      }
      final total = _expand ? width : widths.fold(0.0, (sum, w) => sum + w);
      size = constraints.constrain(Size(total, height));
      var x = 0.0;
      for (final (i, child) in all.indexed) {
        final offset = _direction == TextDirection.ltr
            ? Offset(x, (height - sizes[i].height) / 2)
            : Offset(
                size.width - x - widths[i],
                (height - sizes[i].height) / 2,
              );
        (child.parentData! as _SegmentPlace).offset = offset;
        x += widths[i];
      }
      return;
    }
    var y = 0.0;
    for (final child in all) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      (child.parentData! as _SegmentPlace).offset = Offset(0, y);
      y += child.size.height;
    }
    size = constraints.constrain(Size(width, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
