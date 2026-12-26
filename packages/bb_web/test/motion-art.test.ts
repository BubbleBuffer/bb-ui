import assert from 'node:assert/strict';
import fs from 'node:fs';
import { test } from 'node:test';
import * as arts from '../src/generated/motions.ts';
import { createMotion, type MotionArt } from '../src/motion/motion-art.ts';

const { bell } = arts;
const channels = ['x', 'y', 'rotate', 'scaleX', 'scaleY', 'opacity', 'drawn'] as const;

interface Samples {
  tolerance: number;
  cases: {
    name: string;
    start: string;
    tolerance?: Partial<Record<(typeof channels)[number], number>>;
    changes: ({ at: number } & ({ state: string } | { action: string }))[];
    samples: { t: number; parts: Record<string, Partial<Record<(typeof channels)[number], number>>> }[];
  }[];
}

test('states and actions move as the shared samples say', () => {
  for (const art of Object.values<MotionArt>(arts)) {
    const file = new URL(`../../../parity/icons/${art.name}.samples.json`, import.meta.url);
    const { tolerance, cases } = JSON.parse(fs.readFileSync(file, 'utf8')) as Samples;
    assert.ok(cases.length > 0);
    for (const run of cases) {
      const m = createMotion(art, run.start);
      const waiting = [...run.changes];
      for (const { t, parts } of run.samples) {
        while (waiting[0] && waiting[0].at <= t) {
          const change = waiting.shift()!;
          if ('action' in change) m.play(change.action, change.at);
          else m.to(change.state, change.at);
        }
        const { values } = m.at(t);
        for (const [id, want] of Object.entries(parts)) {
          const row = values[art.parts.findIndex((p) => p.id === id)]!;
          channels.forEach((channel, i) => {
            const value = want[channel];
            const room = run.tolerance?.[channel] ?? tolerance;
            if (value !== undefined) assert.ok(Math.abs(row[i]! - value) <= room, `${art.name}: ${run.name}, ${t} s, ${id} ${channel}: ${row[i]} is not ${value}`);
          });
        }
      }
      assert.equal(m.at(3).moving, false);
    }
  }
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
