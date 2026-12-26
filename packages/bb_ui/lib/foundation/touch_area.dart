// A minimum tappable area around a control that keeps its drawn size.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The distance inside the child's edge where a surplus tap is clamped, so it
/// lands on the child rather than its boundary.
const _hitEpsilon = 0.01;

/// Gives [child] a touch area at least [minWidth] wide and [minHeight] tall:
/// the child keeps its drawn size and sits in the middle, and a tap in the
/// space around it reaches the child. Neighbours in a row or a wrap stack
/// their areas without overlap, since each one's layout box is the area. A width
/// the parent sets reaches the child, so a control fills it as it does without
/// a touch area.
class TouchArea extends SingleChildRenderObjectWidget {
  const TouchArea({
    super.key,
    required this.minHeight,
    this.minWidth = 0,
    this.inset = 0,
    super.child,
  });

  final double minHeight;
  final double minWidth;

  /// How far inside the child's edge a tap from outside lands: the width of a
  /// frame around the child's own tappable parts.
  final double inset;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTouchArea(minHeight, minWidth, inset);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTouchArea)
        ..minHeight = minHeight
        ..minWidth = minWidth
        ..inset = inset;
}

class _RenderTouchArea extends RenderShiftedBox {
  _RenderTouchArea(this._minHeight, this._minWidth, this.inset) : super(null);

  // Read by hit tests only, so a change needs no layout.
  double inset;

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  double _minWidth;
  set minWidth(double value) {
    if (value == _minWidth) return;
    _minWidth = value;
    markNeedsLayout();
  }

  BoxConstraints _forChild(BoxConstraints constraints) =>
      constraints.copyWith(minHeight: 0);

  double _atLeast(double size, double min) => size < min ? min : size;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _atLeast(super.computeMinIntrinsicWidth(height), _minWidth);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _atLeast(super.computeMaxIntrinsicWidth(height), _minWidth);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _atLeast(super.computeMinIntrinsicHeight(width), _minHeight);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _atLeast(super.computeMaxIntrinsicHeight(width), _minHeight);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final size = child?.getDryLayout(_forChild(constraints)) ?? Size.zero;
    return constraints.constrain(
      Size(
        size.width < _minWidth ? _minWidth : size.width,
        size.height < _minHeight ? _minHeight : size.height,
      ),
    );
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.constrain(Size.zero);
      return;
    }
    c.layout(_forChild(constraints), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        c.size.width < _minWidth ? _minWidth : c.size.width,
        c.size.height < _minHeight ? _minHeight : c.size.height,
      ),
    );
    (c.parentData! as BoxParentData).offset = Offset(
      (size.width - c.size.width) / 2,
      (size.height - c.size.height) / 2,
    );
  }

  double _onto(double at, double start, double length) {
    final edge = inset * 2 < length ? inset : 0.0;
    return at.clamp(start + edge, start + length - edge - _hitEpsilon);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    final data = c.parentData! as BoxParentData;
    final left = data.offset.dx, top = data.offset.dy;
    // A tap beside, above or below the child lands on its nearest edge.
    final x = _onto(position.dx, left, c.size.width);
    final y = _onto(position.dy, top, c.size.height);
    return result.addWithPaintOffset(
      offset: Offset(left, top),
      position: Offset(x, y),
      hitTest: (result, local) => c.hitTest(result, position: local),
    );
  }
}
