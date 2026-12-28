// How a dialog shares its height: a head and a foot that stay in sight, and
// between them a body that scrolls. Used by the dialogs of the kit.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The most height the content of a panel has. The panel puts its content in a
/// scroll view, so that all of any content can be reached; a [DialogStack] in it
/// keeps to this height and scrolls its own body instead.
class DialogRoom extends InheritedWidget {
  const DialogRoom({super.key, required this.height, required super.child});
  final double height;

  /// The height around [context], or infinity where nothing limits it.
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DialogRoom>()?.height ??
      double.infinity;

  /// Whether the room around [context] is so low that a dialog has to save on
  /// its title and its padding, as in a low window with a keyboard open.
  static bool isLow(BuildContext context) => of(context) < Heights.dialogMin;

  @override
  bool updateShouldNotify(DialogRoom oldWidget) => height != oldWidget.height;
}

/// [head], [body] and [foot] under each other, as tall as they are or as the
/// room there is: [body] gives way, and has to scroll. [foot] is at the bottom.
///
/// In a [DialogRoom] too low for even a line of the body it is taller than the
/// room, and the panel scrolls as a whole.
class DialogStack extends MultiChildRenderObjectWidget {
  DialogStack({
    super.key,
    Widget head = const SizedBox.shrink(),
    required Widget body,
    required Widget foot,
  }) : super(children: [head, body, foot]);

  @override
  RenderDialogStack createRenderObject(BuildContext context) =>
      RenderDialogStack(DialogRoom.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDialogStack renderObject,
  ) => renderObject.room = DialogRoom.of(context);
}

class _Part extends ContainerBoxParentData<RenderBox> {}

/// The render object of [DialogStack].
class RenderDialogStack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Part>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Part> {
  RenderDialogStack(this._room);

  /// The least of the body that shows.
  static const _least = Space.xxxl;

  double _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Part) child.parentData = _Part();
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .map((child) => child.getMinIntrinsicWidth(double.infinity))
      .reduce(math.max);

  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList()
      .map((child) => child.getMaxIntrinsicWidth(double.infinity))
      .reduce(math.max);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => getChildrenAsList().fold(
    0,
    (sum, child) => sum + child.getMaxIntrinsicHeight(width),
  );

  /// Lays the parts out with [layout] and gives their sizes.
  (Size, Size, Size) _sizes(BoxConstraints constraints, ChildLayouter layout) {
    final [head, body, foot] = getChildrenAsList();
    final wide = constraints.hasBoundedWidth
        ? BoxConstraints.tightFor(width: constraints.maxWidth)
        : const BoxConstraints();
    final top = layout(head, wide), bottom = layout(foot, wide);
    final around = top.height + bottom.height;
    final rest = constraints.hasBoundedHeight
        ? math.max(0.0, constraints.maxHeight - around)
        : math.max(_least, _room - around);
    return (top, layout(body, wide.copyWith(maxHeight: rest)), bottom);
  }

  Size _total(BoxConstraints constraints, (Size, Size, Size) parts) {
    final (head, body, foot) = parts;
    return constraints.constrain(
      Size(
        [head.width, body.width, foot.width].reduce(math.max),
        head.height + body.height + foot.height,
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _total(
    constraints,
    _sizes(constraints, ChildLayoutHelper.dryLayoutChild),
  );

  @override
  void performLayout() {
    final parts = _sizes(constraints, ChildLayoutHelper.layoutChild);
    size = _total(constraints, parts);
    final [head, body, foot] = getChildrenAsList();
    void place(RenderBox child, double y) =>
        (child.parentData! as _Part).offset = Offset(0, y);
    place(head, 0);
    place(body, parts.$1.height);
    place(foot, math.max(parts.$1.height, size.height - parts.$3.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
