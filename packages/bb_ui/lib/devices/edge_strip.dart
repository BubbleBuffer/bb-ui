// Chrome at the edge of a full-screen surface: a small tab at rest and a strip
// of grouped controls when open, hanging from the top or docked at the bottom.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../foundation/hover.dart';
import '../foundation/pressable.dart';
import '../icons/icons.dart';
import '../layout/lines.dart';
import '../tokens.dart';
import '../layout/layout.dart';

/// The corners of the tab and the strip: square where they meet the edge,
/// cut where they hang free.
BorderRadius _hanging(BuildContext context) =>
    context.shape.panel.copyWith(topLeft: Radius.zero, topRight: Radius.zero);

BoxDecoration _surface(BuildContext context, AppColors c) => BlockDecoration(
  color: c.bgElevated,
  borderRadius: _hanging(context),
  border: Border.all(color: c.edge, width: Stroke.bold),
  depth: Blocks.depth,
  side: c.side,
);

/// The resting tab: a status [mark], the [label] (a name), a monospace
/// [value] (a latency) and a chevron. It is a button that opens the strip.
class EdgeTab extends StatelessWidget {
  const EdgeTab({
    super.key,
    required this.label,
    this.value,
    this.mark,
    this.opened = false,
    required this.intent,
  });
  final String label;
  final String? value;

  /// The colour of the dot before the label; no dot when null.
  final Color? mark;

  /// Whether the strip is open; turns the chevron.
  final bool opened;

  /// What a tap does (open or close the strip).
  final Intent intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final control = Container(
      decoration: _surface(context, c),
      child: Pressable(
        intent: intent,
        control: runtimeType,
        controlKey: key,
        label: label,
        semanticLabel: value == null ? label : '$label, $value',
        expanded: opened,
        touchTarget: false,
        borderRadius: _hanging(context),
        lift: 0,
        padding: const EdgeInsets.symmetric(horizontal: Space.md),
        builder: (context, _) => SizedBox(
          height: ControlSize.sm.height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mark != null) ...[
                Container(
                  width: Sizes.dot,
                  height: Sizes.dot,
                  decoration: BlockDecoration(
                    color: mark,
                    shape: BoxShape.circle,
                  ),
                ),
                const Gap(Space.sm),
              ],
              Text(
                label,
                style: ts(
                  context.type.uiSmall,
                  c.textSecondary,
                  weight: Weight.strong,
                ),
              ),
              if (value != null) ...[
                const Gap(Space.sm),
                Text(
                  value!,
                  style: ts(context.type.caption, c.textPrimary, mono: true),
                ),
              ],
              const Gap(Space.sm),
              Icon20(
                opened ? Ico.chevronUp : Ico.chevronDown,
                size: IconSize.sm,
                color: c.iconSecondary,
              ),
            ],
          ),
        ),
      ),
    );
    return Opacity(
      opacity: intentHandler(context, intent) == null ? Alpha.muted : 1,
      child: control,
    );
  }
}

/// The open strip: [groups] side by side with a seam between each. Put a
/// connection group first and the leave action alone in the last group.
///
/// A strip that fits its width keeps its natural size. When the space is
/// narrower than the groups, the strip fills it and scrolls sideways: touch
/// drags it, the mouse wheel and the arrow buttons at either end move it, and
/// moving keyboard focus to a control scrolls that control into view, so
/// every control stays reachable.
///
/// With [pinLast] the last group stays at the end and never scrolls; only the
/// groups before it do. Keyboard and screen-reader order stay as drawn. When
/// the last group leaves less than 144 logical pixels for the groups before
/// it, everything scrolls as it does without [pinLast].
///
/// The strip measures its pinned group in layout, which needs the strip's
/// width, so it cannot sit inside an `IntrinsicWidth` or another widget that
/// asks for intrinsic dimensions. While the first frame measures the pinned
/// group, the strip draws nothing, so a group that does not fit never shows
/// the wrong layout.
///
/// [EdgeStrip.docked] is a flat bar along the bottom edge, for thumbs: it fills
/// the width, and its controls are as tall as a finger needs. Icons get
/// narrower, down to `Sizes.dockItem`, before the bar scrolls. Its popovers open
/// upward: `showPopover(..., above: true, keepFocus: true)`. A tap on it leaves
/// a text field and its on-screen keyboard as they are. Its colour runs on under
/// what the system covers at the bottom edge (a home indicator).
///
/// With [labelled] each button shows its label under its icon, and the items
/// share the width equally, at least `Sizes.dockItem` each.
class EdgeStrip extends StatefulWidget {
  const EdgeStrip({super.key, required this.groups, this.pinLast = false})
    : docked = false,
      above = null,
      below = null,
      labelled = false;

  /// The bar along the bottom edge. Each of [items] is one control.
  const EdgeStrip.docked({
    super.key,
    required List<Widget> items,
    this.pinLast = false,
    this.above,
    this.below,
    this.labelled = false,
  }) : groups = items,
       docked = true;
  final List<Widget> groups;

  /// Whether it lies along the bottom edge instead of hanging from the top.
  final bool docked;

  /// Something over the controls of a docked strip, on the same surface.
  final Widget? above;

  /// Whether the buttons of a docked strip show their names under their icons.
  final bool labelled;

  /// Something under the controls of a docked strip, on the same surface, such
  /// as a `KeyPad` with one row of modifier keys above the keyboard.
  final Widget? below;

  /// Keeps the last group (the leave action) in view while the rest scrolls.
  final bool pinLast;

  @override
  State<EdgeStrip> createState() => _EdgeStripState();
}

/// How far the arrow buttons and the wheel move the strip, as a share of its
/// visible width.
const _scrollShare = 0.6;

/// The least width the scrolling groups need beside a pinned group: two
/// arrows and a control's worth of room. With less, everything scrolls.
const _minScrollWidth = 144.0;

/// A change of the pinned group's measured width below this is noise.
const _widthSlack = 0.5;

class _EdgeStripState extends State<EdgeStrip> {
  final _scroll = ScrollController();

  /// The pinned group's natural width, measured in layout; null until the
  /// first frame, when the strip assumes it fits.
  double? _pinnedWidth;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_changed);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _measured(double width) {
    final old = _pinnedWidth;
    if (old != null && (old - width).abs() < _widthSlack) return;
    _pinnedWidth = width;
    // Layout cannot rebuild; the decision follows a frame later.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _by(double direction) {
    final p = _scroll.position;
    final to = (p.pixels + direction * p.viewportDimension * _scrollShare)
        .clamp(p.minScrollExtent, p.maxScrollExtent);
    _scroll.animateTo(
      to,
      duration: Motion.of(context).standard,
      curve: Motion.easing,
    );
  }

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !_scroll.hasClients) return;
    // A plain wheel moves along the strip; a sideways wheel already does.
    if (e.scrollDelta.dx != 0) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final p = _scroll.position;
      _scroll.jumpTo(
        (p.pixels + e.scrollDelta.dy).clamp(
          p.minScrollExtent,
          p.maxScrollExtent,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final groups = widget.groups;
    final scrolls =
        _scroll.hasClients &&
        _scroll.position.hasContentDimensions &&
        // Equal shares of the width can add up to a hair more than it.
        _scroll.position.maxScrollExtent > _widthSlack;
    final atStart = !scrolls || _scroll.position.pixels <= 0;
    final atEnd =
        !scrolls || _scroll.position.pixels >= _scroll.position.maxScrollExtent;
    final docked = widget.docked;
    final pin = widget.pinLast && groups.length > 1;
    final double padding = docked ? 0 : Space.xs;
    final double seamWidth = docked ? 0 : _seamWidth;
    final above = widget.above;
    final below = widget.below;
    final labelled = widget.labelled;
    Widget controls() => LayoutBuilder(
      builder: (context, box) {
        // A labelled item's width is known before anything is measured.
        final share = box.maxWidth / groups.length;
        final itemWidth = labelled
            ? math.max(share, Sizes.dockItem)
            : share.clamp(Sizes.dockItem, ControlSize.xxl.height);
        Widget slot(Widget item) =>
            labelled ? SizedBox(width: itemWidth, child: item) : item;
        final measured = labelled ? itemWidth : _pinnedWidth;
        // Until the pinned group is measured the layout may be wrong.
        // Hide that frame rather than let it jump.
        final hide = widget.pinLast && measured == null;
        // The pinned group, its seam and the strip's padding come off the
        // width before the rest gets any.
        final room = box.maxWidth - padding * 2 - seamWidth - (measured ?? 0);
        final pinned = pin && (measured == null || room >= _minScrollWidth);
        final body = [
          for (
            var i = 0;
            i < (pin ? groups.length - 1 : groups.length);
            i++
          ) ...[if (i > 0 && !docked) const _Seam(), slot(groups[i])],
        ];
        final row = Opacity(
          opacity: hide ? 0 : 1,
          child: Row(
            mainAxisSize: docked ? MainAxisSize.max : MainAxisSize.min,
            children: [
              if (scrolls)
                _StripArrow(
                  icon: Ico.chevronLeft,
                  label: 'Scroll controls left',
                  onTap: atStart ? null : () => _by(-1),
                ),
              Flexible(
                fit: docked ? FlexFit.tight : FlexFit.loose,
                child: NotificationListener<ScrollMetricsNotification>(
                  // The extent is known only after layout, so the arrows
                  // follow it a frame later.
                  onNotification: (_) {
                    if (mounted) setState(() {});
                    return false;
                  },
                  child: Listener(
                    onPointerSignal: _wheel,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ...body,
                          if (pin && !pinned) ...[
                            if (!docked) const _Seam(),
                            _Natural(
                              onWidth: _measured,
                              child: slot(groups.last),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (scrolls)
                _StripArrow(
                  icon: Ico.chevronRight,
                  label: 'Scroll controls right',
                  onTap: atEnd ? null : () => _by(1),
                ),
              if (pinned) ...[
                if (!docked) const _Seam(),
                _Natural(onWidth: _measured, child: slot(groups.last)),
              ],
            ],
          ),
        );
        if (!docked) return row;
        return _Dock(itemWidth: itemWidth, labelled: labelled, child: row);
      },
    );
    if (docked) {
      return Semantics(
        container: true,
        child: TextFieldTapRegion(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.bgElevated,
              border: Border(top: BorderSide(color: c.edge)),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                top: Stroke.hair,
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (above != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.xs,
                        Space.sm,
                        Space.xs,
                        Space.xs,
                      ),
                      child: above,
                    ),
                  // Labelled buttons set the height, which grows with text.
                  if (labelled)
                    controls()
                  else
                    SizedBox(
                      height: ControlSize.xxl.height,
                      child: controls(),
                    ),
                  if (below != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.xs,
                        0,
                        Space.xs,
                        Space.xs,
                      ),
                      child: below,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      child: Container(
        height: ControlSize.xl.height + Blocks.depth,
        padding: EdgeInsets.symmetric(horizontal: padding),
        decoration: _surface(context, c),
        child: controls(),
      ),
    );
  }
}

/// Tells the buttons of a docked strip how wide an icon is, and whether it
/// has its name under it.
class _Dock extends InheritedWidget {
  const _Dock({
    required this.itemWidth,
    required this.labelled,
    required super.child,
  });
  final double itemWidth;
  final bool labelled;

  static _Dock? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Dock>();

  @override
  bool updateShouldNotify(_Dock old) =>
      old.itemWidth != itemWidth || old.labelled != labelled;
}

/// The most a label under an icon grows with the text size, so that names
/// stay readable in a narrow slot.
const _maxLabelScale = 1.3;

/// The width of a [_Seam].
const _seamWidth = Space.xxs * 2 + Stroke.hair + Space.hair * 2;

/// The line between two groups.
class _Seam extends StatelessWidget {
  const _Seam();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: Space.xxs),
    child: VLine(height: Space.xl),
  );
}

/// Lays its child out at its natural width, reports that width, and clips the
/// child to the space it is given. The pinned group is measured this way so
/// the strip can tell whether it leaves room for the groups that scroll.
class _Natural extends SingleChildRenderObjectWidget {
  const _Natural({required this.onWidth, super.child});
  final ValueChanged<double> onWidth;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNatural(onWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderNatural renderObject) {
    renderObject.onWidth = onWidth;
  }
}

class _RenderNatural extends RenderShiftedBox {
  _RenderNatural(this.onWidth) : super(null);
  ValueChanged<double> onWidth;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = this.child;
    if (child == null) return constraints.smallest;
    return constraints.constrain(child.getDryLayout(_loose(constraints)));
  }

  BoxConstraints _loose(BoxConstraints c) => BoxConstraints(
    maxWidth: double.infinity,
    minHeight: c.minHeight,
    maxHeight: c.maxHeight,
  );

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(_loose(constraints), parentUsesSize: true);
    onWidth(child.size.width);
    size = constraints.constrain(child.size);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (child.size.width <= size.width) {
      super.paint(context, offset);
      return;
    }
    context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
    );
  }
}

/// An arrow at an end of a scrolling [EdgeStrip].
class _StripArrow extends StatelessWidget {
  const _StripArrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final Ico icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Hover(
        onTap: onTap,
        lift: 0,
        radius: Radii.md,
        padding: const EdgeInsets.symmetric(horizontal: Space.xxs),
        child: SizedBox(
          height: ControlSize.md.height,
          child: Center(
            child: Icon20(
              icon,
              size: IconSize.sm,
              color: onTap == null ? c.textDisabled : c.iconSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// A strip control: an [icon] with an optional [label], and a chevron when it
/// opens a popover ([menu]). [selected] marks the one whose popover is open
/// or whose state is on; [signal] draws the label in the accent colour for the
/// live state ("Captured"). In a docked strip it has no chevron: the bar opens
/// upward, and a screen reader hears whether a [menu] is open. In a labelled
/// one the [label] stands under the icon.
class EdgeStripButton extends StatelessWidget {
  const EdgeStripButton({
    super.key,
    required this.icon,
    this.label,
    this.semanticLabel,
    this.selected = false,
    this.signal = false,
    this.menu = false,
    required this.intent,
  });
  final Ico icon;
  final String? label;

  /// Read instead of the [label]; the name of a button without one, which also
  /// shows it as a tooltip, on touch after a long press.
  final String? semanticLabel;
  final bool selected;
  final bool signal;
  final bool menu;

  /// What a tap does. With no enabled Action for it the button is inert.
  final Intent intent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = signal ? c.accentInk : c.textPrimary;
    final strip = _Dock.of(context);
    final dock = strip?.itemWidth;
    final labelled = strip?.labelled ?? false;
    // In a labelled strip the slot gives the width.
    final iconOnly = dock != null && label == null && !labelled;
    final control = Pressable(
      intent: intent,
      control: runtimeType,
      controlKey: key,
      label: label,
      semanticLabel: semanticLabel ?? label,
      tooltip: label == null ? semanticLabel : null,
      icon: icon,
      touchTarget: false,
      selected: selected,
      selectable: true,
      expanded: dock != null && menu ? selected : null,
      selectedColor: c.bgPressed,
      radius: Radii.md,
      padding: EdgeInsets.symmetric(
        horizontal: labelled
            ? Space.hair
            : iconOnly
            ? 0
            : label == null
            ? Space.xs
            : Space.md,
      ),
      builder: (context, _) => labelled
          ? _stacked(context)
          : SizedBox(
              height: (dock == null ? ControlSize.md : ControlSize.xxl).height,
              width: iconOnly ? dock : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon20(
                    icon,
                    size: dock == null ? IconSize.md : IconSize.lg,
                    color: signal ? c.accentInk : c.iconSecondary,
                  ),
                  if (label != null) ...[
                    const Gap(Space.xs),
                    Text(
                      label!,
                      style: ts(
                        context.type.uiSmall,
                        ink,
                        weight: Weight.strong,
                      ),
                    ),
                  ],
                  if (menu && dock == null) ...[
                    const Gap(Space.xxs),
                    Icon20(
                      selected ? Ico.chevronUp : Ico.chevronDown,
                      size: IconSize.xs,
                      color: c.iconTertiary,
                    ),
                  ],
                ],
              ),
            ),
    );
    return Opacity(
      opacity: intentHandler(context, intent) == null ? Alpha.muted : 1,
      child: control,
    );
  }

  /// The icon with the label under it.
  Widget _stacked(BuildContext context) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Sizes.dockLabelled),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon20(
            icon,
            size: IconSize.lg,
            color: signal
                ? c.accentInk
                : selected
                ? c.iconPrimary
                : c.iconSecondary,
          ),
          if (label != null) ...[
            const Gap(Space.xs),
            Text(
              label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: _maxLabelScale),
              style: ts(
                context.type.uiSmall,
                signal
                    ? c.accentInk
                    : selected
                    ? c.textPrimary
                    : c.textSecondary,
                weight: Weight.strong,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
