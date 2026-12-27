// The mascots' own numbers: times, and how the eyes look.

/// How far eyes can look, in view box units.
class EyeRange {
  const EyeRange({required this.x, required this.up, required this.down});

  final double x;
  final double up;
  final double down;
}

/// How long a mascot stays at a stop on its way.
abstract final class Holds {
  /// With its eyes open, before it sits up.
  static const waking = Duration(milliseconds: 800);

  /// Seen from the side, before it turns to the front.
  static const sitting = Duration(milliseconds: 520);

  /// Seen from the side, before it stands up.
  static const seated = Duration(milliseconds: 200);

  /// On its feet, before it walks.
  static const standing = Duration(milliseconds: 220);

  /// Turned round, or up from lying down to the right.
  static const turning = Duration(milliseconds: 230);

  /// Up from lying down to the left.
  static const gettingUp = Duration(milliseconds: 450);

  /// After a walk, before it sits down.
  static const stopping = Duration(milliseconds: 220);

  /// After a walk, before it turns round.
  static const halting = Duration(milliseconds: 170);

  /// How long it goes on enjoying it after the hand is gone.
  static const afterglow = Duration(milliseconds: 900);
}

abstract final class Tail {
  /// Between two nudges while the tail or an ear is held.
  static const nudges = Duration(milliseconds: 620);

  /// How hard they are, next to the first one.
  static const nudge = .45;
}

abstract final class Eyes {
  static const bubbles = EyeRange(x: 2.4, up: 2.4, down: 2.4);
  static const baron = EyeRange(x: 3.9, up: 2, down: 1.4);

  static const parts = [
    'look-left',
    'look-left-glint',
    'look-right',
    'look-right-glint',
  ];

  /// How far down they are, as a share of the height.
  static const level = .42;

  /// From this far off a pointer makes them look all the way.
  static const double farOff = 160;
}
