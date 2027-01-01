// Turns what the kit painted and what it told screen readers into the plain
// records of parity/README.md. Nothing here knows a component by name: paint
// comes from walking the render tree with a recording painting context, and
// semantics from the real semantics tree.

import 'dart:typed_data';
import 'dart:ui' as ui show Tristate;

import 'package:bb_ui/bb_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'registry.dart';

/// Rounds to 0.1 and drops a zero fraction, so 24.0 is written 24.
Object n(num v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.round() : r;
}

List<Object> rectJson(Rect r) => [n(r.left), n(r.top), n(r.width), n(r.height)];

String hex(Color c, [double opacity = 1]) {
  final a = (c.a * opacity * 255).round();
  final v = c.toARGB32() & 0xFFFFFF;
  String two(int x) => x.toRadixString(16).padLeft(2, '0');
  return '#${v.toRadixString(16).padLeft(6, '0')}${two(a)}';
}

/// The stage's own background is not part of what a control paints.
const stageBackground = ValueKey<String>('parity-stage-background');

/// Paints a render tree into a list of records instead of pixels.
///
/// It is a [PaintingContext] that follows the real `paint` of every render
/// object, so order, offsets, transforms, clips and opacity are the kit's.
/// Boxes, text and fields are read from their render objects; custom painters
/// (focus rings) draw into [canvas], which records rects and rounded rects.
class PaintExtractor extends PaintingContext {
  PaintExtractor() : super(ContainerLayer(), Rect.largest);

  final List<Json> out = [];
  Matrix4 matrix = Matrix4.identity();
  double opacity = 1;
  Rect? clip;
  final List<RenderObject> _stack = [];
  late final _RecordingCanvas _canvas = _RecordingCanvas(this);

  /// Paints [root] at the origin.
  List<Json> extract(RenderObject root) {
    paintChild(root, Offset.zero);
    return out;
  }

  @override
  Canvas get canvas => _canvas;

  bool get _inCustomPaint =>
      _stack.isNotEmpty && _stack.last is RenderCustomPaint;

  Rect _global(Rect local) => MatrixUtils.transformRect(matrix, local);

  @override
  void paintChild(RenderObject child, Offset offset) {
    _stack.add(child);
    try {
      _paint(child, offset);
    } finally {
      _stack.removeLast();
    }
  }

  void _paint(RenderObject child, Offset offset) {
    if (child is RenderParagraph) {
      _paragraph(child, offset);
      // What stands in a line as a widget is painted as anything else is.
      for (var c = child.firstChild; c != null; c = child.childAfter(c)) {
        final at = (c.parentData! as TextParentData).offset;
        if (at != null) paintChild(c, offset + at);
      }
      return;
    }
    if (child is RenderEditable) {
      _editable(child, offset);
      return;
    }
    final creator = child.debugCreator;
    if (creator is DebugCreator && child is RenderBox) {
      final widget = creator.element.widget;
      if (widget is ColoredBox && widget.key != stageBackground) {
        _box(_global(offset & child.size), fill: widget.color);
      }
    }
    if (child is RenderCustomPaint) {
      final painter = child.painter;
      if (painter is IcoPainter) {
        out.add({
          'kind': 'icon',
          'name': painter.icon.name,
          'rect': rectJson(_global(offset & child.size)),
          'color': hex(painter.color, opacity),
        });
        return;
      }
    }
    // A table paints what decorates its rows itself, before what is in them.
    if (child is RenderTable) {
      for (final (i, d) in child.rowDecorations.indexed) {
        if (d == null) continue;
        _decoration(d, child.getRowBox(i).shift(offset), TextDirection.ltr);
      }
    }
    if (child is RenderDecoratedBox) {
      if (child.position == DecorationPosition.background) {
        _decorated(child, offset);
      }
      child.paint(this, offset);
      if (child.position == DecorationPosition.foreground) {
        _decorated(child, offset);
      }
      return;
    }
    child.paint(this, offset);
  }

  void _box(
    Rect rect, {
    Color? fill,
    List<double>? radius,
    Json? border,
    Json? borders,
    List<Json>? shadow,
  }) {
    final visibleFill = fill != null && fill.a * opacity > 0;
    if (!visibleFill && border == null && borders == null && shadow == null) {
      return;
    }
    out.add({
      'kind': 'box',
      'rect': rectJson(rect),
      if (visibleFill) 'fill': hex(fill, opacity),
      if (radius != null && radius.any((r) => r > 0))
        'radius': [for (final r in radius) n(r)],
      'border': ?border,
      'borders': ?borders,
      'shadow': ?shadow,
    });
  }

  Json? _side(BorderSide s) => s.style == BorderStyle.none || s.width <= 0
      ? null
      : {'width': n(s.width), 'color': hex(s.color, opacity)};

  void _decorated(RenderDecoratedBox box, Offset offset) => _decoration(
    box.decoration,
    offset & box.size,
    box.configuration.textDirection ?? TextDirection.ltr,
  );

  void _decoration(Decoration d, Rect rect, TextDirection direction) {
    if (d is! BoxDecoration) return;
    final radius = d.borderRadius?.resolve(direction);
    Json? border, borders;
    final b = d.border;
    if (b is Border) {
      final sides = {
        'top': _side(b.top),
        'right': _side(b.right),
        'bottom': _side(b.bottom),
        'left': _side(b.left),
      };
      final present = {
        for (final e in sides.entries)
          if (e.value != null) e.key: e.value!,
      };
      if (present.length == 4 &&
          present.values.every(
            (s) =>
                s['width'] == present['top']!['width'] &&
                s['color'] == present['top']!['color'],
          )) {
        border = present['top'];
      } else if (present.isNotEmpty) {
        borders = present;
      }
    }
    final shadows = <Json>[
      for (final s in d.boxShadow ?? const <BoxShadow>[])
        if (s.color.a * opacity > 0)
          {
            'color': hex(s.color, opacity),
            'x': n(s.offset.dx),
            'y': n(s.offset.dy),
            'blur': n(s.blurRadius),
            'spread': n(s.spreadRadius),
          },
    ];
    _box(
      _global(rect),
      fill: d.color,
      radius: radius == null
          ? null
          : [
              radius.topLeft.x,
              radius.topRight.x,
              radius.bottomRight.x,
              radius.bottomLeft.x,
            ],
      border: border,
      borders: borders,
      shadow: shadows.isEmpty ? null : shadows,
    );
  }

  /// The styled pieces of [span], each with the style it is drawn in.
  List<(String, TextStyle)> _runs(InlineSpan span) {
    final runs = <(String, TextStyle)>[];
    void walk(InlineSpan s, TextStyle? parent) {
      final own = s.style;
      final style = parent == null
          ? own
          : (own == null ? parent : parent.merge(own));
      if (s is TextSpan) {
        final text = s.text;
        if (text != null && text.isNotEmpty) {
          runs.add((text, style ?? const TextStyle()));
        }
        for (final c in s.children ?? const <InlineSpan>[]) {
          walk(c, style);
        }
      }
    }

    walk(span, null);
    return runs;
  }

  double? _weight(TextStyle s) {
    for (final v in s.fontVariations ?? const <FontVariation>[]) {
      if (v.axis == 'wght') return v.value;
    }
    return s.fontWeight?.value.toDouble();
  }

  Rect? _visible(Rect local, Offset offset, Size own, {bool clipToOwn = true}) {
    var r = _global(local.shift(offset));
    if (clipToOwn) r = r.intersect(_global(offset & own));
    final c = clip;
    if (c != null) r = r.intersect(c);
    return r.width <= 0 || r.height <= 0 ? null : r;
  }

  void _text(
    InlineSpan span,
    List<TextBox> boxes,
    Offset offset,
    Size own, {
    required bool clipToOwn,
    bool ellipsis = false,
  }) {
    final runs = _runs(span);
    if (runs.isEmpty || boxes.isEmpty) return;
    final style = runs.first.$2;
    final color = style.color;
    if (color == null || color.a * opacity <= 0) return;
    var local = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      local = local.expandToInclude(b.toRect());
    }
    final rect = _visible(local, offset, own, clipToOwn: clipToOwn);
    if (rect == null) return;
    final plain = runs.map((r) => r.$1).join();
    final size = style.fontSize ?? 14;
    final spacing = style.letterSpacing ?? 0;
    final weight = _weight(style);
    out.add({
      'kind': 'text',
      'text': plain,
      'rect': rectJson(rect),
      'color': hex(color, opacity),
      'family': style.fontFamily,
      'size': n(size),
      if (weight != null) 'weight': n(weight),
      if (style.height != null) 'line': n(style.height! * size),
      if (spacing != 0) 'tracking': n(spacing),
      if (style.fontStyle == FontStyle.italic) 'italic': true,
      if (ellipsis) 'ellipsis': true,
      if (runs.length > 1)
        'runs': [
          for (final r in runs)
            {
              'text': r.$1,
              'color': hex(r.$2.color ?? color, opacity),
              if (_weight(r.$2) != null) 'weight': n(_weight(r.$2)!),
            },
        ],
    });
  }

  void _paragraph(RenderParagraph p, Offset offset) {
    final plain = p.text.toPlainText(includeSemanticsLabels: false);
    // A widget the words end or begin with is not part of their box.
    final widget = String.fromCharCode(PlaceholderSpan.placeholderCodeUnit);
    var start = 0, end = plain.length;
    while (start < end && plain[start] == widget) {
      start++;
    }
    while (end > start && plain[end - 1] == widget) {
      end--;
    }
    if (start == end) return;
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end),
    );
    final before = out.length;
    _text(
      p.text,
      boxes,
      offset,
      p.size,
      clipToOwn: p.overflow != TextOverflow.visible,
      ellipsis: p.overflow == TextOverflow.ellipsis && p.didExceedMaxLines,
    );
    // Nor is the space before it part of the words.
    if (end < plain.length && out.length > before) {
      out.last['text'] = (out.last['text']! as String).trimRight();
    }
  }

  void _editable(RenderEditable e, Offset offset) {
    final span = e.text;
    if (span == null) return;
    final length = span.toPlainText(includeSemanticsLabels: false).length;
    if (length == 0) return;
    final boxes = e.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: length),
    );
    _text(span, boxes, offset, e.size, clipToOwn: true);
  }

  // Layers have no meaning here: the effects are tracked while painting.

  @override
  void appendLayer(Layer layer) {}

  @override
  void addLayer(Layer layer) {}

  @override
  // ignore: must_call_super
  void stopRecordingIfNeeded() {}

  @override
  void setIsComplexHint() {}

  @override
  void setWillChangeHint() {}

  @override
  void pushLayer(
    ContainerLayer childLayer,
    PaintingContextCallback painter,
    Offset offset, {
    Rect? childPaintBounds,
  }) => painter(this, offset);

  void _clipped(Rect rect, PaintingContextCallback painter, Offset offset) {
    final before = clip;
    final g = _global(rect);
    clip = before == null ? g : before.intersect(g);
    try {
      painter(this, offset);
    } finally {
      clip = before;
    }
  }

  @override
  ClipRectLayer? pushClipRect(
    bool needsCompositing,
    Offset offset,
    Rect clipRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.hardEdge,
    ClipRectLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.none) {
      painter(this, offset);
    } else {
      _clipped(clipRect.shift(offset), painter, offset);
    }
    return null;
  }

  @override
  ClipRRectLayer? pushClipRRect(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    RRect clipRRect,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipRRectLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.none) {
      painter(this, offset);
    } else {
      _clipped(clipRRect.outerRect.shift(offset), painter, offset);
    }
    return null;
  }

  @override
  ClipPathLayer? pushClipPath(
    bool needsCompositing,
    Offset offset,
    Rect bounds,
    Path clipPath,
    PaintingContextCallback painter, {
    Clip clipBehavior = Clip.antiAlias,
    ClipPathLayer? oldLayer,
  }) {
    if (clipBehavior == Clip.none) {
      painter(this, offset);
    } else {
      _clipped(bounds.shift(offset), painter, offset);
    }
    return null;
  }

  @override
  ColorFilterLayer pushColorFilter(
    Offset offset,
    ColorFilter colorFilter,
    PaintingContextCallback painter, {
    ColorFilterLayer? oldLayer,
  }) {
    painter(this, offset);
    return ColorFilterLayer(colorFilter: colorFilter);
  }

  @override
  TransformLayer? pushTransform(
    bool needsCompositing,
    Offset offset,
    Matrix4 transform,
    PaintingContextCallback painter, {
    TransformLayer? oldLayer,
  }) {
    final effective = Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..multiply(transform)
      ..translateByDouble(-offset.dx, -offset.dy, 0, 1);
    final before = matrix;
    matrix = before.multiplied(effective);
    try {
      painter(this, offset);
    } finally {
      matrix = before;
    }
    return null;
  }

  @override
  OpacityLayer pushOpacity(
    Offset offset,
    int alpha,
    PaintingContextCallback painter, {
    OpacityLayer? oldLayer,
  }) {
    final before = opacity;
    opacity = before * alpha / 255;
    try {
      painter(this, offset);
    } finally {
      opacity = before;
    }
    return OpacityLayer();
  }
}

/// A canvas that keeps rects and rounded rects drawn by custom painters.
class _RecordingCanvas implements Canvas {
  _RecordingCanvas(this._owner);
  final PaintExtractor _owner;
  Matrix4 _local = Matrix4.identity();
  final List<Matrix4> _saved = [];

  Matrix4 get _total => _owner.matrix.multiplied(_local);

  @override
  void save() => _saved.add(_local.clone());

  @override
  void restore() {
    if (_saved.isNotEmpty) _local = _saved.removeLast();
  }

  @override
  int getSaveCount() => _saved.length + 1;

  @override
  void translate(double dx, double dy) =>
      _local.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) =>
      _local.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void transform(Float64List matrix4) =>
      _local.multiply(Matrix4.fromFloat64List(matrix4));

  @override
  Rect getLocalClipBounds() => Rect.largest;

  @override
  Rect getDestinationClipBounds() => Rect.largest;

  @override
  Float64List getTransform() => _total.storage;

  @override
  void drawRect(Rect rect, Paint paint) =>
      _shape(RRect.fromRectXY(rect, 0, 0), paint);

  @override
  void drawRRect(RRect rrect, Paint paint) => _shape(rrect, paint);

  void _shape(RRect rr, Paint paint) {
    if (!_owner._inCustomPaint) return;
    final color = paint.color;
    if (color.a * _owner.opacity <= 0) return;
    final rect = MatrixUtils.transformRect(_total, rr.outerRect);
    final radius = [
      for (final r in [rr.tlRadiusX, rr.trRadiusX, rr.brRadiusX, rr.blRadiusX])
        n(r),
    ];
    if (paint.style == PaintingStyle.stroke) {
      _owner.out.add({
        'kind': 'ring',
        'rect': rectJson(rect),
        'width': n(paint.strokeWidth),
        'color': hex(color, _owner.opacity),
        'radius': radius,
      });
    } else {
      _owner.out.add({
        'kind': 'box',
        'rect': rectJson(rect),
        'fill': hex(color, _owner.opacity),
        if (radius.any((r) => r != 0)) 'radius': radius,
      });
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The semantics tree as the records of the recording.
///
/// [ids] maps a node's id to the scenario key of the field it belongs to.
List<Json> extractSemantics(SemanticsNode root, Map<int, String> ids) {
  final out = <Json>[];
  var firstRoute = true;
  final intentName = RegExp(r'Intent(<.*>)?$');

  void walk(SemanticsNode node, Matrix4 parent) {
    final transform = node.transform;
    final m = transform == null ? parent : parent.multiplied(transform);
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (!node.isMergedIntoParent && !node.isInvisible && !flags.isHidden) {
      final rect = MatrixUtils.transformRect(m, node.rect);
      String? role;
      if (flags.isTextField) {
        role = 'textbox';
      } else if (flags.scopesRoute) {
        role = firstRoute ? null : 'dialog';
        firstRoute = false;
      } else if (flags.isButton || data.hasAction(SemanticsAction.tap)) {
        role = 'button';
      } else if (data.label.isNotEmpty || data.value.isNotEmpty) {
        role = 'text';
      }
      if (role != null) {
        final id =
            ids[node.id] ??
            (data.identifier.isEmpty || intentName.hasMatch(data.identifier)
                ? null
                : data.identifier);
        final interactive = role == 'button' || role == 'textbox';
        out.add({
          'role': role,
          'id': ?id,
          if (data.label.isNotEmpty) 'label': data.label,
          if (role == 'textbox' && !flags.isObscured) 'value': data.value,
          if (flags.isObscured) 'obscured': true,
          if (flags.isEnabled != ui.Tristate.none)
            'enabled': flags.isEnabled == ui.Tristate.isTrue,
          if (interactive) 'focused': flags.isFocused == ui.Tristate.isTrue,
          if (flags.isSelected != ui.Tristate.none)
            'selected': flags.isSelected == ui.Tristate.isTrue,
          'rect': rectJson(rect),
        });
      }
    }
    for (final c in node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    )) {
      walk(c, m);
    }
  }

  walk(root, Matrix4.identity());
  return out;
}
