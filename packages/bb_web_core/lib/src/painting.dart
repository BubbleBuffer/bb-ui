// The values that describe a box and its text, and the CSS each one is.
import 'dart:math' as math;

import 'ui.dart';

class EdgeInsetsGeometry {
  const EdgeInsetsGeometry();
  EdgeInsets resolve(TextDirection? direction) => this as EdgeInsets;
  double get horizontal => resolve(null).left + resolve(null).right;
  double get vertical => resolve(null).top + resolve(null).bottom;
  EdgeInsetsGeometry add(EdgeInsetsGeometry other) =>
      resolve(null) + other.resolve(null);
}

class EdgeInsets extends EdgeInsetsGeometry {
  const EdgeInsets.fromLTRB(this.left, this.top, this.right, this.bottom);
  const EdgeInsets.all(double v) : left = v, top = v, right = v, bottom = v;
  const EdgeInsets.only({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });
  const EdgeInsets.symmetric({double horizontal = 0, double vertical = 0})
    : left = horizontal,
      right = horizontal,
      top = vertical,
      bottom = vertical;
  final double left, top, right, bottom;
  static const zero = EdgeInsets.all(0);

  EdgeInsets operator +(EdgeInsets o) => EdgeInsets.fromLTRB(
    left + o.left,
    top + o.top,
    right + o.right,
    bottom + o.bottom,
  );
  EdgeInsets operator -(EdgeInsets o) => EdgeInsets.fromLTRB(
    left - o.left,
    top - o.top,
    right - o.right,
    bottom - o.bottom,
  );
  EdgeInsets operator *(double f) =>
      EdgeInsets.fromLTRB(left * f, top * f, right * f, bottom * f);
  EdgeInsets copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) => EdgeInsets.fromLTRB(
    left ?? this.left,
    top ?? this.top,
    right ?? this.right,
    bottom ?? this.bottom,
  );
  Size get collapsedSize => Size(left + right, top + bottom);
  Rect inflateRect(Rect r) => Rect.fromLTRB(
    r.left - left,
    r.top - top,
    r.right + right,
    r.bottom + bottom,
  );

  String? get css => left == 0 && top == 0 && right == 0 && bottom == 0
      ? null
      : '${px(top)} ${px(right)} ${px(bottom)} ${px(left)}';

  @override
  bool operator ==(Object other) =>
      other is EdgeInsets &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;
  @override
  int get hashCode => Object.hash(left, top, right, bottom);
}

class EdgeInsetsDirectional extends EdgeInsets {
  const EdgeInsetsDirectional.only({
    double start = 0,
    super.top,
    double end = 0,
    super.bottom,
  }) : super.only(left: start, right: end);
  const EdgeInsetsDirectional.fromSTEB(
    super.start,
    super.top,
    super.end,
    super.bottom,
  ) : super.fromLTRB();
}

class AlignmentGeometry {
  const AlignmentGeometry();
  Alignment resolve(TextDirection? direction) => this as Alignment;
}

class Alignment extends AlignmentGeometry {
  const Alignment(this.x, this.y);
  final double x, y;
  static const topLeft = Alignment(-1, -1),
      topCenter = Alignment(0, -1),
      topRight = Alignment(1, -1);
  static const centerLeft = Alignment(-1, 0),
      center = Alignment(0, 0),
      centerRight = Alignment(1, 0);
  static const bottomLeft = Alignment(-1, 1),
      bottomCenter = Alignment(0, 1),
      bottomRight = Alignment(1, 1);
  static String flex(double v) => v < 0
      ? 'flex-start'
      : v > 0
      ? 'flex-end'
      : 'center';
  @override
  bool operator ==(Object other) =>
      other is Alignment && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
}

class AlignmentDirectional extends Alignment {
  const AlignmentDirectional(super.start, super.y);
  static const topStart = Alignment.topLeft, topEnd = Alignment.topRight;
  static const centerStart = Alignment.centerLeft,
      centerEnd = Alignment.centerRight;
  static const bottomStart = Alignment.bottomLeft,
      bottomEnd = Alignment.bottomRight;
}

class BorderRadiusGeometry {
  const BorderRadiusGeometry();
  BorderRadius resolve(TextDirection? direction) => this as BorderRadius;
}

class BorderRadius extends BorderRadiusGeometry {
  const BorderRadius.only({
    this.topLeft = Radius.zero,
    this.topRight = Radius.zero,
    this.bottomLeft = Radius.zero,
    this.bottomRight = Radius.zero,
  });
  const BorderRadius.all(Radius r)
    : topLeft = r,
      topRight = r,
      bottomLeft = r,
      bottomRight = r;
  BorderRadius.circular(double r) : this.all(Radius.circular(r));
  const BorderRadius.vertical({
    Radius top = Radius.zero,
    Radius bottom = Radius.zero,
  }) : topLeft = top,
       topRight = top,
       bottomLeft = bottom,
       bottomRight = bottom;
  const BorderRadius.horizontal({
    Radius left = Radius.zero,
    Radius right = Radius.zero,
  }) : topLeft = left,
       bottomLeft = left,
       topRight = right,
       bottomRight = right;
  final Radius topLeft, topRight, bottomLeft, bottomRight;
  static const zero = BorderRadius.all(Radius.zero);

  BorderRadius operator -(BorderRadius o) => BorderRadius.only(
    topLeft: topLeft - o.topLeft,
    topRight: topRight - o.topRight,
    bottomLeft: bottomLeft - o.bottomLeft,
    bottomRight: bottomRight - o.bottomRight,
  );
  BorderRadius operator *(double f) => BorderRadius.only(
    topLeft: topLeft * f,
    topRight: topRight * f,
    bottomLeft: bottomLeft * f,
    bottomRight: bottomRight * f,
  );
  RRect toRRect(Rect rect) => RRect.fromRectAndCorners(
    rect,
    topLeft: topLeft,
    topRight: topRight,
    bottomRight: bottomRight,
    bottomLeft: bottomLeft,
  );

  /// A rounded corner's `border-radius`.
  String get css =>
      '${px(topLeft.x)} ${px(topRight.x)} ${px(bottomRight.x)} ${px(bottomLeft.x)}';

  @override
  bool operator ==(Object other) =>
      other is BorderRadius &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomLeft == bottomLeft &&
      other.bottomRight == bottomRight;
  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomLeft, bottomRight);
}

enum BorderStyle { none, solid }

class BorderSide {
  const BorderSide({
    this.color = const Color(0xFF000000),
    this.width = 1,
    this.style = BorderStyle.solid,
  });
  final Color color;
  final double width;
  final BorderStyle style;
  static const none = BorderSide(width: 0, style: BorderStyle.none);
  String get css => style == BorderStyle.none || width == 0
      ? '0 none'
      : '${px(width)} solid ${color.css}';
  BorderSide copyWith({Color? color, double? width}) => BorderSide(
    color: color ?? this.color,
    width: width ?? this.width,
    style: style,
  );
  @override
  bool operator ==(Object other) =>
      other is BorderSide &&
      other.color == color &&
      other.width == width &&
      other.style == style;
  @override
  int get hashCode => Object.hash(color, width, style);
}

abstract class ShapeBorder {
  const ShapeBorder();
}

abstract class BoxBorder extends ShapeBorder {
  const BoxBorder();
  EdgeInsetsGeometry get dimensions;
}

class Border extends BoxBorder {
  const Border({
    this.top = BorderSide.none,
    this.right = BorderSide.none,
    this.bottom = BorderSide.none,
    this.left = BorderSide.none,
  });
  const Border.fromBorderSide(BorderSide side)
    : top = side,
      right = side,
      bottom = side,
      left = side;
  const Border.symmetric({
    BorderSide vertical = BorderSide.none,
    BorderSide horizontal = BorderSide.none,
  }) : left = vertical,
       right = vertical,
       top = horizontal,
       bottom = horizontal;
  factory Border.all({
    Color color = const Color(0xFF000000),
    double width = 1,
    BorderStyle style = BorderStyle.solid,
  }) => Border.fromBorderSide(
    BorderSide(color: color, width: width, style: style),
  );
  final BorderSide top, right, bottom, left;
  bool get isUniform => top == right && top == bottom && top == left;
  @override
  EdgeInsets get dimensions =>
      EdgeInsets.fromLTRB(left.width, top.width, right.width, bottom.width);
  @override
  bool operator ==(Object other) =>
      other is Border &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom &&
      other.left == left;
  @override
  int get hashCode => Object.hash(top, right, bottom, left);
}

enum BoxShape { rectangle, circle }

enum BlendMode { srcOver, dstIn, modulate }

class BoxShadow {
  const BoxShadow({
    this.color = const Color(0xFF000000),
    this.offset = Offset.zero,
    this.blurRadius = 0,
    this.spreadRadius = 0,
  });
  final Color color;
  final Offset offset;
  final double blurRadius, spreadRadius;
  String get css =>
      '${px(offset.dx)} ${px(offset.dy)} ${px(blurRadius)} ${px(spreadRadius)} ${color.css}';
}

abstract class Gradient {
  const Gradient();
}

class LinearGradient extends Gradient {
  const LinearGradient({
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    required this.colors,
    this.stops,
  });
  final AlignmentGeometry begin, end;
  final List<Color> colors;
  final List<double>? stops;
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    Offset at(AlignmentGeometry a) {
      final to = a.resolve(textDirection);
      return Offset(
        rect.left + rect.width * (to.x + 1) / 2,
        rect.top + rect.height * (to.y + 1) / 2,
      );
    }

    return Shader.linear(at(begin), at(end), colors, stops);
  }
}

class DecorationImage {
  const DecorationImage();
}

class Decoration {
  const Decoration();
  EdgeInsetsGeometry get padding => EdgeInsets.zero;
}

class BoxDecoration extends Decoration {
  const BoxDecoration({
    this.color,
    this.image,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.gradient,
    this.backgroundBlendMode,
    this.shape = BoxShape.rectangle,
  });
  final BlendMode? backgroundBlendMode;
  final Color? color;
  final DecorationImage? image;
  final BoxBorder? border;
  final BorderRadiusGeometry? borderRadius;
  final List<BoxShadow>? boxShadow;
  final Gradient? gradient;
  final BoxShape shape;

  @override
  EdgeInsetsGeometry get padding => border?.dimensions ?? EdgeInsets.zero;

  /// The declarations of a box painted so.
  Map<String, String> get css {
    if (image != null || gradient != null)
      throw UnsupportedError('Decoration image or gradient');
    final b = border as Border?;
    return {
      if (color != null) 'background-color': color!.css,
      if (b != null && b.isUniform) 'border': b.top.css,
      if (b != null && !b.isUniform) ...{
        'border-top': b.top.css,
        'border-right': b.right.css,
        'border-bottom': b.bottom.css,
        'border-left': b.left.css,
      },
      if (shape == BoxShape.circle)
        'border-radius': '50%'
      else if (borderRadius != null)
        'border-radius': borderRadius!.resolve(null).css,
      if (boxShadow != null && boxShadow!.isNotEmpty)
        'box-shadow': [for (final s in boxShadow!) s.css].join(','),
    };
  }
}

class BoxConstraints {
  const BoxConstraints({
    this.minWidth = 0,
    this.maxWidth = double.infinity,
    this.minHeight = 0,
    this.maxHeight = double.infinity,
  });
  const BoxConstraints.tightFor({double? width, double? height})
    : minWidth = width ?? 0,
      maxWidth = width ?? double.infinity,
      minHeight = height ?? 0,
      maxHeight = height ?? double.infinity;
  BoxConstraints.tight(Size size)
    : this.tightFor(width: size.width, height: size.height);
  const BoxConstraints.expand({double? width, double? height})
    : minWidth = width ?? double.infinity,
      maxWidth = width ?? double.infinity,
      minHeight = height ?? double.infinity,
      maxHeight = height ?? double.infinity;
  final double minWidth, maxWidth, minHeight, maxHeight;
  bool get hasBoundedWidth => maxWidth.isFinite;
  bool get hasBoundedHeight => maxHeight.isFinite;
  Size get biggest => Size(maxWidth, maxHeight);
  BoxConstraints loosen() =>
      BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight);
  BoxConstraints deflate(EdgeInsetsGeometry edges) {
    final across = edges.horizontal, down = edges.vertical;
    final least = math.max(0.0, minWidth - across),
        low = math.max(0.0, minHeight - down);
    return BoxConstraints(
      minWidth: least,
      maxWidth: math.max(least, maxWidth - across),
      minHeight: low,
      maxHeight: math.max(low, maxHeight - down),
    );
  }

  BoxConstraints copyWith({
    double? minWidth,
    double? maxWidth,
    double? minHeight,
    double? maxHeight,
  }) => BoxConstraints(
    minWidth: minWidth ?? this.minWidth,
    maxWidth: maxWidth ?? this.maxWidth,
    minHeight: minHeight ?? this.minHeight,
    maxHeight: maxHeight ?? this.maxHeight,
  );
  double constrainWidth([double w = double.infinity]) =>
      math.min(maxWidth, math.max(minWidth, w));
  double constrainHeight([double h = double.infinity]) =>
      math.min(maxHeight, math.max(minHeight, h));

  Map<String, String> get css => {
    if (minWidth == maxWidth && maxWidth.isFinite)
      'width': px(maxWidth)
    else ...{
      if (minWidth == double.infinity)
        'width': '100%'
      else if (minWidth > 0)
        'min-width': px(minWidth),
      if (maxWidth.isFinite) 'max-width': px(maxWidth),
    },
    if (minHeight == maxHeight && maxHeight.isFinite)
      'height': px(maxHeight)
    else ...{
      if (minHeight == double.infinity)
        'height': '100%'
      else if (minHeight > 0)
        'min-height': px(minHeight),
      if (maxHeight.isFinite) 'max-height': px(maxHeight),
    },
  };
}

enum TextOverflow { clip, fade, ellipsis, visible }

class TextStyle {
  const TextStyle({
    this.inherit = true,
    this.color,
    this.backgroundColor,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.letterSpacing,
    this.wordSpacing,
    this.textBaseline,
    this.height,
    this.leadingDistribution,
    this.fontFamily,
    this.fontFamilyFallback,
    this.fontVariations,
    this.fontFeatures,
    this.decoration,
    this.decorationColor,
    this.decorationStyle,
    this.decorationThickness,
    this.overflow,
  });
  final bool inherit;
  final Color? color, backgroundColor, decorationColor;
  final double? fontSize,
      letterSpacing,
      wordSpacing,
      height,
      decorationThickness;
  final FontWeight? fontWeight;
  final FontStyle? fontStyle;
  final TextBaseline? textBaseline;
  final TextLeadingDistribution? leadingDistribution;
  final String? fontFamily;
  final List<String>? fontFamilyFallback;
  final List<FontVariation>? fontVariations;
  final List<FontFeature>? fontFeatures;
  final TextDecoration? decoration;
  final TextDecorationStyle? decorationStyle;
  final TextOverflow? overflow;

  TextStyle copyWith({
    bool? inherit,
    Color? color,
    Color? backgroundColor,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? wordSpacing,
    TextBaseline? textBaseline,
    double? height,
    TextLeadingDistribution? leadingDistribution,
    String? fontFamily,
    List<String>? fontFamilyFallback,
    List<FontVariation>? fontVariations,
    List<FontFeature>? fontFeatures,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double? decorationThickness,
    TextOverflow? overflow,
  }) => TextStyle(
    inherit: inherit ?? this.inherit,
    color: color ?? this.color,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    fontSize: fontSize ?? this.fontSize,
    fontWeight: fontWeight ?? this.fontWeight,
    fontStyle: fontStyle ?? this.fontStyle,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    wordSpacing: wordSpacing ?? this.wordSpacing,
    textBaseline: textBaseline ?? this.textBaseline,
    height: height ?? this.height,
    leadingDistribution: leadingDistribution ?? this.leadingDistribution,
    fontFamily: fontFamily ?? this.fontFamily,
    fontFamilyFallback: fontFamilyFallback ?? this.fontFamilyFallback,
    fontVariations: fontVariations ?? this.fontVariations,
    fontFeatures: fontFeatures ?? this.fontFeatures,
    decoration: decoration ?? this.decoration,
    decorationColor: decorationColor ?? this.decorationColor,
    decorationStyle: decorationStyle ?? this.decorationStyle,
    decorationThickness: decorationThickness ?? this.decorationThickness,
    overflow: overflow ?? this.overflow,
  );

  TextStyle merge(TextStyle? o) => o == null
      ? this
      : !o.inherit
      ? o
      : copyWith(
          color: o.color,
          backgroundColor: o.backgroundColor,
          fontSize: o.fontSize,
          fontWeight: o.fontWeight,
          fontStyle: o.fontStyle,
          letterSpacing: o.letterSpacing,
          wordSpacing: o.wordSpacing,
          textBaseline: o.textBaseline,
          height: o.height,
          leadingDistribution: o.leadingDistribution,
          fontFamily: o.fontFamily,
          fontFamilyFallback: o.fontFamilyFallback,
          fontVariations: o.fontVariations,
          fontFeatures: o.fontFeatures,
          decoration: o.decoration,
          decorationColor: o.decorationColor,
          decorationStyle: o.decorationStyle,
          decorationThickness: o.decorationThickness,
          overflow: o.overflow,
        );

  static TextStyle? lerp(TextStyle? a, TextStyle? b, double t) =>
      t < .5 ? a : b;

  Map<String, String> get css => {
    if (color != null) 'color': color!.css,
    if (backgroundColor != null) 'background-color': backgroundColor!.css,
    if (fontFamily != null)
      'font-family': _stack([fontFamily!, ...?fontFamilyFallback]),
    if (fontSize != null) 'font-size': _rem(fontSize!),
    if (fontWeight != null) 'font-weight': '${fontWeight!.value}',
    if (fontStyle != null) 'font-style': fontStyle!.name,
    if (height != null) 'line-height': cssNum(height!),
    if (letterSpacing != null) 'letter-spacing': px(letterSpacing!),
    if (wordSpacing != null) 'word-spacing': px(wordSpacing!),
    if (fontVariations != null)
      'font-variation-settings': [
        for (final v in fontVariations!) '"${v.axis}" ${cssNum(v.value)}',
      ].join(','),
    if (fontFeatures != null)
      'font-feature-settings': [
        for (final f in fontFeatures!)
          '"${f.feature}"${f.value == 1 ? '' : ' ${f.value}'}',
      ].join(','),
    if (decoration != null) 'text-decoration-line': decoration!.css,
    if (decorationColor != null) 'text-decoration-color': decorationColor!.css,
    if (decorationThickness != null)
      'text-decoration-thickness': px(decorationThickness!),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TextStyle &&
          other.inherit == inherit &&
          other.color == color &&
          other.backgroundColor == backgroundColor &&
          other.fontSize == fontSize &&
          other.fontWeight == fontWeight &&
          other.fontStyle == fontStyle &&
          other.letterSpacing == letterSpacing &&
          other.wordSpacing == wordSpacing &&
          other.height == height &&
          other.fontFamily == fontFamily &&
          other.decoration == decoration &&
          other.decorationColor == decorationColor &&
          other.decorationStyle == decorationStyle &&
          other.decorationThickness == decorationThickness &&
          other.overflow == overflow &&
          _same(other.fontFamilyFallback, fontFamilyFallback) &&
          _same(other.fontVariations, fontVariations) &&
          _same(other.fontFeatures, fontFeatures);
  @override
  int get hashCode =>
      Object.hash(color, fontSize, fontWeight, fontFamily, height, decoration);

  static bool _same(List<Object>? a, List<Object>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

abstract class Curve {
  const Curve();
  String get css => 'ease';

  /// Where the curve is at [t], for an animation the script runs.
  double transform(double t);

  /// The same way, taken from its end.
  Curve get flipped => _Flipped(this);
}

class _Flipped extends Curve {
  const _Flipped(this.of);
  final Curve of;
  @override
  double transform(double t) => 1 - of.transform(1 - t);
}

class Cubic extends Curve {
  const Cubic(this.a, this.b, this.c, this.d);
  final double a, b, c, d;
  @override
  Cubic get flipped => Cubic(1 - c, 1 - d, 1 - a, 1 - b);
  @override
  double transform(double t) {
    double at(double p, double q, double m) =>
        3 * p * (1 - m) * (1 - m) * m + 3 * q * (1 - m) * m * m + m * m * m;
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 24; i++) {
      final middle = (low + high) / 2;
      at(a, c, middle) < t ? low = middle : high = middle;
    }
    return at(b, d, (low + high) / 2);
  }

  @override
  String get css =>
      'cubic-bezier(${cssNum(a)},${cssNum(b)},${cssNum(c)},${cssNum(d)})';
}

class _Linear extends Curve {
  const _Linear();
  @override
  double transform(double t) => t;
  @override
  String get css => 'linear';
}

abstract final class Curves {
  static const Curve linear = _Linear();
  static const ease = Cubic(.25, .1, .25, 1);
  static const easeIn = Cubic(.42, 0, 1, 1);
  static const easeOut = Cubic(0, 0, .58, 1);
  static const easeInOut = Cubic(.42, 0, .58, 1);
  static const easeOutCubic = Cubic(.215, .61, .355, 1);
  static const easeInCubic = Cubic(.55, .055, .675, .19);
  static const easeInOutCubic = Cubic(.645, .045, .355, 1);
  static const fastOutSlowIn = Cubic(.4, 0, .2, 1);
}

class SpringDescription {
  const SpringDescription({
    required this.mass,
    required this.stiffness,
    required this.damping,
  });
  SpringDescription.withDampingRatio({
    required this.mass,
    required this.stiffness,
    double ratio = 1,
  }) : damping = ratio * 2 * math.sqrt(mass * stiffness);
  final double mass, stiffness, damping;
}

class Tolerance {
  const Tolerance({
    this.distance = 1e-3,
    this.time = 1e-3,
    this.velocity = 1e-3,
  });
  final double distance, time, velocity;
}

abstract class Simulation {
  Simulation({this.tolerance = const Tolerance()});
  final Tolerance tolerance;
  double x(double time);
  double dx(double time);
  bool isDone(double time);
}

/// A damped spring from [start] to [end], as Flutter works it out.
class SpringSimulation extends Simulation {
  SpringSimulation(
    SpringDescription spring,
    double start,
    this.end,
    double velocity, {
    super.tolerance,
  }) {
    final SpringDescription(:mass, :stiffness, :damping) = spring;
    final from = start - end, test = damping * damping - 4 * mass * stiffness;
    if (test.abs() < 1e-9) {
      final r = -damping / (2 * mass), c2 = velocity - r * from;
      _at = (t) => (from + c2 * t) * math.exp(r * t);
      _speed = (t) => (r * (from + c2 * t) + c2) * math.exp(r * t);
    } else if (test > 0) {
      final r1 = (-damping - math.sqrt(test)) / (2 * mass),
          r2 = (-damping + math.sqrt(test)) / (2 * mass);
      final c2 = (velocity - r1 * from) / (r2 - r1), c1 = from - c2;
      _at = (t) => c1 * math.exp(r1 * t) + c2 * math.exp(r2 * t);
      _speed = (t) => c1 * r1 * math.exp(r1 * t) + c2 * r2 * math.exp(r2 * t);
    } else {
      final w = math.sqrt(-test) / (2 * mass),
          r = -damping / (2 * mass),
          c2 = (velocity - r * from) / w;
      _at = (t) =>
          math.exp(r * t) * (from * math.cos(w * t) + c2 * math.sin(w * t));
      _speed = (t) =>
          math.exp(r * t) *
          ((c2 * w + r * from) * math.cos(w * t) +
              (r * c2 - from * w) * math.sin(w * t));
    }
  }
  final double end;
  late final double Function(double time) _at, _speed;

  @override
  double x(double time) => end + _at(time);
  @override
  double dx(double time) => _speed(time);
  @override
  bool isDone(double time) =>
      _at(time).abs() < tolerance.distance &&
      _speed(time).abs() < tolerance.velocity;
}

/// Only moves a box, or says at what scale one is shown: the two transforms the
/// kit's boxes use.
class Matrix4 {
  Matrix4.translationValues(this.x, this.y, double z) : scale = 1;
  Matrix4.scaled(this.scale) : x = 0, y = 0;
  Matrix4.identity() : x = 0, y = 0, scale = 1;
  double x, y, scale;

  /// Turns it into what undoes it; 0 where nothing does.
  double invert() {
    if (scale == 0) return 0;
    scale = 1 / scale;
    x *= -scale;
    y *= -scale;
    return 1 / scale;
  }

  double getMaxScaleOnAxis() => scale;
  String get css => 'translate(${px(x)},${px(y)})';
}

class HSLColor {
  const HSLColor.fromAHSL(
    this.alpha,
    this.hue,
    this.saturation,
    this.lightness,
  );
  final double alpha, hue, saturation, lightness;

  factory HSLColor.fromColor(Color color) {
    final r = color.r, g = color.g, b = color.b;
    final high = math.max(r, math.max(g, b)), low = math.min(r, math.min(g, b));
    final range = high - low;
    final lightness = (high + low) / 2;
    final hue = range == 0
        ? 0.0
        : 60 *
              (high == r
                  ? ((g - b) / range) % 6
                  : high == g
                  ? (b - r) / range + 2
                  : (r - g) / range + 4);
    final saturation = range == 0
        ? 0.0
        : (range / (1 - (2 * lightness - 1).abs())).clamp(0.0, 1.0);
    return HSLColor.fromAHSL(color.a, hue, saturation.toDouble(), lightness);
  }

  HSLColor withHue(double hue) =>
      HSLColor.fromAHSL(alpha, hue, saturation, lightness);
  HSLColor withSaturation(double saturation) =>
      HSLColor.fromAHSL(alpha, hue, saturation, lightness);
  HSLColor withLightness(double lightness) =>
      HSLColor.fromAHSL(alpha, hue, saturation, lightness);

  Color toColor() {
    final chroma = (1 - (2 * lightness - 1).abs()) * saturation;
    final second = chroma * (1 - ((hue / 60) % 2 - 1).abs());
    final (r, g, b) = switch (hue ~/ 60) {
      0 => (chroma, second, 0.0),
      1 => (second, chroma, 0.0),
      2 => (0.0, chroma, second),
      3 => (0.0, second, chroma),
      4 => (second, 0.0, chroma),
      _ => (chroma, 0.0, second),
    };
    final match = lightness - chroma / 2;
    int byte(double v) => ((v + match) * 255).round().clamp(0, 255);
    return Color.fromARGB((alpha * 255).round(), byte(r), byte(g), byte(b));
  }
}

/// A text's size as a part of the reader's own, which is 16 pixels where they
/// have not said otherwise. Written the same in the VM and in the browser.
String _rem(double size) {
  final rem = size / 16;
  return '${rem == rem.truncateToDouble() ? rem.toInt() : rem}rem';
}

/// The `font` of CSS and of a canvas for [style]. Without [standIns] it names
/// only the style's own families, as for asking whether they are there: a
/// stand-in's local font may be on no system, which the asking fails on.
String cssFont(TextStyle style, {bool standIns = true}) =>
    '${style.fontStyle == FontStyle.italic ? 'italic ' : ''}${style.fontWeight?.value ?? 400} ${style.fontSize ?? 14}px '
    '${_stack([style.fontFamily ?? 'sans-serif', ...?style.fontFamilyFallback], standIns: standIns)}';

/// The families of CSS. Behind the first stand the names a build may declare
/// local stand-ins for it under, which it takes the place of once it is there;
/// a name nothing is declared under is passed over.
String _stack(List<String> families, {bool standIns = true}) => [
  families.first,
  if (standIns &&
      !const {
        'serif',
        'sans-serif',
        'monospace',
        'cursive',
        'fantasy',
        'system-ui',
      }.contains(families.first)) ...[
    '${families.first} stand-in',
    '${families.first} stand-in 2',
  ],
  ...families.skip(1),
].map((f) => f.contains(' ') ? '"$f"' : f).join(',');
