// The kit's moving icons. The same drawings and motion as icon_motion.dart.
import type { Ico } from '../generated/icons.ts';
import type { MotionArt } from './motion-art.ts';

const stroke = { cap: 'round', join: 'miter', miterLimit: 1.25 } as const;
const spring = { stiffness: 520, damping: 24, mass: 1 };

/** The two sheets shrink away and the check is written in their place. */
export const copyCheck: MotionArt = {
  version: 1,
  name: 'copy-check',
  viewBox: [0, 0, 24, 24],
  stroke,
  enter: { spring },
  parts: [
    {
      id: 'front', stroke: 'ink', strokeWidth: 2.4,
      d: 'M18.42 8.22L20.41 9.39L21.58 11.38L21.58 18.42L20.41 20.41L18.42 21.58L11.38 21.58L9.39 20.41L8.22 18.42L8.22 11.38L9.39 9.39L11.38 8.22Z',
    },
    { id: 'back', stroke: 'ink', strokeWidth: 2.4, d: 'M4.9 15.7L3.68 15.33L2.31 13.49L2.32 5.65L3.52 3.52L5.65 2.32L13.49 2.31L15.33 3.68L15.7 4.9' },
    { id: 'mark', stroke: 'ink', strokeWidth: 3, pivot: [9.5, 17.5], d: 'M4.8 12.8L9.5 17.5L19.2 6.9' },
  ],
  initial: 'rest',
  states: {
    rest: { set: { mark: { drawn: 0, scale: 0.5 } }, enter: { parts: { front: { delay: 0.06 }, back: { delay: 0.03 } } } },
    done: {
      set: { front: { opacity: 0, scale: 0.4, x: -3, y: -3 }, back: { opacity: 0, scale: 0.4, x: 3, y: 3 } },
      enter: { parts: { mark: { delay: 0.07 } } },
    },
  },
};

/** The bell swings from its top, and the clapper lags behind. */
export const bell: MotionArt = {
  version: 1,
  name: 'bell',
  viewBox: [0, 0, 24, 24],
  stroke,
  enter: { spring },
  parts: [
    { id: 'clapper', fill: 'accent', pivot: [12, 2.6], d: 'M9.5 20.72L10.32 19.9L13.68 19.9L14.5 20.72L14.5 21.88L13.68 22.7L10.32 22.7L9.5 21.88Z' },
    {
      id: 'body', stroke: 'ink', strokeWidth: 2.4, pivot: [12, 2.6],
      d: 'M5.89 6.81L5.5 7.91L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.41L16.79 4.38L13.76 2.63L10.26 2.63L8.32 3.74',
    },
  ],
  initial: 'rest',
  states: { rest: {} },
  actions: {
    ring: {
      duration: 0.9,
      parts: {
        body: [{ t: 0 }, { t: 0.2, rotate: 15 }, { t: 0.4, rotate: -12 }, { t: 0.6, rotate: 8 }, { t: 0.8, rotate: -4 }, { t: 1 }],
        clapper: [{ t: 0 }, { t: 0.05 }, { t: 0.25, rotate: 19 }, { t: 0.45, rotate: -16 }, { t: 0.65, rotate: 11 }, { t: 0.84, rotate: -6 }, { t: 1 }],
      },
    },
  },
  sizes: {
    small: {
      parts: {
        body: { d: 'M5.78 7.14L5.5 9.2L5.49 12.16L3.09 14.92L3.09 16.62L4.29 17.82L19.71 17.82L20.91 16.62L20.91 14.92L18.51 12.16L18.54 7.4L16.79 4.37L13.77 2.63L10.28 2.63L8.63 3.58' },
      },
    },
  },
};

/** The icons that are a state of a moving drawing, and what a press plays. */
export const icoMotions: Partial<Record<Ico, { art: MotionArt; state: string; action?: string }>> = {
  copy: { art: copyCheck, state: 'rest' },
  check: { art: copyCheck, state: 'done' },
  bell: { art: bell, state: 'rest', action: 'ring' },
};
