// A column of cards that share its height fairly: one that needs less than its
// equal share takes only what it needs, and the rest goes to the others. A
// Column of Flexibles stops at the equal shares and leaves what a small child
// does not use.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [children] one under another, each [gap] above the next or the end,
/// sharing the height. Each is given a maximum height to fit, by scrolling
/// its own body.
///
/// With [weights], one per child, a child's share is in that proportion; what it
/// does not take still goes to the others.
///
/// A child is not asked to fit below [least] (or the whole height, if that is
/// less): when that does not leave room for all, the column scrolls.
class FairColumn extends StatelessWidget {
  /// Creates the column.
  const FairColumn({
    super.key,
    required this.gap,
    required this.least,
    required this.children,
    this.weights,
  });

  /// The space below each child.
  final double gap;

  /// The least height a child that needs more is given.
  final double least;

  /// What shares the height, each keyed to keep its state.
  final List<Widget> children;

  /// The proportion of the height each child is offered; equal when null.
  final List<int>? weights;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      primary: false,
      child: _Shares(
        gap: gap,
        least: least,
        height: box.maxHeight,
        weights: weights,
        children: children,
      ),
    ),
  );
}

class _Shares extends MultiChildRenderObjectWidget {
  const _Shares({
    required this.gap,
    required this.least,
    required this.height,
    required this.weights,
    required super.children,
  });

  final double gap;
  final double least;

  /// The height to share: what is seen of the scroll view.
  final double height;
  final List<int>? weights;

  @override
  _RenderShares createRenderObject(BuildContext context) =>
      _RenderShares(gap, least, height, weights);

  @override
  void updateRenderObject(BuildContext context, _RenderShares renderObject) {
    renderObject
      ..gap = gap
      ..least = least
      ..height = height
      ..weights = weights;
  }
}

class _Share extends ContainerBoxParentData<RenderBox> {}

class _RenderShares extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Share>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Share> {
  _RenderShares(this._gap, this._least, this._height, this._weights);

  List<int>? _weights;
  set weights(List<int>? value) {
    if (listEquals(value, _weights)) return;
    _weights = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Share) child.parentData = _Share();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final open = getChildrenAsList();
    final weigh = {
      for (final (i, child) in open.indexed) child: _weights?[i] ?? 1,
    };
    var left = math.max(0.0, _height - _gap * open.length);
    final floor = math.max(0.0, math.min(_least, _height - _gap));
    // Every child that takes less than it is offered is done, and what it
    // leaves raises the share of the others, until none does.
    var settled = true;
    while (settled && open.isNotEmpty) {
      final share = left / open.fold(0, (sum, child) => sum + weigh[child]!);
      settled = false;
      open.removeWhere((child) {
        final most = math.max(share * weigh[child]!, floor);
        child.layout(
          BoxConstraints(minWidth: width, maxWidth: width, maxHeight: most),
          parentUsesSize: true,
        );
        if (child.size.height > most - precisionErrorTolerance) return false;
        left = math.max(0, left - child.size.height);
        return settled = true;
      });
    }
    var y = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      (child.parentData! as _Share).offset = Offset(0, y);
      y += child.size.height + _gap;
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
