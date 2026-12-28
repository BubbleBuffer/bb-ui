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

/// The square the artwork is drawn in.
abstract final class MascotUnits {
  static const double side = 200;
}

abstract final class Eyes {
  static const bubbles = EyeRange(x: 2.4, up: 2.4, down: 2.4);
  static const baron = EyeRange(x: 3.9, up: 2, down: 1.4);
  static const lilbub = EyeRange(x: 4, up: 3, down: 2);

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

/// Walking somewhere.
abstract final class Walks {
  /// Units a second on foot.
  static const speed = 73.1;

  /// How long the walk takes to come and go, in seconds, and how much of a
  /// second at full speed it still covers then.
  static const ramp = .25, slowing = .13;

  /// A frame that comes late shows the motion late instead of skipping it.
  static const longestFrame = .064;
}

/// The day of a mascot that is left to itself.
abstract final class Days {
  static const quiet = Duration(seconds: 30);
  static const doze = Duration(seconds: 12);
  static const shortestRest = Duration(seconds: 12);
  static const longestRest = Duration(seconds: 24);

  /// Before it walks off again when somebody has touched it.
  static const afterHand = Duration(seconds: 8);

  /// How near a pointer wakes it, as a share of its size, from a point this
  /// far down.
  static const near = .9, belly = .65;

  /// How far it reaches over its box from the side, as a share of its size.
  static const reach = 1 / 3;

  /// The shortest way worth a walk, and the least share of its room it takes.
  static const worth = 40.0, least = .6;
}
