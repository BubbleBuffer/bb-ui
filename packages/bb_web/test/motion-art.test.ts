import assert from 'node:assert/strict';
import fs from 'node:fs';
import { test } from 'node:test';
import * as arts from '../src/generated/motions.ts';
import { createMotion, createMotionArt, type MotionArt } from '../src/motion/motion-art.ts';

const { bell } = arts;
const channels = ['x', 'y', 'rotate', 'scaleX', 'scaleY', 'opacity', 'drawn'] as const;

const neutral = [0, 0, 0, 1, 1, 1, 1];

type Change = { at: number; state?: string; action?: string; loop?: string | null; jump?: string; poke?: { chain: string; x: number; y: number; force: number } };
type Numbers = Partial<Record<(typeof channels)[number] | 'strokeWidth', number>>;
interface Sample {
  t: number;
  parts: Record<string, Numbers & { pivot?: number[]; fill?: number[]; hidden?: boolean }>;
  /** Only in files for outlines, and there `parts` has only what differs. */
  points?: Record<string, number[]>;
  passing?: boolean;
  edges?: (number | null)[];
  order?: string | null;
}
interface Samples {
  tolerance: number;
  cases: { name: string; start: string; changes: Change[]; samples: Sample[] }[];
}

const read = (file: string) => JSON.parse(fs.readFileSync(new URL(`../../../parity/${file}`, import.meta.url), 'utf8')) as unknown;
const bytes = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

/** Plays the cases of a file, with frames in between when `fps` is given. */
function follows(art: MotionArt, file: string, fps?: number) {
  const { tolerance, cases } = read(file) as Samples;
  assert.ok(cases.length > 0);
  for (const run of cases) {
    const m = createMotion(art, run.start);
    const waiting = [...run.changes];
    let frame = 0;
    const until = (t: number) => {
      for (; fps && frame / fps < t; frame++) m.at(frame / fps);
    };
    for (const { t, parts, points, passing, edges, order } of run.samples) {
      while (waiting[0] && waiting[0].at <= t) {
        const { at, state, action, loop, jump, poke } = waiting.shift()!;
        until(at);
        if (state !== undefined) m.to(state, at);
        if (action !== undefined) m.play(action, at);
        if (loop !== undefined) m.loop(loop, at);
        if (jump !== undefined) m.jump(jump);
        if (poke) m.poke(poke.chain, poke.x, poke.y, poke.force, at);
      }
      until(t);
      const now = m.at(t);
      const close = (got: readonly number[], want: readonly number[], what: string, within = tolerance) => {
        assert.equal(got.length, want.length, what);
        want.forEach((v, i) => assert.ok(Math.abs(got[i]! - v) <= within, `${art.name}: ${run.name}, ${t} s, ${what} ${i}: ${got[i]} is not ${v}`));
      };
      art.parts.forEach((p, i) => {
        const want = parts[p.id] ?? {};
        channels.forEach((channel, c) => {
          const value = want[channel] ?? (points && neutral[c]);
          if (value !== undefined) close([now.values[i]![c]!], [value], `${p.id} ${channel}`);
        });
        if (!points) return;
        const { pivot, strokeWidth, fill, hidden } = now.paint[i]!;
        close(pivot, want.pivot ?? p.pivot!, `${p.id} pivot`);
        close([strokeWidth], [want.strokeWidth ?? p.strokeWidth ?? 0], `${p.id} strokeWidth`);
        if (fill?.startsWith('rgb')) close(fill.match(/\d+/g)!.map(Number), want.fill ?? bytes(p.fill!), `${p.id} fill`, 1);
        else assert.deepEqual([fill, want.fill], [p.fill, undefined]);
        assert.equal(hidden, want.hidden ?? false, `${run.name}, ${t} s, ${p.id} hidden`);
      });
      if (!points) continue;
      for (const [id, want] of Object.entries(points)) close(m.points(id), want, `points of ${id}`);
      assert.equal(m.passing(), passing, `${run.name}, ${t} s, passing`);
      assert.deepEqual(now.order, order == null ? art.parts.map((p) => p.id) : art.orders![order], `${run.name}, ${t} s`);
      edges!.forEach((want, i) => (want === null ? assert.equal(now.edges[i], null) : close([now.edges[i]!], [want], `edge ${i}`)));
    }
    assert.equal(m.at(9).moving, false, `${run.name} ends`);
  }
}

test('states and actions move as the shared samples say', () => {
  for (const art of Object.values<MotionArt>(arts)) follows(art, `icons/${art.name}.samples.json`);
});

test('an artwork moves as the shared samples say, a loop, a state and an action together too', () => {
  const lantern = read('motion/lantern.json') as MotionArt;
  follows(lantern, 'motion/lantern.samples.json');
  follows(lantern, 'motion/lantern.together.samples.json');
});

test('outlines, orders, edges and transitions move as the shared samples say, whatever the frame rate', () => {
  const art = read('motion/lantern-fold.json') as MotionArt;
  for (const fps of [undefined, 60, 23]) follows(art, 'motion/lantern-fold.samples.json', fps);
  // An order that was due before the next move counts, though no frame showed it.
  const m = createMotion(art);
  m.to('flat', 0);
  m.to('hung', 0.09);
  assert.equal(m.at(0.1).order, art.orders!.folding);
});

test('chains swing as the shared samples say, poked and driven by a loop', () => {
  const art = read('motion/lantern-tassel.json') as MotionArt;
  const { chains } = read('motion/lantern-tassel.samples.json') as {
    chains: { chain: string; poke?: { x: number; y: number; force: number }; loop?: string; samples: { t: number; angles: number[]; parts?: Record<string, number[]> }[] }[];
  };
  assert.deepEqual(chains.map((run) => run.loop), [undefined, 'wind']);
  for (const { chain, poke, loop, samples } of chains) {
    const m = createMotion(art);
    const outlines = Object.fromEntries(art.parts.map((p) => [p.id, m.outline(p.id, p.d!)]));
    if (poke) m.poke(chain, poke.x, poke.y, poke.force, 0);
    if (loop) m.loop(loop, 0);
    const near = (got: readonly number[], want: readonly number[], what: string) => {
      assert.equal(got.length, want.length, what);
      want.forEach((v, i) => assert.ok(Math.abs(got[i]! - v) <= 0.001, `${what}: ${got[i]} is not ${v}`));
    };
    for (const { t, angles, parts = {} } of samples) {
      m.at(t);
      near(m.angles(chain), angles, `${loop ?? 'poke'}, ${t} s`);
      for (const [id, want] of Object.entries(parts)) near(outlines[id]!().match(/-?[\d.]+/g)!.map(Number), want, `${t} s, ${id}`);
    }
  }
});

/** Just enough of a page to draw in. Its window shows a view box mirrored, at twice the size, 100 from the left. */
function page() {
  const frames: ((at: number) => void)[] = [];
  const setting = { matches: false, addEventListener: (_: string, f: () => void) => (it.changed = f), removeEventListener: () => (it.changed = () => {}) };
  const defaultView = { matchMedia: () => setting, requestAnimationFrame: (f: (at: number) => void) => frames.push(f), cancelAnimationFrame: () => (frames.length = 0) };
  const element = () => ({
    namespaceURI: 'http://www.w3.org/2000/svg',
    ownerDocument: { defaultView, createElementNS: element },
    attributes: new Map<string, string>(),
    children: [] as unknown[],
    parentNode: null as unknown,
    setAttribute(k: string, v: string) { this.attributes.set(k, v); },
    removeAttribute(k: string) { this.attributes.delete(k); },
    append(c: { parentNode: unknown }) {
      if (this.children.includes(c)) this.children.splice(this.children.indexOf(c), 1);
      this.children.push(c);
      c.parentNode = this;
    },
    remove() {},
    // Of a transform only the moves count.
    getScreenCTM() {
      const moves = [...(this.attributes.get('transform') ?? '').matchAll(/translate\((\S+) (\S+)\)/g)];
      const [x, y] = [1, 2].map((i) => moves.reduce((sum, m) => sum + Number(m[i]), 0));
      return { a: -2, b: 0, c: 0, d: 2, e: 100 - 2 * x!, f: 2 * y! };
    },
    isPointInStroke: () => false,
    // Curves count as lines through their points.
    isPointInFill({ x, y }: { x: number; y: number }) {
      const n = this.attributes.get('d')!.match(/-?[\d.]+/g)!.map(Number);
      let inside = false;
      for (let i = 0, j = n.length - 2; i < n.length; j = i, i += 2) {
        const [ax, ay, bx, by] = [n[i]!, n[i + 1]!, n[j]!, n[j + 1]!];
        if (ay > y !== by > y && x < ax + ((bx - ax) * (y - ay)) / (by - ay)) inside = !inside;
      }
      return inside;
    },
  });
  let at = 0;
  const it = { setting, frames, element, changed: () => {}, frame: () => frames.splice(0).forEach((f) => f((at += 20))) };
  return it;
}

test('a poke swings the part under the pointer and rings out; with less motion it does nothing', () => {
  const { setting, frames, frame, element } = page();
  const host = element();
  const art = read('motion/lantern-tassel.json') as MotionArt;
  const drawn = createMotionArt(host as unknown as Element, art);
  const tassel = (host.children[0] as ReturnType<typeof element>).children[2] as ReturnType<typeof element>;
  const rest = tassel.attributes.get('d')!;
  const tip = { clientX: 100 - 2 * 21, clientY: 2 * 71 };
  assert.deepEqual(drawn.touchAt(tip), { part: 'tassel', chain: 'hang', x: 21, y: 71 });

  setting.matches = true;
  drawn.poke('hang', 30, 60);
  assert.equal(frames.length, 0);
  setting.matches = false;

  drawn.poke('hang', 30, 60);
  for (let i = 0; i < 6; i++) frame();
  assert.equal(drawn.touchAt(tip).part, undefined, 'it swung away');
  const [x, y] = tassel.attributes.get('d')!.match(/-?[\d.]+/g)!.map(Number);
  assert.equal(drawn.touchAt({ clientX: 100 - 2 * (x! + 1), clientY: 2 * (y! + 4) }).chain, 'hang');
  for (let i = 0; i < 500 && frames.length; i++) frame();
  assert.equal(frames.length, 0, 'no more frames');
  assert.equal(tassel.attributes.get('d'), rest);
  assert.throws(() => drawn.poke('gone', 0, 0), /no chain "gone"/);
});

test('a lantern goes into its box behind the edge, and then no more frames come', () => {
  const { frames, frame, element } = page();
  const host = element();
  const drawn = createMotionArt(host as unknown as Element, read('motion/lantern-fold.json') as MotionArt);
  type Item = ReturnType<typeof element>;
  const children = () => (host.children[0] as Item).children as Item[];
  const item = (id: string) => children().find((c) => (c.children[0] as Item | undefined)?.attributes.get('data-part') === id)!;
  const path = (id: string) => item(id).children[0] as Item;
  assert.equal(item('glass').attributes.has('clip-path'), false);
  assert.ok(path('glow').attributes.get('clip-path'));
  assert.equal(path('ribbon').attributes.get('d')!.replace(/[^A-Z]/g, ''), 'M' + 'C'.repeat(12), 'a curve');
  // The glow is in front of the glass there, but cut to it.
  assert.equal(drawn.touchAt({ clientX: 100 - 2 * 50, clientY: 2 * 44 }).part, 'glass');

  drawn.to('boxed');
  frame();
  assert.ok(children().indexOf(item('ribbon')) > children().indexOf(item('door')), 'the order of the move');
  for (let i = 0; i < 500 && frames.length; i++) frame();
  assert.equal(frames.length, 0);
  const cut = children().find((c) => `url(#${c.attributes.get('id')})` === item('glass').attributes.get('clip-path'))!.children[0] as Item;
  assert.equal(Number(cut.attributes.get('y')) + Number(cut.attributes.get('height')), 96);
  assert.equal(path('pleats').attributes.get('display'), 'none');
  assert.equal(path('pleats').attributes.get('stroke-width'), '0.5');
  assert.ok(children().indexOf(item('ribbon')) < children().indexOf(item('door')));
});

test('a touch passes over what an edge hides', () => {
  const { element } = page();
  const art = read('motion/lantern-fold.json') as MotionArt;
  const [edge, ...others] = art.edges!;
  // It runs through the cap, whose lower half is behind it.
  const drawn = createMotionArt(element() as unknown as Element, { ...art, edges: [{ ...edge!, y: 101 }, ...others] }, { state: 'boxed' });
  const at = (y: number) => drawn.touchAt({ clientX: 100 - 2 * 50, clientY: 2 * y }).part;
  assert.deepEqual([at(100), at(102)], ['cap', undefined]);
});

test('a loop stops when the system asks for less motion, and comes back', () => {
  const web = page();
  const { setting, frames, frame, element } = web;
  const host = element();
  const drawn = createMotionArt(host as unknown as Element, read('motion/lantern.json') as MotionArt);
  const handle = (host.children[0] as ReturnType<typeof element>).children[0] as ReturnType<typeof element>;
  drawn.loop('sway');
  for (let i = 0; i < 5; i++) frame();
  assert.ok(handle.attributes.has('transform'));
  assert.equal(frames.length, 1);

  setting.matches = true;
  web.changed();
  frame();
  assert.equal(handle.attributes.has('transform'), false);
  assert.equal(frames.length, 0, 'no more frames');

  setting.matches = false;
  web.changed();
  frame();
  frame();
  assert.equal(frames.length, 1);
  assert.ok(handle.attributes.has('transform'));
  drawn.destroy();
});

test('unknown versions and names are refused', () => {
  assert.throws(() => createMotion({ ...bell, version: 2 as 1 }), /version 2/);
  assert.throws(() => createMotion(bell).to('gone', 0), /no state "gone"/);
  const fold = read('motion/lantern-fold.json') as MotionArt;
  const [ribbon, ...others] = fold.parts;
  for (const [change, message] of [
    [{ parts: [{ ...ribbon!, outline: 'gone' }, ...others] }, /no outline "gone"/],
    [{ parts: [{ ...ribbon!, d: 'M0 0' }, ...others] }, /"ribbon" needs either d or outline/],
    [{ outlines: { ...fold.outlines, glow: { shapes: { front: [0, 0, 1, 1], flat: [0, 0] } } } }, /"glow" do not have the same points/],
    [{ orders: { ...fold.orders, left: ['gone'] } }, /no part "gone"/],
    [{ states: { ...fold.states, hung: { order: 'gone' } } }, /no order "gone"/],
    [{ transitions: [{ through: [{ state: 'gone', near: 1 }] }] }, /no state "gone"/],
    [{ transitions: [{ outlines: { glow: [{ at: 0, shape: 'gone' }, { at: 1 }] } }] }, /no shape "gone"/],
    [{ lead: undefined }, /needs a lead/],
  ] as [Partial<MotionArt>, RegExp][]) assert.throws(() => createMotion({ ...fold, ...change }), message);
});

test('the engine is one file without imports', () => {
  assert.doesNotMatch(fs.readFileSync(new URL('../src/motion/motion-art.ts', import.meta.url), 'utf8'), /^\s*import\b|\bimport\(/m);
});
