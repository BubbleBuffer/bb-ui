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
  /** The path data. A part has this or `outline`. */
  d?: string;
  /** The id of the outline it draws, whose shape changes with the state. */
  outline?: string;
  /** Only from this point of the outline to that one, counted from 0. */
  span?: readonly [first: number, last: number];
  /** It is not drawn while its outline is less high than this. */
  hideBelow?: number;
  /** Closed outlines; it is drawn only inside them. They move with the part. */
  clip?: readonly string[];
  stroke?: ArtColor;
  strokeWidth?: number;
  fill?: ArtColor;
  /** What the part turns and scales around; the middle of the view box when left out. */
  pivot?: readonly [x: number, y: number];
}
/** Values by id. A text is the id of another one in the same map, which has the same value. */
export type ArtMap<T> = Readonly<Record<string, T | string>>;
/** Points that parts are drawn from, in a few shapes that go over into each other point by point. */
export interface ArtOutline {
  /** The line is not closed. */
  open?: boolean;
  /** A chain bends it smoothly. */
  curve?: boolean;
  /** The points that start a new piece. */
  breaks?: readonly number[];
  /** x, y, x, y, and so on. The first is the one a chain bends, and stands in for one a state does not have. */
  shapes: Readonly<Record<string, readonly number[]>>;
}
/** A line across the drawing, such as the top of a box, that hides what is below it. */
export interface ArtEdge {
  y: number;
  /** So much lower it cuts at first, while the part `by` has only begun to go down. */
  over: number;
  /** Nothing is hidden until this part is below its place. */
  by: string;
  parts: readonly string[];
}
/** What a state changes about how a part is painted. */
export interface ArtPaint {
  strokeWidth?: number;
  fill?: `#${string}`;
  pivot?: readonly [x: number, y: number];
}
export interface ArtState {
  /** Each outline takes the first of these shapes that it has. */
  shape?: readonly string[];
  /** One of the art's `orders`; the order of the parts when left out. */
  order?: string;
  /** A part that is not named is where it was drawn. */
  set?: ArtMap<ArtPose>;
  paint?: ArtMap<ArtPaint>;
  /** How the state is entered from any other one. */
  enter?: { spring?: ArtSpring; parts?: ArtMap<{ delay?: number }> };
}
/** Where something heads for from a time on. The last one of a list is what the state says. */
export interface ArtStop extends ArtPose {
  /** In seconds after the start of the move. */
  at: number;
  /** Of an outline: the shape to head for. A pose is of a part, and comes on top of that of the state. */
  shape?: string;
  spring?: ArtSpring;
  /** It is there at once. */
  jump?: boolean;
  /** Only for what is at rest where it was. */
  settled?: boolean;
}
/** How to go from one of some states to one of others. For each thing the first one counts that says something about it. */
export interface ArtTransition {
  /** Any state when left out. */
  from?: readonly string[];
  to?: readonly string[];
  /** States to pass on the way; `near` is how close the `lead` must come to one. */
  through?: readonly { state: string; near: number }[];
  spring?: ArtSpring;
  /** When which order is taken. Without a name it is that of the state. */
  order?: readonly { at: number; order?: string }[];
  outlines?: ArtMap<readonly ArtStop[]>;
  parts?: ArtMap<readonly ArtStop[]>;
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
  /** It waits until the `lead` is this close to its place in the state. */
  near?: number;
  parts: ArtMap<readonly ArtKey[]>;
}
/** The angle a loop gives the first joint of a chain at `t`, in degrees; 0 when left out. */
export interface ArtBend {
  t: number;
  bend?: number;
  easing?: ArtEasing;
}
export interface ArtLoop extends Omit<ArtAction, 'near'> {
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
  outlines?: Readonly<Record<string, ArtOutline>>;
  /** In paint order. */
  parts: readonly ArtPart[];
  /** A part is on one of them at most. */
  chains?: readonly ArtChain[];
  /** A part is behind one of them at most. */
  edges?: readonly ArtEdge[];
  /** The part that tells how far a move has come. */
  lead?: string;
  /** Other paint orders: the ids of all parts. */
  orders?: Readonly<Record<string, readonly string[]>>;
  initial: string;
  states: Readonly<Record<string, ArtState>>;
  transitions?: readonly ArtTransition[];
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
/** Loops take over from each other in this many seconds. */
const crossing = 0.25;
/** How often, in seconds, it looks whether the lead is near enough. */
const look = 1 / 120;
/** What is this close to the state it leaves rests there. */
const settledWithin = 3;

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

/** Where a group heads for from a time on; at once without a spring. */
interface Stop {
  at: number;
  target: readonly number[];
  spring: ArtSpring | null;
}
/** Numbers that move together, from stop to stop. */
interface Group {
  /** The numbers at a time, which never goes back. */
  step(now: number): readonly number[];
  go(now: number, stops: Stop[]): void;
  jump(target: readonly number[]): void;
  moving(): boolean;
}

function createGroup(value: readonly number[]): Group {
  let speed = value.map(() => 0);
  let run: { since: number; from: readonly number[]; speed: readonly number[]; target: readonly number[]; spring: ArtSpring } | null = null;
  let next: Stop[] = [];
  let stepped = -1;
  const rest = (at: readonly number[]) => {
    value = at;
    speed = at.map(() => 0);
    run = null;
  };
  const advance = (now: number) => {
    if (!run) return;
    const { since, from, speed: was, target, spring } = run;
    const time = Math.max(0, now - since);
    // One spring for all: what a distance of 1 and a speed of 1 become.
    const [a, da] = springAt(spring, 1, 0, 0, time);
    const [b, db] = springAt(spring, 0, 1, 0, time);
    value = target.map((to, i) => to + a * (from[i]! - to) + b * was[i]!);
    speed = target.map((to, i) => da * (from[i]! - to) + db * was[i]!);
    if (value.every((v, i) => Math.abs(v - target[i]!) < near && Math.abs(speed[i]!) < near)) rest(target);
  };
  const step = (now: number) => {
    if (now === stepped && !(next[0] && next[0].at <= now)) return value;
    stepped = now;
    while (next[0] && next[0].at <= now) {
      const { at, target, spring } = next.shift()!;
      advance(at);
      if (spring) run = { since: at, from: value, speed, target, spring };
      else rest(target);
    }
    advance(now);
    return value;
  };
  return {
    step,
    go(now, stops) {
      step(now);
      next = stops;
    },
    jump(target) {
      next = [];
      rest(target);
    },
    moving: () => run !== null || next.length > 0,
  };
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
  /** Finds where points are on the chain, and gives what bends them: x, y, x, y, and so on. */
  place(points: readonly number[]): () => number[];
  /** The same for the points of path data. */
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
    place(numbers) {
      const points = Array.from({ length: numbers.length / 2 }, (_, k) => {
        const [px, py] = [numbers[2 * k]!, numbers[2 * k + 1]!];
        const { piece, along } = near(px, py);
        const [dx, dy] = pieces[piece]!;
        const qx = px - line[piece]![0];
        const qy = py - line[piece]![1];
        // How far along the piece, and what is left to the side of it.
        const s = (qx * dx + qy * dy) / (dx * dx + dy * dy);
        return { piece, along, s, x: qx - s * dx, y: qy - s * dy };
      });
      return () => {
        bent ??= bend();
        return points.flatMap(({ piece, along, s, x, y }) => {
          const start = bent![piece]!;
          const [dx, dy] = pieces[piece]!;
          const { cos, sin } = turn(along);
          return [start.x + s * (start.cos * dx - start.sin * dy) + cos * x - sin * y, start.y + s * (start.sin * dx + start.cos * dy) + sin * x + cos * y];
        });
      };
    },
    bind(d) {
      const bits = d.match(/[a-z]|[-+]?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?/gi) ?? [];
      const numbers = bits.flatMap((bit, i) => (/^[a-z]/i.test(bit) ? [] : [i]));
      const moved = this.place(numbers.map((i) => Number(bits[i])));
      return () => {
        if (resting) return d;
        moved().forEach((v, k) => (bits[numbers[k]!] = v.toFixed(4)));
        return bits.join(' ');
      };
    },
  };
}

/** A loop with the share it has by now. */
interface Playing {
  keys: ArtLoop;
  since: number;
  /** Its share goes from one to the other from `at` on. */
  from: number;
  to: number;
  at: number;
}
const shareOf = ({ from, to, at }: Playing, now: number) => {
  const x = Math.min(1, Math.max(0, (now - at) / crossing));
  return from + (to - from) * x * x * (3 - 2 * x);
};
const loopAt = ({ keys, since }: Playing, now: number) => (Math.max(0, now - since) / keys.duration) % 1;

/** The chains of an artwork and the loops that swing them. */
function createSwings({ chains = [] }: MotionArt) {
  const all: Record<string, Swing> = Object.fromEntries(chains.map((chain) => [chain.id, createSwing(chain)]));
  const byPart = Object.fromEntries(chains.flatMap(({ id, parts }) => parts.map((part) => [part, all[id]])));
  return {
    all,
    of: (part: string): Swing | undefined => byPart[part],
    advance(now: number, loops: readonly Playing[]) {
      for (const [id, swing] of Object.entries(all)) {
        const driving = loops.filter((l) => l.keys.chains?.[id]);
        const drive = (time: number) =>
          driving.reduce((sum, l) => {
            const [{ bend = 0 }, to, share] = around(l.keys.chains![id]!, loopAt(l, time));
            return sum + shareOf(l, time) * (bend + ((to.bend ?? 0) - bend) * share);
          }, 0);
        swing.advance(now, driving.length ? drive : undefined);
      }
    },
    rest: () => Object.values(all).forEach((swing) => swing.rest()),
    moving: () => Object.values(all).some((swing) => !swing.resting()),
  };
}

/** The points of the outlines, and what is drawn from them. */
interface Outlines {
  groups: Group[];
  /** How far each number of an outline is from its place in a state. */
  off(id: string, state: string, now: number): number[];
  go(id: string, state: string, now: number, stops: readonly Planned[]): void;
  jump(state: string): void;
  /** The numbers of a part's outline at a time that is not before the last, bent by its chain. */
  points(part: ArtPart, now: number): readonly number[];
  path(part: ArtPart, now: number): string;
  /** Whether a part's outline is too low to draw the part. */
  hidden(part: ArtPart, now: number): boolean;
  clip(ids: readonly string[], now: number): string;
}

function createOutlines(art: MotionArt, state: string, swingOf: (part: string) => Swing | undefined): Outlines {
  const all = art.outlines ?? {};
  /** The numbers of a shape, and at the end whether it is the first one. */
  const shapeOf = (id: string, name: string, own?: string): readonly number[] => {
    const { shapes } = all[id]!;
    const first = Object.keys(shapes)[0]!;
    const key = own ?? art.states[name]!.shape?.find((s) => shapes[s]) ?? first;
    return [...shapes[key]!, key === first ? 1 : 0];
  };
  const groups = Object.fromEntries(Object.keys(all).map((id) => [id, createGroup(shapeOf(id, state))]));
  // Nothing goes lower than the lowest point of all shapes: what stands on something does not sink into it.
  const floors = Object.fromEntries(Object.entries(all).map(([id, { shapes }]) => [id, Math.max(...Object.values(shapes).flatMap((s) => s.filter((_, i) => i % 2)))]));

  /** All points or some of them; those of a curve with 11 more between each two. */
  const pick = ({ curve }: ArtOutline, numbers: readonly number[], [first, last]: readonly [number, number] = [0, numbers.length / 2 - 1]) => {
    const own = numbers.slice(2 * first, 2 * last + 2);
    if (!curve) return own;
    const more = own.slice(0, 2);
    for (let i = 0; i + 3 < own.length; i += 2) for (let k = 1; k <= 12; k++) for (const c of [i, i + 1]) more.push(own[c]! + ((own[c + 2]! - own[c]!) * k) / 12);
    return more;
  };
  // By part, where its points are on its chain.
  const placed: Record<string, { rest: readonly number[]; moved: () => number[] }> = {};
  const flat = (id: string, now: number, span?: ArtPart['span']) =>
    pick(all[id]!, groups[id]!.step(now).slice(0, -1).map((v, i) => (i % 2 ? Math.min(v, floors[id]!) : v)), span);
  const points = ({ id, outline, span }: ArtPart, now: number) => {
    const drawn = flat(outline!, now, span);
    const swing = swingOf(id);
    // Only as much of it as there is of the shape the chain belongs to.
    const share = groups[outline!]!.step(now).at(-1)!;
    if (!swing || share <= 0 || swing.resting()) return drawn;
    if (!placed[id]) {
      const rest = pick(all[outline!]!, Object.values(all[outline!]!.shapes)[0]!, span);
      placed[id] = { rest, moved: swing.place(rest) };
    }
    const { rest, moved } = placed[id];
    return moved().map((v, i) => drawn[i]! + share * (v - rest[i]!));
  };
  const path = ({ open, curve, breaks }: ArtOutline, numbers: readonly number[]) => {
    let d = '';
    for (let k = 0; k < numbers.length / 2; k++) {
      const starts = k === 0 || breaks?.includes(k);
      d += (starts ? (k && !open ? 'Z' : '') + 'M' : !curve ? 'L' : k % 3 === 1 ? 'C' : ' ') + numbers[2 * k]!.toFixed(3) + ' ' + numbers[2 * k + 1]!.toFixed(3);
    }
    return open ? d : d + 'Z';
  };
  return {
    groups: Object.values(groups),
    off(id, name, now) {
      const goal = shapeOf(id, name);
      return groups[id]!.step(now).slice(0, -1).map((v, i) => v - goal[i]!);
    },
    go: (id, name, now, stops) => groups[id]!.go(now, stops.map((s) => ({ ...s, target: shapeOf(id, name, s.shape) }))),
    jump: (name) => Object.entries(groups).forEach(([id, group]) => group.jump(shapeOf(id, name))),
    points,
    path: (part, now) => path(all[part.outline!]!, points(part, now)),
    hidden({ outline, hideBelow }, now) {
      if (!outline || !hideBelow) return false;
      const ys = flat(outline, now).filter((_, i) => i % 2);
      return Math.max(...ys) - Math.min(...ys) < hideBelow;
    },
    clip: (ids, now) => ids.map((id) => path(all[id]!, flat(id, now))).join(''),
  };
}

/** How a part is painted just now, apart from its values. */
export interface ArtPainted {
  pivot: readonly [x: number, y: number];
  strokeWidth: number;
  /** A colour role or a CSS colour. */
  fill: string | undefined;
  /** Its outline is too low to draw it. */
  hidden: boolean;
}
export interface MotionFrame {
  /** By part, in the order of the art's `parts`. */
  values: ArtValues[];
  paint: ArtPainted[];
  /** Where each of the art's edges cuts; null for one that hides nothing. */
  edges: (number | null)[];
  /** The ids of the parts in paint order. */
  order: readonly string[];
  /** Whether there is more to come. */
  moving: boolean;
}

/** An artwork's motion without a page: times in seconds in, values out. */
export interface Motion {
  /** Moves to a state from wherever the parts are, at the speed they have, by way of the states a transition names. */
  to(state: string, now: number): void;
  /** Puts the parts in a state at once. */
  jump(state: string): void;
  /** Plays an action on top of the state, from its start; one with `near` waits until the lead is there. */
  play(action: string, now: number): void;
  /** Repeats a loop until it is given another one, or null. They take over from each other smoothly, or `atOnce`. */
  loop(name: string | null, now: number, atOnce?: boolean): void;
  /**
   * Pushes a chain away from a point beside it, in view box units; `force` is 1
   * for a normal poke. The point counts on the drawing at rest: where the chain
   * and its parts are just now makes no difference.
   */
  poke(chain: string, x: number, y: number, force: number, now: number): void;
  /** Moves parts softly by so much, in view box units, on top of everything else, until another shift. An edge does not follow. */
  shift(parts: readonly string[], x: number, y: number, now: number): void;
  /** The angles of a chain's joints in degrees, from the root to the tip, as of the last call with a time. */
  angles(chain: string): readonly number[];
  /** Takes the path data of a part once, and gives what returns it as it is bent by now. */
  outline(part: string, d: string): () => string;
  /** The numbers and the path data of a part with an `outline`, as of the last call with a time. */
  points(part: string): readonly number[];
  path(part: string): string;
  /** The path data of whole outlines together, as of the last call with a time. */
  clip(outlines: readonly string[]): string;
  /** Whether other states still come before the one asked for. */
  passing(): boolean;
  /** Whether an action plays, or waits until its state is reached. */
  playing(): boolean;
  /** Everything at a time, and whether there is more to come. */
  at(now: number): MotionFrame;
}

function find<T>(art: MotionArt, kind: string, all: Readonly<Record<string, T>> | undefined, name: string): T {
  const found = all?.[name];
  if (!found) throw new Error(`${art.name} has no ${kind} "${name}"`);
  return found;
}

function read<T>(map: ArtMap<T> | undefined, id: string): T | undefined {
  const own = map?.[id];
  return (typeof own === 'string' ? map![own] : own) as T | undefined;
}

/** Refuses an artwork that names what it does not have. */
function check(art: MotionArt): void {
  const parts = Object.fromEntries(art.parts.map((p) => [p.id, p]));
  for (const { id, d, outline, clip = [] } of art.parts) {
    if ((d === undefined) === (outline === undefined)) throw new Error(`${art.name}: part "${id}" needs either d or outline`);
    for (const name of outline === undefined ? clip : [outline, ...clip]) find(art, 'outline', art.outlines, name);
  }
  for (const [id, { shapes }] of Object.entries(art.outlines ?? {})) {
    if (new Set(Object.values(shapes).map((s) => s.length)).size !== 1) throw new Error(`${art.name}: the shapes of outline "${id}" do not have the same points`);
  }
  for (const name of [...(art.lead === undefined ? [] : [art.lead]), ...(art.edges ?? []).map((e) => e.by), ...Object.values(art.orders ?? {}).flat()]) find(art, 'part', parts, name);
  const rules = art.transitions ?? [];
  if (art.lead === undefined && (rules.some((t) => t.through) || Object.values(art.actions ?? {}).some((a) => a.near !== undefined))) throw new Error(`${art.name} needs a lead`);
  for (const { order } of [...Object.values(art.states), ...rules.flatMap((t) => t.order ?? [])]) if (order !== undefined) find(art, 'order', art.orders, order);
  for (const { through = [], outlines = {} } of rules) {
    for (const { state } of through) find(art, 'state', art.states, state);
    for (const id of Object.keys(outlines)) for (const { shape } of read(outlines, id)!) if (shape !== undefined) find(art, 'shape', find(art, 'outline', art.outlines, id).shapes, shape);
  }
}

/** A stop with its time, before it has its numbers. */
interface Planned extends Omit<ArtStop, 'spring'> {
  spring: ArtSpring | null;
}
/** What icons do without, so that a page with nothing else does not carry it. */
interface Extras {
  swings: typeof createSwings;
  outlines: typeof createOutlines;
}

/** How a part goes to where it is shifted: softly, and not past it. */
const shifting: ArtSpring = { stiffness: 200, damping: 2 * Math.sqrt(200), mass: 1 };
const calm = ({ stiffness, mass }: ArtSpring): ArtSpring => ({ mass, stiffness: stiffness * quick, damping: 2 * Math.sqrt(stiffness * quick * mass) });
const holds = ({ from, to }: ArtTransition, left: string, entered: string) => (from?.includes(left) ?? true) && (to?.includes(entered) ?? true);

function motionOf(art: MotionArt, state: string, extras?: Extras): Motion {
  if (art.version !== 1) throw new Error(`${art.name}: motion version ${String(art.version)} is not known`);
  const { parts, transitions = [] } = art;
  const [left, top, width, height] = art.viewBox;
  find(art, 'state', art.states, state);
  const plain = parts.map((p) => p.id);
  const lead = parts.findIndex((p) => p.id === art.lead);
  const swings = extras?.swings(art);

  // What a state asks for.
  const poseOf = (name: string, part: string) => valuesOf(read(find(art, 'state', art.states, name).set, part));
  const paintOf = (name: string, p: ArtPart) => ({ pivot: [left + width / 2, top + height / 2] as const, strokeWidth: 0, ...p, ...read(art.states[name]!.paint, p.id) });
  const inkOf = (name: string, p: ArtPart) => [1, 3, 5].map((i) => parseInt(paintOf(name, p).fill!.slice(i, i + 2), 16));
  const sizeOf = (name: string, p: ArtPart) => {
    const { pivot, strokeWidth } = paintOf(name, p);
    return [...pivot, strokeWidth];
  };

  // What moves.
  const lines = extras?.outlines(art, state, swings!.of);
  const tracks = parts.map((p) => {
    const pose = poseOf(state, p.id);
    const paints = Object.values(art.states).map((s) => read(s.paint, p.id));
    return {
      pose: createGroup(pose.slice(0, firstShare)),
      shares: createGroup(pose.slice(firstShare)),
      size: createGroup(sizeOf(state, p)),
      ink: paints.some((s) => s?.fill) ? createGroup(inkOf(state, p)) : undefined,
    };
  });
  const groups = [...(lines?.groups ?? []), ...tracks.flatMap((t) => [t.pose, t.shares, t.size, ...(t.ink ? [t.ink] : [])])];
  let order = art.states[state]!.order;
  let swaps: { at: number; order: string | undefined }[] = [];
  // The states still to come; the last one is what was asked for.
  let route: { state: string; near?: number }[] = [];
  let looked = 0;
  let action: { keys: ArtAction; since: number } | null = null;
  let waiting: ArtAction | null = null;
  let loops: Playing[] = [];
  /** How far parts are moved from outside. */
  const shifts = new Map<string, Group>();

  /** Whether the lead is within `reach` of where a state has it. */
  const nearTo = (name: string, reach: number, now: number) => {
    const { id, outline } = parts[lead]!;
    const goal = poseOf(name, id);
    const [x, y] = tracks[lead]!.pose.step(now).map((v, c) => v - goal[c]!);
    return (outline ? lines!.off(outline, name, now) : [0, 0]).every((v, i) => Math.abs(v + (i % 2 ? y! : x!)) < reach);
  };
  const reorder = (now: number) => {
    for (; swaps[0] && swaps[0].at <= now; swaps.shift()) order = swaps[0].order;
  };
  const move = (name: string, now: number) => {
    reorder(now);
    const from = state;
    const { enter, order: own } = find(art, 'state', art.states, name);
    const rules = transitions.filter((t) => holds(t, from, name));
    /** What the first of them says that says anything about it. */
    const said = <T>(get: (rule: ArtTransition) => T | undefined) => rules.map(get).find((v) => v !== undefined);
    const spring = said((t) => t.spring) ?? enter?.spring ?? art.enter.spring;
    swaps = (said((t) => t.order) ?? [{ at: 0 }]).map((o: { at: number; order?: string }) => ({ at: now + o.at, order: o.order ?? own }));
    const plan = (stops: readonly ArtStop[] = [{ at: 0 }], delay: number, settled: boolean) => {
      const list: Planned[] = [];
      // After one that is left out the next comes at its time.
      let early: number | undefined;
      for (const stop of stops) {
        if (stop.settled && !settled) early ??= stop.at;
        else {
          list.push({ ...stop, at: now + delay + (early ?? stop.at), spring: stop.jump ? null : (stop.spring ?? spring) });
          early = undefined;
        }
      }
      return list;
    };
    const rests = (off: readonly number[]) => off.every((v) => Math.abs(v) < settledWithin);
    const still = lead < 0 || nearTo(from, settledWithin, now);
    const plans: Record<string, Planned[]> = {};
    if (lines) {
      for (const id of Object.keys(art.outlines ?? {})) {
        plans[id] = plan(said((t) => read(t.outlines, id)), 0, still && rests(lines.off(id, from, now)));
        lines.go(id, name, now, plans[id]);
      }
    }
    parts.forEach((p, i) => {
      const { pose, shares, size, ink } = tracks[i]!;
      const goal = poseOf(name, p.id);
      const was = poseOf(from, p.id);
      const settled = still && rests(pose.step(now).slice(0, 2).map((v, c) => v - was[c]!));
      const stops = plan(said((t) => read(t.parts, p.id)), read(enter?.parts, p.id)?.delay ?? 0, settled);
      const targets = stops.map((s) => valuesOf(s).map((v, c) => (c < 3 ? goal[c]! + v : goal[c]! * v)));
      pose.go(now, stops.map(({ at, spring }, k) => ({ at, spring, target: targets[k]!.slice(0, firstShare) })));
      shares.go(now, stops.map(({ at, spring }, k) => ({ at, spring: spring && calm(spring), target: targets[k]!.slice(firstShare) })));
      // The size goes along with the outline, a colour with the last change of order.
      const first = (plans[p.outline!] ?? stops)[0]!;
      size.go(now, [{ at: first.at, spring: first.spring, target: sizeOf(name, p) }]);
      ink?.go(now, [{ at: first.spring ? swaps.at(-1)!.at : first.at, spring: first.spring && calm(first.spring), target: inkOf(name, p) }]);
    });
    state = name;
  };
  /** Starts the move to the next state, once the lead is near enough to the one before. */
  const go = (now: number) => {
    for (let next; (next = route[0]); route.shift()) {
      if (next.near === undefined) {
        route = [];
        return move(next.state, now);
      }
      if (!nearTo(next.state, next.near, now)) {
        if (next.state !== state) move(next.state, now);
        return;
      }
      state = next.state;
    }
  };
  const advance = (now: number) => {
    // Always at the same times, whatever the frames.
    for (; (route.length || waiting) && looked <= now + 1e-9; looked += look) {
      go(looked);
      if (waiting && !route.length && nearTo(state, waiting.near!, looked)) {
        action = { keys: waiting, since: looked };
        waiting = null;
      }
    }
  };

  const add = (values: ArtValues, keys: readonly ArtKey[] | undefined, t: number, share: number) => {
    if (keys) keysAt(keys, t).forEach((v, c) => (values[c] = c < 3 ? values[c]! + share * v : values[c]! * (1 + share * (v - 1))));
  };
  const part = (id: string) => parts[plain.indexOf(id)]!;

  let now = 0;
  return {
    to(name, time) {
      find(art, 'state', art.states, name);
      advance((now = time));
      if (route.at(-1)?.state === name) return;
      waiting = null;
      route = [...(transitions.find((t) => t.through && holds(t, state, name))?.through ?? []), { state: name }];
      go(now);
      looked = now + look;
    },
    jump(name) {
      parts.forEach((p, i) => {
        const { pose, shares, size, ink } = tracks[i]!;
        const goal = poseOf(name, p.id);
        pose.jump(goal.slice(0, firstShare));
        shares.jump(goal.slice(firstShare));
        size.jump(sizeOf(name, p));
        ink?.jump(inkOf(name, p));
      });
      lines?.jump(name);
      swings?.rest();
      shifts.clear();
      [state, order, swaps, route, action, waiting] = [name, art.states[name]!.order, [], [], null, null];
    },
    play(name, time) {
      advance((now = time));
      const keys = find(art, 'action', art.actions, name);
      if (keys.near === undefined) {
        action = { keys, since: now };
        return;
      }
      if (!route.length) looked = now;
      waiting = keys;
      advance(now);
    },
    loop(name, time, atOnce = false) {
      const keys = name === null ? null : find(art, 'loop', art.loops, name);
      now = time;
      swings?.advance(now, loops);
      if (atOnce) loops = [];
      if ((loops.find((l) => l.to)?.keys ?? null) === keys) return;
      loops = loops.map((l) => ({ ...l, from: shareOf(l, now), to: 0, at: now }));
      if (keys) loops.push({ keys, since: now, at: now, from: 0, to: 1 });
    },
    poke(chain, x, y, force, time) {
      const swing = find(art, 'chain', swings?.all, chain);
      now = time;
      swings?.advance(now, loops);
      swing.poke(x, y, force);
    },
    shift(ids, x, y, time) {
      now = time;
      for (const id of ids) {
        find(art, 'part', Object.fromEntries(parts.map((p) => [p.id, p])), id);
        if (!shifts.has(id)) shifts.set(id, createGroup([0, 0]));
        shifts.get(id)!.go(now, [{ at: now, target: [x, y], spring: shifting }]);
      }
    },
    angles: (chain) => find(art, 'chain', swings?.all, chain).angles,
    outline: (id, d) => swings?.of(id)?.bind(d) ?? (() => d),
    points: (id) => lines!.points(part(id), now),
    path: (id) => lines!.path(part(id), now),
    clip: (ids) => lines!.clip(ids, now),
    passing: () => route.length > 0,
    playing: () => action !== null || waiting !== null,
    at(time) {
      advance((now = time));
      swings?.advance(now, loops);
      for (const group of groups) group.step(now);
      reorder(now);
      loops = loops.filter((l) => l.to || now - l.at < crossing);
      if (action && now - action.since >= action.keys.duration) action = null;
      const values = tracks.map((t) => [...t.pose.step(now), ...t.shares.step(now)] as ArtValues);
      // How far a part went down counts without what plays on top.
      const edges = (art.edges ?? []).map(({ y, over, by }) => {
        const down = values[plain.indexOf(by)]![1];
        return down > 0 ? y + Math.max(0, over - down) : null;
      });
      const playing: [keys: ArtAction, t: number, share: number][] = loops.map((l) => [l.keys, loopAt(l, now), shareOf(l, now)]);
      if (action) playing.unshift([action.keys, Math.max(0, now - action.since) / action.keys.duration, 1]);
      for (const [keys, t, share] of playing) parts.forEach((p, i) => add(values[i]!, read(keys.parts, p.id), t, share));
      for (const [id, by] of shifts) by.step(now).forEach((v, c) => (values[plain.indexOf(id)]![c]! += v));
      const paint = parts.map((p, i): ArtPainted => {
        const [x, y, strokeWidth] = tracks[i]!.size.step(now);
        const ink = tracks[i]!.ink?.step(now).map((v) => Math.round(Math.min(255, Math.max(0, v))));
        return { pivot: [x!, y!], strokeWidth: Math.max(0, strokeWidth!), fill: ink ? `rgb(${ink.join()})` : p.fill, hidden: lines?.hidden(p, now) ?? false };
      });
      const moving = playing.length > 0 || route.length > 0 || waiting !== null || swaps.length > 0 || [...groups, ...shifts.values()].some((g) => g.moving()) || swings?.moving() === true;
      return { values, paint, edges, order: art.orders?.[order!] ?? plain, moving };
    },
  };
}

export function createMotion(art: MotionArt, state: string = art.initial): Motion {
  check(art);
  return motionOf(art, state, { swings: createSwings, outlines: createOutlines });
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
  /**
   * Moves parts by `x` and `y` view box units on top of everything else, such as
   * eyes that follow a pointer. They go there softly and stay until they are
   * shifted again; 0 and 0 takes them back. An edge does not follow a shift.
   */
  shift(parts: readonly string[], x: number, y: number): void;
  /** Whether other states still come before the one asked for. */
  passing(): boolean;
  /** Whether an action plays, or waits until its state is reached. */
  playing(): boolean;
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
  const { handle, group, items, painted } = draw(host, art, createMotion(art, options.state), options);
  return {
    ...handle,
    touchAt({ clientX, clientY }) {
      const { order, values, paint, edges } = painted();
      const here = undo(group.getScreenCTM(), clientX, clientY) ?? { x: NaN, y: NaN };
      const part = order.findLast((name) => {
        const i = items.findIndex((it) => it.part.id === name);
        const { path, item, edge, part: { fill, stroke, clip } } = items[i]!;
        const [, , , , , opacity, drawn] = values[i]!;
        // What is cut to an outline only marks what is under it.
        if (clip || item.parentNode !== group || paint[i]!.hidden || opacity < faint || drawn <= 0) return false;
        // An edge hides what is below it.
        if (here.y >= (edges[edge] ?? Infinity)) return false;
        const at = undo(path.getScreenCTM(), clientX, clientY);
        return at !== null && ((fill !== undefined && path.isPointInFill(at)) || (stroke !== undefined && path.isPointInStroke(at)));
      });
      return { part, chain: art.chains?.find((c) => part !== undefined && c.parts.includes(part))?.id, ...here };
    },
  };
}

/** The same for an artwork without outlines and chains that nobody pokes. A page with nothing else does not carry the rest. */
export function createIconArt(host: Element, art: MotionArt, options: MotionArtOptions = {}): Omit<MotionArtHandle, 'touchAt'> {
  return draw(host, art, motionOf(art, options.state ?? art.initial), options).handle;
}

function draw(host: Element, art: MotionArt, motion: Motion, options: MotionArtOptions) {
  const doc = host.ownerDocument;
  const page = doc.defaultView!;
  const make = <K extends keyof SVGElementTagNameMap>(name: K, attributes: Record<string, string | number> = {}): SVGElementTagNameMap[K] => {
    const element = doc.createElementNS(svg, name);
    for (const [key, value] of Object.entries(attributes)) element.setAttribute(key, String(value));
    return element;
  };
  const ink = options.ink ?? 'currentColor';
  const color = (c: string | undefined) => (c === undefined ? 'none' : c === 'ink' ? ink : c === 'accent' ? (options.accent ?? ink) : c);
  const group = make('g', { 'stroke-linecap': art.stroke?.cap ?? 'round', 'stroke-linejoin': art.stroke?.join ?? 'miter', 'stroke-miterlimit': art.stroke?.miterLimit ?? 1.25 });
  let root: Element = group;
  if (host.namespaceURI !== svg) {
    root = make('svg', { viewBox: art.viewBox.join(' '), width: '100%', height: '100%', 'aria-hidden': 'true' });
    root.append(group);
  }
  const unique = `motion-${Math.random().toString(36).slice(2)}`;
  const clips = new Map<string, { shape: Element; url: string }>();
  /** One clip for each name, with `shape` in it. */
  const clipOf = (name: string, shape: () => Element) => {
    if (!clips.has(name)) {
      const clip = make('clipPath', { id: `${unique}-${clips.size}` });
      const own = shape();
      clip.append(own);
      group.append(clip);
      clips.set(name, { shape: own, url: `url(#${unique}-${clips.size})` });
    }
    return clips.get(name)!.url;
  };
  const small = options.small ? art.sizes?.small : undefined;
  const [left, top, width, height] = art.viewBox;
  const items = art.parts.map((part) => {
    const own = small?.parts?.[part.id];
    const path = make('path', { 'data-part': part.id, stroke: color(part.stroke) });
    if (part.clip) path.setAttribute('clip-path', clipOf(part.clip.join(' '), () => make('path')));
    // An edge stays where it is while the part moves: it cuts a group around it.
    const edge = art.edges?.findIndex((e) => e.parts.includes(part.id)) ?? -1;
    let item: Element = path;
    if (edge >= 0) (item = make('g')).append(path);
    const shown = new Map<Element, Record<string, string | null>>([[path, {}], [item, {}]]);
    /** Only what changed. */
    const set = (name: string, value: string | null, to: Element = path) => {
      const was = shown.get(to)!;
      if ((was[name] ?? null) === value) return;
      was[name] = value;
      if (value === null) to.removeAttribute(name);
      else to.setAttribute(name, value);
    };
    const d = part.outline === undefined ? motion.outline(part.id, own?.d ?? part.d!) : () => motion.path(part.id);
    const cut = edge < 0 ? null : clipOf(`edge ${edge}`, () => make('rect', { x: left - 4 * width, y: top - 4 * height, width: 9 * width, height: 0 }));
    return { part, path, item, set, d, edge, cut, strokeWidth: own?.strokeWidth };
  });

  let frameNow: MotionFrame;
  let order: readonly string[] | undefined;
  const paint = () => {
    frameNow = motion.at(now);
    const { values, paint, edges } = frameNow;
    if (frameNow.order !== order) {
      order = frameNow.order;
      for (const id of order) if (!small?.without?.includes(id)) group.append(items.find((i) => i.part.id === id)!.item);
    }
    for (const { part: { clip } } of items) if (clip) clips.get(clip.join(' '))!.shape.setAttribute('d', motion.clip(clip));
    edges.forEach((y, i) => y !== null && clips.get(`edge ${i}`)?.shape.setAttribute('height', String(Math.max(0, y - top + 4 * height))));
    items.forEach(({ part, item, set, d, edge, cut, strokeWidth }, i) => {
      const [x, y, rotate, sx, sy, opacity, drawn] = values[i]!;
      const { pivot: [px, py], fill, hidden, strokeWidth: stroke } = paint[i]!;
      const still = x === 0 && y === 0 && rotate === 0 && sx === 1 && sy === 1;
      set('d', d());
      set('fill', color(fill));
      if (part.stroke) set('stroke-width', String(strokeWidth ?? stroke));
      set('display', hidden || opacity <= 0 || drawn <= 0 ? 'none' : null);
      set('transform', still ? null : `translate(${px + x} ${py + y}) rotate(${rotate}) scale(${sx} ${sy}) translate(${-px} ${-py})`);
      set('opacity', opacity >= 1 ? null : String(Math.max(0, opacity)));
      // One dash as long as the share that is there.
      set('pathLength', drawn >= 1 ? null : '1');
      set('stroke-dasharray', drawn >= 1 ? null : `${Math.max(0, drawn)} 1`);
      if (cut) set('clip-path', edges[edge] === null ? null : cut, item);
    });
  };

  // Time counts from the first frame and only while there are frames, so a page
  // that stalls shows the motion late instead of skipping it.
  let now = 0;
  let last: number | null = null;
  let frame = 0;
  const tick = (at: number) => {
    now += last === null ? 0 : Math.min((at - last) / 1000, longestFrame);
    paint();
    last = frameNow.moving ? at : null;
    frame = frameNow.moving ? page.requestAnimationFrame(tick) : 0;
  };
  const wake = () => {
    if (!frame) frame = page.requestAnimationFrame(tick);
  };
  const setting = page.matchMedia('(prefers-reduced-motion: reduce)');
  const reduced = () => options.reduced ?? setting.matches;
  let state = options.state ?? art.initial;
  let loop: string | null = null;
  // The setting can change while something plays.
  const settingChanged = () => {
    if (reduced()) motion.jump(state);
    motion.loop(reduced() ? null : loop, now, reduced());
    wake();
  };
  if (options.reduced === undefined) setting.addEventListener('change', settingChanged);

  paint();
  host.append(root);
  const handle: Omit<MotionArtHandle, 'touchAt'> = {
    to(name) {
      if (reduced()) {
        motion.jump(name);
        paint();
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
    shift(parts, x, y) {
      if (reduced()) return;
      motion.shift(parts, x, y, now);
      wake();
    },
    passing: motion.passing,
    playing: motion.playing,
    destroy() {
      setting.removeEventListener('change', settingChanged);
      page.cancelAnimationFrame(frame);
      root.remove();
    },
  };
  return { handle, group, items, painted: () => frameNow };
}
