// The public side of the motion player: an artwork from JSON, and the widget
// that shows it.

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'motion_data.dart';
import 'motion_json.dart';
import 'motion_paint.dart';
import 'motion_player.dart';
import 'on_screen.dart';

/// A move by less than this many pixels of the screen is not seen.
const _seenMove = .25;

const _lookEvery = Duration(milliseconds: 100);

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

  final MotionData _data;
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

/// Plays the actions of the [MotionArtView]s it is given to, pokes their chains
/// and shifts their parts.
class MotionArtController {
  final _views = <_MotionArtViewState>{};

  /// Plays [action] on top of the state, from its start. It takes the place of
  /// one that is still playing. An artwork can make an action wait until the
  /// state is reached; another state drops it. Without a view, or when the system asks for
  /// less motion, nothing plays.
  void play(String action) {
    for (final view in _views) {
      view._play(action);
    }
  }

  /// Pushes [chain] away from a point beside it, in view box units, with a
  /// [force] of 1 for a normal poke. When the system asks for less motion,
  /// nothing moves.
  ///
  /// The point counts on the drawing at rest, so a [MotionArtTouch.position] is
  /// a few units off while the part is moved, which does not show.
  void poke(String chain, double x, double y, [double force = 1]) {
    for (final view in _views) {
      view._poke(chain, Offset(x, y), force);
    }
  }

  /// Moves [parts] by [x] and [y] view box units on top of everything else, such
  /// as eyes that follow a pointer. They go there softly and stay until they are
  /// shifted again; 0 and 0 takes them back. An edge does not follow a shift.
  /// When the system asks for less motion, nothing moves.
  void shift(Iterable<String> parts, double x, double y) {
    for (final view in _views) {
      view._shift(parts, Offset(x, y));
    }
  }

  /// Whether other states still come before the one that was asked for. A new
  /// state counts from the end of the frame that brings it.
  bool get passing => _views.any((view) => view._player.passing);

  /// Whether an action plays, or waits until its state is reached.
  bool get playing => _views.any((view) => view._player.playing);
}

/// Shows a [MotionArt] and moves it.
///
/// It goes to [state] when that changes, from wherever the parts are. A [loop]
/// repeats on top, and so does an action a [controller] plays. A new loop fades
/// in while the one before fades out. A loop rests while nobody can see it, on
/// another page or scrolled away, and goes on from there. When the system asks
/// for less motion, states switch at once and neither loops nor actions play.
///
/// Without a [width] or [height] the artwork is as large as its view box, or as
/// its parent makes it; with one of them the other follows.
class MotionArtView extends StatefulWidget {
  const MotionArtView({
    super.key,
    required this.art,
    this.state,
    this.loop,
    this.controller,
    this.onTouch,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.semanticLabel,
    this.ink,
    this.accent,
  });

  final MotionArt art;

  /// The name of a state; the artwork's own first one when left out.
  final String? state;

  /// The name of a loop to repeat, or null for none.
  final String? loop;
  final MotionArtController? controller;

  /// Called when a pointer comes down anywhere on this, also where nothing is
  /// painted. It takes no part in gestures, so whatever is around it still gets
  /// its taps and drags.
  final void Function(MotionArtTouch touch)? onTouch;
  final double? width;
  final double? height;

  /// How the view box fills the size. Parts may swing out of it, except where
  /// the fit crops it.
  final BoxFit fit;

  /// What a screen reader says. Without one the artwork is decoration.
  final String? semanticLabel;

  /// The colours of the parts drawn in ink and in accent; the text colour and
  /// the apricot of the icons' details when left out.
  final Color? ink;
  final Color? accent;

  @override
  State<MotionArtView> createState() => _MotionArtViewState();
}

class _MotionArtViewState extends State<MotionArtView>
    with TickerProviderStateMixin {
  late MotionPlayer _player;
  late String _state;
  final _canvas = GlobalKey();
  bool _reduced = false;

  /// Of the screen, to a logical one.
  double _pixels = 1;

  /// The loop that plays, whether it rests out of sight, and whether that is
  /// looked at after the next frame.
  String? _loop;
  bool _held = false;
  bool _watching = false;
  Duration _looked = Duration.zero;

  MotionData get _art => widget.art._data;

  @override
  void initState() {
    super.initState();
    _start();
    widget.controller?._views.add(this);
  }

  /// The state to be in, when the artwork has it.
  String? get _wanted {
    final state = widget.state ?? _art.initial;
    return _art.states.containsKey(state) ? state : null;
  }

  void _start() {
    _state = _wanted ?? _art.initial;
    _player = MotionPlayer(this, _art, _state);
    _loop = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = Motion.of(context).reduced;
    _pixels = MediaQuery.devicePixelRatioOf(context);
    if (_reduced) _player.enter(_state, atOnce: true);
    _setLoop();
  }

  @override
  void didUpdateWidget(MotionArtView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._views.remove(this);
      widget.controller?._views.add(this);
    }
    if (old.art != widget.art) {
      _player.dispose();
      _start();
    } else if (old.state != widget.state) {
      if (_wanted case final state?) {
        _player.enter(_state = state, atOnce: _reduced);
      }
    }
    _setLoop();
  }

  @override
  void dispose() {
    widget.controller?._views.remove(this);
    _player.dispose();
    super.dispose();
  }

  void _play(String action) {
    assert(_has('action', _art.actions, action));
    if (_art.actions.containsKey(action) && !_reduced) _player.play(action);
  }

  void _poke(String chain, Offset at, double force) {
    assert(_has('chain', _art.chains, chain));
    if (_art.chains.containsKey(chain) && !_reduced) {
      _player.poke(chain, at, force);
    }
  }

  void _shift(Iterable<String> parts, Offset by) {
    assert(parts.every((part) => _has('part', _art.parts, part)));
    if (!_reduced) _player.shift(parts.where(_art.parts.containsKey), by);
  }

  void _touched(PointerDownEvent event) {
    final box = _canvas.currentContext!.findRenderObject()! as RenderBox;
    final at = box.globalToLocal(event.position) + _art.viewBox.topLeft;
    final part = partAt(_player, at);
    widget.onTouch?.call(
      MotionArtTouch(
        at,
        part: part,
        chain: part == null ? null : _art.chainOf(part),
      ),
    );
  }

  /// For the app's author. Whoever uses the app sees the artwork go on as if
  /// nothing was asked.
  bool _has(String kind, Map<String, Object> all, String? name) =>
      name == null ||
      all.containsKey(name) ||
      (throw FlutterError('The artwork "${_art.name}" has no $kind "$name".'));

  void _setLoop() {
    final loop = _reduced || !_art.loops.containsKey(widget.loop)
        ? null
        : widget.loop;
    if (loop == _loop) return;
    _player.loop(_loop = loop, atOnce: _reduced);
    _held = false;
    _watch();
  }

  /// How far a part has to move to be seen, in view box units.
  double get _grain {
    final shown = context.size!.longestSide / _art.viewBox.longestSide;
    return shown == 0 ? 0 : _seenMove / (shown * _pixels);
  }

  /// Looks after a frame whether a loop can be seen: after every one while it
  /// rests, and ten times a second while it plays. It asks for no frames itself:
  /// without one, nothing has moved in or out of sight.
  void _watch() {
    if (_watching || _loop == null) return;
    _watching = true;
    SchedulerBinding.instance.addPostFrameCallback((now) {
      _watching = false;
      if (!mounted || _loop == null) return;
      if (!_held && now - _looked < _lookEvery) return _watch();
      _looked = now;
      final held = !isOnScreen(context.findRenderObject());
      if (held != _held) _player.holdLoops(_held = held);
      if (!held) _player.grain = _grain;
      _watch();
    });
  }

  @override
  Widget build(BuildContext context) {
    assert(_has('state', _art.states, widget.state));
    assert(_has('loop', _art.loops, widget.loop));
    final colors = context.colors;
    final label = widget.semanticLabel;
    return Semantics(
      label: label,
      image: label == null ? null : true,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Listener(
              behavior: widget.onTouch == null
                  ? HitTestBehavior.deferToChild
                  : HitTestBehavior.translucent,
              onPointerDown: widget.onTouch == null ? null : _touched,
              child: FittedBox(
                fit: widget.fit,
                clipBehavior: switch (widget.fit) {
                  BoxFit.contain ||
                  BoxFit.scaleDown ||
                  BoxFit.fill => Clip.none,
                  _ => Clip.hardEdge,
                },
                child: CustomPaint(
                  key: _canvas,
                  size: _art.viewBox.size,
                  painter: MotionPainter(
                    _player,
                    ink: widget.ink ?? colors.textPrimary,
                    accent: widget.accent ?? colors.palette.spaceApricot,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the artwork of [player] with its view box on the canvas.
class MotionPainter extends CustomPainter {
  const MotionPainter(this.player, {required this.ink, required this.accent})
    : super(repaint: player);

  final MotionPlayer player;
  final Color ink;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final box = player.art.viewBox;
    canvas.translate(-box.left, -box.top);
    paintMotion(canvas, player, ink: ink, accent: accent);
  }

  @override
  bool shouldRepaint(MotionPainter old) =>
      old.player != player || old.ink != ink || old.accent != accent;
}
