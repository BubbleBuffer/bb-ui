// A painter on a real canvas: drawn at the device's pixel ratio, once a frame
// at most, only when it says it changed, and only while it can be seen.
import 'dart:js_interop';
import 'dart:math' as math;

import 'canvas.dart';
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'path.dart';
import 'ui.dart';

extension type _Context(JSObject _) implements JSObject {
  external void save();
  external void restore();
  external void translate(double x, double y);
  external void scale(double x, double y);
  external void rotate(double radians);
  external void setTransform(
    double a,
    double b,
    double c,
    double d,
    double e,
    double f,
  );
  external void clearRect(double x, double y, double width, double height);
  external void clip(JSObject path);
  external void fill(JSObject path);
  external void stroke(JSObject path);
  external void fillText(String text, double x, double y);
  external _Metrics measureText(String text);
  external _Gradient createLinearGradient(
    double x0,
    double y0,
    double x1,
    double y1,
  );
  external set fillStyle(JSAny style);
  external set strokeStyle(JSAny style);
  external set lineWidth(double width);
  external set lineCap(String cap);
  external set lineJoin(String join);
  external set miterLimit(double limit);
  external set globalAlpha(double alpha);
  external _Matrix getTransform();
  external void drawImage(JSObject image, double x, double y);
  external _Canvas get canvas;
  external set font(String font);
  external set letterSpacing(String spacing);
}

extension type _Matrix(JSObject _) implements JSObject {
  external double get a;
  external double get b;
  external double get c;
  external double get d;
  external double get e;
  external double get f;
}

extension type _Metrics(JSObject _) implements JSObject {
  external double get width;
  external double get fontBoundingBoxAscent;
  external double get fontBoundingBoxDescent;
}

extension type _Gradient(JSObject _) implements JSObject {
  external void addColorStop(double offset, String color);
}

@JS('Path2D')
extension type _Path._(JSObject _) implements JSObject {
  external _Path();
  external void moveTo(double x, double y);
  external void lineTo(double x, double y);
  external void quadraticCurveTo(double cx, double cy, double x, double y);
  external void bezierCurveTo(
    double ax,
    double ay,
    double bx,
    double by,
    double x,
    double y,
  );
  external void closePath();
}

/// [path] as the canvas takes it, made by its calls: a browser reads them many
/// times faster than it reads a path's words.
_Path _shape(Path path) {
  if (path.native case final made?) return made as _Path;
  final shape = _Path();
  final p = path.points;
  var at = 0;
  for (final verb in path.verbs) {
    switch (verb) {
      case 'M':
        shape.moveTo(p[at], p[at + 1]);
        at += 2;
      case 'L':
        shape.lineTo(p[at], p[at + 1]);
        at += 2;
      case 'Q':
        shape.quadraticCurveTo(p[at], p[at + 1], p[at + 2], p[at + 3]);
        at += 4;
      case 'C':
        shape.bezierCurveTo(
          p[at],
          p[at + 1],
          p[at + 2],
          p[at + 3],
          p[at + 4],
          p[at + 5],
        );
        at += 6;
      default:
        shape.closePath();
    }
  }
  path.native = shape;
  return shape;
}

extension type _Canvas(JSObject _) implements JSObject {
  external _Context getContext(String type);
  external int get width;
  external set width(int width);
  external int get height;
  external set height(int height);
  external _Style get style;
}

extension type _Style(JSObject _) implements JSObject {
  external set cssText(String css);
  external set color(String color);
  external String get transition;
  external set transition(String transition);
}

extension type _Computed(JSObject _) implements JSObject {
  external String get color;
}

extension type _Host(JSObject _) implements JSObject {
  external _Style get style;
  external void replaceChildren(JSObject child);
}

extension type _Fonts(JSObject _) implements JSObject {
  external bool check(String font);
  external JSPromise<JSAny?> load(String font);
}

extension type _Query(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
}

@JS('ResizeObserver')
extension type _Resizes._(JSObject _) implements JSObject {
  external _Resizes(JSFunction changed);
  external void observe(JSObject element);
  external void disconnect();
}

extension type _Resized(JSObject _) implements JSObject {
  external _Box get contentRect;
}

extension type _Box(JSObject _) implements JSObject {
  external double get width;
  external double get height;
}

@JS('IntersectionObserver')
extension type _Sight._(JSObject _) implements JSObject {
  external _Sight(JSFunction changed);
  external void observe(JSObject element);
  external void disconnect();
}

extension type _Seen(JSObject _) implements JSObject {
  external bool get isIntersecting;
}

@JS('document.createElement')
external JSObject _create(String tag);
@JS('document.fonts')
external _Fonts get _fonts;
@JS('getComputedStyle')
external _Computed _computed(JSObject element);
@JS('requestAnimationFrame')
external void _frame(JSFunction run);
@JS('devicePixelRatio')
external double get _ratio;
@JS('matchMedia')
external _Query _media(String query);
@JS('addEventListener')
external void _onWindow(String type, JSFunction listener);

final _ruler = _Canvas(_create('canvas')).getContext('2d');

void _write(_Context context, TextStyle style) {
  context
    ..font = cssFont(style)
    ..letterSpacing = '${style.letterSpacing ?? 0}px';
}

/// Whether [measureText] guesses.
const guessedText = false;

/// Width, height and baseline of one line of [text].
(double, double, double) measureText(String text, TextStyle style) {
  _write(_ruler, style);
  final box = _ruler.measureText(text);
  final up = box.fontBoundingBoxAscent, down = box.fontBoundingBoxDescent;
  final size = style.fontSize ?? 14;
  final height = style.height == null ? up + down : size * style.height!;
  return (box.width, height, height * up / (up + down));
}

/// Runs [painter] on [canvas].
void paintOn(CustomPainter painter, Canvas canvas, Size size) =>
    painter.paint(canvas, size);

/// Those that want drawing in the next frame.
final _waiting = <Painting>{};

/// Those on the page, for what changes every drawing at once.
final _alive = <Painting>{};

void _all() {
  for (final one in _alive) {
    one
      .._colours.clear()
      ..again();
  }
}

/// A theme's colours change with the device, and a canvas holds what it was
/// given; the same for the pixel ratio when the page is zoomed.
final bool _follow = () {
  _media('(prefers-color-scheme:dark)')
      .addEventListener('change', ((JSAny _) => _all()).toJS);
  var ratio = _ratio;
  _onWindow(
    'resize',
    ((JSAny _) {
      if (_ratio == ratio) return;
      ratio = _ratio;
      _all();
    }).toJS,
  );
  return true;
}();

/// How far past its box, of its size, a scaled drawing may still be seen.
const _past = .25;

void _draw() {
  final now = [..._waiting];
  _waiting.clear();
  for (final one in now) {
    one._paint();
  }
}

/// The painting of one CustomPaint.
class Painting implements Shows {
  CustomPainter? _painter;
  _Host? _host;
  _Canvas? _canvas;
  _Resizes? _resizes;
  _Sight? _sight;
  var _width = 0.0, _height = 0.0;
  var _seen = false, _dirty = true, _shown = false;

  /// What each colour comes to here: one that names a variable of the page is
  /// read from it once.
  final _colours = <Color, String>{};

  /// The size the painter draws at, scaled into the box; null draws the box's.
  Size? _own;

  VNode surface(
    Element element,
    CustomPainter painter,
    Size own,
    Css css, {
    bool fitted = false,
  }) {
    _own = fitted ? own : null;
    final old = _painter;
    _painter = painter;
    if (old != null &&
        !identical(old, painter) &&
        (old.runtimeType != painter.runtimeType ||
            painter.shouldRepaint(old))) {
      again();
    }
    final last = retained && forced == 0 ? element.node : null;
    if (last != null &&
        identical(last.own, this) &&
        last.stays &&
        sameCss(last.css, css))
      return last;
    return VNode('div', css: css)..own = this;
  }

  @override
  void show(Object element) {
    final host = _Host(element as JSObject);
    if (_host case final old? when old == host) return;
    dispose();
    _follow;
    _host = host;
    _canvas = null;
    _shown = false;
    _dirty = true;
    _alive.add(this);
    _resizes = _Resizes(
      ((JSArray<_Resized> entries, JSAny _) {
        final box = entries.toDart.last.contentRect;
        if (box.width == _width && box.height == _height) return;
        _width = box.width;
        _height = box.height;
        again();
      }).toJS,
    )..observe(host);
    _sight = _Sight(
      ((JSArray<_Seen> entries, JSAny _) {
        _seen = entries.toDart.last.isIntersecting;
        _want();
      }).toJS,
    )..observe(host);
  }

  void again() {
    _dirty = true;
    _want();
  }

  void _want() {
    if (!_seen || !_dirty || _width <= 0 || _height <= 0) return;
    if (_waiting.isEmpty) _frame(((JSAny _) => _draw()).toJS);
    _waiting.add(this);
  }

  void _paint() {
    final host = _host, painter = _painter;
    if (host == null || painter == null || !_seen || !_dirty) return;
    _dirty = false;
    final own = _own, around = own == null ? 1 : 1 + 2 * _past;
    final wide = (_width * around * _ratio).round(),
        tall = (_height * around * _ratio).round();
    if (wide == 0 || tall == 0) return;
    final canvas = _canvas ??= _Canvas(_create('canvas'))
      ..style.cssText = own == null
          ? 'display:block;width:100%;height:100%'
          : 'position:absolute;max-width:none;left:${-_past * 100}%;top:${-_past * 100}%;'
                'width:${around * 100}%;height:${around * 100}%';
    final context = canvas.getContext('2d');
    if (canvas.width != wide || canvas.height != tall) {
      canvas
        ..width = wide
        ..height = tall;
    } else {
      context
        ..setTransform(1, 0, 0, 1, 0, 0)
        ..clearRect(0, 0, wide.toDouble(), tall.toDouble());
    }
    if (own == null) {
      context.setTransform(wide / _width, 0, 0, tall / _height, 0, 0);
    } else {
      final sharp = wide / (_width * around);
      // Room around the box for what reaches past the drawing's edges.
      final scale = math.min(_width / own.width, _height / own.height);
      context.setTransform(
        sharp * scale,
        0,
        0,
        sharp * scale,
        sharp * ((_width - own.width * scale) / 2 + _width * _past),
        sharp * ((_height - own.height * scale) / 2 + _height * _past),
      );
    }
    final on = _WebCanvas(context, host, _colours);
    painter.paint(on, own ?? Size(_width, _height));
    on._done();
    if (_shown) return;
    // The written drawing stays until the words can be drawn in their font.
    final missing = [
      for (final font in on._words)
        if (!_fonts.check(font)) font,
    ];
    if (missing.isEmpty) {
      _shown = true;
      host.replaceChildren(canvas);
    } else {
      for (final font in missing) {
        _fonts.load(font).toDart.then((_) => again());
      }
    }
  }

  void dispose() {
    _resizes?.disconnect();
    _sight?.disconnect();
    _alive.remove(this);
    _waiting.remove(this);
    _host = null;
  }
}

class _WebCanvas extends Canvas {
  _WebCanvas(this._context, this._host, this._colours) {
    _context.save();
    _context.miterLimit = 4;
  }

  /// The one drawn on: the canvas's own, or the open layer's.
  _Context _context;
  double _miter = 4;

  /// What each open layer is laid onto: at which depth, and how see-through.
  final _layers = <(int, double, _Context)>[];
  final _Host _host;
  var _depth = 0;

  /// The fonts words were written in.
  final _words = <String>{};

  final Map<Color, String> _colours;

  /// What the context is set to, so that it is told only of changes.
  String? _fill, _stroke, _cap, _join;
  double? _line;

  String _colour(Color color) =>
      _colours[color] ??= color.expr == null ? color.css : _read(color.css);

  String _read(String css) {
    // Read back while the host eases, it would be the colour it comes from.
    final style = _host.style;
    final eased = style.transition;
    style.transition = 'none';
    style.color = css;
    final colour = _computed(_host).color;
    style.transition = eased;
    return colour;
  }

  void _filled(String colour) {
    if (colour == _fill) return;
    _context.fillStyle = (_fill = colour).toJS;
  }

  void _forget() {
    _fill = _stroke = _cap = _join = null;
    _line = null;
    _miter = 0;
  }

  void _done() {
    while (_depth > 0) {
      restore();
    }
    _context.restore();
  }

  @override
  void save() {
    _context.save();
    _depth++;
  }

  @override
  void restore() {
    if (_depth == 0) return;
    if (_layers.isNotEmpty && _layers.last.$1 == _depth) {
      final (_, alpha, under) = _layers.removeLast();
      final layer = _context.canvas;
      _context = under;
      _context
        ..save()
        ..setTransform(1, 0, 0, 1, 0, 0)
        ..globalAlpha = alpha
        ..drawImage(layer, 0, 0)
        ..restore();
    }
    _context.restore();
    _depth--;
    _forget();
  }

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    save();
    final from = _context.canvas, at = _context.getTransform();
    final layer = _Canvas(_create('canvas'))
      ..width = from.width
      ..height = from.height;
    _layers.add((_depth, paint.color.a, _context));
    _context = layer.getContext('2d')
      ..setTransform(at.a, at.b, at.c, at.d, at.e, at.f);
    _forget();
  }

  @override
  void translate(double dx, double dy) => _context.translate(dx, dy);
  @override
  void scale(double sx, [double? sy]) => _context.scale(sx, sy ?? sx);
  @override
  void rotate(double radians) => _context.rotate(radians);
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _context.clip(_shape(path));

  JSAny _gradient(Paint paint) {
    final shader = paint.shader!;
    final gradient = _context.createLinearGradient(
      shader.from.dx,
      shader.from.dy,
      shader.to.dx,
      shader.to.dy,
    );
    for (final (i, color) in shader.colors.indexed) {
      gradient.addColorStop(
        shader.stops?[i] ?? i / (shader.colors.length - 1),
        _colour(color),
      );
    }
    return gradient;
  }

  @override
  void drawPath(Path path, Paint paint) {
    final shape = _shape(path);
    final shader = paint.shader;
    if (paint.style == PaintingStyle.fill) {
      if (shader == null) {
        _filled(_colour(paint.color));
      } else {
        _fill = null;
        _context.fillStyle = _gradient(paint);
      }
      _context.fill(shape);
      return;
    }
    if (shader == null) {
      final colour = _colour(paint.color);
      if (colour != _stroke) _context.strokeStyle = (_stroke = colour).toJS;
    } else {
      _stroke = null;
      _context.strokeStyle = _gradient(paint);
    }
    // A width of nothing is a hair: one pixel of the screen.
    final width = paint.strokeWidth == 0 ? 1 / _ratio : paint.strokeWidth;
    if (width != _line) _context.lineWidth = _line = width;
    final cap = paint.strokeCap.name, join = paint.strokeJoin.name;
    if (paint.strokeMiterLimit != _miter)
      _context.miterLimit = _miter = paint.strokeMiterLimit;
    if (cap != _cap) _context.lineCap = _cap = cap;
    if (join != _join) _context.lineJoin = _join = join;
    _context.stroke(shape);
  }

  @override
  void drawText(String text, TextStyle style, Offset at, double baseline) {
    _words.add(cssFont(style, standIns: false));
    _write(_context, style);
    _filled(_colour(style.color ?? const Color(0xFF000000)));
    _context.fillText(text, at.dx, at.dy + baseline);
  }
}
