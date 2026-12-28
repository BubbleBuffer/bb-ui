import assert from 'node:assert/strict';
import { test } from 'node:test';
import { cats, createMascot, petted, poses, seated, way, type Mascot, type MascotPose, type Stance } from '../src/mascots/mascots.ts';
import { page } from './page.ts';

test('all files have what the poses, the hands and the eyes need', async () => {
  for (const name of Object.keys(cats) as Mascot[]) {
    const art = await cats[name].art();
    for (const { state, loop, sided } of [...Object.values<Stance>(poses), petted, seated]) {
      for (const side of sided ? ['', '-right'] : ['']) {
        assert.ok(art.states[state + side], `${name}: ${state}${side}`);
        assert.ok(loop === null || art.loops![loop + side], `${name}: ${loop}${side}`);
      }
    }
    for (const action of ['tap', 'trick', 'happy']) assert.ok(art.actions![action], `${name}: ${action}`);
    for (const part of ['look-left', 'look-left-glint', 'look-right', 'look-right-glint']) assert.ok(art.parts.some((p) => p.id === part), `${name}: ${part}`);
    // The light line around them bends with them.
    for (const [chain, line] of [['tail', 'glow-tail-rim'], ['ear-l', 'glow-rim-l'], ['ear-r', 'glow-rim-r']]) {
      assert.ok(art.chains!.find((c) => c.id === chain)!.parts.includes(line!), `${name}: ${line}`);
    }
  }
});

test('it gets from pose to pose as a cat does', () => {
  const stops = (from: Stance, was: boolean, to: MascotPose, right: boolean) =>
    way(from, was, poses[to], right).map(({ stance, right, hold }) => `${stance.state}${stance.sided ? (right ? ' right' : ' left') : ''} ${stance.loop} ${hold}`);
  for (const [from, was, to, right, want] of [
    ['asleep', false, 'sitting', false, ['drowsy calm 0.8', 'rest idle 0']],
    ['asleep', false, 'walking', false, ['stand left side-idle 0.45', 'stand left walk 0']],
    ['sitting', false, 'walking', true, ['seat right side-idle 0.2', 'stand right side-idle 0.22', 'stand right walk 0']],
    ['walking', true, 'walking', false, ['stand right side-idle 0.17', 'stand left side-idle 0.23', 'stand left walk 0']],
    ['walking', true, 'standing', true, ['stand right side-idle 0']],
    ['walking', true, 'sitting', true, ['stand right side-idle 0.22', 'seat right side-idle 0.52', 'rest idle 0']],
    ['standing', false, 'asleep', false, ['asleep asleep 0']],
    ['peeking', false, 'sitting', false, ['rest idle 0']],
  ] as [MascotPose, boolean, MascotPose, boolean, string[]][]) assert.deepEqual(stops(poses[from], was, to, right), want, `${from} to ${to}`);
});

test('asked to, it says the name of the one shown', () => {
  const host = page().element();
  const cat = createMascot(host as unknown as HTMLElement, { label: true });
  const name = () => (host.children[0] as typeof host).attributes.get('aria-label');
  assert.equal(name(), 'Bubbles');
  cat.mascot = 'baron';
  assert.equal(name(), 'Baron');
  cat.mascot = 'lilbub';
  assert.equal(name(), 'LilBub');
  cat.destroy();
});

test('it walks to a place, unless something comes in between', async () => {
  const { setting, frames, frame, element } = page();
  const host = element();
  const cat = createMascot(host as unknown as HTMLElement);
  await cat.ready;
  const box = host.children[0] as ReturnType<typeof element>;
  const x = () => Number(/-?[\d.]+/.exec(box.style.transform)?.[0] ?? 0);
  const run = (n: number) => {
    for (let i = 0; i < n; i++) frame();
  };

  const there = cat.walkTo(300);
  run(400);
  assert.equal(await there, true);
  assert.ok(Math.abs(x() - 300) < 2, `${x()}`);
  assert.deepEqual([cat.facing, cat.pose], ['right', 'sitting']);

  const back = cat.walkTo(0);
  run(100);
  cat.pose = 'asleep';
  assert.equal(await back, false);
  run(60);
  const stopped = x();
  assert.ok(stopped > 5 && stopped < 295, `${stopped}`);
  run(60);
  assert.equal(x(), stopped);

  setting.matches = true;
  assert.equal(await cat.walkTo(40), true);
  assert.equal(x(), 40);
  cat.destroy();
  assert.equal(frames.length, 0);
});
