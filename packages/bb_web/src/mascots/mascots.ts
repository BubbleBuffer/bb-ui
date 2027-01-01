// The house cats, Bubbles and Baron, for any page. The twin of the Flutter
// package bb_mascots: the same names, the same ways from pose to pose.
import { createMotionArt, type MotionArt, type MotionArtHandle } from '../motion/motion-art.ts';

/** How a mascot is while it is shown: a state of the artwork with the loop that belongs to it. */
export interface Stance {
  state: string;
  /** Null when it is still. */
  loop: string | null;
  /** It is seen from the side: the state and the loop have a twin that faces right. */
  sided?: boolean;
  lies?: boolean;
  /** Its eyes are shut, out of sight or busy, so they follow nothing. */
  blind?: boolean;
}

/** The poses a page can ask for. A new one is a line here and its state in the files. */
export const poses = {
  sitting: { state: 'rest', loop: 'idle' },
  drowsy: { state: 'drowsy', loop: 'calm', lies: true },
  asleep: { state: 'asleep', loop: 'asleep', lies: true, blind: true },
  /** Only the eyes and ears are above the edge. */
  peeking: { state: 'peek', loop: 'idle' },
  /** Still, so that its ears stay below the edge. */
  hidden: { state: 'hidden', loop: null, blind: true },
  /** Busy, for as long as something takes. */
  thinking: { state: 'thinking', loop: 'thinking', blind: true },
  confused: { state: 'confused', loop: 'confused', blind: true },
  waving: { state: 'waving', loop: 'waving' },
  standing: { state: 'stand', loop: 'side-idle', sided: true },
  /** Walks on the spot; `walkTo` gets it somewhere. */
  walking: { state: 'stand', loop: 'walk', sided: true },
} satisfies Record<string, Stance>;
export const petted: Stance = { state: 'petted', loop: 'calm', blind: true };
/** Sitting, seen from the side: between sitting and standing. */
export const seated: Stance = { state: 'seat', loop: 'side-idle', sided: true };

export type MascotPose = keyof typeof poses;
export type MascotFacing = 'left' | 'right';

/** A file as the artwork it is. Its own type would be longer than the file. */
const artwork = async (file: Promise<{ default: unknown }>) => (await file).default as MotionArt;

/** The names, the files, and how far the eyes can look in view box units. */
export const cats = {
  bubbles: { label: 'Bubbles', art: () => artwork(import('./art/bubbles.json', { with: { type: 'json' } })), eyes: { x: 2.4, up: 2.4, down: 2.4 } },
  baron: { label: 'Baron', art: () => artwork(import('./art/baron.json', { with: { type: 'json' } })), eyes: { x: 3.9, up: 2, down: 1.4 } },
};
export type Mascot = keyof typeof cats;

const eyes = ['look-left', 'look-left-glint', 'look-right', 'look-right-glint'];

export interface Step {
  stance: Stance;
  right: boolean;
  /** How long it stays, in seconds, after it has got there. */
  hold: number;
  action?: string;
}

/** The steps to a pose, that one included. What is between two states of the artwork is in its file. */
export function way(from: Stance, was: boolean, to: Stance, right: boolean): Step[] {
  const { asleep, drowsy, standing, walking } = poses;
  const last = { stance: to, right, hold: 0 };
  const step = (stance: Stance, right: boolean, hold: number) => ({ stance, right, hold });
  if (!to.sided) {
    if (to.lies) return [last];
    // It opens its eyes before it sits up, and sits down before it turns to the front.
    if (from === asleep) return [step(drowsy, right, 0.8), last];
    if (!from.sided || from === seated) return [last];
    return [...(from === walking ? [step(standing, was, 0.22)] : []), step(seated, was, 0.52), last];
  }
  // Lying down the head is on the left, so it gets up that way in one go.
  if (from.lies) return [step(standing, right, right ? 0.23 : 0.45), last];
  if (from.state !== to.state) return [step(seated, right, 0.2), step(standing, right, 0.22), last];
  if (was === right) return [last];
  // On its feet it stops, turns with a few steps and goes on.
  return [...(from === walking ? [step(standing, was, 0.17)] : []), step(standing, right, 0.23), last];
}

export interface MascotOptions {
  /** Which one; without it, Bubbles in light surroundings and Baron in dark ones. */
  mascot?: Mascot;
  /** `sitting` when left out. */
  pose?: MascotPose;
  /** Which way it stands; `left` when left out. */
  facing?: MascotFacing;
  /** It answers a tap, is petted while it is held, and its tail and ears wobble. On unless false. */
  interactive?: boolean;
  /** Its eyes follow the pointer, where there is one that hovers. */
  follow?: boolean;
  /** What a screen reader calls it; true for the name of the one shown. Without one it is decoration. */
  label?: string | true;
  /** How fast it walks, in pixels for each unit of the artwork's 200. Measured when left out. */
  scale?: number;
  /** As the system says when left out. */
  reduced?: boolean;
}

export interface MascotHandle {
  /** Setting it moves the mascot there. While it is petted it goes there afterwards. */
  pose: MascotPose;
  facing: MascotFacing;
  /** Null fits the surroundings; set it again when their colours change. */
  mascot: Mascot | null;
  /** Its big trick. It sits up for it first, and goes back to its pose after. */
  trick(): void;
  /** A short moment of joy, the same way as the trick. */
  happy(): void;
  /**
   * Walks along the edge until it is `x` pixels right of where the page put it,
   * then goes back to its pose. True when it got there, false when something
   * else came in between.
   */
  walkTo(x: number): Promise<boolean>;
  /** Settles when the artwork is there. */
  readonly ready: Promise<void>;
  destroy(): void;
}

/** Units a second on foot. */
const speed = 73.1;
/** How long the walk takes to come and go, and how much of a second at full speed it still covers then. */
const ramp = 0.25;
const slowing = 0.13;
/** A page that stalls shows the motion late instead of skipping it. */
const longestFrame = 0.064;
/** After this long, in milliseconds, a touch is a hand that stays. */
const petAfter = 350;
/** How far a finger or a mouse moves before it strokes, less than a page takes to scroll. */
const touchSlop = 4;
const mouseSlop = 2;
/** How far beside the cat a finger still touches it, in pixels. */
const fingerReach = 14;
/** How long it goes on enjoying it after the hand is gone. */
const afterglow = 0.9;
/** Between two nudges while the tail or an ear is held, in milliseconds. */
const tickles = 620;
/** The eyes look all the way at a pointer this far off, in pixels, and are this far down. */
const farOff = 160;
const eyeLevel = 0.42;

/** Whether what is around `host` is dark: the theme's word, or the system's where a page follows that. */
function isDark(host: Element): boolean {
  const page = host.ownerDocument.defaultView!;
  const schemes = page.getComputedStyle(host).colorScheme;
  return schemes.includes('dark') && (!schemes.includes('light') || page.matchMedia('(prefers-color-scheme: dark)').matches);
}

/** Puts a mascot into `host`, which gives it its size: a square. From the side it reaches a third further. */
export function createMascot(host: HTMLElement, options: MascotOptions = {}): MascotHandle {
  const page = host.ownerDocument.defaultView!;
  const setting = page.matchMedia('(prefers-reduced-motion: reduce)');
  const reduced = () => options.reduced ?? setting.matches;
  const box = host.ownerDocument.createElement('div');
  Object.assign(box.style, { width: '100%', height: '100%' });
  if (options.label !== undefined) box.setAttribute('role', 'img');
  if (typeof options.label === 'string') box.setAttribute('aria-label', options.label);
  host.append(box);

  let pose = options.pose ?? 'sitting';
  let right = options.facing === 'right';
  let wish = options.mascot ?? null;
  let cat: Mascot | undefined;
  let art: MotionArtHandle | undefined;
  let gone = false;

  // What it does now, and what comes after.
  let stance: Stance = poses[pose];
  let faces = right;
  let steps: Step[] = [];
  let left = 0;
  let frame = 0;
  let last: number | null = null;

  const named = (name: string) => name + (stance.sided && faces ? '-right' : '');
  const show = (step: Step) => {
    ({ stance, right: faces, hold: left } = step);
    art?.to(named(stance.state));
    art?.loop(stance.loop && named(stance.loop));
    if (step.action) art?.play(step.action);
    look();
  };
  /** Starts on new steps; what was on its way is dropped. */
  const go = (next: Step[]) => {
    steps = reduced() ? next.slice(-1) : next;
    show(steps.shift()!);
    if (!frame) frame = page.requestAnimationFrame(tick);
  };
  const toPose = (from = stance) => way(from, faces, poses[pose], right);
  const act = (action: string) => {
    if (reduced()) return;
    stay();
    const there = way(stance, faces, poses.sitting, faces);
    there.at(-1)!.action = action;
    go([...there, ...toPose(poses.sitting)]);
  };

  // ---- Walking somewhere.
  let x = 0;
  let pace = 0;
  let trip: { to: number; done: (arrived: boolean) => void } | null = null;
  const place = (to: number) => {
    x = to;
    box.style.transform = `translateX(${x}px)`;
  };
  const stay = (arrived = false) => {
    const was = trip;
    trip = null;
    was?.done(arrived);
  };
  const travel = (seconds: number) => {
    const velocity = speed * (options.scale ?? box.clientWidth / 200);
    const side = faces ? 1 : -1;
    if (trip && stance === poses.walking && (trip.to - x) * side <= velocity * slowing) {
      stay(true);
      go(toPose());
    }
    // Steps get longer and shorter in the time the walk takes to come and go, so the paws do not slide.
    const by = seconds / ramp;
    pace += Math.max(-by, Math.min(by, (trip && stance === poses.walking ? side : 0) - pace));
    const size = Math.abs(pace);
    if (pace) place(x + Math.sign(pace) * size * size * (3 - 2 * size) * velocity * seconds);
  };

  const tick = (at: number) => {
    const seconds = last === null ? 0 : Math.min((at - last) / 1000, longestFrame);
    last = at;
    if (steps.length && !art?.passing() && !art?.playing() && (left -= seconds) <= 0) show(steps.shift()!);
    travel(seconds);
    if (steps.length || trip || pace) frame = page.requestAnimationFrame(tick);
    else [frame, last] = [0, null];
  };

  // ---- Eyes.
  let pointer: PointerEvent | undefined;
  const look = () => {
    if (!pointer || !cat) return;
    const { left, top, width, height } = box.getBoundingClientRect();
    const [dx, dy] = [pointer.clientX - left - width / 2, pointer.clientY - top - height * eyeLevel];
    const far = Math.hypot(dx, dy);
    const share = stance.blind || !far ? 0 : Math.min(1, far / farOff) / far;
    const range = cats[cat].eyes;
    art?.shift(eyes, dx * share * range.x, dy * share * (dy < 0 ? range.up : range.down));
  };
  const moved = (event: PointerEvent) => {
    if (event.pointerType === 'touch') return;
    pointer = event;
    look();
  };
  if (options.follow) page.addEventListener('pointermove', moved);

  // ---- Hands. A hand that came down on the cat taps it, or pets it when it stays
  // or strokes. `down` is where it came down on the cat.
  let down: { id: number; x: number; y: number } | undefined;
  let hand: number | undefined;
  let nudges: number | undefined;
  let petting = false;
  const pet = () => {
    hand = undefined;
    if (petting) return;
    petting = true;
    stay();
    go(way(stance, faces, petted, faces));
  };
  const letGo = (event?: PointerEvent) => {
    if (event && event.pointerId !== down?.id) return;
    down = undefined;
    page.clearInterval(nudges);
    page.clearTimeout(hand);
    if (hand !== undefined && event?.type === 'pointerup') act('tap');
    hand = undefined;
    if (!petting) return;
    petting = false;
    if (!gone) go([{ stance: petted, right: faces, hold: afterglow }, ...toPose(petted)]);
  };
  // A finger may come down a little beside the cat.
  const touched = (of: MotionArtHandle, { clientX, clientY, pointerType }: PointerEvent) => {
    const at = of.touchAt({ clientX, clientY });
    for (let i = 0; i < 16 && at.part === undefined && pointerType === 'touch'; i++) {
      const far = i < 8 ? fingerReach / 2 : fingerReach;
      const near = of.touchAt({
        clientX: clientX + far * Math.cos((i * Math.PI) / 4),
        clientY: clientY + far * Math.sin((i * Math.PI) / 4),
      });
      if (near.part !== undefined) return near;
    }
    return at;
  };
  const pressed = (event: PointerEvent) => {
    if (!event.isPrimary || event.button || !art) return;
    // One whose end never came.
    letGo();
    const { part, chain, x, y } = touched(art, event);
    if (part !== undefined) down = { id: event.pointerId, x: event.clientX, y: event.clientY };
    if (chain) {
      art.poke(chain, x, y);
      nudges = page.setInterval(() => art?.poke(chain, x, y, 0.45), tickles);
    } else if (part !== undefined) {
      hand = page.setTimeout(pet, petAfter);
    }
  };
  // A stroke is a hand from its first pixels, and no tap.
  const stroked = (event: PointerEvent) => {
    if (!down || event.pointerId !== down.id) return;
    // It was let go where the page did not hear of it.
    if (!event.buttons) return letGo();
    const slop = event.pointerType === 'mouse' ? mouseSlop : touchSlop;
    if (Math.hypot(event.clientX - down.x, event.clientY - down.y) <= slop) return;
    page.clearInterval(nudges);
    page.clearTimeout(hand);
    pet();
  };
  if (options.interactive !== false) {
    // A long touch is a hand, not a selection.
    box.style.setProperty('user-select', 'none');
    box.style.setProperty('-webkit-user-select', 'none');
    box.style.setProperty('-webkit-touch-callout', 'none');
    box.addEventListener('pointerdown', pressed);
    // The page's CSS cannot tell the cat from the rest of its box.
    box.addEventListener(
      'touchmove',
      (event) => {
        if (down && event.cancelable) event.preventDefault();
      },
      { passive: false },
    );
    page.addEventListener('pointermove', stroked);
    page.addEventListener('pointerup', letGo);
    page.addEventListener('pointercancel', letGo);
  }

  // ---- Which one.
  const choose = async () => {
    const chosen = wish ?? (isDark(host) ? 'baron' : 'bubbles');
    if (chosen === cat) return;
    cat = chosen;
    if (options.label === true) box.setAttribute('aria-label', cats[chosen].label);
    const file = await cats[chosen].art();
    if (gone || cat !== chosen) return;
    art?.destroy();
    art = createMotionArt(box, file, { state: named(stance.state), reduced: options.reduced });
    (box.firstElementChild as SVGElement).style.overflow = 'visible';
    art.loop(stance.loop && named(stance.loop));
    look();
  };
  const ready = choose();

  return {
    get pose() {
      return pose;
    },
    set pose(value) {
      if (value === pose) return;
      pose = value;
      stay();
      if (!petting) go(toPose());
    },
    get facing() {
      return right ? 'right' : 'left';
    },
    set facing(value) {
      if (value === this.facing) return;
      right = value === 'right';
      const to: Stance = poses[pose];
      if (!petting && !trip && to.sided) go(toPose());
    },
    get mascot() {
      return wish;
    },
    set mascot(value) {
      wish = value;
      void choose();
    },
    trick: () => act('trick'),
    happy: () => act('happy'),
    walkTo(to) {
      stay();
      if (reduced() || Math.abs(to - x) < 1) {
        place(to);
        return Promise.resolve(true);
      }
      right = to > x;
      return new Promise((done) => {
        trip = { to, done };
        go(way(stance, faces, poses.walking, right));
      });
    },
    ready,
    destroy() {
      gone = true;
      stay();
      letGo();
      page.cancelAnimationFrame(frame);
      page.removeEventListener('pointermove', moved);
      page.removeEventListener('pointermove', stroked);
      page.removeEventListener('pointerup', letGo);
      page.removeEventListener('pointercancel', letGo);
      art?.destroy();
      box.remove();
    },
  };
}
