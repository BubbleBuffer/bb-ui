// Who there is, the poses, and the ways between them. The web kit's twin is
// mascots.ts, with the same names and times.

import 'mascot_tokens.dart';

enum Mascot {
  bubbles('Bubbles', Eyes.bubbles),
  baron('Baron', Eyes.baron),
  lilbub('LilBub', Eyes.lilbub);

  const Mascot(this.label, this.eyes);

  /// The one that keeps this theme company: Baron the dark one, Bubbles the
  /// light one. LilBub is not chosen here; ask for it by name.
  factory Mascot.fitting({required bool dark}) => dark ? baron : bubbles;

  /// Its name, for people to read or hear.
  final String label;

  /// How far the eyes can look.
  final EyeRange eyes;

  String get asset => 'packages/bb_mascots/art/$name.json';
}

/// Which way a mascot that is seen from the side looks.
enum MascotFacing { left, right }

/// What a mascot does until it is told otherwise. A new pose is a line here and
/// its state in the artwork.
enum MascotPose {
  sitting(Stance('rest', 'idle')),
  drowsy(Stance('drowsy', 'calm', lies: true)),
  asleep(Stance('asleep', 'asleep', lies: true, blind: true)),

  /// Only the eyes and ears are above the edge it sits on.
  peeking(Stance('peek', 'idle')),

  /// Still, so that its ears stay below the edge.
  hidden(Stance('hidden', null, blind: true)),

  /// Busy, for as long as something takes.
  thinking(Stance('thinking', 'thinking', blind: true)),
  confused(Stance('confused', 'confused', blind: true)),
  waving(Stance('waving', 'waving')),
  standing(Stance('stand', 'side-idle', sided: true)),

  /// Walks on the spot. The app moves it along.
  walking(Stance('stand', 'walk', sided: true));

  const MascotPose(this.stance);

  final Stance stance;
}

/// A state of the artwork with the loop that belongs to it.
class Stance {
  const Stance(
    this.state,
    this.loop, {
    this.sided = false,
    this.lies = false,
    this.blind = false,
  });

  /// Held by a hand that stays. An app does not ask for it.
  static const petted = Stance('petted', 'calm', blind: true);

  /// Sitting, seen from the side: between sitting and standing.
  static const seated = Stance('seat', 'side-idle', sided: true);

  final String state;

  /// Null when it is still.
  final String? loop;

  /// It is seen from the side: the state and the loop have a twin that faces
  /// right.
  final bool sided;
  final bool lies;

  /// Its eyes are shut, out of sight or busy, so they follow nothing.
  final bool blind;
}

/// One stop on the way to a pose.
class Step {
  const Step(
    this.stance,
    this.facing, {
    this.hold = Duration.zero,
    this.action,
  });

  final Stance stance;
  final MascotFacing facing;

  /// How long it stays after it has got there and the [action] is over.
  final Duration hold;
  final String? action;

  String get state => '${stance.state}$_side';
  String? get loop => switch (stance.loop) {
    final loop? => '$loop$_side',
    null => null,
  };

  String get _side =>
      stance.sided && facing == MascotFacing.right ? '-right' : '';
}

/// The steps from [from] to [to], that one included. What is between two states
/// of the artwork is in its file.
List<Step> wayTo(Stance to, MascotFacing facing, {required Step from}) {
  final last = Step(to, facing);
  final Step(stance: at, facing: was) = from;
  final asleep = MascotPose.asleep.stance;
  final standing = MascotPose.standing.stance;
  final walks = at == MascotPose.walking.stance;
  if (!to.sided) {
    return [
      // It opens its eyes before it sits up.
      if (at == asleep && !to.lies)
        Step(MascotPose.drowsy.stance, facing, hold: Holds.waking)
      // It sits down before it turns to the front.
      else if (at.sided && at != Stance.seated && !to.lies) ...[
        if (walks) Step(standing, was, hold: Holds.stopping),
        Step(Stance.seated, was, hold: Holds.sitting),
      ],
      last,
    ];
  }
  return [
    // Lying down the head is on the left, so it gets up that way in one go.
    if (at.lies)
      Step(
        standing,
        facing,
        hold: facing == MascotFacing.left ? Holds.gettingUp : Holds.turning,
      )
    else if (at.state != to.state) ...[
      Step(Stance.seated, facing, hold: Holds.seated),
      Step(standing, facing, hold: Holds.standing),
    ]
    // On its feet it stops, turns with a few steps and goes on.
    else if (was != facing) ...[
      if (walks) Step(standing, was, hold: Holds.halting),
      Step(standing, facing, hold: Holds.turning),
    ],
    last,
  ];
}
