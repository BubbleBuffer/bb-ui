// The public side of the motion player: an artwork from JSON, and the widget
// that shows it.

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'motion_data.dart';
import 'motion_model.dart';
import 'motion_paint.dart';
import 'motion_player.dart';
import 'on_screen.dart';

export 'motion_model.dart' show MotionArt, MotionArtTouch;

const _lookEvery = Duration(milliseconds: 100);

/// A scale to divide by where there is none.
const _noScale = 1e-9;

/// Plays the actions of the [MotionArtView]s it is given to, pokes their chains
/// and shifts their parts.
class MotionArtController implements MotionArtActs {
  final _views = <_MotionArtViewState>{};

  /// Plays [action] on top of the state, from its start. It takes the place of
  /// one that is still playing. An artwork can make an action wait until the
  /// state is reached; another state drops it. Without a view, or when the system asks for
  /// less motion, nothing plays.
  @override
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
  @override
  void poke(String chain, double x, double y, [double force = 1]) {
    for (final view in _views) {
      view._poke(chain, x, y, force);
    }
  }

  /// Moves [parts] by [x] and [y] view box units on top of everything else, such
  /// as eyes that follow a pointer. They go there softly and stay until they are
  /// shifted again; 0 and 0 takes them back. An edge does not follow a shift.
  /// When the system asks for less motion, nothing moves.
  @override
  void shift(Iterable<String> parts, double x, double y) {
    for (final view in _views) {
      view._shift(parts, x, y);
    }
  }

  /// Whether other states still come before the one that was asked for. A new
  /// state counts from the end of the frame that brings it.
  @override
  bool get passing => _views.any((view) => view._player.passing);

  /// Whether an action plays, or waits until its state is reached.
  @override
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
    this.fingerReach = 0,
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

  /// How far beside the drawing a finger still touches it, in logical pixels.
  final double fingerReach;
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
  late MotionArtModel _model;
  final _canvas = GlobalKey();
  bool _reduced = false;

  /// Of the screen, to a logical one.
  double _pixels = 1;

  /// Whether the loop is looked at after the next frame.
  bool _watching = false;
  Duration _looked = Duration.zero;

  /// Whether animations run where this is, which tells when that changes.
  ValueListenable<TickerModeData>? _mode;

  MotionData get _art => widget.art.data;

  @override
  void initState() {
    super.initState();
    _start();
    widget.controller?._views.add(this);
  }

  void _start() {
    final state = MotionArtModel.startIn(widget.art, widget.state);
    _player = MotionPlayer(this, _art, state);
    _model = MotionArtModel(_player, state);
  }

  void _show() {
    if (_model.show(widget.state, widget.loop, reduced: _reduced)) _watch();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = Motion.of(context).reduced;
    _pixels = MediaQuery.devicePixelRatioOf(context);
    final mode = TickerMode.getValuesNotifier(context);
    if (mode != _mode) {
      _mode?.removeListener(_watch);
      _mode = mode..addListener(_watch);
    }
    _show();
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
    }
    _show();
  }

  @override
  void dispose() {
    _mode?.removeListener(_watch);
    widget.controller?._views.remove(this);
    _player.dispose();
    super.dispose();
  }

  void _play(String action) {
    assert(_has('action', _art.actions, action));
    _model.play(action);
  }

  void _poke(String chain, double x, double y, double force) {
    assert(_has('chain', _art.chains, chain));
    _model.poke(chain, x, y, force);
  }

  void _shift(Iterable<String> parts, double x, double y) {
    assert(parts.every((part) => _has('part', _art.parts, part)));
    _model.shift(parts, x, y);
  }

  void _touched(PointerDownEvent event) {
    final box = _canvas.currentContext!.findRenderObject()! as RenderBox;
    final at = box.globalToLocal(event.position) + _art.viewBox.topLeft;
    final reach = event.kind == PointerDeviceKind.touch
        ? widget.fingerReach /
              math.max(box.getTransformTo(null).getMaxScaleOnAxis(), _noScale)
        : 0.0;
    widget.onTouch?.call(_model.touch(at, reach: reach));
  }

  /// For the app's author. Whoever uses the app sees the artwork go on as if
  /// nothing was asked.
  bool _has(String kind, Map<String, Object> all, String? name) =>
      name == null ||
      all.containsKey(name) ||
      (throw FlutterError('The artwork "${_art.name}" has no $kind "$name".'));

  /// Looks after a frame whether a loop can be seen: after every one while it
  /// rests, and ten times a second while it plays. It asks for no frames itself:
  /// without one, nothing has moved in or out of sight. Where animations are off
  /// it does not look at all, and [_mode] says when they are on again.
  void _watch() {
    if (_watching || !_model.looping) return;
    _watching = true;
    SchedulerBinding.instance.addPostFrameCallback((now) {
      _watching = false;
      if (!mounted || !_model.looping) return;
      if (!_model.resting && now - _looked < _lookEvery) return _watch();
      _looked = now;
      final off = !_mode!.value.enabled;
      final held = off || !isOnScreen(context.findRenderObject());
      _model.rest(held);
      if (!held) _model.shown(context.size!.longestSide, _pixels);
      if (!off) _watch();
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
