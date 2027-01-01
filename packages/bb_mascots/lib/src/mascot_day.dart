// What a mascot does with its day when nobody tells it: it sits, gets drowsy
// and falls asleep where it is quiet, wakes when somebody comes near, and
// stretches its legs in between. MascotModel lives it.

import 'dart:ui';

import 'package:flutter/foundation.dart' show immutable;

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
