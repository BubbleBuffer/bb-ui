// Works out what the design tool's samples leave out: where the parts of
// lantern.json are while a loop, a change of state and an action run at once,
// and how the chain of lantern-tassel.json swings with a loop that comes in
// slowly. It shares nothing with the two players it tests: springs are
// integrated step by step.
//   node parity/motion/samples.mjs [--check]
import fs from 'node:fs';

const at = (name) => new URL(name, import.meta.url);
const read = (name) => JSON.parse(fs.readFileSync(at(name), 'utf8'));
const art = read('lantern.json');
const channels = ['x', 'y', 'rotate', 'scaleX', 'scaleY', 'opacity', 'drawn'];
const stepsPerSecond = 50_000;

const pose = ({ x = 0, y = 0, rotate = 0, scale = 1, opacity = 1, drawn = 1 } = {}) => [x, y, rotate, ...(Array.isArray(scale) ? scale : [scale, scale]), opacity, drawn];
const target = (state, part) => pose(art.states[state].set?.[part]);

/** Every channel of `part` at the times `ts`, from its equation of motion. */
function springs(part, start, changes, ts) {
  const x = target(start, part);
  const v = x.map(() => 0);
  let to = { goal: [...x], spring: art.enter.spring };
  const starts = [];
  for (const { at, state } of changes) {
    const { enter } = art.states[state];
    const time = at + (enter?.parts?.[part]?.delay ?? 0);
    // A start that has not come when the next change does is dropped.
    while (starts.length && starts.at(-1).time > at) starts.pop();
    starts.push({ time, goal: target(state, part), spring: enter?.spring ?? art.enter.spring });
  }
  const out = [];
  for (let n = 0; out.length < ts.length; n++) {
    const now = n / stepsPerSecond;
    while (starts.length && starts[0].time <= now + 1e-9) to = starts.shift();
    if (now + 1e-9 >= ts[out.length]) out.push([...x]);
    const { stiffness, damping, mass } = to.spring;
    for (let c = 0; c < x.length; c++) {
      const share = c >= 5;
      const k = share ? stiffness * 3 : stiffness;
      const d = share ? 2 * Math.sqrt(k * mass) : damping;
      const force = (place, speed) => (-k * (place - to.goal[c]) - d * speed) / mass;
      const h = 1 / stepsPerSecond;
      const half = v[c] + (force(x[c], v[c]) * h) / 2;
      const middle = x[c] + (v[c] * h) / 2;
      x[c] += half * h;
      v[c] += force(middle, half) * h;
    }
  }
  return out;
}

const curves = { linear: null, 'ease-in': [0.42, 1], 'ease-out': [0, 0.58], 'ease-in-out': [0.42, 0.58] };
function eased(name, share) {
  if (!curves[name]) return share;
  // Walks along the curve until it is at `share`.
  const [a, b] = curves[name];
  const x = (t) => 3 * a * t * (1 - t) ** 2 + 3 * b * t * t * (1 - t) + t ** 3;
  let t = 0;
  for (let step = 0.1; step > 1e-12; step /= 10) while (t + step <= 1 && x(t + step) <= share) t += step;
  return 3 * t * t - 2 * t ** 3;
}
function keyed(keys, t) {
  if (!keys) return pose();
  const next = keys.findIndex((k) => k.t > t);
  if (next < 0) return pose(keys.at(-1));
  const [a, b] = [keys[next - 1], keys[next]];
  const share = eased(a.easing ?? 'ease-in-out', (t - a.t) / (b.t - a.t));
  return pose(a).map((from, c) => from + (pose(b)[c] - from) * share);
}

const cases = [
  {
    name: 'loop-state-and-action',
    start: 'off',
    changes: [
      { at: 0, loop: 'sway' },
      { at: 0.1, state: 'lit' },
      { at: 0.25, action: 'flare' },
      { at: 0.4, state: 'off' },
      { at: 0.44, state: 'lit' },
      { at: 1.4, loop: null },
    ],
  },
];
const smooth = (x) => { const s = Math.min(1, Math.max(0, x)); return s * s * (3 - 2 * s); };
const round = (n) => Number(n.toFixed(6)) || 0;
for (const run of cases) {
  const ts = Array.from({ length: 51 }, (_, i) => round(i * 0.03));
  const last = (kind, t) => run.changes.filter((c) => kind in c && c.at <= t + 1e-9).at(-1);
  const rows = Object.fromEntries(art.parts.map(({ id }) => [id, springs(id, run.start, run.changes.filter((c) => c.state), ts)]));
  // Whole loops only: none here ends before it is all there.
  const loops = run.changes.filter((c) => 'loop' in c).map((c, i, all) => ({ ...c, end: all[i + 1]?.at ?? Infinity }));
  run.samples = ts.map((t, i) => ({
    t,
    parts: Object.fromEntries(
      art.parts.map(({ id }) => {
        const values = rows[id][i];
        const add = (more) => more.forEach((v, c) => (values[c] = c < 3 ? values[c] + v : values[c] * v));
        const action = last('action', t);
        if (action) add(keyed(art.actions[action.action].parts[id], Math.min(1, (t - action.at) / art.actions[action.action].duration)));
        for (const { loop, at, end } of loops) {
          if (!loop || t < at) continue;
          // It comes in from its start and goes out from its end, each in a quarter of a second.
          const share = smooth((t - at) / 0.25) * (1 - smooth((t - end) / 0.25));
          add(keyed(art.loops[loop].parts[id], ((t - at) / art.loops[loop].duration) % 1).map((v, c) => (c < 3 ? share * v : 1 + share * (v - 1))));
        }
        return [id, Object.fromEntries(channels.map((name, c) => [name, round(values[c])]))];
      }),
    ),
  }));
}

const line = (o) => JSON.stringify(o);
const together = `{"version":1,"name":"lantern","tolerance":0.002,"cases":[${cases
  .map(({ samples, ...run }) => `\n{${line(run).slice(1, -1)},"samples":[\n${samples.map(line).join(',\n')}\n]}`)
  .join(',')}\n]}\n`;

/** The angles of a chain that a loop swings from time 0 on. */
function swing({ joints, stiffness, ratio }, { duration, chains }, id, ts) {
  const angles = Array(joints).fill(0);
  const speeds = [...angles];
  const bend = (t) => {
    const keys = chains[id];
    const next = keys.findIndex((k) => k.t > t);
    const [a, b] = [keys[next - 1], keys[next]];
    return a.bend + (b.bend - a.bend) * eased(a.easing ?? 'ease-in-out', (t - a.t) / (b.t - a.t));
  };
  // A chain moves in steps of 1/480 s.
  let n = 0;
  return ts.map((t) => {
    for (; (n + 1) / 480 <= t + 1e-9; n++) {
      const now = n / 480;
      const goal = smooth(now / 0.25) * bend((now / duration) % 1);
      const pulls = angles.map((angle, i) => stiffness * ((i ? angles[i - 1] : goal) - angle) - 2 * ratio * Math.sqrt(stiffness) * speeds[i]);
      pulls.forEach((pull, i) => (angles[i] += (speeds[i] += pull / 480) / 480));
    }
    return angles.map(round);
  });
}
const tassel = read('lantern-tassel.json');
const swung = read('lantern-tassel.samples.json');
for (const { chain, loop, samples } of swung.chains) {
  if (!loop) continue;
  const angles = swing(tassel.chains.find((c) => c.id === chain), tassel.loops[loop], chain, samples.map((s) => s.t));
  samples.forEach((s, i) => (s.angles = angles[i]));
}

for (const [file, text] of [['lantern.together.samples.json', together], ['lantern-tassel.samples.json', `${JSON.stringify(swung, null, 2)}\n`]]) {
  if (!process.argv.includes('--check')) fs.writeFileSync(at(file), text);
  else if (fs.readFileSync(at(file), 'utf8').replaceAll('\r\n', '\n') !== text) {
    console.error(`${file} is stale: run node parity/motion/samples.mjs`);
    process.exit(1);
  }
}
