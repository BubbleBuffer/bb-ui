/// A viewport onto a canvas, without widgets: zoom, offset, limits, bounds,
/// fit, reveal and the mapping between screen and content coordinates.
///
/// It is the lower layer of the canvas (`canvas.dart` builds the pointer
/// handling on it) and works alone, for a surface that draws and routes its own
/// input, such as a remote picture that zooms.
library;

// The fields are private and the parameters public, so they cannot be
// initializing formals.
// ignore_for_file: prefer_initializing_formals

import 'package:flutter/widgets.dart';

const _epsilon = 1e-9;
const _defaultMinZoom = 0.1;
const _defaultMaxZoom = 16.0;

/// Where the content may sit in a [BbViewport] with [BbViewport.contentBounds].
enum BbViewportBounds {
  /// The content may go anywhere, or off the view altogether.
  free,

  /// The content always covers the view: the zoom never drops below the one
  /// at which the content fills the view, and the content's edges never come
  /// inside it. A picture that zooms in a window behaves like this.
  cover,

  /// Any point of the content may reach the centre of the view and none can
  /// go further, so the content never leaves the view entirely. A drawing
  /// that may be panned past its edges behaves like this.
  reachable,
}

/// Zoom and pan of a canvas, as a model other code listens to.
///
/// The mapping is `screen = content * zoom + offset`: [offset] is where the
/// content's origin is on screen, in logical pixels of the view. The view is
/// [viewSize] big; set it with [resize] (a `BbCanvas` does so itself).
///
/// ```dart
/// final viewport = BbViewport(minZoom: 1, maxZoom: 4,
///     bounds: BbViewportBounds.cover, contentBounds: Offset.zero & picture);
/// viewport.zoomBy(pointer, 1.1);   // the content point under [pointer] stays
/// final content = viewport.toContent(pointer);
/// ```
class BbViewport extends ChangeNotifier {
  BbViewport({
    double zoom = 1,
    Offset offset = Offset.zero,
    double minZoom = _defaultMinZoom,
    double maxZoom = _defaultMaxZoom,
    BbViewportBounds bounds = BbViewportBounds.free,
    Rect? contentBounds,
    Size viewSize = Size.zero,
    this.resetZoom = 1,
  }) : assert(minZoom > 0 && minZoom <= maxZoom),
       _minZoom = minZoom,
       _maxZoom = maxZoom,
       _bounds = bounds,
       _contentBounds = contentBounds,
       _viewSize = viewSize,
       _zoom = zoom,
       _offset = offset {
    _apply(_zoom, _offset);
  }

  /// The zoom [reset] returns to.
  final double resetZoom;

  double _zoom;
  Offset _offset;
  double _minZoom;
  double _maxZoom;
  BbViewportBounds _bounds;
  Rect? _contentBounds;
  Size _viewSize;

  /// The zoom factor; `1` is one content unit per logical pixel.
  double get zoom => _zoom;

  /// Where the content's origin is on screen.
  Offset get offset => _offset;

  /// The size of the view in logical pixels.
  Size get viewSize => _viewSize;

  /// The extent of the content, for [bounds], [fit] and [reset]; null when the
  /// content has no known edge.
  Rect? get contentBounds => _contentBounds;

  BbViewportBounds get bounds => _bounds;

  /// The limits the app asked for. Use [lowestZoom] and [highestZoom] for
  /// those in force.
  double get minZoom => _minZoom;
  double get maxZoom => _maxZoom;

  /// The zoom at which the content just fills the view on both axes; null
  /// when there is no [contentBounds] or no view yet.
  double? get coverZoom {
    final c = _contentBounds;
    if (c == null || c.isEmpty || _viewSize.isEmpty) return null;
    final x = _viewSize.width / c.width;
    final y = _viewSize.height / c.height;
    return x > y ? x : y;
  }

  /// The lowest zoom in force: [minZoom], or the cover zoom when the bounds
  /// are [BbViewportBounds.cover] and that is higher.
  double get lowestZoom {
    final cover = _bounds == BbViewportBounds.cover ? coverZoom : null;
    return cover != null && cover > _minZoom ? cover : _minZoom;
  }

  /// The highest zoom in force: [maxZoom], but never below [lowestZoom].
  double get highestZoom => _maxZoom < lowestZoom ? lowestZoom : _maxZoom;

  /// Whether the zoom differs from [resetZoom].
  bool get isZoomed => (_zoom - resetZoom).abs() > _epsilon;

  /// The part of the content in view, in content coordinates.
  Rect get visibleContent => rectToContent(Offset.zero & _viewSize);

  /// The mapping as a matrix, to hand to a `Transform` that holds content
  /// drawn in its own units.
  Matrix4 get matrix => Matrix4(
    _zoom,
    0,
    0,
    0,
    0,
    _zoom,
    0,
    0,
    0,
    0,
    1,
    0,
    _offset.dx,
    _offset.dy,
    0,
    1,
  );

  // Mapping ----------------------------------------------------------------

  Offset toContent(Offset screen) => (screen - _offset) / _zoom;
  Offset toScreen(Offset content) => content * _zoom + _offset;

  Rect rectToContent(Rect screen) =>
      Rect.fromPoints(toContent(screen.topLeft), toContent(screen.bottomRight));
  Rect rectToScreen(Rect content) =>
      Rect.fromPoints(toScreen(content.topLeft), toScreen(content.bottomRight));

  /// A length on screen as content units, and back.
  double lengthToContent(double screen) => screen / _zoom;
  double lengthToScreen(double content) => content * _zoom;

  // Changes ----------------------------------------------------------------

  /// Sets the size of the view. The offset keeps its value and the bounds are
  /// applied again, which can move the content.
  ///
  /// Returns whether anything changed. With [notify] false the listeners are
  /// not told, for a caller that sizes the viewport while building; it then
  /// calls [notifyChanged] after the frame.
  bool resize(Size size, {bool notify = true}) {
    if (size == _viewSize) return false;
    _viewSize = size;
    _apply(_zoom, _offset, force: true, notify: notify);
    return true;
  }

  /// Tells the listeners the viewport changed, after a [resize] that did not.
  void notifyChanged() => notifyListeners();

  set minZoom(double value) => _setLimits(value, _maxZoom);
  set maxZoom(double value) => _setLimits(_minZoom, value);

  set bounds(BbViewportBounds value) {
    if (value == _bounds) return;
    _bounds = value;
    _apply(_zoom, _offset, force: true);
  }

  set contentBounds(Rect? value) {
    if (value == _contentBounds) return;
    _contentBounds = value;
    _apply(_zoom, _offset, force: true);
  }

  void _setLimits(double min, double max) {
    assert(min > 0 && min <= max);
    if (min == _minZoom && max == _maxZoom) return;
    _minZoom = min;
    _maxZoom = max;
    _apply(_zoom, _offset, force: true);
  }

  /// Sets zoom and offset together; both are clamped.
  void jumpTo({double? zoom, Offset? offset}) =>
      _apply(zoom ?? _zoom, offset ?? _offset);

  /// Zooms to [zoom], keeping the content under the screen point [focal]
  /// where it is (unless the bounds stop it).
  void zoomAt(Offset focal, double zoom) {
    final next = _clampZoom(zoom);
    final ratio = next / _zoom;
    _apply(next, focal - (focal - _offset) * ratio);
  }

  /// Multiplies the zoom by [factor] about the screen point [focal].
  void zoomBy(Offset focal, double factor) => zoomAt(focal, _zoom * factor);

  /// Zooms about the centre of the view.
  void zoomAtCenter(double zoom) => zoomAt(_viewCenter, zoom);

  /// Moves the content by [delta] screen pixels.
  void panBy(Offset delta) => _apply(_zoom, _offset + delta);

  /// Puts the content point [content] at the centre of the view, and sets
  /// [zoom] when given. This is how a camera follows a point.
  void centerOn(Offset content, {double? zoom}) {
    final z = zoom == null ? _zoom : _clampZoom(zoom);
    _apply(z, _viewCenter - content * z);
  }

  /// Pans the least that brings [content] (a rect in content coordinates)
  /// inside the view less [margin]. A rect too big for that is aligned at its
  /// top-left. Does not change the zoom.
  void reveal(Rect content, {EdgeInsets margin = EdgeInsets.zero}) {
    final inner = margin.deflateRect(Offset.zero & _viewSize);
    final r = rectToScreen(content);
    var dx = 0.0, dy = 0.0;
    if (r.width > inner.width || r.left < inner.left) {
      dx = inner.left - r.left;
    } else if (r.right > inner.right) {
      dx = inner.right - r.right;
    }
    if (r.height > inner.height || r.top < inner.top) {
      dy = inner.top - r.top;
    } else if (r.bottom > inner.bottom) {
      dy = inner.bottom - r.bottom;
    }
    if (dx != 0 || dy != 0) panBy(Offset(dx, dy));
  }

  /// [reveal] for a single content point.
  void revealPoint(Offset content, {EdgeInsets margin = EdgeInsets.zero}) =>
      reveal(Rect.fromPoints(content, content), margin: margin);

  /// The zoom [fit] would set for [rect] (the content bounds by default).
  double? fitZoom({Rect? rect, EdgeInsets padding = EdgeInsets.zero}) {
    final r = rect ?? _contentBounds;
    if (r == null || r.isEmpty || _viewSize.isEmpty) return null;
    final inner = padding.deflateRect(Offset.zero & _viewSize);
    if (inner.isEmpty) return null;
    final x = inner.width / r.width;
    final y = inner.height / r.height;
    return _clampZoom(x < y ? x : y);
  }

  /// Zooms and pans so [rect] (the content bounds by default) fills the view
  /// less [padding] and sits in its middle. With [maxZoom], does not zoom in
  /// past that (a small drawing stays at its size). Does nothing without a
  /// rect or a view size.
  void fit({
    Rect? rect,
    EdgeInsets padding = EdgeInsets.zero,
    double? maxZoom,
  }) {
    final r = rect ?? _contentBounds;
    var z = fitZoom(rect: r, padding: padding);
    if (r == null || z == null) return;
    if (maxZoom != null && z > maxZoom) z = _clampZoom(maxZoom);
    final inner = padding.deflateRect(Offset.zero & _viewSize);
    _apply(z, inner.center - r.center * z);
  }

  /// Goes back to [resetZoom] with the content's top-left corner (the origin
  /// without [contentBounds]) at the top-left of the view.
  void reset() {
    final z = _clampZoom(resetZoom);
    _apply(z, -(_contentBounds?.topLeft ?? Offset.zero) * z);
  }

  // Internals --------------------------------------------------------------

  Offset get _viewCenter => _viewSize.center(Offset.zero);

  double _clampZoom(double z) {
    final lo = lowestZoom, hi = highestZoom;
    return z < lo ? lo : (z > hi ? hi : z);
  }

  Offset _clampOffset(double z, Offset o) {
    final c = _contentBounds;
    if (c == null || _viewSize.isEmpty || _bounds == BbViewportBounds.free) {
      return o;
    }
    return Offset(
      _clampAxis(z, o.dx, c.left, c.right, _viewSize.width),
      _clampAxis(z, o.dy, c.top, c.bottom, _viewSize.height),
    );
  }

  double _clampAxis(double z, double o, double lo, double hi, double view) {
    double min, max;
    if (_bounds == BbViewportBounds.cover) {
      min = view - hi * z;
      max = -lo * z;
      // Content smaller than the view cannot cover it; centre it.
      if (min > max) return (min + max) / 2;
    } else {
      min = view / 2 - hi * z;
      max = view / 2 - lo * z;
    }
    return o < min ? min : (o > max ? max : o);
  }

  void _apply(
    double zoom,
    Offset offset, {
    bool force = false,
    bool notify = true,
  }) {
    final z = _clampZoom(zoom);
    final o = _clampOffset(z, offset);
    final changed = z != _zoom || o != _offset;
    _zoom = z;
    _offset = o;
    if (notify && (changed || force)) notifyListeners();
  }
}
