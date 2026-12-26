import assert from 'node:assert/strict';
import fs from 'node:fs';
import { test } from 'node:test';
import * as arts from '../src/generated/motions.ts';
import { createMotion, createMotionArt, type MotionArt } from '../src/motion/motion-art.ts';

const { bell } = arts;
const channels = ['x', 'y', 'rotate', 'scaleX', 'scaleY', 'opacity', 'drawn'] as const;

interface Samples {
  tolerance: number;
  cases: {
    name: string;
    start: string;
    changes: ({ at: number } & ({ state: string } | { action: string } | { loop: string | null }))[];
    samples: { t: number; parts: Record<string, Partial<Record<(typeof channels)[number], number>>> }[];
  }[];
}

const read = (file: string) => JSON.parse(fs.readFileSync(new URL(`../../../parity/${file}`, import.meta.url), 'utf8')) as unknown;

function follows(art: MotionArt, file: string) {
  const { tolerance, cases } = read(file) as Samples;
  assert.ok(cases.length > 0);
  for (const run of cases) {
    const m = createMotion(art, run.start);
    const waiting = [...run.changes];
    for (const { t, parts } of run.samples) {
      while (waiting[0] && waiting[0].at <= t) {
        const change = waiting.shift()!;
        if ('action' in change) m.play(change.action, change.at);
        else if ('loop' in change) m.loop(change.loop, change.at);
        else m.to(change.state, change.at);
      }
      const { values } = m.at(t);
      for (const [id, want] of Object.entries(parts)) {
        const row = values[art.parts.findIndex((p) => p.id === id)]!;
        channels.forEach((channel, i) => {
          const value = want[channel];
          if (value !== undefined) assert.ok(Math.abs(row[i]! - value) <= tolerance, `${art.name}: ${run.name}, ${t} s, ${id} ${channel}: ${row[i]} is not ${value}`);
        });
      }
    }
    assert.equal(m.at(9).moving, false);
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

test('an action plays on top of the state and ends neutral', () => {
  const m = createMotion(bell);
  const rest = m.at(0).values;
  m.play('ring', 0);
  const [clapper, body] = m.at(0.18).values;
  const [clapperAfter, bodyAfter] = m.at(0.216).values;
  assert.ok(Math.abs(body![2] - 15) < 1e-6);
  assert.ok(bodyAfter![2] < body![2] && clapperAfter![2] > clapper![2], 'the clapper lags');
  assert.equal(m.at(0.5).moving, true);
  assert.deepEqual(m.at(0.9), { values: rest, moving: false });
});

test('a loop stops when the system asks for less motion, and comes back', () => {
  const frames: ((at: number) => void)[] = [];
  let changed = () => {};
  const setting = { matches: false, addEventListener: (_: string, f: () => void) => (changed = f), removeEventListener: () => (changed = () => {}) };
  const defaultView = { matchMedia: () => setting, requestAnimationFrame: (f: (at: number) => void) => frames.push(f), cancelAnimationFrame: () => (frames.length = 0) };
  const element = () => ({ namespaceURI: 'http://www.w3.org/2000/svg', ownerDocument: { defaultView, createElementNS: element }, attributes: new Map<string, string>(), children: [] as unknown[], setAttribute(k: string, v: string) { this.attributes.set(k, v); }, removeAttribute(k: string) { this.attributes.delete(k); }, append(c: unknown) { this.children.push(c); }, remove() {} });
  let at = 0;
  const frame = () => frames.splice(0).forEach((f) => f((at += 20)));

  const host = element();
  const drawn = createMotionArt(host as unknown as Element, read('motion/lantern.json') as MotionArt);
  const handle = (host.children[0] as ReturnType<typeof element>).children[0] as ReturnType<typeof element>;
  drawn.loop('sway');
  for (let i = 0; i < 5; i++) frame();
  assert.ok(handle.attributes.has('transform'));
  assert.equal(frames.length, 1);

  setting.matches = true;
  changed();
  frame();
  assert.equal(handle.attributes.has('transform'), false);
  assert.equal(frames.length, 0, 'no more frames');

  setting.matches = false;
  changed();
  frame();
  assert.equal(frames.length, 1);
  assert.ok(handle.attributes.has('transform'));
  drawn.destroy();
});

test('unknown versions and names are refused', () => {
  assert.throws(() => createMotion({ ...bell, version: 2 as 1 }), /version 2/);
  assert.throws(() => createMotion(bell).to('gone', 0), /no state "gone"/);
});

test('the engine is one file without imports', () => {
  assert.doesNotMatch(fs.readFileSync(new URL('../src/motion/motion-art.ts', import.meta.url), 'utf8'), /^\s*import\b|\bimport\(/m);
});
