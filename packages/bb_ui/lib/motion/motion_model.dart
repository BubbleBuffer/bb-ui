// What shows a MotionArt does, without a widget: the artwork, the state and the
// loop it is in, and what is asked of it.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show immutable;

import 'motion_data.dart';
import 'motion_json.dart';
import 'motion_paint.dart';
import 'motion_play.dart';

/// A move by less than this many pixels of the screen is not seen.
const _seenMove = .25;

/// The ways a finger's reach is looked around, and the angle between two.
const _ways = 8, _between = math.pi / 4;

/// An artwork made of parts that move: its states, its actions and its loops.
/// Show it with a [MotionArtView].
///
/// Read it once and keep it. A view that gets another one starts over.
@immutable
class MotionArt {
  /// Reads the JSON form of a motion, format version 1.
  ///
  /// Throws a [FormatException] that starts with the field at fault:
  /// `parts[2].strokeWidth: must be above 0`. The outlines for small drawings
  /// (`sizes`) are left out.
  MotionArt.fromJson(Map<String, Object?> json) : _data = motionFromJson(json);

  const MotionArt._(this._data);

  /// [MotionArt.fromJson] a piece at a time (`motionReading`): null until the
  /// last step, which gives the artwork.
  static Iterable<MotionArt?> reading(Map<String, Object?> json) =>
      motionReading(json)
          .map((data) => data == null ? null : MotionArt._(data));

  final MotionData _data;

  /// What was read, for what plays it.
  MotionData get data => _data;
}

/// Where a finger or a pointer came down on a [MotionArtView].
@immutable
class MotionArtTouch {
  const MotionArtTouch(this.position, {this.part, this.chain});

  /// In view box units.
  final Offset position;

  /// The topmost part that is painted there.
  final String? part;

  /// The chain that [part] is on.
  final String? chain;
}

/// What an artwork on a page can be asked to do: see [MotionArtController],
/// which has the same names.
abstract interface class MotionArtActs {
  void play(String action);
  void poke(String chain, double x, double y, [double force = 1]);
  void shift(Iterable<String> parts, double x, double y);
  bool get passing;
  bool get playing;
}

/// One artwork in [player], shown in a state with a loop. With less motion it
/// switches states at once and is otherwise still.
class MotionArtModel implements MotionArtActs {
  /// [player] was made in the state [_state].
  MotionArtModel(this.player, this._state);

  final MotionPlay player;

  MotionData get _art => player.art;

  String _state;
  String? _playingLoop;
  bool _reduced = false, _held = false;

  /// The state a view starts in when [state] is asked for.
  static String startIn(MotionArt art, String? state) =>
      art.data.states.containsKey(state) ? state! : art.data.initial;

  /// Whether it has a loop that [rest] could stop.
  bool get looping => _playingLoop != null;

  /// Goes to [state] and repeats [loop]. True when another loop plays now.
  bool show(String? state, String? loop, {bool reduced = false}) {
    final wanted = state ?? _art.initial;
    final there = _art.states.containsKey(wanted);
    if (there && (wanted != _state || reduced && !_reduced)) {
      player.enter(wanted, atOnce: reduced);
      _state = wanted;
    }
    _reduced = reduced;
    final next = reduced || !_art.loops.containsKey(loop) ? null : loop;
    if (next == _playingLoop) return false;
    player.loop(_playingLoop = next, atOnce: reduced);
    _held = false;
    return true;
  }

  /// Rests the loop while nobody can see it.
  void rest(bool held) {
    if (held != _held) player.holdLoops(_held = held);
  }

  bool get resting => _held;

  /// Says how large the drawing is shown: its longer side, and the pixels of
  /// the screen to a logical one.
  void shown(double side, double pixels) {
    final longest = side / _art.viewBox.longestSide;
    player.grain = longest == 0 ? 0 : _seenMove / (longest * pixels);
  }

  @override
  void play(String action) {
    if (_art.actions.containsKey(action) && !_reduced) player.play(action);
  }

  @override
  void poke(String chain, double x, double y, [double force = 1]) {
    if (_art.chains.containsKey(chain) && !_reduced) {
      player.poke(chain, Offset(x, y), force);
    }
  }

  @override
  void shift(Iterable<String> parts, double x, double y) {
    if (_reduced) return;
    player.shift(parts.where(_art.parts.containsKey), Offset(x, y));
  }

  @override
  bool get passing => player.passing;

  @override
  bool get playing => player.playing;

  /// What a pointer at [at], in view box units, comes down on: what is painted
  /// there, or else what is nearest around it, at most [reach] away.
  MotionArtTouch touch(Offset at, {double reach = 0}) {
    var part = partAt(player, at);
    for (var ring = 1; ring <= 2 && part == null && reach > 0; ring++) {
      for (var i = 0; i < _ways && part == null; i++) {
        final way = Offset(math.cos(i * _between), math.sin(i * _between));
        part = partAt(player, at + way * (reach * ring / 2));
      }
    }
    return MotionArtTouch(
      at,
      part: part,
      chain: part == null ? null : _art.chainOf(part),
    );
  }

  /// Draws the artwork with its view box as large as it fits in [size].
  void paint(
    Canvas canvas,
    Size size, {
    required Color ink,
    required Color accent,
  }) {
    final box = _art.viewBox;
    final (scale, left, top) = fit(size);
    canvas
      ..save()
      ..translate(left, top)
      ..scale(scale, scale)
      ..translate(-box.left, -box.top);
    paintMotion(canvas, player, ink: ink, accent: accent);
    canvas.restore();
  }

  /// How large a unit of the view box is in [size], and where the box starts.
  (double, double, double) fit(Size size) {
    final box = _art.viewBox;
    final x = size.width / box.width, y = size.height / box.height;
    final scale = x < y ? x : y;
    return (
      scale,
      (size.width - box.width * scale) / 2,
      (size.height - box.height * scale) / 2,
    );
  }
}
