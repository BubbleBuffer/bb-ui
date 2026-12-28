// Children in rows that follow the room there is. The rows are laid out by one
// render object, so a child that moves to another row stays the same child and
// keeps its state: typed text, focus, scroll position.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Which children share a row, by the room there is.
@immutable
abstract class RowPlan {
  const RowPlan();

  /// The children of every row where there is [room], as their indexes and in
  /// their own order. Less room never gives longer rows.
  List<List<int>> rows(double room);

  /// The share of a row's width a child gets.
  int share(int child) => 1;
}

/// Lays [children] out in the rows of [plan].
///
/// Rows get shorter as soon as they have to, and longer only with
/// [RenderWidthRows.slack] to spare, so neither a slow drag past a threshold nor a
/// scrollbar that appears makes the rows jump back and forth.
///
/// Focus goes through one child before the next, and so does a screen reader.
class WidthRows extends MultiChildRenderObjectWidget {
  WidthRows({
    super.key,
    required this.plan,
    required this.gap,
    required this.runGap,
    required this.level,
    required List<Widget> children,
  }) : super(children: [for (final child in children) _whole(child)]);

  final RowPlan plan;

  /// Between two children in a row, and between two rows.
  final double gap, runGap;

  /// Whether the children of a row are equally high.
  final bool level;

  // A key moves up to where the children are told apart.
  static Widget _whole(Widget child) => FocusTraversalGroup(
    key: child.key == null ? null : ValueKey(child.key),
    child: Semantics(container: true, explicitChildNodes: true, child: child),
  );

  @override
  RenderWidthRows createRenderObject(BuildContext context) => RenderWidthRows(
    plan: plan,
    gap: gap,
    runGap: runGap,
    level: level,
    direction: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, RenderWidthRows renderObject) =>
      renderObject
        ..plan = plan
        ..gap = gap
        ..runGap = runGap
        ..level = level
        ..direction = Directionality.of(context);
}

class _Place extends ContainerBoxParentData<RenderBox> {}

/// The render object of [WidthRows].
class RenderWidthRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  RenderWidthRows({
    required this._plan,
    required this._gap,
    required this._runGap,
    required this._level,
    required this._direction,
  });

  /// How much more room than they need longer rows get before they replace
  /// shorter ones. Wider than a scrollbar.
  static const slack = 24.0;

  RowPlan _plan;
  set plan(RowPlan value) {
    if (value == _plan) return;
    _plan = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double _runGap;
  set runGap(double value) {
    if (value == _runGap) return;
    _runGap = value;
    markNeedsLayout();
  }

  bool _level;
  set level(bool value) {
    if (value == _level) return;
    _level = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  /// The room the last layout planned with; null before the first.
  double? _room;

  /// The room to plan with at [width]: follows a narrower width at once and a
  /// wider one [slack] behind.
  double _roomFor(double width) {
    final last = _room;
    if (last == null || width <= last) return width;
    return math.max(last, width - slack);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  /// Every row's children, each with its width.
  Iterable<List<(RenderBox, double)>> _rows(double width) sync* {
    final children = getChildrenAsList();
    for (final row in _plan.rows(_roomFor(width))) {
      final room = width - _gap * (row.length - 1);
      final shares = row.fold(0, (sum, i) => sum + _plan.share(i));
      yield [
        for (final i in row) (children[i], room * _plan.share(i) / shares),
      ];
    }
  }

  double _height(
    double width,
    double Function(RenderBox child, double width) heightOf,
  ) {
    var height = 0.0;
    for (final (at, row) in _rows(width).indexed) {
      if (at > 0) height += _runGap;
      height += row.fold(0, (most, c) => math.max(most, heightOf(c.$1, c.$2)));
    }
    return height;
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
    assert(constraints.hasBoundedWidth, 'These rows need a bounded width.');
    final width = constraints.maxWidth;
    _room = _roomFor(width);
    var top = 0.0;
    for (final (at, row) in _rows(width).indexed) {
      if (at > 0) top += _runGap;
      for (final (child, room) in row) {
        child.layout(
          BoxConstraints.tightFor(width: room),
          parentUsesSize: true,
        );
      }
      double tallest() =>
          row.fold(0, (most, c) => math.max(most, c.$1.size.height));
      var height = tallest();
      if (_level && row.length > 1) {
        // The others grow to the tallest. Only a least height: a tight one
        // would keep a child that grows later from telling this parent.
        for (final (child, room) in row) {
          if (child.size.height == height) continue;
          child.layout(
            BoxConstraints(minWidth: room, maxWidth: room, minHeight: height),
            parentUsesSize: true,
          );
        }
        height = tallest();
      }
      var start = 0.0;
      for (final (child, room) in row) {
        (child.parentData! as _Place).offset = Offset(
          _direction == TextDirection.ltr ? start : width - start - room,
          top,
        );
        start += room + _gap;
      }
      top += height;
    }
    size = constraints.constrain(Size(width, top));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
