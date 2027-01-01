// Cards of any height packed into two columns, or one where they don't fit.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// One child of [PackedColumns], with the weight it counts for when the
/// children are placed in columns.
typedef PackedChild = ({Widget child, int weight});

/// The columns of the packed layout.
const _both = 2;

/// Packs [children] into two columns when two of [minCardWidth] fit beside
/// each other, with [gap] between them, and into one column in their own order
/// otherwise.
///
/// Going through the children in order, each goes into the column whose
/// children's weights add up to less so far; the first column takes a tie
/// (left in a left-to-right page). The columns are uneven inside, and the last
/// child of the shorter column stretches so both columns end level.
///
/// Focus goes through one column, then the next. A child keeps its state
/// (typed text, focus, scroll position) when the width changes and it moves to
/// another column. Give the children keys when they can be added, removed or
/// put in another order.
///
/// For cards as high as what is in them. Every child is built, and it needs a
/// bounded width.
class PackedColumns extends StatelessWidget {
  const PackedColumns({
    super.key,
    required this.children,
    this.minCardWidth = Widths.card,
    this.gap = Space.lg,
  });

  /// The children, in reading order, each with its weight.
  final List<PackedChild> children;

  /// The least width of a card that shares its row.
  final double minCardWidth;

  /// Between two cards, beside and below each other.
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (children.length < 2 || width < 2 * minCardWidth + gap) {
        return _PackedBox(
          columns: 1,
          firstCount: children.length,
          gap: gap,
          children: [for (final (:child, weight: _) in children) _whole(child)],
        );
      }
      final first = <int>[], second = <int>[];
      var firstWeight = 0, secondWeight = 0;
      for (final (i, child) in children.indexed) {
        if (firstWeight <= secondWeight) {
          first.add(i);
          firstWeight += child.weight;
        } else {
          second.add(i);
          secondWeight += child.weight;
        }
      }
      return _PackedBox(
        columns: _both,
        firstCount: first.length,
        gap: gap,
        children: [
          for (final i in [...first, ...second]) _whole(children[i].child),
        ],
      );
    },
  );

  // A key moves up to where the children are told apart.
  static Widget _whole(Widget child) => FocusTraversalGroup(
    key: child.key == null ? null : ValueKey(child.key),
    child: Semantics(container: true, explicitChildNodes: true, child: child),
  );
}

class _PackedBox extends MultiChildRenderObjectWidget {
  const _PackedBox({
    required this.columns,
    required this.firstCount,
    required this.gap,
    required super.children,
  });

  final int columns;
  final int firstCount;
  final double gap;

  @override
  _RenderPackedColumns createRenderObject(BuildContext context) =>
      _RenderPackedColumns(
        columns: columns,
        firstCount: firstCount,
        gap: gap,
        direction: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPackedColumns renderObject,
  ) => renderObject
    ..columns = columns
    ..firstCount = firstCount
    ..gap = gap
    ..direction = Directionality.of(context);
}

class _Place extends ContainerBoxParentData<RenderBox> {}

class _RenderPackedColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  _RenderPackedColumns({
    required this._columns,
    required this._firstCount,
    required this._gap,
    required this._direction,
  });

  int _columns;
  set columns(int value) {
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  int _firstCount;
  set firstCount(int value) {
    if (value == _firstCount) return;
    _firstCount = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  double _stackedHeight(
    List<RenderBox> column,
    double width,
    double Function(RenderBox child, double width) heightOf,
  ) {
    var height = 0.0;
    for (final (i, child) in column.indexed) {
      if (i > 0) height += _gap;
      height += heightOf(child, width);
    }
    return height;
  }

  double _height(
    double width,
    double Function(RenderBox child, double width) heightOf,
  ) {
    final children = getChildrenAsList();
    if (_columns == 1) return _stackedHeight(children, width, heightOf);
    final room = (width - _gap) / 2;
    final cut = _firstCount.clamp(0, children.length);
    return math.max(
      _stackedHeight(children.sublist(0, cut), room, heightOf),
      _stackedHeight(children.sublist(cut), room, heightOf),
    );
  }

  double _widest(double Function(RenderBox child) widthOf) =>
      getChildrenAsList().fold(
        0,
        (most, child) => math.max(most, widthOf(child)),
      );

  @override
  double computeMinIntrinsicWidth(double height) =>
      _widest((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _widest((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = constraints.maxWidth;
    return constraints.constrain(
      Size(
        width,
        _height(
          width,
          (child, width) =>
              child.getDryLayout(BoxConstraints.tightFor(width: width)).height,
        ),
      ),
    );
  }

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth, 'PackedColumns needs a bounded width.');
    final width = constraints.maxWidth;
    final children = getChildrenAsList();
    final room = _columns == 1 ? width : (width - _gap) / 2;
    final cut = _columns == 1
        ? children.length
        : _firstCount.clamp(0, children.length);
    final columns = _columns == 1
        ? [children]
        : [children.sublist(0, cut), children.sublist(cut)];

    final heights = <List<double>>[];
    final totals = <double>[];
    for (final column in columns) {
      final columnHeights = <double>[];
      var total = 0.0;
      for (final (i, child) in column.indexed) {
        if (i > 0) total += _gap;
        child.layout(
          BoxConstraints.tightFor(width: room),
          parentUsesSize: true,
        );
        columnHeights.add(child.size.height);
        total += child.size.height;
      }
      heights.add(columnHeights);
      totals.add(total);
    }

    if (_columns == 2 &&
        columns[0].isNotEmpty &&
        columns[1].isNotEmpty &&
        totals[0] != totals[1]) {
      final short = totals[0] < totals[1] ? 0 : 1;
      final tall = 1 - short;
      final at = columns[short].length - 1;
      final child = columns[short][at];
      final height = heights[short][at] + (totals[tall] - totals[short]);
      child.layout(
        BoxConstraints(minWidth: room, maxWidth: room, minHeight: height),
        parentUsesSize: true,
      );
      heights[short][at] = child.size.height;
      var total = 0.0;
      for (final (i, h) in heights[short].indexed) {
        if (i > 0) total += _gap;
        total += h;
      }
      totals[short] = total;
    }

    var height = 0.0;
    for (final (side, column) in columns.indexed) {
      final left = _columns == 1
          ? 0.0
          : side == 0
          ? (_direction == TextDirection.ltr ? 0.0 : room + _gap)
          : (_direction == TextDirection.ltr ? room + _gap : 0.0);
      var top = 0.0;
      for (final (i, child) in column.indexed) {
        if (i > 0) top += _gap;
        (child.parentData! as _Place).offset = Offset(left, top);
        top += heights[side][i];
      }
      height = math.max(height, top);
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
