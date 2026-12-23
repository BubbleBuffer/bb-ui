// Which of the kit's icons move. Their drawings and motion are generated from
// parity/motion, as are those of icon_motion.dart.
import type { Ico } from '../generated/icons.ts';
import {
  baron, bell, bubbles, copyCheck, download, eye, heart, home, lock, mail, paw, pin, refresh, search, send, settings, smile, sparkles, star, trash, wifi,
} from '../generated/motions.ts';
import type { MotionArt } from './motion-art.ts';

/** The icons that are a state of a moving drawing, and what a press plays. */
export const icoMotions: Partial<Record<Ico, { art: MotionArt; state: string; action?: string }>> = {
  copy: { art: copyCheck, state: 'rest' },
  check: { art: copyCheck, state: 'done' },
  bell: { art: bell, state: 'rest', action: 'ring' },
  trash: { art: trash, state: 'rest', action: 'toss' },
  refresh: { art: refresh, state: 'rest', action: 'turn' },
  heart: { art: heart, state: 'rest', action: 'beat' },
  search: { art: search, state: 'rest', action: 'look' },
  home: { art: home, state: 'rest', action: 'peek' },
  star: { art: star, state: 'rest', action: 'pop' },
  settings: { art: settings, state: 'rest', action: 'turn' },
  sendHorizontal: { art: send, state: 'rest', action: 'fly' },
  lock: { art: lock, state: 'rest', action: 'snap' },
  eye: { art: eye, state: 'rest', action: 'blink' },
  download: { art: download, state: 'rest', action: 'drop' },
  sparkles: { art: sparkles, state: 'rest', action: 'twinkle' },
  mapPin: { art: pin, state: 'rest', action: 'hop' },
  mail: { art: mail, state: 'rest', action: 'hop' },
  paw: { art: paw, state: 'rest', action: 'knead' },
  smile: { art: smile, state: 'rest', action: 'tilt' },
  wifi: { art: wifi, state: 'rest', action: 'pulse' },
  bubbles: { art: bubbles, state: 'rest', action: 'tilt' },
  baron: { art: baron, state: 'rest', action: 'slow-blink' },
};
