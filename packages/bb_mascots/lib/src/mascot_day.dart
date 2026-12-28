// What a mascot does with its day when nobody tells it: it sits, gets drowsy
// and falls asleep where it is quiet, wakes when somebody comes near, and
// stretches its legs in between.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'mascot.dart';
import 'mascot_tokens.dart';

/// A day a mascot spends by itself. It gets drowsy and sleeps when nothing
/// happens in the app, wakes when a pointer comes near or a hand is on it, and
/// walks a little along its edge where it has [room].
@immutable
class MascotDay {
  const MascotDay({
    this.quiet = Days.quiet,
    this.doze = Days.doze,
    this.shortestRest = Days.shortestRest,
    this.longestRest = Days.longestRest,
    this.room,
  });

  /// Without a pointer or a key in the app, until it gets drowsy.
  final Duration quiet;

  /// From drowsy to asleep.
  final Duration doze;

  /// Between two walks. How long exactly is up to the mascot.
  final Duration shortestRest, longestRest;

  /// How far it is free to the left of the place, on the screen, where it was
  /// put. Asked before each walk. Null for a mascot that stays where it is.
  final double Function(Rect place)? room;
}

/// What the day asks of the mascot that spends it.
abstract interface class DayMascot {
  /// Goes to the pose of the day, which has changed.
  void follow();

  /// Goes back to its place without a walk.
  void goHome();
  Future<bool> walkTo(double x);

  /// Where it was put, on the screen; null while it is nowhere.
  Rect? get place;

  /// How far it is from there.
  double get away;
}

class DayKeeper with WidgetsBindingObserver {
  DayKeeper(this.day, this.mascot) {
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointed);
    HardwareKeyboard.instance.addHandler(_typed);
    _begin();
  }

  MascotDay day;
  final DayMascot mascot;
  MascotPose pose = MascotPose.sitting;

  /// Whether it keeps still, because the system asks for less motion.
  bool still = false;

  final _random = math.Random();
  bool _held = false, _walking = false, _tired = false;
  Timer? _rest, _stroll;

  void dispose() {
    _pause();
    WidgetsBinding.instance.removeObserver(this);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointed);
    HardwareKeyboard.instance.removeHandler(_typed);
  }

  void _pause() {
    _rest?.cancel();
    _stroll?.cancel();
  }

  void _begin() {
    _stirred();
    _strollSoon();
  }

  // ---- Quiet.

  /// Something happened: the quiet starts anew.
  void _stirred() {
    _tired = false;
    if (pose != MascotPose.sitting) return;
    _rest?.cancel();
    _rest = Timer(day.quiet, _tire);
  }

  void _tire() {
    if (_walking || _held) {
      _tired = true;
      return;
    }
    _stroll?.cancel();
    _be(MascotPose.drowsy);
    _rest = Timer(day.doze, () => _be(MascotPose.asleep));
  }

  void _be(MascotPose next) {
    pose = next;
    mascot.follow();
  }

  /// Somebody is there.
  void wake() {
    if (pose != MascotPose.sitting) {
      _be(MascotPose.sitting);
      _strollSoon();
    }
    _stirred();
  }

  /// A hand came down on it. It stays put until [letGo].
  void hold() {
    _held = true;
    wake();
  }

  void letGo() {
    if (!_held) return;
    _held = false;
    _strollSoon(least: Days.afterHand);
    if (_tired) _tire();
  }

  /// It was asked for something that takes a moment.
  void busy() {
    wake();
    _strollSoon(least: Days.afterHand);
  }

  bool _typed(KeyEvent event) {
    _stirred();
    return false;
  }

  void _pointed(PointerEvent event) {
    _stirred();
    if (event is PointerUpEvent || event is PointerCancelEvent) letGo();
    final place = mascot.place;
    if (place == null || pose == MascotPose.sitting) return;
    if (event.kind == PointerDeviceKind.touch) return;
    final middle =
        place.topLeft +
        Offset(place.width / 2 + mascot.away, place.height * Days.belly);
    if ((event.position - middle).distance < place.width * Days.near) wake();
  }

  // ---- Walks.

  void _strollSoon({Duration least = Duration.zero}) {
    _stroll?.cancel();
    if (day.room == null) return;
    final spread = day.longestRest - day.shortestRest;
    final rest = day.shortestRest + spread * _random.nextDouble();
    _stroll = Timer(rest < least ? least : rest, () => unawaited(_walk()));
  }

  Future<void> _walk() async {
    final place = mascot.place;
    if (still || _held || _walking || pose != MascotPose.sitting) {
      return _strollSoon();
    }
    if (place == null) return _strollSoon();
    final far = day.room!(place) - place.width * Days.reach;
    final home = mascot.away != 0;
    if (!home && far < Days.worth) return _strollSoon();
    _walking = true;
    final share = Days.least + _random.nextDouble() * (1 - Days.least);
    await mascot.walkTo(home ? 0 : -far * share);
    // It may be gone by now, or be home without having walked.
    if (!_walking) return;
    _walking = false;
    _strollSoon();
    if (_tired) _tire();
  }

  /// What is around it has moved: its place is not where it was.
  void moved() {
    if (mascot.away == 0 && !_walking) return;
    _walking = false;
    mascot.goHome();
    _strollSoon();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      state == AppLifecycleState.resumed ? _begin() : _pause();
}
