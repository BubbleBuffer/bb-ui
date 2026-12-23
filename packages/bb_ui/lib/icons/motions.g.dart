// Generated from parity/motion. Do not edit.
// dart format off

part of 'icon_motion.dart';

const copyCheck = MotionArt(
  spring: SpringDescription(mass: 1, stiffness: 520, damping: 24),
  parts: {
    'front': MotionPart(
      'M18.42 8.22L20.41 9.39L21.58 11.38L21.58 18.42L20.41 20.41L18.42 21.58L11.38 21.58L9.39 20.41L8.22 18.42L8.22 11.38L9.39 9.39L11.38 8.22Z',
      width: 2.4,
    ),
    'back': MotionPart(
      'M4.9 15.7L3.68 15.33L2.31 13.49L2.32 5.65L3.52 3.52L5.65 2.32L13.49 2.31L15.33 3.68L15.7 4.9',
      width: 2.4,
    ),
    'mark': MotionPart(
      'M4.8 12.8L9.5 17.5L19.2 6.9',
      width: 3,
      pivot: Offset(9.5, 17.5),
    ),
  },
  states: {
    'rest': MotionState(
      set: {
        'mark': PartPose(scale: 0.5, drawn: 0),
      },
      delays: {
        'front': Duration(milliseconds: 60),
        'back': Duration(milliseconds: 30),
      },
    ),
    'done': MotionState(
      set: {
        'front': PartPose(x: -3, y: -3, scale: 0.4, opacity: 0),
        'back': PartPose(x: 3, y: 3, scale: 0.4, opacity: 0),
      },
      delays: {
        'mark': Duration(milliseconds: 70),
      },
    ),
  },
);

const bell = MotionArt(
  spring: SpringDescription(mass: 1, stiffness: 520, damping: 24),
  parts: {
    'clapper': MotionPart(
      'M9.5 20.72L10.32 19.9L13.68 19.9L14.5 20.72L14.5 21.88L13.68 22.7L10.32 22.7L9.5 21.88Z',
      role: PartRole.accent,
      pivot: Offset(12, 2.6),
    ),
    'body': MotionPart(
      'M5.89 6.81L5.5 7.91L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.41L16.79 4.38L13.76 2.63L10.26 2.63L8.32 3.74',
      small: 'M5.78 7.14L5.5 9.2L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.4L16.79 4.37L13.77 2.63L10.28 2.63L8.63 3.58',
      width: 2.4,
      pivot: Offset(12, 2.6),
    ),
  },
  states: {
    'rest': MotionState(),
  },
  actions: {
    'ring': MotionAction(Duration(milliseconds: 900), {
      'body': [
        (0, PartPose()),
        (0.2, PartPose(rotate: 15)),
        (0.4, PartPose(rotate: -12)),
        (0.6, PartPose(rotate: 8)),
        (0.8, PartPose(rotate: -4)),
        (1, PartPose()),
      ],
      'clapper': [
        (0, PartPose()),
        (0.05, PartPose()),
        (0.25, PartPose(rotate: 19)),
        (0.45, PartPose(rotate: -16)),
        (0.65, PartPose(rotate: 11)),
        (0.84, PartPose(rotate: -6)),
        (1, PartPose()),
      ],
    }),
  },
);
