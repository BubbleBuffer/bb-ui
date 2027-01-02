// The values of dart:ui. A colour keeps the CSS that names it beside its
// number, so a theme colour comes out as its variable.
import 'dart:math' as math;

String _n(num v) {
  // Three places, without the zeros at the end. No RegExp: it would be all
  // the script has of them.
  if (v == v.truncateToDouble() && v.abs() < 1e15) return v.toInt().toString();
  final s = v.toStringAsFixed(3);
  if (!s.contains('.')) return s;
  var end = s.length;
  while (s[end - 1] == '0') {
    end--;
  }
  return s.substring(0, s[end - 1] == '.' ? end - 1 : end);
}

/// A length in CSS.
String px(num v) => v == 0 ? '0' : '${_n(v)}px';

/// A number in CSS.
String cssNum(num v) => _n(v);

class Color {
  const Color(int value)
    : _value = value & 0xFFFFFFFF,
      expr = null,
      _named = 255;

  /// [value] named by [expr], CSS of this colour with the alpha [named]; that
  /// of [value] unless told.
  const Color.css(int value, this.expr, [int? named])
    : _value = value,
      _named = named ?? (value >> 24) & 0xff;
  const Color.fromARGB(int a, int r, int g, int b)
    : _value =
          ((a & 0xff) << 24 | (r & 0xff) << 16 | (g & 0xff) << 8 | (b & 0xff)),
      expr = null,
      _named = 255;
  Color.fromRGBO(int r, int g, int b, double opacity)
    : this.fromARGB((opacity * 255).round(), r, g, b);

  final int _value;
  final String? expr;

  /// The alpha [expr] already carries.
  final int _named;

  int toARGB32() => _value;
  int get value => _value;
  double get a => ((_value >> 24) & 0xff) / 255;
  double get r => ((_value >> 16) & 0xff) / 255;
  double get g => ((_value >> 8) & 0xff) / 255;
  double get b => (_value & 0xff) / 255;
  int get alpha => (_value >> 24) & 0xff;

  String get _solid =>
      expr ?? '#${(_value & 0xffffff).toRadixString(16).padLeft(6, '0')}';

  /// The CSS of this colour.
  String get css {
    if (expr == null) {
      if (alpha == 255) return _solid;
      return '#${(_value & 0xffffff).toRadixString(16).padLeft(6, '0')}${alpha.toRadixString(16).padLeft(2, '0')}';
    }
    if (alpha == _named) return expr!;
    if (alpha == 0) return 'transparent';
    return alpha < _named
        ? 'color-mix(in srgb, $expr ${_n(alpha / _named * 100)}%, transparent)'
        : 'rgb(from $expr r g b / ${_n(a)})';
  }

  static int _pack(double a, double r, double g, double b) {
    int c(double v) => (v * 255).round().clamp(0, 255);
    return c(a) << 24 | c(r) << 16 | c(g) << 8 | c(b);
  }

  Color withValues({double? alpha, double? red, double? green, double? blue}) {
    final value = _pack(alpha ?? a, red ?? r, green ?? g, blue ?? b);
    // Another red, green or blue is no longer the colour that was named.
    return (value ^ _value) & 0xffffff == 0
        ? Color.css(value, expr, _named)
        : Color(value);
  }

  Color withAlpha(int a) =>
      Color.css((_value & 0xffffff) | (a << 24), expr, _named);
  Color withOpacity(double o) => withValues(alpha: o);

  static Color _mix(Color x, Color y, double t, double alpha) {
    double m(double p, double q) => p + (q - p) * t;
    final value = _pack(alpha, m(x.r, y.r), m(x.g, y.g), m(x.b, y.b));
    if (x.expr == null && y.expr == null) return Color(value);
    if (t <= 0) return Color.css(value, x.expr, x._named);
    if (t >= 1) return Color.css(value, y.expr, y._named);
    return Color.css(
      value,
      'color-mix(in srgb, ${y._solid} ${_n(t * 100)}%, ${x._solid})',
      (x._named + (y._named - x._named) * t).round(),
    );
  }

  static Color? lerp(Color? x, Color? y, double t) {
    if (x == null) return y == null ? null : y.withValues(alpha: y.a * t);
    if (y == null) return x.withValues(alpha: x.a * (1 - t));
    return _mix(x, y, t, x.a + (y.a - x.a) * t);
  }

  static Color alphaBlend(Color foreground, Color background) {
    final f = foreground.a, b = background.a;
    if (f == 0) return background;
    if (f == 1) return foreground;
    final out = f + b * (1 - f);
    return _mix(background, foreground._solidly, f / out, out);
  }

  /// This colour without its alpha. CSS's color-mix weighs a colour by the alpha
  /// its name carries as well, so a tint goes into a blend solid.
  Color get _solidly => expr == null || _named == 255
      ? this
      : Color.css(_value | 0xff000000, 'rgb(from $expr r g b / 1)', 255);

  double computeLuminance() {
    double lin(double c) => c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  }

  @override
  bool operator ==(Object other) =>
      other is Color && other._value == _value && other.expr == expr;
  @override
  int get hashCode => Object.hash(_value, expr);
}

class Offset {
  const Offset(this.dx, this.dy);
  final double dx, dy;
  static const zero = Offset(0, 0);
  Offset operator +(Offset o) => Offset(dx + o.dx, dy + o.dy);
  Offset operator -(Offset o) => Offset(dx - o.dx, dy - o.dy);
  Offset operator *(double f) => Offset(dx * f, dy * f);
  Offset operator /(double f) => Offset(dx / f, dy / f);
  Offset translate(double x, double y) => Offset(dx + x, dy + y);
  Offset operator -() => Offset(-dx, -dy);
  Rect operator &(Size s) => Rect.fromLTWH(dx, dy, s.width, s.height);
  double get distance => math.sqrt(dx * dx + dy * dy);
  double get distanceSquared => dx * dx + dy * dy;
  double get direction => math.atan2(dy, dx);
  bool get isFinite => dx.isFinite && dy.isFinite;
  static Offset? lerp(Offset? a, Offset? b, double t) =>
      a == null && b == null ? null : (a ?? zero) * (1 - t) + (b ?? zero) * t;
  @override
  bool operator ==(Object other) =>
      other is Offset && other.dx == dx && other.dy == dy;
  @override
  int get hashCode => Object.hash(dx, dy);
}

class Size {
  const Size(this.width, this.height);
  const Size.square(double d) : width = d, height = d;
  const Size.fromHeight(double h) : width = double.infinity, height = h;
  final double width, height;
  static const zero = Size(0, 0);
  static const infinite = Size(double.infinity, double.infinity);
  double get aspectRatio => height == 0 ? 0 : width / height;
  double get shortestSide => math.min(width, height);
  double get longestSide => math.max(width, height);
  bool get isEmpty => width <= 0 || height <= 0;
  bool get isFinite => width.isFinite && height.isFinite;
  Offset center(Offset origin) =>
      Offset(origin.dx + width / 2, origin.dy + height / 2);
  bool contains(Offset p) =>
      p.dx >= 0 && p.dx < width && p.dy >= 0 && p.dy < height;
  Size operator *(double f) => Size(width * f, height * f);
  Size operator /(double f) => Size(width / f, height / f);
  @override
  bool operator ==(Object other) =>
      other is Size && other.width == width && other.height == height;
  @override
  int get hashCode => Object.hash(width, height);
}

class Radius {
  const Radius.circular(double r) : x = r, y = r;
  const Radius.elliptical(this.x, this.y);
  final double x, y;
  static const zero = Radius.circular(0);
  Radius operator -(Radius o) => Radius.elliptical(x - o.x, y - o.y);
  Radius operator +(Radius o) => Radius.elliptical(x + o.x, y + o.y);
  Radius operator *(double f) => Radius.elliptical(x * f, y * f);
  Radius operator /(double f) => Radius.elliptical(x / f, y / f);
  @override
  bool operator ==(Object other) =>
      other is Radius && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
}

class Rect {
  const Rect.fromLTRB(this.left, this.top, this.right, this.bottom);
  const Rect.fromLTWH(double l, double t, double w, double h)
    : this.fromLTRB(l, t, l + w, t + h);
  Rect.fromCircle({required Offset center, required double radius})
    : this.fromCenter(center: center, width: radius * 2, height: radius * 2);
  Rect.fromCenter({
    required Offset center,
    required double width,
    required double height,
  }) : this.fromLTRB(
         center.dx - width / 2,
         center.dy - height / 2,
         center.dx + width / 2,
         center.dy + height / 2,
       );
  Rect.fromPoints(Offset a, Offset b)
    : this.fromLTRB(
        math.min(a.dx, b.dx),
        math.min(a.dy, b.dy),
        math.max(a.dx, b.dx),
        math.max(a.dy, b.dy),
      );
  static const zero = Rect.fromLTRB(0, 0, 0, 0);
  static const largest = Rect.fromLTRB(-1e9, -1e9, 1e9, 1e9);
  static Rect? lerp(Rect? a, Rect? b, double t) {
    if (a == null && b == null) return null;
    final from = a ?? Rect.zero, to = b ?? Rect.zero;
    double at(double x, double y) => x + (y - x) * t;
    return Rect.fromLTRB(
      at(from.left, to.left),
      at(from.top, to.top),
      at(from.right, to.right),
      at(from.bottom, to.bottom),
    );
  }

  final double left, top, right, bottom;
  Size get size => Size(width, height);
  double get shortestSide => math.min(width.abs(), height.abs());
  double get longestSide => math.max(width.abs(), height.abs());
  bool get isEmpty => left >= right || top >= bottom;
  Offset get bottomLeft => Offset(left, bottom);
  Offset get bottomRight => Offset(right, bottom);
  Offset get topCenter => Offset(left + width / 2, top);
  Offset get bottomCenter => Offset(left + width / 2, bottom);
  Offset get centerLeft => Offset(left, top + height / 2);
  Offset get centerRight => Offset(right, top + height / 2);
  bool contains(Offset p) =>
      p.dx >= left && p.dx < right && p.dy >= top && p.dy < bottom;
  bool overlaps(Rect o) =>
      right > o.left && o.right > left && bottom > o.top && o.bottom > top;
  Rect shift(Offset by) =>
      Rect.fromLTRB(left + by.dx, top + by.dy, right + by.dx, bottom + by.dy);
  Rect translate(double x, double y) => shift(Offset(x, y));
  Rect inflate(double d) =>
      Rect.fromLTRB(left - d, top - d, right + d, bottom + d);
  Rect deflate(double d) => inflate(-d);
  Rect intersect(Rect o) => Rect.fromLTRB(
    math.max(left, o.left),
    math.max(top, o.top),
    math.min(right, o.right),
    math.min(bottom, o.bottom),
  );
  Rect expandToInclude(Rect o) => Rect.fromLTRB(
    math.min(left, o.left),
    math.min(top, o.top),
    math.max(right, o.right),
    math.max(bottom, o.bottom),
  );
  double get width => right - left;
  double get height => bottom - top;
  Offset get topLeft => Offset(left, top);
  Offset get topRight => Offset(right, top);
  Offset get center => Offset(left + width / 2, top + height / 2);
  @override
  bool operator ==(Object other) =>
      other is Rect &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;
  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

class RRect {
  const RRect.fromRectAndCorners(
    this.outerRect, {
    this.topLeft = Radius.zero,
    this.topRight = Radius.zero,
    this.bottomRight = Radius.zero,
    this.bottomLeft = Radius.zero,
  });
  const RRect.fromRectAndRadius(this.outerRect, Radius radius)
    : topLeft = radius,
      topRight = radius,
      bottomRight = radius,
      bottomLeft = radius;
  final Rect outerRect;
  final Radius topLeft, topRight, bottomRight, bottomLeft;
  double get tlRadiusX => topLeft.x;
  double get trRadiusX => topRight.x;
  double get brRadiusX => bottomRight.x;
  double get blRadiusX => bottomLeft.x;
  double get left => outerRect.left;
  double get top => outerRect.top;
  double get right => outerRect.right;
  double get bottom => outerRect.bottom;
  double get width => outerRect.width;
  double get height => outerRect.height;
}

class FontWeight {
  const FontWeight._(this.value);
  final int value;
  static const w100 = FontWeight._(100),
      w200 = FontWeight._(200),
      w300 = FontWeight._(300);
  static const w400 = FontWeight._(400),
      w500 = FontWeight._(500),
      w600 = FontWeight._(600);
  static const w700 = FontWeight._(700),
      w800 = FontWeight._(800),
      w900 = FontWeight._(900);
  static const normal = w400, bold = w700;
}

enum FontStyle { normal, italic }

class FontVariation {
  const FontVariation(this.axis, this.value);
  final String axis;
  final double value;
  @override
  bool operator ==(Object other) =>
      other is FontVariation && other.axis == axis && other.value == value;
  @override
  int get hashCode => Object.hash(axis, value);
}

class FontFeature {
  const FontFeature.tabularFigures() : feature = 'tnum', value = 1;
  const FontFeature.disable(this.feature) : value = 0;
  const FontFeature(this.feature, [this.value = 1]);
  final String feature;
  final int value;
}

class TextDecoration {
  const TextDecoration._(this.css);
  final String css;
  static const none = TextDecoration._('none');
  static const underline = TextDecoration._('underline');
  static const lineThrough = TextDecoration._('line-through');

  static TextDecoration combine(List<TextDecoration> decorations) {
    final lines = {
      for (final decoration in decorations)
        if (decoration != none) ...decoration.css.split(' '),
    };
    return lines.isEmpty ? none : TextDecoration._(lines.join(' '));
  }

  @override
  bool operator ==(Object other) => other is TextDecoration && other.css == css;

  @override
  int get hashCode => css.hashCode;
}

class Locale {
  const Locale(this.languageCode, [this.countryCode]);
  final String languageCode;
  final String? countryCode;
}

enum Brightness { dark, light }

enum TextAlign { left, right, center, justify, start, end }

enum TextDirection { rtl, ltr }

enum TextBaseline { alphabetic, ideographic }

enum TextLeadingDistribution { proportional, even }

enum TextDecorationStyle { solid, double, dotted, dashed, wavy }

enum Clip { none, hardEdge, antiAlias, antiAliasWithSaveLayer }

enum PaintingStyle { fill, stroke }

enum StrokeCap { butt, round, square }

enum StrokeJoin { miter, round, bevel }

enum SemanticsValidationResult { none, valid, invalid }

enum SemanticsRole {
  none,
  main,
  navigation,
  radioGroup,
  tab,
  tabBar,
  menu,
  menuItem,
  list,
  listItem,
  dialog,
  alert,
  status,
  progressBar,
  table,
  row,
  cell,
  columnHeader,
  complementary,
  contentInfo,
  region,
  form,
  search,
}

typedef VoidCallback = void Function();

double? lerpDouble(num? a, num? b, double t) =>
    a == null && b == null ? null : (a ?? 0) + ((b ?? 0) - (a ?? 0)) * t;

class Paint {
  Color color = const Color(0xFF000000);
  double strokeWidth = 0;
  double strokeMiterLimit = 4;
  PaintingStyle style = PaintingStyle.fill;
  StrokeCap strokeCap = StrokeCap.butt;
  StrokeJoin strokeJoin = StrokeJoin.miter;
  bool isAntiAlias = true;
  Shader? shader;
}

/// A fill that varies across a shape: the colours of a line from [from] to [to].
class Shader {
  const Shader.linear(this.from, this.to, this.colors, this.stops);
  final Offset from, to;
  final List<Color> colors;
  final List<double>? stops;
}
