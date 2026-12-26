// SVG path data as a canvas path.

import 'dart:math' as math;
import 'dart:ui';

final _paths = <String, Path>{};

/// The path [d] describes, parsed once. Throws a [FormatException] when it is
/// not SVG path data.
Path pathOf(String d) => _paths[d] ??= _parse(d);

/// A command letter, a number, or what may stand between them.
final _token = RegExp(
  r'([a-zA-Z])|([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)|[\s,]+',
);

/// How many numbers a command takes.
const _counts = {
  'M': 2,
  'L': 2,
  'H': 1,
  'V': 1,
  'C': 6,
  'S': 4,
  'Q': 4,
  'T': 2,
  'A': 7,
  'Z': 0,
};

Path _parse(String d) {
  final path = Path();
  // Where the pen is, where its outline began, and the last control point with
  // the kind of curve it belongs to.
  var pen = Offset.zero;
  var begin = Offset.zero;
  (String, Offset)? control;

  Never fail() => throw FormatException('is not SVG path data', d);

  void run(String letter, List<double> v) {
    final command = letter.toUpperCase();
    final from = letter == command ? Offset.zero : pen;
    // The points of the command; an arc has only its last one.
    final points = switch (command) {
      'H' => [Offset(from.dx + v.single, pen.dy)],
      'V' => [Offset(pen.dx, from.dy + v.single)],
      _ => [
        for (final (x, y) in (command == 'A' ? v.skip(_arcEnd) : v).pairs)
          from + Offset(x, y),
      ],
    };
    // Goes on from the curve before, when that is of the same kind.
    Offset mirrored(String kind) => switch (control) {
      (final last, final at) when last == kind => pen + (pen - at),
      _ => pen,
    };
    (String, Offset)? next;
    switch ((command, points)) {
      case ('M', [final to]):
        path.moveTo(to.dx, to.dy);
        begin = to;
      case ('L' || 'H' || 'V', [final to]):
        path.lineTo(to.dx, to.dy);
      case ('C', [final a, final b, final to]):
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
        next = ('C', b);
      case ('S', [final b, final to]):
        final a = mirrored('C');
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, to.dx, to.dy);
        next = ('C', b);
      case ('Q', [final a, final to]):
        path.quadraticBezierTo(a.dx, a.dy, to.dx, to.dy);
        next = ('Q', a);
      case ('T', [final to]):
        final a = mirrored('Q');
        path.quadraticBezierTo(a.dx, a.dy, to.dx, to.dy);
        next = ('Q', a);
      case ('A', [final to]):
        final [rx, ry, rotation, large, sweep, ...] = v;
        path.arcToPoint(
          to,
          radius: Radius.elliptical(rx.abs(), ry.abs()),
          rotation: rotation,
          largeArc: large != 0,
          clockwise: sweep != 0,
        );
      case ('Z', _):
        path.close();
        pen = begin;
    }
    control = next;
    if (points.isNotEmpty) pen = points.last;
  }

  String? letter;
  var numbers = <double>[];
  void flush() {
    final command = letter;
    if (command == null) {
      if (numbers.isNotEmpty) fail();
      return;
    }
    final count = _counts[command.toUpperCase()] ?? fail();
    if (numbers.length % math.max(count, 1) != 0 ||
        (count == 0) != numbers.isEmpty) {
      fail();
    }
    if (count == 0) return run(command, const []);
    for (var i = 0; i < numbers.length; i += count) {
      // More points after a move are lines.
      final repeated = i == 0
          ? command
          : switch (command) {
              'M' => 'L',
              'm' => 'l',
              _ => command,
            };
      run(repeated, numbers.sublist(i, i + count));
    }
  }

  var at = 0;
  while (at < d.length) {
    // The two flags of an arc may stand together: "a3 3 0 013 3".
    if (letter?.toUpperCase() == 'A' &&
        _flags.contains(numbers.length % _counts['A']!) &&
        (d[at] == '0' || d[at] == '1')) {
      numbers.add(double.parse(d[at++]));
      continue;
    }
    final match = _token.matchAsPrefix(d, at) ?? fail();
    at = match.end;
    if (match[1] case final next?) {
      if (letter == null && next.toUpperCase() != 'M') fail();
      flush();
      letter = next;
      numbers = [];
    } else if (match[2] case final number?) {
      numbers.add(double.parse(number));
    }
  }
  flush();
  return path;
}

/// Which numbers of an arc are flags.
const _flags = {3, 4};

/// Where the point of an arc starts, after its radii, rotation and flags.
const _arcEnd = 5;

extension on Iterable<double> {
  /// Two at a time.
  Iterable<(double, double)> get pairs sync* {
    final all = iterator;
    while (all.moveNext()) {
      final first = all.current;
      if (all.moveNext()) yield (first, all.current);
    }
  }
}
