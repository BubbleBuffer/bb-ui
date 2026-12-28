// A chain of springs in motion and the outlines it bends. The web kit's twin is
// createSwing in motion-art.ts; both are tested against the same samples.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'motion_data.dart';
import 'path_data.dart';

/// A chain moves in steps of this many seconds.
const _step = 1 / 480;

/// In seconds. A longer gap between two frames counts as this.
const _longestFrame = .05;

/// A whole step may come out this much short.
const _rounding = 1e-9;

/// Closer to rest and slower than this, in degrees and degrees per second, a
/// chain is at rest.
const _near = .01;

/// How far a joint can bend beyond its share of the limit, in degrees.
const _slack = 8;

/// The share of a poke that joints before the place it hits get.
const _behind = .25;

const _halfTurn = 180;
const _half = .5;

/// Where a point is on a chain at rest: beside which piece, at which share of
/// the line, and on which side of it.
typedef _Place = ({int piece, double along, double side});

/// How a point hangs on a chain: how far along its piece, and how far away
/// from it.
typedef ChainHold = ({int piece, double along, double share, Offset away});

/// A turn, as its cosine and sine.
typedef _Turn = (double, double);

Offset _turned(Offset v, _Turn turn) {
  final (cos, sin) = turn;
  return Offset(cos * v.dx - sin * v.dy, sin * v.dx + cos * v.dy);
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

/// A [MotionChain] and how it is bent now.
class ChainSwing {
  ChainSwing(this.chain)
    : angles = List.filled(chain.joints, 0),
      _speeds = List.filled(chain.joints, 0),
      _pieces = [
        for (final (i, end) in chain.line.skip(1).indexed) end - chain.line[i],
      ];

  final MotionChain chain;

  /// Of the joints, in degrees, from the root to the tip.
  final List<double> angles;
  final List<double> _speeds;
  final List<Offset> _pieces;
  final _bound = <String, (PlainPath, List<ChainHold>)>{};

  /// The most a point of the chain has moved since its joints were at [before].
  double movedSince(List<double> before) {
    var turned = 0.0;
    for (var i = 0; i < angles.length; i++) {
      turned += (angles[i] - before[i]).abs();
    }
    return turned * math.pi / _halfTurn * _length / angles.length;
  }

  late final _length = _pieces.fold(0.0, (sum, piece) => sum + piece.distance);

  /// The time that is not in a whole step yet.
  double _left = 0;

  /// Where the pieces start and how they are turned, until the next step.
  List<(Offset, _Turn)>? _bent;

  /// Goes up with every step.
  int get version => _version;
  int _version = 0;

  bool get resting => _resting;
  bool _resting = true;

  /// Straight and still, at once.
  void rest() {
    angles.fillRange(0, angles.length, 0);
    _speeds.fillRange(0, _speeds.length, 0);
    _left = 0;
    _bent = null;
    _resting = true;
  }

  /// Lets [seconds] pass. [drive] is the angle the first joint follows, some
  /// time before now.
  void pass(double seconds, [double Function(double before)? drive]) {
    if (_resting && drive == null) return;
    _resting = false;
    _left = math.min(_left + seconds, _longestFrame);
    for (; _left >= _step - _rounding; _left -= _step) {
      _advance(drive?.call(_left) ?? 0);
    }
    if (drive == null &&
        angles.every((angle) => angle.abs() < _near) &&
        _speeds.every((speed) => speed.abs() < _near)) {
      rest();
    }
  }

  void _advance(double drive) {
    final MotionChain(:stiffness, :ratio, :limit, :joints) = chain;
    final damping = 2 * ratio * math.sqrt(stiffness);
    // All speeds from the angles before the step, then all angles.
    for (var i = 0; i < joints; i++) {
      final target = i == 0 ? drive : angles[i - 1];
      _speeds[i] +=
          (stiffness * (target - angles[i]) - damping * _speeds[i]) * _step;
    }
    for (var i = 0; i < joints; i++) {
      final most = limit * (i + 1) / joints + _slack;
      angles[i] = (angles[i] + _speeds[i] * _step).clamp(-most, most);
    }
    _bent = null;
    _version++;
  }

  /// Pushes the joints away from [at]: fully from there to the tip.
  void poke(Offset at, double force) {
    final (piece: _, :along, :side) = _place(at);
    final kick = (side < 0 ? 1 : -1) * chain.kick * force;
    for (var i = 0; i < chain.joints; i++) {
      _speeds[i] += i + 1 >= along * chain.joints ? kick : kick * _behind;
    }
    _resting = false;
  }

  /// The place on the line nearest to [at]. Pieces without length are passed
  /// over.
  _Place _place(Offset at) {
    var best = double.infinity;
    _Place place = (piece: 0, along: 0, side: 0);
    for (final (i, piece) in _pieces.indexed) {
      final length = _dot(piece, piece);
      if (length == 0) continue;
      final q = at - chain.line[i];
      var t = math.max(0.0, _dot(q, piece) / length);
      if (i < _pieces.length - 1) t = math.min(1, t);
      final distance = (q - piece * t).distance;
      if (distance >= best) continue;
      best = distance;
      place = (
        piece: i,
        along: (i + t) / _pieces.length,
        side: piece.dx * q.dy - piece.dy * q.dx,
      );
    }
    return place;
  }

  /// The bend at a share of the line.
  _Turn _turnAt(double along) {
    final x = along * chain.joints - _half;
    final double degrees;
    if (x <= 0) {
      degrees = angles.first * along * chain.joints * 2;
    } else {
      final i = math.min(chain.joints - 1, x.floor());
      final next = i + 1 < chain.joints ? angles[i + 1] : angles[i];
      degrees = angles[i] + (next - angles[i]) * (x - i);
    }
    final angle = degrees * math.pi / _halfTurn;
    return (math.cos(angle), math.sin(angle));
  }

  List<(Offset, _Turn)> _bend() {
    var start = chain.line.first;
    final out = <(Offset, _Turn)>[];
    for (final (i, piece) in _pieces.indexed) {
      final turn = _turnAt((i + _half) / _pieces.length);
      out.add((start, turn));
      start += _turned(piece, turn);
    }
    return out;
  }

  /// Finds where [points] are on the chain at rest; once for each outline.
  List<ChainHold> holdsOf(Iterable<Offset> points) => [
    for (final point in points)
      if (_place(point) case (:final piece, :final along, side: _))
        _hold(point - chain.line[piece], piece, along),
  ];

  ChainHold _hold(Offset q, int piece, double along) {
    final way = _pieces[piece];
    final share = _dot(q, way) / _dot(way, way);
    return (piece: piece, along: along, share: share, away: q - way * share);
  }

  /// Puts the points of [holds] as they are bent now into [out], x and y in
  /// turn.
  void place(List<ChainHold> holds, Float64List out) {
    final bent = _bent ??= _bend();
    for (final (i, (:piece, :along, :share, :away)) in holds.indexed) {
      final (start, turn) = bent[piece];
      final point =
          start +
          _turned(_pieces[piece] * share, turn) +
          _turned(away, _turnAt(along));
      out[2 * i] = point.dx;
      out[2 * i + 1] = point.dy;
    }
  }

  /// The points of the outline [d] as they are bent now.
  List<Offset> pointsOf(String d) {
    final (_, holds) = _bound[d] ??= switch (PlainPath(d)) {
      final path => (path, holdsOf(path.points)),
    };
    final flat = Float64List(2 * holds.length);
    place(holds, flat);
    return [
      for (var i = 0; i < holds.length; i++)
        Offset(flat[2 * i], flat[2 * i + 1]),
    ];
  }

  /// The outline [d] as it is bent now.
  Path outline(String d) {
    if (_resting) return pathOf(d);
    final points = pointsOf(d);
    return _bound[d]!.$1.through(points);
  }
}
