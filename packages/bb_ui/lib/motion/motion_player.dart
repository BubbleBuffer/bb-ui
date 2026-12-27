// Plays a MotionData and paints it. It knows no icons, themes, presses or
// settings: whoever uses it decides what plays, when and in which colours.

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../foundation/motion_values.dart';
import 'chain_swing.dart';
import 'motion_data.dart';
import 'path_data.dart';

const _halfTurn = 180;

/// Fainter than this, a part cannot be touched.
const _faint = .01;

/// How many places of a line are looked at over half its width.
const _perReach = 2;

/// How much stiffer a fade is than the move it goes with: gone before the next
/// part is there.
const _quick = 3;

/// An artwork in motion: the channels of its parts, moving to a state, with an
/// action and a loop on top.
class MotionPlayer extends MotionValues {
  MotionPlayer(TickerProvider vsync, this.art, String state)
    : super(vsync, [...art.valuesOf(state), 1, 0]);

  final MotionData art;
  MotionAction? _action;
  MotionAction? _loop;

  /// Which value is how far the action has played, after those of the parts,
  /// and which one is where in its round the loop is.
  int get _played => art.parts.length * PartPose.channels;
  int get _round => _played + 1;

  late final _swings = {
    for (final MapEntry(key: id, value: chain) in art.chains.entries)
      id: ChainSwing(chain),
  };

  /// The chain each part is on.
  late final _hung = {
    for (final MapEntry(key: id, value: chain) in art.chains.entries)
      for (final part in chain.parts) part: _swings[id]!,
  };

  /// Whether the loop is stopped where it is, and the chains it drives with it.
  bool _held = false;
  bool _stopped(String chain) =>
      _held && (_loop?.chains.containsKey(chain) ?? false);

  @override
  bool get moving =>
      super.moving ||
      _swings.entries.any((e) => !e.value.resting && !_stopped(e.key));

  /// Moves to [state] from wherever the parts are, at the speed they have, or
  /// puts them there [atOnce] and ends the action.
  void enter(String state, {bool atOnce = false}) {
    final to = art.states[state]!;
    final spring = to.spring ?? art.spring;
    final move = Move.spring(spring);
    final calm = Move.spring(
      SpringDescription.withDampingRatio(
        mass: spring.mass,
        stiffness: spring.stiffness * _quick,
      ),
    );
    final names = art.parts.keys.toList();
    for (final (i, target) in art.valuesOf(state).indexed) {
      if (atOnce) {
        jump(i, target);
      } else {
        this.to(
          i,
          target,
          PartPose.isShare(i % PartPose.channels) ? calm : move,
          delay: to.delays[names[i ~/ PartPose.channels]] ?? Duration.zero,
        );
      }
    }
    if (atOnce) {
      _action = null;
      for (final swing in _swings.values) {
        swing.rest();
      }
      jump(_played, 1);
    }
  }

  /// Plays [action] on top of the state, from its start.
  void play(String action) {
    final playing = _action = art.actions[action]!;
    jump(_played, 0);
    to(_played, 1, Move.ease(playing.duration, Curves.linear));
  }

  /// Repeats [name] until it is given another loop, or null.
  void loop(String? name) {
    _loop = art.loops[name];
    jump(_round, 0);
    holdLoop(false);
  }

  /// Stops the loop where it is, or lets it go on from there.
  void holdLoop(bool held) {
    final loop = _loop;
    _held = held;
    if (held || loop == null) {
      jump(_round, this[_round]);
    } else {
      to(_round, 1, Move.repeat(loop.duration));
    }
    if (moving) wake();
  }

  /// Pushes [chain] away from [at], in view box units.
  void poke(String chain, Offset at, double force) {
    swingOf(chain).poke(at, force);
    wake();
  }

  /// How [chain] is bent.
  ChainSwing swingOf(String chain) => _swings[chain]!;

  @override
  void passed(double seconds) {
    for (final MapEntry(key: id, value: swing) in _swings.entries) {
      if (_stopped(id)) continue;
      final loop = _loop;
      if (loop == null || !loop.chains.containsKey(id)) {
        swing.pass(seconds);
        continue;
      }
      final round =
          loop.duration.inMicroseconds / Duration.microsecondsPerSecond;
      swing.pass(
        seconds,
        (before) => loop.bendAt(id, (this[_round] - before / round) % 1)!,
      );
    }
  }

  /// The outline [d] of [part] as its chain bends it now.
  Path outlineOf(String part, String d) => _hung[part]?.outline(d) ?? pathOf(d);

  /// Where the parts are now, in paint order.
  List<PartPose> get poses => [
    for (final (i, part) in art.parts.keys.indexed) _pose(i, part),
  ];

  PartPose _pose(int index, String part) {
    final at = index * PartPose.channels;
    var pose = PartPose.of([
      for (var i = 0; i < PartPose.channels; i++) this[at + i],
    ]);
    if (_action case final action?) {
      pose = pose.under(action.at(part, this[_played]));
    }
    if (_loop case final loop?) pose = pose.under(loop.at(part, this[_round]));
    return pose;
  }
}

/// Paints [player]'s artwork as it is now, in view box units.
void paintMotion(
  Canvas canvas,
  MotionPlayer player, {
  required Color ink,
  required Color accent,
  bool small = false,
}) {
  final art = player.art;
  final poses = player.poses;
  for (final (i, MapEntry(key: name, value: part))
      in art.parts.entries.indexed) {
    final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
        poses[i];
    // Turned around at speed, even a calm spring can run past its target.
    final shown = opacity.clamp(0.0, 1.0);
    final length = drawn.clamp(0.0, 1.0);
    if (shown == 0 || length == 0) continue;
    final PartColor? fill = part.fill, stroke = part.stroke;
    // A line over its own fill fades with it, as one.
    final together = shown < 1 && fill != null && stroke != null;
    Color faded(PartColor of) {
      final color = of.pick(ink: ink, accent: accent);
      // The caller's or the artwork's own colour, fading.
      // ignore: bb_lints/no_raw_colors
      return together ? color : color.withValues(alpha: color.a * shown);
    }

    final d = small ? part.small ?? part.d : part.d;
    final path = player.outlineOf(name, d);
    final pivot = part.pivot ?? art.viewBox.center;
    if (together) {
      // Only the alpha of the paint counts.
      // ignore: bb_lints/no_raw_colors
      final layer = Paint()..color = ink.withValues(alpha: shown);
      canvas.saveLayer(null, layer);
    } else {
      canvas.save();
    }
    canvas
      ..translate(pivot.dx + x, pivot.dy + y)
      ..rotate(rotate * math.pi / _halfTurn)
      ..scale(scaleX, scaleY)
      ..translate(-pivot.dx, -pivot.dy);
    if (fill != null) canvas.drawPath(path, Paint()..color = faded(fill));
    if (stroke != null) {
      canvas.drawPath(
        length == 1 ? path : _start(path, length),
        Paint()
          ..color = faded(stroke)
          ..style = PaintingStyle.stroke
          ..strokeCap = art.cap
          ..strokeJoin = art.join
          ..strokeMiterLimit = art.miterLimit
          ..strokeWidth = small ? part.smallWidth ?? part.width : part.width,
      );
    }
    canvas.restore();
  }
}

/// The topmost part that is painted at [at], in view box units.
String? partAt(MotionPlayer player, Offset at) {
  final art = player.art;
  final poses = player.poses;
  for (final (i, MapEntry(key: name, value: part))
      in art.parts.entries.indexed.toList().reversed) {
    final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
        poses[i];
    if (opacity < _faint || drawn <= 0 || scaleX == 0 || scaleY == 0) continue;
    // Back to where the part is drawn, before it is moved, turned and scaled.
    final pivot = part.pivot ?? art.viewBox.center;
    final away = at - pivot - Offset(x, y);
    final angle = -rotate * math.pi / _halfTurn;
    final (cos, sin) = (math.cos(angle), math.sin(angle));
    final here =
        pivot +
        Offset(
          (cos * away.dx - sin * away.dy) / scaleX,
          (sin * away.dx + cos * away.dy) / scaleY,
        );
    final path = player.outlineOf(name, part.d);
    if (part.fill != null && path.contains(here)) return name;
    if (part.stroke == null) continue;
    final line = drawn < 1 ? _start(path, drawn) : path;
    if (_onLine(line, here, part.width / 2)) return name;
  }
  return null;
}

/// Whether [at] is within [reach] of [line], by places along it.
bool _onLine(Path line, Offset at, double reach) {
  if (!line.getBounds().inflate(reach).contains(at)) return false;
  for (final metric in line.computeMetrics()) {
    final steps = math.max(1, (metric.length / reach * _perReach).ceil());
    for (var i = 0; i <= steps; i++) {
      final place = metric.getTangentForOffset(metric.length * i / steps);
      if (place != null && (place.position - at).distance <= reach) return true;
    }
  }
  return false;
}

/// The first [share] of a line. One with several outlines shows that much of
/// its whole length on each, as a dash does.
Path _start(Path path, double share) {
  final metrics = path.computeMetrics().toList();
  final length = metrics.fold(0.0, (sum, m) => sum + m.length) * share;
  final out = Path();
  for (final metric in metrics) {
    out.addPath(metric.extractPath(0, length), Offset.zero);
  }
  return out;
}
