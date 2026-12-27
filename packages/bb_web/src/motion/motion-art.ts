// The web kit's motion engine: draws an artwork made of named parts and moves
// it between its states. The twin of lib/motion in the Flutter kit.
//
// This file has no imports and only erasable types, so a page can carry a copy
// of it on its own. Keep it that way.

/** A colour role, or a fixed `#hex` colour. */
export type ArtColor = 'ink' | 'accent' | `#${string}`;
export interface ArtSpring {
  stiffness: number;
  damping: number;
  mass: number;
}
/**
 * Where a part is, as changes from its drawing: scaled, then turned around its
 * pivot, then moved. Moves are in view box units, turns in degrees clockwise.
 */
export interface ArtPose {
  x?: number;
  y?: number;
  rotate?: number;
  scale?: number | readonly [x: number, y: number];
  opacity?: number;
  /** How much of the line is there, from its start. At 0 there is nothing. */
  drawn?: number;
}
export interface ArtPart {
  id: string;
  d: string;
  stroke?: ArtColor;
  strokeWidth?: number;
  fill?: ArtColor;
  /** What the part turns and scales around; the middle of the view box when left out. */
  pivot?: readonly [x: number, y: number];
}
export interface ArtState {
  /** A part that is not named is where it was drawn. */
  set?: Readonly<Record<string, ArtPose>>;
  /** How the state is entered from any other one. */
  enter?: { spring?: ArtSpring; parts?: Readonly<Record<string, { delay?: number }>> };
}
export type ArtEasing = 'linear' | 'ease-in' | 'ease-out' | 'ease-in-out';
/** A pose at `t`, from 0 to 1. `easing` leads to the next key; ease-in-out when left out. */
export interface ArtKey extends ArtPose {
  t: number;
  easing?: ArtEasing;
}
/** Something that plays on top of the state and ends where it began. */
export interface ArtAction {
  /** In seconds. */
  duration: number;
  parts: Readonly<Record<string, readonly ArtKey[]>>;
}
/** The angle a loop gives the first joint of a chain at `t`, in degrees; 0 when left out. */
export interface ArtBend {
  t: number;
  bend?: number;
  easing?: ArtEasing;
}
export interface ArtLoop extends ArtAction {
  /** What the loop does to chains, by their ids. */
  chains?: Readonly<Record<string, readonly ArtBend[]>>;
}
/**
 * A curve that parts hang on, such as a ribbon. Its joints are springs, each
 * following the one before, so what happens at the root runs on to the tip.
 */
export interface ArtChain {
  id: string;
  /** Their `d` has only absolute M, L, C, Q and Z, every command written out. */
  parts: readonly string[];
  joints: number;
  /** The curve at rest, from the root to the tip, in 30 straight pieces. */
  line: readonly (readonly [x: number, y: number])[];
  stiffness: number;
  /** The damping ratio of the joints. */
  ratio: number;
  /** The speed a poke gives, in degrees per second. */
  kick: number;
  /** About how far the tip may bend, in degrees. */
  limit: number;
}
export interface MotionArt {
  version: 1;
  name: string;
  viewBox: readonly [x: number, y: number, width: number, height: number];
  stroke?: { cap?: 'butt' | 'round' | 'square'; join?: 'miter' | 'round' | 'bevel'; miterLimit?: number };
  enter: { spring: ArtSpring };
  /** In paint order. */
  parts: readonly ArtPart[];
  /** A part is on one of them at most. */
  chains?: readonly ArtChain[];
  initial: string;
  states: Readonly<Record<string, ArtState>>;
  actions?: Readonly<Record<string, ArtAction>>;
  loops?: Readonly<Record<string, ArtLoop>>;
  /** Other outlines for small drawings; names and motion are shared. */
  sizes?: { small?: { parts?: Readonly<Record<string, { d: string; strokeWidth?: number }>>; without?: readonly string[] } };
}

/** x, y, rotate, scaleX, scaleY, opacity, drawn. */
export type ArtValues = [number, number, number, number, number, number, number];

/** Opacity and drawn are shares: they must not bounce, or something faded out flickers back. */
const firstShare = 5;
/** How much stiffer a fade is than the move it goes with. */
const quick = 3;
/** Closer and slower than this, a value is there. */
const near = 0.001;
/** In seconds. A longer gap between two frames counts as this. */
const longestFrame = 0.05;

function valuesOf(pose: ArtPose | undefined): ArtValues {
  const scale = pose?.scale ?? 1;
  const [sx, sy] = typeof scale === 'number' ? [scale, scale] : scale;
  return [pose?.x ?? 0, pose?.y ?? 0, pose?.rotate ?? 0, sx, sy, pose?.opacity ?? 1, pose?.drawn ?? 1];
}

/** Place and speed of a spring, `time` after it left `from` at `speed`. */
function springAt({ stiffness, damping, mass }: ArtSpring, from: number, speed: number, target: number, time: number): [value: number, speed: number] {
  const d = from - target;
  const b = damping / (2 * mass);
  const w2 = stiffness / mass;
  const disc = b * b - w2;
  if (Math.abs(disc) < 1e-9 * w2) {
    const e = Math.exp(-b * time);
    const c = speed + b * d;
    return [target + (d + c * time) * e, (c - b * (d + c * time)) * e];
  }
  if (disc > 0) {
    const r1 = -b - Math.sqrt(disc);
    const r2 = -b + Math.sqrt(disc);
    const c2 = (speed - r1 * d) / (r2 - r1);
    const e1 = (d - c2) * Math.exp(r1 * time);
    const e2 = c2 * Math.exp(r2 * time);
    return [target + e1 + e2, r1 * e1 + r2 * e2];
  }
  const w = Math.sqrt(-disc);
  const e = Math.exp(-b * time);
  const c = (speed + b * d) / w;
  const x = e * (d * Math.cos(w * time) + c * Math.sin(w * time));
  return [target + x, e * w * (c * Math.cos(w * time) - d * Math.sin(w * time)) - b * x];
}

interface Run {
  since: number;
  from: number;
  speed: number;
  target: number;
  spring: ArtSpring;
}
interface Track {
  value: number;
  speed: number;
  run?: Run | undefined;
  /** What comes after a delay; until then the value keeps going where it was. */
  next?: { at: number; target: number; spring: ArtSpring } | undefined;
}

function advance(track: Track, now: number): void {
  const run = track.run;
  if (!run) return;
  [track.value, track.speed] = springAt(run.spring, run.from, run.speed, run.target, Math.max(0, now - run.since));
  if (Math.abs(track.value - run.target) < near && Math.abs(track.speed) < near) {
    track.value = run.target;
    track.speed = 0;
    track.run = undefined;
  }
}

function step(track: Track, now: number): void {
  const next = track.next;
  if (!next || next.at > now) return advance(track, now);
  advance(track, next.at);
  track.next = undefined;
  track.run = { since: next.at, from: track.value, speed: track.speed, target: next.target, spring: next.spring };
  advance(track, now);
}

const curves: Record<ArtEasing, readonly [number, number, number, number]> = {
  linear: [0, 0, 1, 1],
  'ease-in': [0.42, 0, 1, 1],
  'ease-out': [0, 0, 0.58, 1],
  'ease-in-out': [0.42, 0, 0.58, 1],
};

/** A cubic bezier from 0,0 to 1,1, as CSS and Flutter have it. */
function ease(name: ArtEasing, x: number): number {
  if (name === 'linear' || x <= 0 || x >= 1) return x;
  const [x1, y1, x2, y2] = curves[name];
  const at = (a: number, b: number, t: number) => 3 * a * (1 - t) * (1 - t) * t + 3 * b * (1 - t) * t * t + t * t * t;
  let low = 0;
  let high = 1;
  for (let i = 0; i < 24; i++) {
    const mid = (low + high) / 2;
    if (at(x1, x2, mid) < x) low = mid;
    else high = mid;
  }
  return at(y1, y2, (low + high) / 2);
}

/** The keys around `t`, and how far it is from the first of them to the second. */
function around<K extends { t: number; easing?: ArtEasing }>(keys: readonly K[], t: number): [from: K, to: K, share: number] {
  const i = keys.findIndex((k) => k.t > t);
  const after = keys[i];
  const before = keys[i - 1];
  if (!after || !before) {
    const only = after ?? keys[keys.length - 1]!;
    return [only, only, 0];
  }
  return [before, after, ease(before.easing ?? 'ease-in-out', (t - before.t) / (after.t - before.t))];
}

function keysAt(keys: readonly ArtKey[], t: number): ArtValues {
  const [before, after, share] = around(keys, t);
  const from = valuesOf(before);
  return valuesOf(after).map((v, c) => from[c]! + (v - from[c]!) * share) as ArtValues;
}

/** A chain moves in steps of this many seconds. */
const chainStep = 1 / 480;
/** Closer to rest and slower than this, in degrees and degrees per second, a chain is at rest. */
const chainNear = 0.01;

/** A chain in motion. */
interface Swing {
  /** Moves on to `now`; `drive` is the angle the first joint follows at a time. */
  advance(now: number, drive?: (time: number) => number): void;
  poke(x: number, y: number, force: number): void;
  /** Straight and still, at once. */
  rest(): void;
  readonly angles: readonly number[];
  resting(): boolean;
  /** Finds where the points of `d` are on the chain, and gives what bends them. */
  bind(d: string): () => string;
}

function createSwing({ line, joints, stiffness, ratio, kick, limit }: ArtChain): Swing {
  const pieces = line.slice(1).map(([x, y], i) => [x - line[i]![0], y - line[i]![1]] as const);
  const angles = Array.from({ length: joints }, () => 0);
  const speeds = [...angles];
  let resting = true;
  // Up to where the steps have come.
  let time = 0;
  // Where the pieces start and the sine and cosine of their turns, until the next step.
  let bent: { x: number; y: number; cos: number; sin: number }[] | null = null;

  /** The nearest place on the line: its piece, its share of the line, and the side of it. */
  const near = (x: number, y: number) => {
    let best = Infinity;
    let place = { piece: 0, along: 0, side: 0 };
    pieces.forEach(([dx, dy], piece) => {
      const length = dx * dx + dy * dy;
      if (length === 0) return;
      const qx = x - line[piece]![0];
      const qy = y - line[piece]![1];
      let t = Math.max(0, (qx * dx + qy * dy) / length);
      if (piece < pieces.length - 1) t = Math.min(1, t);
      const distance = Math.hypot(qx - t * dx, qy - t * dy);
      if (distance >= best) return;
      best = distance;
      place = { piece, along: (piece + t) / pieces.length, side: Math.sign(dx * qy - dy * qx) };
    });
    return place;
  };
  /** The sine and cosine of the bend at a share of the line. */
  const turn = (along: number) => {
    const x = along * joints - 0.5;
    const i = Math.min(joints - 1, Math.max(0, Math.floor(x)));
    const from = angles[i]!;
    const degrees = x <= 0 ? from * along * joints * 2 : from + ((angles[i + 1] ?? from) - from) * (x - i);
    const g = (degrees * Math.PI) / 180;
    return { cos: Math.cos(g), sin: Math.sin(g) };
  };
  const bend = () => {
    let [x, y] = line[0]!;
    return pieces.map(([dx, dy], i) => {
      const { cos, sin } = turn((i + 0.5) / pieces.length);
      const start = { x, y, cos, sin };
      x += cos * dx - sin * dy;
      y += sin * dx + cos * dy;
      return start;
    });
  };
  const rest = () => {
    angles.fill(0);
    speeds.fill(0);
    resting = true;
    bent = null;
  };
  return {
    rest,
    angles,
    resting: () => resting,
    advance(now, drive) {
      if (resting && !drive) {
        time = now;
        return;
      }
      resting = false;
      const damping = 2 * ratio * Math.sqrt(stiffness);
      // A whole step may come out a rounding error short.
      for (; time + chainStep <= now + 1e-9; time += chainStep) {
        const goal = drive?.(time) ?? 0;
        // All speeds from the angles before the step, then all angles.
        for (let i = 0; i < joints; i++) speeds[i]! += (stiffness * ((i ? angles[i - 1]! : goal) - angles[i]!) - damping * speeds[i]!) * chainStep;
        for (let i = 0; i < joints; i++) {
          const most = (limit * (i + 1)) / joints + 8;
          angles[i] = Math.max(-most, Math.min(most, angles[i]! + speeds[i]! * chainStep));
        }
        bent = null;
      }
      if (!drive && [...angles, ...speeds].every((v) => Math.abs(v) < chainNear)) rest();
    },
    poke(x, y, force) {
      const { along, side } = near(x, y);
      // Away from the finger, all of it from there to the tip.
      for (let i = 0; i < joints; i++) speeds[i]! -= (side || 1) * kick * force * (i + 1 >= along * joints ? 1 : 0.25);
      resting = false;
    },
    bind(d) {
      const bits = d.match(/[a-z]|[-+]?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/gi) ?? [];
      const points: { at: number; piece: number; along: number; s: number; x: number; y: number }[] = [];
      for (let at = 0; at < bits.length; at++) {
        if (/[a-z]/i.test(bits[at]![0]!)) continue;
        const [px, py] = [Number(bits[at]), Number(bits[at + 1])];
        const { piece, along } = near(px, py);
        const [dx, dy] = pieces[piece]!;
        const qx = px - line[piece]![0];
        const qy = py - line[piece]![1];
        // How far along the piece, and what is left to the side of it.
        const s = (qx * dx + qy * dy) / (dx * dx + dy * dy);
        points.push({ at: at++, piece, along, s, x: qx - s * dx, y: qy - s * dy });
      }
      return () => {
        if (resting) return d;
        bent ??= bend();
        for (const { at, piece, along, s, x, y } of points) {
          const start = bent[piece]!;
          const [dx, dy] = pieces[piece]!;
          const { cos, sin } = turn(along);
          bits[at] = (start.x + s * (start.cos * dx - start.sin * dy) + cos * x - sin * y).toFixed(4);
          bits[at + 1] = (start.y + s * (start.sin * dx + start.cos * dy) + sin * x + cos * y).toFixed(4);
        }
        return bits.join(' ');
      };
    },
  };
}

/** An artwork's motion without a page: times in seconds in, values out. */
export interface Motion {
  /** Moves to a state from wherever the parts are, at the speed they have. */
  to(state: string, now: number): void;
  /** Puts the parts in a state at once. */
  jump(state: string): void;
  /** Plays an action on top of the state, from its start. */
  play(action: string, now: number): void;
  /** Repeats a loop until it is given another one, or null. */
  loop(name: string | null, now: number): void;
  /**
   * Pushes a chain away from a point beside it, in view box units; `force` is 1
   * for a normal poke. The point counts on the drawing at rest: where the chain
   * and its parts are just now makes no difference.
   */
  poke(chain: string, x: number, y: number, force: number, now: number): void;
  /** The angles of a chain's joints in degrees, from the root to the tip, as of the last call with a time. */
  angles(chain: string): readonly number[];
  /** Takes an outline of a part once, and gives what returns it as it is bent by now. */
  outline(part: string, d: string): () => string;
  /** The values of every part, in paint order, and whether there is more to come. */
  at(now: number): { values: ArtValues[]; moving: boolean };
}

function find<T>(art: MotionArt, kind: string, all: Readonly<Record<string, T>> | undefined, name: string): T {
  const found = all?.[name];
  if (!found) throw new Error(`${art.name} has no ${kind} "${name}"`);
  return found;
}

export function createMotion(art: MotionArt, state: string = art.initial): Motion {
  if (art.version !== 1) throw new Error(`${art.name}: motion version ${String(art.version)} is not known`);
  const targets = (name: string) => {
    const { set } = find(art, 'state', art.states, name);
    return art.parts.map((p) => valuesOf(set?.[p.id]));
  };
  const tracks = targets(state).map((values) => values.map((value): Track => ({ value, speed: 0 })));
  let action: { keys: ArtAction; since: number } | null = null;
  let loop: { keys: ArtLoop; since: number } | null = null;
  const loopAt = (now: number) => (Math.max(0, now - loop!.since) / loop!.keys.duration) % 1;
  const swings = Object.fromEntries((art.chains ?? []).map((chain) => [chain.id, createSwing(chain)]));
  const swingAll = (now: number) => {
    for (const [id, swing] of Object.entries(swings)) {
      const keys = loop?.keys.chains?.[id];
      swing.advance(
        now,
        keys &&
          ((time) => {
            const [{ bend = 0 }, to, share] = around(keys, loopAt(time));
            return bend + ((to.bend ?? 0) - bend) * share;
          }),
      );
    }
  };

  const add = (values: ArtValues, keys: readonly ArtKey[] | undefined, t: number) => {
    if (keys) keysAt(keys, t).forEach((v, c) => (values[c] = c < 3 ? values[c]! + v : values[c]! * v));
  };
  return {
    to(name, now) {
      const enter = find(art, 'state', art.states, name).enter;
      const spring = enter?.spring ?? art.enter.spring;
      const stiffness = spring.stiffness * quick;
      const calm = { mass: spring.mass, stiffness, damping: 2 * Math.sqrt(stiffness * spring.mass) };
      targets(name).forEach((values, p) => {
        const at = now + (enter?.parts?.[art.parts[p]!.id]?.delay ?? 0);
        values.forEach((target, c) => {
          const track = tracks[p]![c]!;
          step(track, now);
          track.next = { at, target, spring: c >= firstShare ? calm : spring };
        });
      });
    },
    jump(name) {
      targets(name).forEach((values, p) => values.forEach((value, c) => (tracks[p]![c] = { value, speed: 0 })));
      for (const swing of Object.values(swings)) swing.rest();
      action = null;
    },
    play(name, now) {
      action = { keys: find(art, 'action', art.actions, name), since: now };
    },
    loop(name, now) {
      const next = name === null ? null : { keys: find(art, 'loop', art.loops, name), since: now };
      swingAll(now);
      loop = next;
    },
    poke(chain, x, y, force, now) {
      const swing = find(art, 'chain', swings, chain);
      swingAll(now);
      swing.poke(x, y, force);
    },
    angles: (chain) => find(art, 'chain', swings, chain).angles,
    outline(part, d) {
      const chain = art.chains?.find((c) => c.parts.includes(part));
      return chain ? swings[chain.id]!.bind(d) : () => d;
    },
    at(now) {
      swingAll(now);
      let moving = loop !== null || Object.values(swings).some((swing) => !swing.resting());
      const values = tracks.map((part) => {
        for (const track of part) {
          step(track, now);
          moving ||= track.run !== undefined || track.next !== undefined;
        }
        return part.map((track) => track.value) as ArtValues;
      });
      if (action) {
        const t = Math.max(0, now - action.since) / action.keys.duration;
        if (t >= 1) action = null;
        else {
          moving = true;
          art.parts.forEach((p, i) => add(values[i]!, action!.keys.parts[p.id], t));
        }
      }
      if (loop) {
        const t = loopAt(now);
        art.parts.forEach((p, i) => add(values[i]!, loop!.keys.parts[p.id], t));
      }
      return { values, moving };
    },
  };
}

export interface MotionArtOptions {
  /** The state to start in, at once; the art's own when left out. */
  state?: string;
  /** Draws the small outlines. */
  small?: boolean;
  /** Any CSS colour; `ink` when left out. */
  accent?: string;
  /** Any CSS colour; the text colour around it when left out. */
  ink?: string;
  /** Switches at once and plays nothing. Follows the system's setting when left out. */
  reduced?: boolean;
}
export interface MotionArtHandle {
  to(state: string): void;
  play(action: string): void;
  loop(name: string | null): void;
  /**
   * Pushes a chain away from a point beside it, in view box units; `force` is 1
   * when left out. The point counts on the drawing at rest, so one from
   * `touchAt` is a few units off while the part is moved, which does not show.
   */
  poke(chain: string, x: number, y: number, force?: number): void;
  /** What is under a pointer, by its place in the window. */
  touchAt(pointer: { clientX: number; clientY: number }): MotionArtTouch;
  /** Takes the drawing out of the page. */
  destroy(): void;
}

export interface MotionArtTouch {
  /** The topmost part that is painted there. */
  part: string | undefined;
  /** The chain that part is on. */
  chain: string | undefined;
  /** In view box units. */
  x: number;
  y: number;
}

/** Fainter than this, a part cannot be touched. */
const faint = 0.01;

/** The point that `matrix` takes to `x`, `y`; null when it flattens everything. */
function undo(matrix: DOMMatrix | null, x: number, y: number): { x: number; y: number } | null {
  if (!matrix) return null;
  const { a, b, c, d, e, f } = matrix;
  const size = a * d - b * c;
  if (!size) return null;
  return { x: (d * (x - e) - c * (y - f)) / size, y: (a * (y - f) - b * (x - e)) / size };
}

const svg = 'http://www.w3.org/2000/svg';

/** Draws `art` into `host`: an svg or a group of one, or any element, which then gets an svg that fills it. */
export function createMotionArt(host: Element, art: MotionArt, options: MotionArtOptions = {}): MotionArtHandle {
  const motion = createMotion(art, options.state);
  const doc = host.ownerDocument;
  const page = doc.defaultView!;
  const group = doc.createElementNS(svg, 'g');
  let root: Element = group;
  if (host.namespaceURI !== svg) {
    root = doc.createElementNS(svg, 'svg');
    root.setAttribute('viewBox', art.viewBox.join(' '));
    root.setAttribute('width', '100%');
    root.setAttribute('height', '100%');
    root.setAttribute('aria-hidden', 'true');
    root.append(group);
  }
  const ink = options.ink ?? 'currentColor';
  const color = (c: ArtColor | undefined) => (c === undefined ? 'none' : c === 'ink' ? ink : c === 'accent' ? (options.accent ?? ink) : c);
  group.setAttribute('stroke-linecap', art.stroke?.cap ?? 'round');
  group.setAttribute('stroke-linejoin', art.stroke?.join ?? 'miter');
  group.setAttribute('stroke-miterlimit', String(art.stroke?.miterLimit ?? 1.25));
  const small = options.small ? art.sizes?.small : undefined;
  const outlines: { now: () => string; shown: string }[] = [];
  const paths = art.parts.map((part) => {
    const path = doc.createElementNS(svg, 'path');
    path.setAttribute('data-part', part.id);
    const own = small?.parts?.[part.id];
    const strokeWidth = own?.strokeWidth ?? part.strokeWidth;
    const d = own?.d ?? part.d;
    path.setAttribute('d', d);
    outlines.push({ now: motion.outline(part.id, d), shown: d });
    path.setAttribute('stroke', color(part.stroke));
    if (strokeWidth !== undefined) path.setAttribute('stroke-width', String(strokeWidth));
    path.setAttribute('fill', color(part.fill));
    if (!small?.without?.includes(part.id)) group.append(path);
    return path;
  });
  const [left, top, width, height] = art.viewBox;

  let painted: readonly ArtValues[] = [];
  const paint = (values: readonly ArtValues[]) => {
    painted = values;
    outlines.forEach((outline, i) => {
      const d = outline.now();
      if (d !== outline.shown) paths[i]!.setAttribute('d', (outline.shown = d));
    });
    values.forEach(([x, y, rotate, sx, sy, opacity, drawn], i) => {
      const path = paths[i]!;
      const [px, py] = art.parts[i]!.pivot ?? [left + width / 2, top + height / 2];
      const set = (name: string, value: string | null) => (value === null ? path.removeAttribute(name) : path.setAttribute(name, value));
      const still = x === 0 && y === 0 && rotate === 0 && sx === 1 && sy === 1;
      set('display', opacity <= 0 || drawn <= 0 ? 'none' : null);
      set('transform', still ? null : `translate(${px + x} ${py + y}) rotate(${rotate}) scale(${sx} ${sy}) translate(${-px} ${-py})`);
      set('opacity', opacity >= 1 ? null : String(Math.max(0, opacity)));
      // One dash as long as the share that is there.
      set('pathLength', drawn >= 1 ? null : '1');
      set('stroke-dasharray', drawn >= 1 ? null : `${Math.max(0, drawn)} 1`);
    });
  };

  // Time counts from the first frame and only while there are frames, so a page
  // that stalls shows the motion late instead of skipping it.
  let now = 0;
  let last: number | null = null;
  let frame = 0;
  const draw = (at: number) => {
    now += last === null ? 0 : Math.min((at - last) / 1000, longestFrame);
    const { values, moving } = motion.at(now);
    paint(values);
    last = moving ? at : null;
    frame = moving ? page.requestAnimationFrame(draw) : 0;
  };
  const wake = () => {
    if (!frame) frame = page.requestAnimationFrame(draw);
  };
  const setting = page.matchMedia('(prefers-reduced-motion: reduce)');
  const reduced = () => options.reduced ?? setting.matches;
  let state = options.state ?? art.initial;
  let loop: string | null = null;
  // The setting can change while something plays.
  const settingChanged = () => {
    if (reduced()) motion.jump(state);
    motion.loop(reduced() ? null : loop, now);
    wake();
  };
  if (options.reduced === undefined) setting.addEventListener('change', settingChanged);

  paint(motion.at(now).values);
  host.append(root);
  return {
    to(name) {
      if (reduced()) {
        motion.jump(name);
        paint(motion.at(now).values);
      } else {
        motion.to(name, now);
        wake();
      }
      state = name;
    },
    play(action) {
      if (reduced()) return;
      motion.play(action, now);
      wake();
    },
    loop(name) {
      motion.loop(reduced() ? null : name, now);
      loop = name;
      wake();
    },
    poke(chain, x, y, force = 1) {
      if (reduced()) return;
      motion.poke(chain, x, y, force, now);
      wake();
    },
    touchAt({ clientX, clientY }) {
      let part: string | undefined;
      for (let i = paths.length - 1; i >= 0 && part === undefined; i--) {
        const path = paths[i]!;
        const [, , , , , opacity, drawn] = painted[i]!;
        if (path.parentNode !== group || opacity < faint || drawn <= 0) continue;
        const at = undo(path.getScreenCTM(), clientX, clientY);
        const { fill, stroke } = art.parts[i]!;
        if (at && ((fill && path.isPointInFill(at)) || (stroke && path.isPointInStroke(at)))) part = art.parts[i]!.id;
      }
      const { x, y } = undo(group.getScreenCTM(), clientX, clientY) ?? { x: NaN, y: NaN };
      return { part, chain: art.chains?.find((c) => part !== undefined && c.parts.includes(part))?.id, x, y };
    },
    destroy() {
      setting.removeEventListener('change', settingChanged);
      page.cancelAnimationFrame(frame);
      root.remove();
    },
  };
}
