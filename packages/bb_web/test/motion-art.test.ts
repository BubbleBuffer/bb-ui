import assert from 'node:assert/strict';
import fs from 'node:fs';
import { test } from 'node:test';
import { bell, copyCheck } from '../src/motion/arts.ts';
import { createMotion, type ArtSpring } from '../src/motion/motion-art.ts';

const part = (art: typeof copyCheck, id: string) => art.parts.findIndex((p) => p.id === id);
const front = part(copyCheck, 'front');
const mark = part(copyCheck, 'mark');
const [x, , , sx, , opacity, drawn] = [0, 1, 2, 3, 4, 5, 6] as const;

/** The same spring in small steps, to compare the formula with. */
function stepped({ stiffness, damping, mass }: ArtSpring, from: number, target: number, time: number): number {
  const dt = 1e-5;
  let place = from;
  let speed = 0;
  for (let t = 0; t < time; t += dt) {
    speed += ((-stiffness * (place - target) - damping * speed) / mass) * dt;
    place += speed * dt;
  }
  return place;
}

test('parts follow their springs after their delays', () => {
  const m = createMotion(copyCheck);
  m.to('done', 10);
  const { values } = m.at(10.1);
  const spring = copyCheck.enter.spring;
  const near = (a: number, b: number) => assert.ok(Math.abs(a - b) < 2e-3, `${a} is not ${b}`);
  near(values[front]![x], stepped(spring, 0, -3, 0.1));
  near(values[mark]![sx], stepped(spring, 0.5, 1, 0.03));
  const stiffness = spring.stiffness * 3;
  near(values[front]![opacity], stepped({ mass: 1, stiffness, damping: 2 * Math.sqrt(stiffness) }, 1, 0, 0.1));
  assert.deepEqual(m.at(12), { values: createMotion(copyCheck, 'done').at(0).values, moving: false });
});

test('a move turned around halfway keeps its place, and drops what was waiting', () => {
  const m = createMotion(copyCheck);
  m.to('done', 0);
  const before = m.at(0.05).values;
  m.to('rest', 0.05);
  assert.deepEqual(m.at(0.05).values, before);
  // The front sheet waits, so it still goes the old way; the mark never starts.
  assert.ok(m.at(0.06).values[front]![x] < before[front]![x]);
  for (let t = 0.06; t < 1; t += 0.01) assert.equal(m.at(t).values[mark]![drawn], 0);
  assert.equal(m.at(2).moving, false);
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

test('unknown versions and names are refused', () => {
  assert.throws(() => createMotion({ ...bell, version: 2 as 1 }), /version 2/);
  assert.throws(() => createMotion(bell).to('gone', 0), /no state "gone"/);
});

test('the engine is one file without imports', () => {
  assert.doesNotMatch(fs.readFileSync(new URL('../src/motion/motion-art.ts', import.meta.url), 'utf8'), /^\s*import\b|\bimport\(/m);
});
