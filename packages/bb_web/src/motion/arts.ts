// Which of the kit's icons move. Their drawings and motion are generated from
// parity/motion, as are those of icon_motion.dart.
import type { Ico } from '../generated/icons.ts';
import { bell, copyCheck, heart, refresh, trash } from '../generated/motions.ts';
import type { MotionArt } from './motion-art.ts';

/** The icons that are a state of a moving drawing, and what a press plays. */
export const icoMotions: Partial<Record<Ico, { art: MotionArt; state: string; action?: string }>> = {
  copy: { art: copyCheck, state: 'rest' },
  check: { art: copyCheck, state: 'done' },
  bell: { art: bell, state: 'rest', action: 'ring' },
  trash: { art: trash, state: 'rest', action: 'toss' },
  refresh: { art: refresh, state: 'rest', action: 'turn' },
  heart: { art: heart, state: 'rest', action: 'beat' },
};
