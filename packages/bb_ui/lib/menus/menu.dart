// Menus: the elevated surface, header, item and separator rows, and a
// popover route that places a menu next to an anchor rectangle (desktop).
// On mobile the same content goes into a bottom sheet (sheet.dart).

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../actions.dart';
import '../icons/icons.dart';
import '../layout/lines.dart';
import '../foundation/pop_in.dart';
import '../tokens.dart';
import '../lists/list_row.dart';

/// Elevated menu surface: a [BlockCard] that clips its content.
class MenuSurface extends StatelessWidget {
  const MenuSurface({
    super.key,
    required this.child,
    this.radius,
    this.padding,
    this.width,
    this.ears = false,
  });
  final Widget child;

  /// The size of the corners, made [Radii.uneven]; null uses the panel's.
  final double? radius;
  final EdgeInsetsGeometry? padding;
  final double? width;

  /// Cat ears on top, for a surface that waits for an answer.
  final bool ears;

  @override
  Widget build(BuildContext context) {
    final corners = radius == null
        ? context.shape.panel
        : Radii.uneven(radius!);
    return BlockCard(
      width: width,
      borderRadius: corners,
      ears: ears,
      // The padding is inside the clip, so a focus ring has it to draw in.
      child: BlockClip(
        borderRadius: corners,
        child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ),
    );
  }
}

/// The small grey label at the top of a menu section.
class MenuHeader extends StatelessWidget {
  const MenuHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.sm, Space.xs, Space.sm, Space.xs),
    child: Text(
      text,
      style: ts(context.type.uiSmall, context.colors.textTertiary),
    ),
  );
}

/// One menu row: icon (an [Ico] or any [leading] widget), label, optional
/// trailing widget. [danger] draws it in the destructive colour.
/// Forwards to [ListRow]; kept until apps have moved.
class MenuItem extends StatelessWidget {
  const MenuItem({
    super.key,
    required this.label,
    required this.intent,
    this.icon,
    this.leading,
    this.trailing,
    this.selected = false,
    this.danger = false,
    this.onHover,
    this.firstLine = false,
    this.enabled = true,
    this.closesMenu = false,
    this.detail,
  });
  final String label;

  /// A second line under the label, quieter than it: a path, a model, a
  /// status. One line, cut with an ellipsis.
  final String? detail;

  /// [label] stands in for a missing page title (the page's first line):
  /// tertiary italics.
  final bool firstLine;

  /// What a tap does. With no enabled Action for it the row is inert and
  /// drawn disabled.
  final Intent intent;

  /// False draws the row disabled and does not run [intent], whatever the
  /// Intent would resolve to. Semantics and the control inventory report it
  /// disabled. For a pick row: `enabled: valid`.
  final bool enabled;

  /// Closes the popover the row is in, then runs [intent]: for a command that
  /// opens a dialog or a file chooser. The handler is resolved as usual (in the
  /// route first, then at the opener), so the row is disabled when nothing
  /// enabled answers. Outside a popover it pops nothing and just runs the
  /// Intent. A [PickIntent] row already closes its popover; this has no
  /// further effect there.
  final bool closesMenu;
  final Ico? icon;
  final Widget? leading;
  final Widget? trailing;
  final bool selected;
  final bool danger;
  final VoidCallback? onHover;

  @override
  Widget build(BuildContext context) {
    VoidCallback Function(VoidCallback handler)? wrap;
    if (closesMenu &&
        intent is! PickIntent<Object?> &&
        ModalRoute.of(context) is PopoverRoute) {
      final navigator = Navigator.of(context);
      wrap = (handler) => () {
        navigator.pop();
        handler();
      };
    }
    return ListRow(
      label: label,
      intent: intent,
      icon: icon,
      leading: leading,
      detail: detail,
      trailing: trailing,
      selected: selected,
      danger: danger,
      touchTarget: false,
      markAs: MenuItem,
      controlKey: key,
      enabled: enabled,
      firstLine: firstLine,
      onHover: onHover,
      wrapHandler: wrap,
    );
  }
}

class MenuSeparator extends StatelessWidget {
  const MenuSeparator({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.xs),
    child: HLine(color: context.colors.border),
  );
}

/// A menu of [MenuItem]s and separators on a [MenuSurface].
class MenuList extends StatelessWidget {
  const MenuList({
    super.key,
    required this.children,
    this.width = Widths.menu,
    this.header,
  });
  final List<Widget> children;
  final double width;
  final String? header;

  @override
  Widget build(BuildContext context) => MenuSurface(
    width: width,
    padding: const EdgeInsets.all(Space.xs),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [if (header != null) MenuHeader(header!), ...children],
    ),
  );
}

/// A popup with a transparent barrier that shows [builder]'s menu below
/// (or above, when there is no room) the global rectangle [anchor]. The
/// route turns it into the coordinates of the navigator's overlay, so a
/// navigator that is offset, scaled or rotated in the window places the
/// popover under the anchor all the same, and the edges it keeps clear of
/// are the overlay's, not the window's.
class PopoverRoute<T> extends PopupRoute<T> {
  PopoverRoute({
    required this.anchor,
    required this.builder,
    this.duration = Motion.fast,
    this.opener,
    this.above = false,
    this.keepFocus = false,
  }) : super(requestFocus: keepFocus ? false : null);
  final Rect anchor;
  final WidgetBuilder builder;
  final Duration duration;

  /// The context that opened the popover: controls inside find the Actions
  /// visible there (see [RouteOpener]), and a `PickIntent` pops the popover.
  final BuildContext? opener;

  /// Whether it opens above [anchor], in the middle over it, for a bar at the
  /// bottom edge. It then never covers the anchor: tall content gets the height
  /// that is left above it.
  final bool above;

  /// Whether the keyboard focus stays where it is. A text field keeps it, and
  /// the on-screen keyboard stays open while the person uses the popover. Esc
  /// closes the popover all the same.
  final bool keepFocus;

  @override
  void install() {
    super.install();
    if (keepFocus) FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    if (keepFocus) FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    super.dispose();
  }

  // The focus is outside the route, so Esc would go to what is below it.
  KeyEventResult _onKey(KeyEvent event) {
    if (!isCurrent ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    navigator?.maybePop();
    return KeyEventResult.handled;
  }

  // A tap beside a text field takes its focus on some platforms.
  Widget _keepingFocus(Widget child) =>
      keepFocus ? TextFieldTapRegion(child: child) : child;

  @override
  Widget buildModalBarrier() => _keepingFocus(super.buildModalBarrier());

  /// [anchor] in the overlay's own coordinates; [anchor] itself when the
  /// overlay is not laid out or its transform cannot be inverted.
  Rect _anchorInOverlay() {
    final overlay = navigator?.overlay?.context.findRenderObject();
    if (overlay is! RenderBox || !overlay.hasSize) return anchor;
    final fromWindow = overlay.getTransformTo(null);
    if (fromWindow.invert() == 0) return anchor;
    return MatrixUtils.transformRect(fromWindow, anchor);
  }

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'Close';
  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final page = RouteDismissActions(
      child: CustomSingleChildLayout(
        delegate: _PopoverLayout(
          _anchorInOverlay(),
          above: above,
          top: above ? MediaQuery.paddingOf(context).top : 0,
        ),
        child: PopIn(
          from: Blocks.menuPopFrom,
          alignment: above ? Alignment.bottomCenter : Alignment.topCenter,
          child: _keepingFocus(builder(context)),
        ),
      ),
    );
    final from = opener;
    return from == null
        ? page
        : RouteOpener(opener: from, answersPick: true, child: page);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => MediaQuery.disableAnimationsOf(context)
      ? child
      : FadeTransition(opacity: animation, child: child);
}

class _PopoverLayout extends SingleChildLayoutDelegate {
  _PopoverLayout(this.anchor, {required this.above, required this.top});
  final Rect anchor;
  final bool above;

  /// What the system covers at the top edge.
  final double top;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => above
      ? constraints.loosen().copyWith(
          maxHeight: math.max(0, anchor.top - Space.xxs - Space.sm - top),
        )
      : constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) {
    const m = Space.sm;
    final left = above ? anchor.center.dx - child.width / 2 : anchor.left;
    final x = math.max(m, math.min(left, size.width - child.width - m));
    if (above) return Offset(x, anchor.top - Space.xxs - child.height);
    final below = anchor.bottom + Space.xxs;
    final y = below + child.height <= size.height - m
        ? below
        : math.max(m, anchor.top - Space.xxs - child.height);
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PopoverLayout old) =>
      old.anchor != anchor || old.above != above || old.top != top;
}

/// Shows [builder] as a popover under the global rectangle [anchor]; completes
/// with what it pops. Controls inside see the Actions visible at [context], and a `MenuItem`
/// whose intent is a `PickIntent(value)` pops the popover with `value`.
///
/// From a bar at the bottom edge, open it [above]. Beside a text field with an
/// on-screen keyboard, [keepFocus] leaves both as they are.
Future<T?> showPopover<T>(
  BuildContext context,
  Rect anchor,
  WidgetBuilder builder, {
  bool above = false,
  bool keepFocus = false,
}) => Navigator.of(context).push(
  PopoverRoute<T>(
    anchor: anchor,
    builder: builder,
    duration: Motion.of(context).fast,
    opener: context,
    above: above,
    keepFocus: keepFocus,
  ),
);

/// The global rectangle of [context]'s render box (to anchor a popover): the
/// box as painted, so under a scale or rotation it is the bounding rectangle of
/// the transformed box.
Rect globalRectOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}
