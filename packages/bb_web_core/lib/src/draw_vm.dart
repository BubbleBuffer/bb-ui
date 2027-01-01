// A painter's drawing as the written page holds it: SVG, there before the
// script and until its canvas has drawn. Only the browser knows how wide words
// are: here their width is a guess, and the browser centres them on it.
import 'canvas.dart';
import 'framework.dart';
import 'node.dart';
import 'painting.dart';
import 'path.dart';
import 'tight.dart';
import 'ui.dart';

/// Whether a painter is running: only then may words go unmeasured.
var _drawing = false;

/// Whether [measureText] guesses.
const guessedText = true;

/// Width, height and baseline of one line of [text], in a sans-serif of usual
/// widths.
(double, double, double) measureText(String text, TextStyle style) {
  if (!_drawing)
    throw UnsupportedError('TextPainter: the browser lays the text out');
  final size = style.fontSize ?? 14, height = size * (style.height ?? 1.2);
  var ems = 0.0;
  for (final letter in text.split('')) {
    ems += ' .,:;!|\'ijl'.contains(letter)
        ? .28
        : 'frt()[]-I1'.contains(letter)
        ? .4
        : 'mwMW@%'.contains(letter)
        ? .86
        : letter != letter.toLowerCase()
        ? .66
        : .56;
  }
  final width = ems * size + text.length * (style.letterSpacing ?? 0);
  return (
    width * ((style.fontWeight?.value ?? 400) >= 600 ? 1.05 : 1),
    height,
    height * .8,
  );
}

/// Runs [painter] on [canvas].
void paintOn(CustomPainter painter, Canvas canvas, Size size) {
  final was = _drawing;
  _drawing = true;
  try {
    painter.paint(canvas, size);
  } finally {
    _drawing = was;
  }
}

/// The painting of one CustomPaint.
class Painting {
  static var _made = 0;
  final _id = 'p${_made++}';

  VNode surface(
    Element element,
    CustomPainter painter,
    Size own,
    Css css, {
    bool fitted = false,
  }) {
    if (fitted) {
      final canvas = SvgCanvas();
      paintOn(painter, canvas, own);
      return VNode('div', css: css)
        ..markup = canvas.fitted(own).replaceAll(idMark, '$idMark$_id');
    }
    final box = boxAbove(element);
    var width = box.width, height = box.height;
    // What the box above says, then the size the CustomPaint was given.
    width ??= own.width > 0 && own.width.isFinite ? own.width : null;
    height ??= own.height > 0 && own.height.isFinite ? own.height : null;
    var centred = false;
    if (box.ratio case final ratio?) {
      height ??= width == null ? 200 : width / ratio;
      width ??= height * ratio;
    } else if (height != null && (width == null || box.laidOut)) {
      // A width that the browser's layout decides: the drawing stays in the
      // middle at its own scale, as far as one for this width reaches.
      width ??= 600;
      centred = true;
    } else {
      height ??= width ?? 100;
      width ??= height;
    }
    final canvas = SvgCanvas();
    paintOn(painter, canvas, Size(width, height));
    // The id stands where the SVG names its own parts, so that two drawings
    // that differ in nothing else are told apart from two that do.
    return VNode('div', css: css)
      ..markup = canvas
          .document(Size(width, height), centred: centred)
          .replaceAll(idMark, '$idMark$_id');
  }

  void again() {}
  void dispose() {}
}

/// Where a drawing's ids start.
const idMark = '\u0001';

/// Writes what a painter draws as SVG.
class SvgCanvas extends Canvas {
  final _out = StringBuffer(), _defs = StringBuffer();
  final _saved = <(int, List<String>)>[];
  var _open = 0, _ids = 0;

  /// The moves no group around holds yet. What is drawn says them itself: an
  /// element for each would cost the page's layout far more than its words.
  var _moves = <String>[];

  String get _transform =>
      _moves.isEmpty ? '' : ' transform="${_moves.join(' ')}"';

  void _group(String attributes) {
    _out.write('<g $attributes$_transform>');
    _moves = [];
    _open++;
  }

  String _id() => '$idMark-${_ids++}';

  /// The clip paths defined so far, by their outline.
  final _clips = <String, String>{};

  @override
  void save() => _saved.add((_open, [..._moves]));

  @override
  void restore() {
    if (_saved.isEmpty) return;
    final (to, moves) = _saved.removeLast();
    for (; _open > to; _open--) {
      _out.write('</g>');
    }
    _moves = moves;
  }

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    save();
    _group('opacity="${cssNum(paint.color.a)}"');
  }

  /// Adds a move, unless it moves nothing.
  void _move(String move, String still) {
    if (move != still) _moves.add(move);
  }

  @override
  void translate(double dx, double dy) =>
      _move('translate(${cssNum(dx)} ${cssNum(dy)})', 'translate(0 0)');
  @override
  void scale(double sx, [double? sy]) =>
      _move('scale(${cssNum(sx)} ${cssNum(sy ?? sx)})', 'scale(1 1)');
  @override
  void rotate(double radians) => _move(
    'rotate(${cssNum(radians * 180 / 3.141592653589793)})',
    'rotate(0)',
  );

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) {
    final id = _clips.putIfAbsent(path.svg, () {
      final id = _id();
      _defs.write('<clipPath id="$id"><path d="${path.svg}"/></clipPath>');
      return id;
    });
    _group('clip-path="url(#$id)"');
  }

  String _ink(Paint paint) {
    final shader = paint.shader;
    if (shader == null) return paint.color.css;
    final id = _id();
    _defs.write(
      '<linearGradient id="$id" gradientUnits="userSpaceOnUse" x1="${cssNum(shader.from.dx)}" y1="${cssNum(shader.from.dy)}" '
      'x2="${cssNum(shader.to.dx)}" y2="${cssNum(shader.to.dy)}">',
    );
    for (final (i, color) in shader.colors.indexed) {
      final at = shader.stops?[i] ?? i / (shader.colors.length - 1);
      _defs.write(
        '<stop offset="${cssNum(at)}" style="stop-color:${color.css}"/>',
      );
    }
    _defs.write('</linearGradient>');
    return 'url(#$id)';
  }

  @override
  void drawPath(Path path, Paint paint) {
    final ink = _ink(paint);
    _out.write('<path d="${path.svgFromLast}" style="');
    if (paint.style == PaintingStyle.fill) {
      _out.write('fill:$ink"$_transform/>');
      return;
    }
    _out.write(
      'fill:none;stroke:$ink;stroke-width:${cssNum(paint.strokeWidth == 0 ? 1 : paint.strokeWidth)}',
    );
    if (paint.strokeCap != StrokeCap.butt)
      _out.write(';stroke-linecap:${paint.strokeCap.name}');
    if (paint.strokeJoin != StrokeJoin.miter)
      _out.write(';stroke-linejoin:${paint.strokeJoin.name}');
    if (paint.strokeMiterLimit != 4)
      _out.write(';stroke-miterlimit:${cssNum(paint.strokeMiterLimit)}');
    _out.write(
      '"$_transform${paint.strokeWidth == 0 ? ' vector-effect="non-scaling-stroke"' : ''}/>',
    );
  }

  @override
  void drawText(String text, TextStyle style, Offset at, double baseline) {
    // By its middle, so that a wrong guess of the width moves both ends alike.
    final (width, _, _) = measureText(text, style);
    final spacing = style.letterSpacing;
    _out.write(
      '<text x="${cssNum(at.dx + width / 2)}" y="${cssNum(at.dy + baseline)}" text-anchor="middle" '
      'style="font:${cssFont(style).replaceAll('"', "'")};fill:${(style.color ?? const Color(0xFF000000)).css}'
      '${spacing == null ? '' : ';letter-spacing:${cssNum(spacing)}px'}"$_transform>'
      '${text.replaceAll('&', '&amp;').replaceAll('<', '&lt;')}</text>',
    );
  }

  /// The drawing of [size] scaled to sit whole in the middle of its box, what
  /// reaches past its edges shown.
  String fitted(Size size) {
    final body = document(size);
    final at = body.indexOf('preserveAspectRatio="xMinYMin meet"');
    return body.replaceRange(
      at,
      at + 'preserveAspectRatio="xMinYMin meet"'.length,
      'overflow="visible"',
    );
  }

  /// The drawing of [size]: scaled to its box from the top left, or [centred]
  /// across it at its own scale.
  String document(Size size, {bool centred = false}) {
    while (_saved.isNotEmpty) {
      restore();
    }
    final content =
        '${'$_defs'.isEmpty ? '' : '<defs>$_defs</defs>'}$_out${'</g>' * _open}';
    final width = cssNum(size.width), height = cssNum(size.height);
    return centred
        ? '<svg aria-hidden="true" width="100%" height="100%"><svg x="50%" overflow="visible">'
              '<g transform="translate(${cssNum(-size.width / 2)} 0)">$content</g></svg></svg>'
        : '<svg aria-hidden="true" width="100%" height="100%" viewBox="0 0 $width $height" preserveAspectRatio="xMinYMin meet">$content</svg>';
  }
}
