// Path geometry in plain Dart, the same in the VM and the browser. A path is
// kept as moves, lines and curves: what is drawn is its SVG words, which the
// browser's Path2D reads too, and what is asked of it is worked out here.
import 'dart:math' as math;

import 'ui.dart';

/// Where on a path, and which way it goes there.
class Tangent {
  const Tangent(this.position, this.vector);
  final Offset position, vector;
  double get angle => -math.atan2(vector.dy, vector.dx);
}

/// How far along a quarter circle a Bézier curve's handles reach.
const _kappa = 0.5522847498;

/// The pieces a curve is cut into where its length or inside is asked.
const _cuts = 24;

class Path {
  /// One letter each of M, L, Q, C and Z, and their points in turn.
  final _verbs = <String>[];
  final _points = <double>[];
  double _x = 0, _y = 0, _fromX = 0, _fromY = 0;

  /// Whether the next line starts a new contour from where the last began.
  bool _fresh = true;

  /// The browser's own form of it, kept until the path changes.
  Object? native;

  /// What it is made of: one letter each of M, L, Q, C and Z, and their points
  /// in turn.
  List<String> get verbs => _verbs;
  List<double> get points => _points;

  void _add(String verb, List<double> points) {
    native = null;
    _verbs.add(verb);
    _points.addAll(points);
    _x = points[points.length - 2];
    _y = points[points.length - 1];
  }

  void moveTo(double x, double y) {
    _add('M', [x, y]);
    _fromX = x;
    _fromY = y;
    _fresh = false;
  }

  void _begin() {
    if (_fresh) moveTo(_x, _y);
  }

  void lineTo(double x, double y) {
    _begin();
    _add('L', [x, y]);
  }

  void quadraticBezierTo(double x1, double y1, double x2, double y2) {
    _begin();
    _add('Q', [x1, y1, x2, y2]);
  }

  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) {
    _begin();
    _add('C', [x1, y1, x2, y2, x3, y3]);
  }

  void relativeMoveTo(double x, double y) => moveTo(_x + x, _y + y);
  void relativeLineTo(double x, double y) => lineTo(_x + x, _y + y);

  void close() {
    if (_fresh) return;
    native = null;
    _verbs.add('Z');
    _x = _fromX;
    _y = _fromY;
    _fresh = true;
  }

  void addPolygon(List<Offset> points, bool close) {
    if (points.isEmpty) return;
    moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      lineTo(p.dx, p.dy);
    }
    if (close) this.close();
  }

  void addRect(Rect r) =>
      addPolygon([r.topLeft, r.topRight, r.bottomRight, r.bottomLeft], true);

  void addOval(Rect r) => _round(r, [
    for (var i = 0; i < 4; i++) Radius.elliptical(r.width / 2, r.height / 2),
  ]);

  void addRRect(RRect r) {
    // As in Flutter, corners too large for a side are scaled down together.
    var scale = 1.0;
    void fit(double side, double a, double b) {
      if (a + b > side && a + b > 0) scale = math.min(scale, side / (a + b));
    }

    fit(r.width, r.topLeft.x, r.topRight.x);
    fit(r.width, r.bottomLeft.x, r.bottomRight.x);
    fit(r.height, r.topLeft.y, r.bottomLeft.y);
    fit(r.height, r.topRight.y, r.bottomRight.y);
    _round(r.outerRect, [
      r.topLeft * scale,
      r.topRight * scale,
      r.bottomRight * scale,
      r.bottomLeft * scale,
    ]);
  }

  /// A rectangle with [corners] rounded, from the top left clockwise.
  void _round(Rect r, List<Radius> corners) {
    final [tl, tr, br, bl] = corners;
    void corner(
      double fromX,
      double fromY,
      double overX,
      double overY,
      double toX,
      double toY,
    ) {
      if (fromX == toX && fromY == toY) return;
      cubicTo(
        fromX + (overX - fromX) * _kappa,
        fromY + (overY - fromY) * _kappa,
        toX + (overX - toX) * _kappa,
        toY + (overY - toY) * _kappa,
        toX,
        toY,
      );
    }

    // An oval's corners meet: the side between them would be a line to where
    // the path already is.
    void side(double x, double y) {
      if ((x - _x).abs() > 1e-6 || (y - _y).abs() > 1e-6) lineTo(x, y);
    }

    moveTo(r.left + tl.x, r.top);
    side(r.right - tr.x, r.top);
    corner(r.right - tr.x, r.top, r.right, r.top, r.right, r.top + tr.y);
    side(r.right, r.bottom - br.y);
    corner(
      r.right,
      r.bottom - br.y,
      r.right,
      r.bottom,
      r.right - br.x,
      r.bottom,
    );
    side(r.left + bl.x, r.bottom);
    corner(r.left + bl.x, r.bottom, r.left, r.bottom, r.left, r.bottom - bl.y);
    side(r.left, r.top + tl.y);
    corner(r.left, r.top + tl.y, r.left, r.top, r.left + tl.x, r.top);
    close();
  }

  Path shift(Offset by) {
    final to = Path()
      .._verbs.addAll(_verbs)
      .._points.addAll([
        for (var i = 0; i < _points.length; i++)
          _points[i] + (i.isEven ? by.dx : by.dy),
      ]);
    return to
      .._x = _x + by.dx
      .._y = _y + by.dy
      .._fromX = _fromX + by.dx
      .._fromY = _fromY + by.dy
      .._fresh = _fresh;
  }

  void addPath(Path path, Offset offset) {
    final from = path.shift(offset);
    native = null;
    _verbs.addAll(from._verbs);
    _points.addAll(from._points);
    _x = from._x;
    _y = from._y;
    _fromX = from._fromX;
    _fromY = from._fromY;
    _fresh = from._fresh;
  }

  /// A piece of an ellipse from where the path is to [end], as SVG's `A` draws
  /// it, [rotation] in degrees. Made of curves of a quarter turn at most.
  void arcToPoint(
    Offset end, {
    Radius radius = Radius.zero,
    double rotation = 0,
    bool largeArc = false,
    bool clockwise = true,
  }) {
    _begin();
    var rx = radius.x.abs(), ry = radius.y.abs();
    final start = Offset(_x, _y);
    if (start == end) return;
    if (rx == 0 || ry == 0) return lineTo(end.dx, end.dy);
    final turn = rotation * math.pi / 180,
        cos = math.cos(turn),
        sin = math.sin(turn);
    final half = (start - end) / 2;
    final x = cos * half.dx + sin * half.dy, y = cos * half.dy - sin * half.dx;
    // Radii too small to reach are grown until they do.
    final short = x * x / (rx * rx) + y * y / (ry * ry);
    if (short > 1) {
      rx *= math.sqrt(short);
      ry *= math.sqrt(short);
    }
    final over = rx * rx * y * y + ry * ry * x * x;
    var far = math.sqrt(math.max(0, rx * rx * ry * ry - over) / over);
    if (largeArc == clockwise) far = -far;
    final cx = far * rx * y / ry, cy = -far * ry * x / rx;
    final middle = (start + end) / 2;
    final ox = cos * cx - sin * cy + middle.dx,
        oy = sin * cx + cos * cy + middle.dy;
    final from = math.atan2((y - cy) / ry, (x - cx) / rx);
    var by = math.atan2((-y - cy) / ry, (-x - cx) / rx) - from;
    if (clockwise && by < 0) by += 2 * math.pi;
    if (!clockwise && by > 0) by -= 2 * math.pi;
    final pieces = math.max(1, (by.abs() / (math.pi / 2) - 1e-9).ceil());
    final step = by / pieces, handle = 4 / 3 * math.tan(step / 4);
    Offset at(double u, double v) => Offset(
      ox + cos * rx * u - sin * ry * v,
      oy + sin * rx * u + cos * ry * v,
    );
    for (var i = 0; i < pieces; i++) {
      final a = from + step * i, b = a + step;
      final first = at(
        math.cos(a) - handle * math.sin(a),
        math.sin(a) + handle * math.cos(a),
      );
      final second = at(
        math.cos(b) + handle * math.sin(b),
        math.sin(b) - handle * math.cos(b),
      );
      final to = i == pieces - 1 ? end : at(math.cos(b), math.sin(b));
      cubicTo(first.dx, first.dy, second.dx, second.dy, to.dx, to.dy);
    }
  }

  /// The path as SVG says it.
  String get svg {
    final out = StringBuffer();
    var at = 0;
    for (final verb in _verbs) {
      out.write(verb);
      for (var i = 0; i < _size(verb); i++) {
        if (i > 0) out.write(' ');
        out.write(cssNum(_points[at++]));
      }
    }
    return out.toString();
  }

  /// [svg] with every number but where a contour starts told from the point
  /// before it. A shape drawn again elsewhere then reads the same, which
  /// packing for the wire makes next to nothing of.
  String get svgFromLast {
    final out = StringBuffer();
    var at = 0;
    // In the numbers as they are written, so that no rounding adds up.
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
    double written(int i) => double.parse(cssNum(_points[i]));
    for (final verb in _verbs) {
      final size = _size(verb);
      if (size == 0) {
        out.write('z');
        (x, y) = (startX, startY);
        continue;
      }
      final move = verb == 'M';
      out.write(move ? verb : verb.toLowerCase());
      for (var i = 0; i < size; i++) {
        if (i > 0) out.write(' ');
        out.write(cssNum(written(at + i) - (move ? 0 : (i.isEven ? x : y))));
      }
      (x, y) = (written(at + size - 2), written(at + size - 1));
      if (move) (startX, startY) = (x, y);
      at += size;
    }
    return out.toString();
  }

  static int _size(String verb) => switch (verb) {
    'Z' => 0,
    'Q' => 4,
    'C' => 6,
    _ => 2,
  };

  /// The box of every point, those that only pull a curve among them, as in
  /// Flutter.
  Rect getBounds() {
    if (_points.isEmpty) return Rect.zero;
    var left = _points[0], right = left, top = _points[1], bottom = top;
    for (var i = 2; i < _points.length; i += 2) {
      left = math.min(left, _points[i]);
      right = math.max(right, _points[i]);
      top = math.min(top, _points[i + 1]);
      bottom = math.max(bottom, _points[i + 1]);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Each contour as straight pieces, and whether it was closed.
  List<(List<Offset>, bool)> _flat() {
    final out = <(List<Offset>, bool)>[];
    var line = <Offset>[];
    var at = 0;
    void end(bool closed) {
      if (line.length > 1) out.add((line, closed));
      line = <Offset>[];
    }

    Offset next() => Offset(_points[at++], _points[at++]);
    for (final verb in _verbs) {
      switch (verb) {
        case 'M':
          end(false);
          line.add(next());
        case 'L':
          line.add(next());
        case 'Q':
          final a = line.last, b = next(), c = next();
          for (var i = 1; i <= _cuts; i++) {
            final t = i / _cuts, u = 1 - t;
            line.add(a * (u * u) + b * (2 * u * t) + c * (t * t));
          }
        case 'C':
          final a = line.last, b = next(), c = next(), d = next();
          for (var i = 1; i <= _cuts; i++) {
            final t = i / _cuts, u = 1 - t;
            line.add(
              a * (u * u * u) +
                  b * (3 * u * u * t) +
                  c * (3 * u * t * t) +
                  d * (t * t * t),
            );
          }
        case 'Z':
          if (line.isNotEmpty && line.last != line.first) line.add(line.first);
          end(true);
      }
    }
    end(false);
    return out;
  }

  /// Whether [point] is inside, every contour taken as closed.
  bool contains(Offset point) {
    var winding = 0;
    for (final (line, _) in _flat()) {
      for (var i = 0; i < line.length; i++) {
        final a = line[i], b = line[(i + 1) % line.length];
        if ((a.dy <= point.dy) == (b.dy <= point.dy)) continue;
        final x = a.dx + (point.dy - a.dy) / (b.dy - a.dy) * (b.dx - a.dx);
        if (x > point.dx) winding += b.dy > a.dy ? 1 : -1;
      }
    }
    return winding != 0;
  }

  List<PathMetric> computeMetrics({bool forceClosed = false}) => [
    for (final (line, closed) in _flat())
      PathMetric._(
        forceClosed && !closed && line.first != line.last
            ? [...line, line.first]
            : line,
        closed || forceClosed,
      ),
  ];
}

/// One contour of a path, measured.
class PathMetric {
  PathMetric._(this._line, this.isClosed) {
    var total = 0.0;
    for (var i = 1; i < _line.length; i++) {
      _upTo.add(total += (_line[i] - _line[i - 1]).distance);
    }
  }
  final List<Offset> _line;
  final bool isClosed;
  final _upTo = <double>[0];
  double get length => _upTo.last;

  /// The part from [start] to [end] along it, as straight pieces.
  Path extractPath(double start, double end, {bool startWithMoveTo = true}) {
    final from = start.clamp(0.0, length), to = end.clamp(0.0, length);
    final out = Path();
    if (from >= to) return out;
    final first = getTangentForOffset(from)!.position,
        last = getTangentForOffset(to)!.position;
    out.moveTo(first.dx, first.dy);
    for (var i = 1; i < _line.length; i++) {
      if (_upTo[i] > from && _upTo[i] < to)
        out.lineTo(_line[i].dx, _line[i].dy);
    }
    out.lineTo(last.dx, last.dy);
    return out;
  }

  Tangent? getTangentForOffset(double distance) {
    if (length == 0) return null;
    final at = distance.clamp(0.0, length);
    var i = 1;
    while (i < _upTo.length - 1 && _upTo[i] < at) {
      i++;
    }
    final a = _line[i - 1], b = _line[i];
    final piece = _upTo[i] - _upTo[i - 1];
    final way = piece == 0 ? const Offset(1, 0) : (b - a) / piece;
    return Tangent(a + way * (at - _upTo[i - 1]), way);
  }
}
