// The buttons at the foot of a dialog, a panel or a sheet.

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../buttons/label_lines.dart';
import '../tokens.dart';

/// How [DialogButtons] stand next to each other when they fit.
enum DialogRow {
  /// Each as wide as its label, at the end.
  end,

  /// All equally wide, over the whole width.
  even,

  /// Never: always under each other.
  none,
}

/// The buttons of a dialog, a panel or a sheet: in one row with the main one
/// last, or, when their labels do not fit in it, under each other at the full
/// width with the main one on top. The choice follows the labels and the text
/// size, not a fixed width. A label too long for that too takes a second line.
///
/// Give it as the `footer` of `showPanel`, `DialogFrame` or `SheetSurface`:
/// it stays in view there while the content scrolls.
///
/// ```dart
/// DialogButtons(
///   leading: Button.quiet(label: 'Reset', intent: reset),
///   children: [
///     Button.secondary(label: 'Cancel', intent: const DismissIntent()),
///     Button.primary(label: 'Save', intent: save),
///   ],
/// )
/// ```
class DialogButtons extends MultiChildRenderObjectWidget {
  DialogButtons({
    super.key,
    required List<Widget> children,
    Widget? leading,
    this.row = DialogRow.end,
  }) : assert(children.isNotEmpty),
       _hasLeading = leading != null,
       super(
         children: [
           for (final child in [?leading, ...children])
             TwoLineLabels(
               key: child.key == null ? null : ValueKey(child.key),
               child: child,
             ),
         ],
       );

  /// Whether the first child stands on the other side, below all others when
  /// they are stacked.
  final bool _hasLeading;
  bool get hasLeading => _hasLeading;
  final DialogRow row;

  @override
  RenderDialogButtons createRenderObject(BuildContext context) =>
      RenderDialogButtons(
        hasLeading: _hasLeading,
        row: row,
        direction: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDialogButtons renderObject,
  ) => renderObject.update(
    hasLeading: _hasLeading,
    row: row,
    direction: Directionality.of(context),
  );
}

class _Place extends ContainerBoxParentData<RenderBox> {}

/// The render object of [DialogButtons].
class RenderDialogButtons extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  RenderDialogButtons({
    required this._hasLeading,
    required this._row,
    required this._direction,
  });

  static const _gap = Space.sm;

  bool _hasLeading;
  DialogRow _row;
  TextDirection _direction;

  void update({
    required bool hasLeading,
    required DialogRow row,
    required TextDirection direction,
  }) {
    if (hasLeading == _hasLeading && row == _row && direction == _direction) {
      return;
    }
    _hasLeading = hasLeading;
    _row = row;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  static double _wide(RenderBox child) =>
      child.getMaxIntrinsicWidth(double.infinity);

  /// The least width of the row.
  double _rowWidth(List<RenderBox> all) {
    final wide = [for (final child in all) _wide(child)];
    var width = _gap * (all.length - 1);
    if (_row == DialogRow.even) {
      final main = wide.skip(_hasLeading ? 1 : 0);
      width += main.reduce(math.max) * main.length;
      return _hasLeading ? width + wide.first : width;
    }
    return wide.fold(width, (sum, w) => sum + w);
  }

  bool _fits(List<RenderBox> all, double width) =>
      _row != DialogRow.none && _rowWidth(all) <= width;

  /// The width of each child in a row that fits in [width].
  List<double> _widths(List<RenderBox> all, double width) {
    if (_row != DialogRow.even) return [for (final child in all) _wide(child)];
    final lead = _hasLeading ? _wide(all.first) : 0.0;
    final count = all.length - (_hasLeading ? 1 : 0);
    final each = (width - lead - _gap * (all.length - 1)) / count;
    return [if (_hasLeading) lead, for (var i = 0; i < count; i++) each];
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList()
      .map((child) => child.getMinIntrinsicWidth(height))
      .reduce(math.max);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final all = getChildrenAsList();
    return _row == DialogRow.none
        ? all.map(_wide).reduce(math.max)
        : _rowWidth(all);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  double _height(double width, double Function(RenderBox, double) heightOf) {
    final all = getChildrenAsList();
    if (_fits(all, width)) {
      final widths = _widths(all, width);
      return [for (final (i, child) in all.indexed) heightOf(child, widths[i])]
          .reduce(math.max);
    }
    return all.fold(
      _gap * (all.length - 1),
      (sum, child) => sum + heightOf(child, width),
    );
  }

  double _widthIn(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : computeMaxIntrinsicWidth(double.infinity);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final width = _widthIn(constraints);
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
    final all = getChildrenAsList();
    final width = _widthIn(constraints);
    if (_fits(all, width)) {
      _layoutRow(all, width);
      return;
    }
    var y = 0.0;
    for (final child in [
      ...all.skip(_hasLeading ? 1 : 0).toList().reversed,
      if (_hasLeading) all.first,
    ]) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      _place(child, Offset(0, y));
      y += child.size.height + _gap;
    }
    size = constraints.constrain(Size(width, y - _gap));
  }

  void _layoutRow(List<RenderBox> all, double width) {
    final widths = _widths(all, width);
    var height = 0.0;
    for (final (i, child) in all.indexed) {
      child.layout(
        BoxConstraints.tightFor(width: widths[i]),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
    }
    size = constraints.constrain(Size(width, height));
    // From the end, so what is left over is after the leading one.
    var end = width;
    for (var i = all.length - 1; i >= 0; i--) {
      final child = all[i];
      final start = i == 0 && _hasLeading ? 0.0 : end - widths[i];
      _place(
        child,
        Offset(
          _direction == TextDirection.ltr ? start : width - start - widths[i],
          (height - child.size.height) / 2,
        ),
      );
      end = start - _gap;
    }
  }

  static void _place(RenderBox child, Offset offset) =>
      (child.parentData! as _Place).offset = offset;

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
