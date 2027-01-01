// Paints what a MotionPlay plays, and finds the part at a place.

import 'dart:math' as math;
import 'dart:ui';

import 'motion_data.dart';
import 'motion_play.dart';

const _halfTurn = 180;

/// Fainter than this, a part cannot be touched.
const _faint = .01;

/// How many places of a line are looked at over half its width.
const _perReach = 2;

/// Paints [player]'s artwork as it is now, or in these [poses], in view box
/// units.
void paintMotion(
  Canvas canvas,
  MotionPlay player, {
  required Color ink,
  required Color accent,
  bool small = false,
  List<PartPose>? poses,
}) {
  final art = player.art;
  poses ??= player.poses;
  final parts = art.parts.values.toList();
  for (final i in player.painted) {
    final part = parts[i];
    final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
        poses[i];
    // Turned around at speed, even a calm spring can run past its target.
    final shown = opacity.clamp(0.0, 1.0);
    final length = drawn.clamp(0.0, 1.0);
    if (shown == 0 || length == 0) continue;
    final (:pivot, :width, :fill, :hidden) = player.lookOf(i);
    if (hidden) continue;
    final stroke = part.stroke;
    // A line over its own fill fades with it, as one.
    final together = shown < 1 && fill != null && stroke != null;
    Color faded(PartColor of) {
      final color = of.pick(ink: ink, accent: accent);
      // The caller's or the artwork's own colour, fading.
      // ignore: bb_lints/no_raw_colors
      return together ? color : color.withValues(alpha: color.a * shown);
    }

    final path = player.pathOfPart(i, small: small);
    if (together) {
      // Only the alpha of the paint counts.
      // ignore: bb_lints/no_raw_colors
      final layer = Paint()..color = ink.withValues(alpha: shown);
      canvas.saveLayer(null, layer);
    } else {
      canvas.save();
    }
    // An edge stays where it is while the part moves; a clip goes along.
    if (player.cutOf(i) case final cut?) {
      final Rect(:left, :top, :right) = Rect.largest;
      canvas.clipRect(Rect.fromLTRB(left, top, right, cut));
    }
    canvas
      ..translate(pivot.dx + x, pivot.dy + y)
      ..rotate(rotate * math.pi / _halfTurn)
      ..scale(scaleX, scaleY)
      ..translate(-pivot.dx, -pivot.dy);
    if (player.clipOf(i) case final clip?) canvas.clipPath(clip);
    if (fill != null) canvas.drawPath(path, Paint()..color = faded(fill));
    // A canvas draws a line of no width as a thin one.
    final line = small ? part.smallWidth ?? width : width;
    if (stroke != null && line > 0) {
      canvas.drawPath(
        length == 1 ? path : _start(path, length),
        Paint()
          ..color = faded(stroke)
          ..style = PaintingStyle.stroke
          ..strokeCap = art.cap
          ..strokeJoin = art.join
          ..strokeMiterLimit = art.miterLimit
          ..strokeWidth = line,
      );
    }
    canvas.restore();
  }
}

/// The topmost part that is painted at [at], in view box units. A part with a
/// clip only marks what is under it.
String? partAt(MotionPlay player, Offset at) {
  final art = player.art;
  final poses = player.poses;
  final parts = art.parts.entries.toList();
  for (final i in player.painted.reversed) {
    final MapEntry(key: name, value: part) = parts[i];
    final PartPose(:x, :y, :rotate, :scaleX, :scaleY, :opacity, :drawn) =
        poses[i];
    if (opacity < _faint || drawn <= 0 || scaleX == 0 || scaleY == 0) continue;
    final (:pivot, :width, fill: _, :hidden) = player.lookOf(i);
    if (hidden || part.clip.isNotEmpty) continue;
    if (player.cutOf(i) case final cut? when at.dy >= cut) continue;
    // Back to where the part is drawn, before it is moved, turned and scaled.
    final away = at - pivot - Offset(x, y);
    final angle = -rotate * math.pi / _halfTurn;
    final (cos, sin) = (math.cos(angle), math.sin(angle));
    final here =
        pivot +
        Offset(
          (cos * away.dx - sin * away.dy) / scaleX,
          (sin * away.dx + cos * away.dy) / scaleY,
        );
    final path = player.pathOfPart(i);
    if (part.fill != null && path.contains(here)) return name;
    if (part.stroke == null || width == 0) continue;
    final line = drawn < 1 ? _start(path, drawn) : path;
    if (_onLine(line, here, width / 2)) return name;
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
