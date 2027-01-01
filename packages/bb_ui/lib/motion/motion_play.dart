// Plays a MotionData. It knows no icons, themes, presses or settings: whoever
// uses it decides what plays, when and in which colours, and gives it its
// frames. The web kit's twin is motion-art.ts; both are tested against the same
// samples.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show protected;
import 'package:flutter/physics.dart';

import 'chain_swing.dart';
import 'motion_data.dart';
import 'number_group.dart';
import 'outline_shape.dart';
import 'path_data.dart';
import 'playing.dart';

/// How much stiffer a fade is than the move it goes with: gone before the next
/// part is there.
const _quick = 3;

/// How often, in seconds, it looks whether a state on the way is near enough.
const _look = 1 / 120;

/// What is this close to the state it leaves rests there, in view box units.
const _settledWithin = 3.0;

/// How many numbers of a place say where a part is.
const _xAndY = 2;

/// The least change of an opacity that can be seen.
const _leastFade = 1 / 64;

/// How a part goes to where it is shifted: softly, and not past it.
const _shiftStiffness = 200.0;
final _shifting = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: _shiftStiffness,
);

/// While nothing but loops play and none of them is seen to move, it looks this
/// often, in seconds, whether one does.
const _lookAgain = .045;

/// In degrees.
const _halfTurn = 180;

/// While nothing but loops play, a slow move is drawn half as often as the
/// screen can: within this many seconds only a move of so many grains is drawn.
/// After such a move every frame is drawn for a moment, so that a walk does not
/// change its rate between two steps.
const _unhurried = 1 / 32, _hurried = 16, _staysHurried = .2;

/// Two times this close are the same.
const _rounding = 1e-9;

SpringDescription _calm(SpringDescription spring) =>
    SpringDescription.withDampingRatio(
      mass: spring.mass,
      stiffness: spring.stiffness * _quick,
    );

/// How a part is painted now, besides its pose.
typedef PartLook = ({Offset pivot, double width, PartColor? fill, bool hidden});

/// An artwork in motion: its parts and outlines on their way to a state, by way
/// of others where a transition says so, with an action and loops on top.
///
/// While it is [running] it wants a [tick] with every frame.
class MotionPlay {
  MotionPlay(this.art, String state)
    : _state = state,
      _order = art.states[state]!.order;

  final MotionData art;

  bool get running => _running;
  bool _running = false;

  /// It wants frames from now on.
  @protected
  void woke() {}

  /// It wants no more of them.
  @protected
  void slept() {}

  /// There is something new to see.
  @protected
  void changed() {}

  /// The seconds that passed while there were frames, and those before the
  /// frames that are running.
  double _time = 0;
  double _before = 0;

  /// The state of the last move.
  String _state;
  String? _order;
  List<({double at, String? order})> _reorders = const [];

  /// The states still to come, and when it looks at them next.
  List<MotionPassage> _route = const [];
  double _nextLook = 0;
  Playing? _action;
  MotionAction? _waiting;
  final _loops = <PlayingLoop>[];

  /// How far parts are moved from outside, by their id.
  final _shifts = <String, NumberGroup>{};

  /// Since when the loops are stopped, and the chains they drive with them.
  double? _heldAt;

  late final Map<String, ChainSwing> _swings = {
    for (final MapEntry(key: id, value: chain) in art.chains.entries)
      id: ChainSwing(chain),
  };
  late final Map<String, MovingOutline> _outlines = {
    for (final MapEntry(key: id, value: outline) in art.outlines.entries)
      id: MovingOutline(outline, art.states[_state]!),
  };
  final _views = <(String, (int, int)?, String?), OutlineView>{};
  final _clips = <String, OutlineClip>{};
  late final _tracks = [
    for (final MapEntry(key: id, value: part) in art.parts.entries)
      _track(id, part),
  ];
  late final _groups = [
    for (final outline in _outlines.values) outline.group,
    for (final track in _tracks) ...track.groups,
  ];
  late final _names = art.parts.keys.toList();
  late final _lead = art.lead == null ? null : _tracks[_indexOf(art.lead!)];
  late final _edgeParts = [
    for (final edge in art.edges) _tracks[_indexOf(edge.by)],
  ];

  /// The parts by number in every order; that without a name is their own.
  late final Map<String?, List<int>> _orders = {
    null: [for (var i = 0; i < _names.length; i++) i],
    for (final MapEntry(key: name, value: parts) in art.orders.entries)
      name: [for (final part in parts) _indexOf(part)],
  };

  int _indexOf(String part) => _names.indexOf(part);

  _Track _track(String id, MotionPart part) {
    final chain = art.chainOf(id);
    final paints = [for (final state in art.states.values) ?state.paint[id]];
    final pose = art.poseIn(_state, id);
    final edge = art.edges.indexWhere((edge) => edge.parts.contains(id));
    return _Track(
      id,
      part,
      place: NumberGroup(pose.place),
      shares: NumberGroup(pose.shares),
      size: paints.any((paint) => paint.pivot != null || paint.width != null)
          ? NumberGroup(_sizeIn(_state, id, part))
          : null,
      fill: paints.any((paint) => paint.fill != null)
          ? NumberGroup(_fillIn(_state, id, part))
          : null,
      pivot: part.pivot ?? art.viewBox.center,
      view: part.outline == null
          ? null
          : _view(part.outline!, part.span, chain),
      swing: _swings[chain],
      clip: part.clip.isEmpty
          ? null
          : _clips[part.clip.join(' ')] ??= OutlineClip([
              for (final outline in part.clip) _view(outline, null, null),
            ]),
      edge: edge < 0 ? null : edge,
    );
  }

  OutlineView _view(String outline, (int, int)? span, String? chain) =>
      _views[(outline, span, chain)] ??= OutlineView(
        _outlines[outline]!,
        span: span,
        swing: _swings[chain],
      );

  /// The pivot and the line width.
  List<double> _sizeIn(String state, String id, MotionPart part) {
    final paint = art.states[state]!.paint[id];
    final pivot = paint?.pivot ?? part.pivot ?? art.viewBox.center;
    return [pivot.dx, pivot.dy, paint?.width ?? part.width];
  }

  List<double> _fillIn(String state, String id, MotionPart part) =>
      (art.states[state]!.paint[id]?.fill ?? part.fill)!.channels!;

  /// The least move that can be seen, in view box units. While only loops play,
  /// a frame in which no part has moved that far since the last one is not
  /// drawn: a slow breath takes a few frames a second and a blink takes all.
  /// At 0 every frame is drawn.
  double grain = 0;

  /// The poses and the bends that were drawn last, and when it looks at the
  /// loops again.
  List<PartPose>? _drawn;
  Map<String, List<double>> _bends = const {};
  double _nextGlance = 0;
  double _drawnAt = 0;
  double _hurriedUntil = 0;

  // ---- What is asked of it.

  /// Moves to [state] from wherever the parts are, at the speed they have, or
  /// puts them there [atOnce] and ends the action.
  void enter(String state, {bool atOnce = false}) {
    if (atOnce) return _jump(state);
    if (_route.isNotEmpty && _route.last.state == state) return;
    _waiting = null;
    final through = art.transitions
        .where((t) => t.through != null && t.applies(_state, state))
        .firstOrNull
        ?.through;
    _route = [...?through, (state: state, near: 0.0)];
    _pass(_time);
    _nextLook = _time + _look;
    _wake();
  }

  void _jump(String name) {
    final state = art.states[name]!;
    for (final outline in _outlines.values) {
      outline.group.jump(outline.targetIn(state));
    }
    for (final track in _tracks) {
      final pose = art.poseIn(name, track.id);
      track.place.jump(pose.place);
      track.shares.jump(pose.shares);
      track.size?.jump(_sizeIn(name, track.id, track.part));
      track.fill?.jump(_fillIn(name, track.id, track.part));
    }
    for (final swing in _swings.values) {
      swing.rest();
    }
    _shifts.clear();
    _state = name;
    _order = state.order;
    _reorders = const [];
    _route = const [];
    _action = null;
    _waiting = null;
    _changed();
  }

  /// Plays [action] on top of the state, from its start or from this [share]
  /// of it on.
  void play(String action, {double share = 0}) {
    final asked = art.actions[action]!;
    if (asked.near == null || share > 0) {
      _waiting = null;
      _action = Playing(asked, _time - share * secondsOf(asked.duration));
    } else {
      if (_route.isEmpty) _nextLook = _time;
      _waiting = asked;
      _advance(_time);
    }
    _wake();
  }

  /// Repeats [name] until it is given another loop, or null. The one before
  /// fades out while this one fades in, or stops [atOnce].
  void loop(String? name, {bool atOnce = false}) {
    holdLoops(false);
    final next = art.loops[name];
    if (atOnce) {
      _loops.clear();
      _changed();
    }
    if (_loops.where((loop) => loop.to == 1).firstOrNull?.keys == next) return;
    for (final loop in _loops) {
      loop.fade(0, _time);
    }
    if (next != null) _loops.add(PlayingLoop(next, _time));
    _wake();
  }

  /// Stops the loops where they are, or lets them go on from there.
  void holdLoops(bool held) {
    if (held) {
      _heldAt ??= _time;
    } else if (_heldAt case final since?) {
      for (final loop in _loops) {
        loop.shift(_time - since);
      }
      _heldAt = null;
      _wake();
    }
  }

  /// Pushes [chain] away from [at], in view box units.
  void poke(String chain, Offset at, double force) {
    swingOf(chain).poke(at, force);
    _wake();
  }

  /// Moves [parts] softly to [by] from where the state, the action and the
  /// loops have them, until another shift. It does not count for an edge.
  void shift(Iterable<String> parts, Offset by) {
    for (final part in parts) {
      (_shifts[part] ??= NumberGroup([0, 0])).go(_time, [
        (at: _time, target: [by.dx, by.dy], spring: _shifting),
      ]);
    }
    _wake();
  }

  // ---- What there is to see.

  /// How [chain] is bent.
  ChainSwing swingOf(String chain) => _swings[chain]!;

  /// Whether other states still come first.
  bool get passing => _route.isNotEmpty;

  /// Whether an action plays, or waits until the state is reached.
  bool get playing => _action != null || _waiting != null;

  /// The name of the order the parts are painted in, and their numbers in it.
  String? get order => _order;
  List<int> get painted => _orders[_order]!;

  /// Whether there is more to come.
  bool get moving => (_loops.isNotEmpty && _heldAt == null) || _movingBesides;

  /// Whether anything but the loops, and the chains they drive, moves.
  bool get _movingBesides =>
      _route.isNotEmpty ||
      _waiting != null ||
      _action != null ||
      _reorders.isNotEmpty ||
      _groups.any((group) => group.moving) ||
      _shifts.values.any((shift) => shift.moving) ||
      _swings.entries.any(
        (e) =>
            !e.value.resting &&
            !_stopped(e.key) &&
            !_loops.any((loop) => _drives(loop, e.key)),
      );

  /// Where the parts are now, by their number.
  List<PartPose> get poses =>
      _poses ??= [for (final track in _tracks) _pose(track)];
  List<PartPose>? _poses;

  /// Where the parts are at this [share] of [action] when nothing else moves.
  List<PartPose> posesIn(String action, double share) {
    final asked = art.actions[action]!;
    return [
      for (final (i, pose) in poses.indexed)
        switch (asked.at(_names[i], share)) {
          final by? => pose.under(by),
          null => pose,
        },
    ];
  }

  PartPose _pose(_Track track) {
    var pose = PartPose.of(track.place.values, track.shares.values);
    if (_action case final action?) {
      final keys = action.keys.at(track.id, action.progressAt(_time));
      if (keys != null) pose = pose.under(keys);
    }
    for (final loop in _loops) {
      final keys = loop.keys.at(track.id, loop.progressAt(_loopTime));
      if (keys != null) pose = pose.under(keys, loop.shareAt(_loopTime));
    }
    if (_shifts[track.id]?.values case final by?) {
      pose = pose.under(PartPose(x: by[0], y: by[1]));
    }
    return pose;
  }

  PartLook lookOf(int part) {
    final track = _tracks[part];
    final hideBelow = track.part.hideBelow;
    final size = track.size?.values;
    final fill = track.fill?.values;
    return (
      pivot: size == null ? track.pivot : Offset(size[0], size[1]),
      width: size == null
          ? track.part.width
          : size[2].clamp(0.0, double.infinity),
      fill: fill == null ? track.part.fill : PartColor.rgb(fill),
      hidden: hideBelow != null && track.view!.outline.height < hideBelow,
    );
  }

  /// Where the edge that a part is behind cuts it; null when nothing does.
  double? cutOf(int part) => switch (_tracks[part].edge) {
    final edge? => _cut(edge),
    null => null,
  };

  /// Where each edge cuts; null for one that is open.
  List<double?> get cuts => [
    for (var i = 0; i < art.edges.length; i++) _cut(i),
  ];

  double? _cut(int edge) =>
      art.edges[edge].cutAt(_edgeParts[edge].place.values[1]);

  /// The path of a part as it is now.
  Path pathOfPart(int part, {bool small = false}) {
    final _Track(:view, :swing, part: MotionPart(:d, small: smallD)) =
        _tracks[part];
    if (view != null) return view.path;
    final own = small ? smallD ?? d : d;
    return swing?.outline(own) ?? pathOf(own);
  }

  /// The numbers of the points of a part with an outline.
  Float64List? pointsOfPart(int part) => _tracks[part].view?.points;

  /// What a part is only painted inside of.
  Path? clipOf(int part) => _tracks[part].clip?.path;

  // ---- Time.

  void _wake() {
    if (_running) return;
    _before = _time;
    _running = true;
    woke();
  }

  void _changed() {
    _poses = null;
    _drawn = null;
    changed();
  }

  /// Whether a part is seen to have moved since the last frame that was drawn.
  bool _shows() {
    if (_time < _nextGlance) return false;
    final (was, now) = (_drawn, poses);
    if (was != null) {
      // The far end of a part that turns or grows moves the most.
      final reach = art.viewBox.longestSide / 2;
      var most = 0.0;
      void moved(double by) => most = math.max(most, by.abs());
      void turned(double degrees) =>
          moved(degrees * math.pi / _halfTurn * reach);
      for (var i = 0; i < now.length; i++) {
        final (a, b) = (was[i], now[i]);
        moved(a.x - b.x);
        moved(a.y - b.y);
        turned(a.rotate - b.rotate);
        moved((a.scaleX - b.scaleX) * reach);
        moved((a.scaleY - b.scaleY) * reach);
        moved((a.opacity - b.opacity) / _leastFade * grain);
        moved((a.drawn - b.drawn) * reach);
      }
      for (final MapEntry(key: id, value: swing) in _swings.entries) {
        moved(swing.movedSince(_bends[id]!));
      }
      final soon = _time - _drawnAt < _unhurried;
      if (soon && most >= grain * _hurried) {
        _hurriedUntil = _time + _staysHurried;
      }
      final hurries = _time < _hurriedUntil;
      if (soon && !hurries) return false;
      if (most < grain) {
        // Where a quick move turns around it stands still for one frame only.
        if (!hurries) _nextGlance = _time + _lookAgain;
        return false;
      }
    }
    _drawn = now;
    _drawnAt = _time;
    _bends = {
      for (final MapEntry(key: id, value: swing) in _swings.entries)
        id: List.of(swing.angles),
    };
    return true;
  }

  /// Moves on to the frame [elapsed] after it started to run.
  void tick(Duration elapsed) {
    if (!_running) return;
    final last = _time;
    _time = _before + secondsOf(elapsed);
    _advance(_time);
    _swing(_time - last);
    for (final group in _groups.followedBy(_shifts.values)) {
      group.step(_time);
    }
    _reorder(_time);
    if (_heldAt == null) _loops.removeWhere((loop) => loop.goneAt(_time));
    if (_action case final action? when action.overAt(_time)) _action = null;
    if (!moving) {
      _running = false;
      slept();
    }
    if (grain == 0 || _movingBesides || !_running) return _changed();
    _poses = null;
    if (_shows()) changed();
  }

  double get _loopTime => _heldAt ?? _time;

  bool _drives(PlayingLoop loop, String chain) =>
      loop.keys.chains.containsKey(chain);
  bool _stopped(String chain) =>
      _heldAt != null && _loops.any((loop) => _drives(loop, chain));

  void _swing(double seconds) {
    for (final MapEntry(key: id, value: swing) in _swings.entries) {
      if (_stopped(id)) continue;
      final driving = _loops.where((loop) => _drives(loop, id)).toList();
      if (driving.isEmpty) {
        swing.pass(seconds);
        continue;
      }
      swing.pass(seconds, (before) {
        final time = _time - before;
        var bend = 0.0;
        for (final loop in driving) {
          final own = loop.keys.bendAt(id, loop.progressAt(time))!;
          bend += loop.shareAt(time) * own;
        }
        return bend;
      });
    }
  }

  // ---- From state to state.

  /// Does what is due up to [now] on the way and for an action that waits.
  void _advance(double now) {
    while ((_route.isNotEmpty || _waiting != null) &&
        _nextLook <= now + _rounding) {
      _pass(_nextLook);
      final waiting = _waiting;
      if (waiting != null &&
          _route.isEmpty &&
          _isNear(_state, waiting.near!, _nextLook)) {
        _action = Playing(waiting, _nextLook);
        _waiting = null;
      }
      _nextLook += _look;
    }
  }

  /// Starts the next move of the route when it is time for it.
  void _pass(double now) {
    while (_route.isNotEmpty) {
      final (:state, :near) = _route.first;
      if (_route.length == 1) {
        _route = const [];
        return _move(state, now);
      }
      if (!_isNear(state, near, now)) {
        if (state != _state) _move(state, now);
        return;
      }
      _state = state;
      _route = _route.sublist(1);
    }
  }

  /// Whether the leading part is within [reach] of where [state] has it.
  bool _isNear(String state, double reach, double now) {
    final lead = _lead;
    if (lead == null) return true;
    final goal = art.poseIn(state, lead.id);
    final at = lead.place.step(now);
    final (x, y) = (at[0] - goal.x, at[1] - goal.y);
    final outline = lead.view?.outline;
    if (outline == null) return x.abs() < reach && y.abs() < reach;
    final shape = outline.targetIn(art.states[state]!);
    final points = outline.group.step(now);
    for (var i = 0; i < shape.length - 1; i++) {
      final off = points[i] - shape[i] + (i.isEven ? x : y);
      if (off.abs() >= reach) return false;
    }
    return true;
  }

  void _reorder(double now) {
    while (_reorders.isNotEmpty && _reorders.first.at <= now) {
      _order = _reorders.first.order;
      _reorders = _reorders.sublist(1);
    }
  }

  void _move(String name, double now) {
    _reorder(now);
    final (from, to) = (art.states[_state]!, art.states[name]!);
    final rules = [
      for (final rule in art.transitions)
        if (rule.applies(_state, name)) rule,
    ];
    // What the first of them says that says anything about it.
    T? pick<T extends Object>(T? Function(MotionTransition rule) read) =>
        rules.map(read).nonNulls.firstOrNull;
    final spring = pick((rule) => rule.spring) ?? to.spring ?? art.spring;
    _reorders = [
      for (final (:at, :order)
          in pick((rule) => rule.order) ?? const [(at: 0.0, order: null)])
        (at: now + at, order: order ?? to.order),
    ];

    // Stops with their times and springs. After one that is left out, the next
    // comes at its time.
    List<_Stop> plan(
      List<MotionStop>? stops, {
      required bool settled,
      double delay = 0,
    }) {
      final out = <_Stop>[];
      double? early;
      for (final stop in stops ?? const [MotionStop(0)]) {
        if (stop.settled && !settled) {
          early ??= stop.at;
          continue;
        }
        out.add((
          at: now + delay + (early ?? stop.at),
          stop: stop,
          spring: stop.jump ? null : stop.spring ?? spring,
        ));
        early = null;
      }
      return out;
    }

    final still = _isNear(_state, _settledWithin, now);
    bool rests(List<double> at, List<double> was, int count) {
      if (!still) return false;
      for (var i = 0; i < count; i++) {
        if ((at[i] - was[i]).abs() >= _settledWithin) return false;
      }
      return true;
    }

    final first = <String, _Stop>{};
    for (final MapEntry(key: id, value: outline) in _outlines.entries) {
      final was = outline.targetIn(from);
      final stops = plan(
        pick((rule) => rule.outlines[id]),
        settled: rests(outline.group.step(now), was, was.length - 1),
      );
      first[id] = stops.first;
      outline.group.go(now, [
        for (final (:at, :stop, :spring) in stops)
          (at: at, target: outline.targetIn(to, stop.shape), spring: spring),
      ]);
    }
    for (final track in _tracks) {
      final _Track(:id, :part) = track;
      final goal = art.poseIn(name, id);
      final stops = plan(
        pick((rule) => rule.parts[id]),
        settled: rests(
          track.place.step(now),
          art.poseIn(_state, id).place,
          _xAndY,
        ),
        delay: secondsOf(to.delays[id] ?? Duration.zero),
      );
      final poses = [
        for (final (at: _, :stop, spring: _) in stops) goal.under(stop.pose),
      ];
      track.place.go(now, [
        for (final (i, (:at, stop: _, :spring)) in stops.indexed)
          (at: at, target: poses[i].place, spring: spring),
      ]);
      track.shares.go(now, [
        for (final (i, (:at, stop: _, :spring)) in stops.indexed)
          (
            at: at,
            target: poses[i].shares,
            spring: spring == null ? null : _calm(spring),
          ),
      ]);
      // Sizes go along with the outline, a colour with the last change of
      // order.
      final lead = first[part.outline] ?? stops.first;
      track.size?.go(now, [
        (at: lead.at, target: _sizeIn(name, id, part), spring: lead.spring),
      ]);
      track.fill?.go(now, [
        (
          at: lead.spring == null ? lead.at : _reorders.last.at,
          target: _fillIn(name, id, part),
          spring: lead.spring == null ? null : _calm(lead.spring!),
        ),
      ]);
    }
    _state = name;
  }
}

typedef _Stop = ({double at, MotionStop stop, SpringDescription? spring});

/// What moves of a part, and what it is drawn with.
class _Track {
  _Track(
    this.id,
    this.part, {
    required this.place,
    required this.shares,
    required this.size,
    required this.fill,
    required this.pivot,
    required this.view,
    required this.swing,
    required this.clip,
    required this.edge,
  });
  final String id;
  final MotionPart part;
  final NumberGroup place;
  final NumberGroup shares;

  /// The pivot and the line width, and red, green and blue; null for what no
  /// state changes.
  final NumberGroup? size;
  final NumberGroup? fill;

  /// Where no state moves it.
  final Offset pivot;
  final OutlineView? view;
  final ChainSwing? swing;
  final OutlineClip? clip;
  final int? edge;

  List<NumberGroup> get groups => [place, shares, ?size, ?fill];
}
