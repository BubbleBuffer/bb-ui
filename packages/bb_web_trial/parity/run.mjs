// Plays the scenario of every web part (parity/compared.json of the build) on
// the built web pages and compares the recording with the Flutter one, with the comparison and the
// tolerances of parity/README.md:
//
//   node parity/run.mjs <out folder> --reference <Flutter recording> [--recording dir]
//
// It needs pngjs (packages/bb_web has it). Exit code 1 when something differs.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { chrome, serve, sleep, code } from '../chrome.mjs';
import { extractPaint } from '../../bb_web/parity/extract.mjs';
import { paintOf, find } from './read.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(here, '../../..');
const [out, ...args] = process.argv.slice(2);
const option = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const reference = option('--reference');
if (!out || !reference) throw new Error('usage: node parity/run.mjs <out folder> --reference <dir> [--recording dir]');
const recordingDir = path.resolve(option('--recording', path.join(out, 'parity-recording')));
const compared = JSON.parse(fs.readFileSync(path.join(out, 'parity/compared.json'), 'utf8'));
const allThemes = ['light', 'dark', 'touch', 'pawth', 'pawth-dark'];
// A switch, a link, a box that is ticked and an item of a menu are each a button
// to the Flutter recorder, and so is a slider, which has a tap there. A picture
// a group and a progress bar that have a name are each a text.
const controls = ['button', 'switch', 'link', 'checkbox', 'radio', 'menuitem', 'menuitemradio', 'menuitemcheckbox', 'slider', 'textbox', 'searchbox', 'DisclosureTriangle'];
const roleOf = Object.fromEntries(controls.map((r) => [r, r.endsWith('box') && r !== 'checkbox' ? 'textbox' : 'button']));
Object.assign(roleOf, { StaticText: 'text', image: 'text', group: 'text', navigation: 'text', progressbar: 'text' });

/** As in packages/bb_web/parity/run.mjs: what a screen reader would stop at. */
async function semantics(page) {
  const { nodes } = await page.send('Accessibility.getFullAXTree');
  const list = [];
  const byId = new Map(nodes.map((n) => [n.nodeId, n]));
  const insideControl = (n) => {
    for (let p = byId.get(n.parentId); p; p = byId.get(p.parentId)) {
      if (controls.includes(p.role?.value)) return true;
    }
    return false;
  };
  for (const node of nodes) {
    let role = roleOf[node.role?.value];
    // Flutter's slider that takes nothing has no tap either: it is a text.
    const off = node.role?.value === 'slider' && node.properties?.some((p) => p.name === 'disabled' && p.value?.value);
    if (off) role = 'text';
    if (!role || node.ignored || node.backendDOMNodeId === undefined) continue;
    if (role === 'text' && (insideControl(node) || !String(node.name?.value ?? '').trim())) continue;
    const props = Object.fromEntries((node.properties ?? []).map((p) => [p.name, p.value?.value]));
    const { object } = await page.send('DOM.resolveNode', { backendNodeId: node.backendDOMNodeId });
    const { result } = await page.send('Runtime.callFunctionOn', {
      objectId: object.objectId,
      returnByValue: true,
      functionDeclaration: `function () {
        const own = this.nodeType === 3 ? this.parentElement : this;
        // A control's rect is its hit area, which a ::before may make larger.
        let r = own.getBoundingClientRect();
        const reach = getComputedStyle(own, '::before');
        // A reach that takes no room is not part of Flutter's box.
        if (reach.content !== 'none' && reach.position === 'absolute' && !own.hasAttribute('data-reach')) {
          const width = Math.max(r.width, parseFloat(reach.width)), height = Math.max(r.height, parseFloat(reach.height));
          r = new DOMRect(r.left - (width - r.width) / 2, r.top - (height - r.height) / 2, width, height);
        }
        // A heading's id is where links lead, not the name Flutter gives a node.
        // A text that is all of a marked element carries its name.
        const marked = own.closest('[data-id]');
        const id = marked && marked.textContent === own.textContent ? marked.dataset.id : own.matches('input, textarea') ? own.id : '';
        const round = (n) => Math.round(n * 10) / 10;
        // What is scrolled or cut out of sight is not there, and the rest is as
        // large as it shows, as in the Flutter recorder.
        let [left, top, right, bottom] = [r.left, r.top, r.right, r.bottom];
        // Flutter's box of a link among words is 4 px larger on every side.
        const among = own.tagName === 'A' && getComputedStyle(own).display === 'inline';
        // Words in a line fill its height, as a paragraph of Flutter's does.
        if (!among && getComputedStyle(own).display === 'inline' && own.getClientRects().length) {
          const half = (parseFloat(getComputedStyle(own).lineHeight) - own.getClientRects()[0].height) / 2;
          if (half > 0) [top, bottom] = [top - half, bottom + half];
        }
        if (among) [left, top, right, bottom] = [left - 4, top - 4, right + 4, bottom + 4];
        for (let e = own.parentElement; e && e !== document.body; e = e.parentElement) {
          const s = getComputedStyle(e);
          if (s.overflowX === 'visible' && s.overflowY === 'visible') continue;
          const c = e.getBoundingClientRect();
          [left, top, right, bottom] = [Math.max(left, c.left), Math.max(top, c.top), Math.min(right, c.right), Math.min(bottom, c.bottom)];
        }
        // The paragraph a run of words is part of.
        let block = own;
        while (block.parentElement && /^(inline|inline-block|contents)$/.test(getComputedStyle(block).display)) block = block.parentElement;
        const all = [...document.querySelectorAll('*')];
        return { order: all.indexOf(own), block: all.indexOf(block), id: id || null,
          // The web says "selected" of a button as pressed or current, which the tree has no property for.
          selected: own.hasAttribute('aria-pressed') ? own.getAttribute('aria-pressed') === 'true'
            : own.hasAttribute('aria-current') ? own.getAttribute('aria-current') !== 'false' : null,
          // What has no box of its own, as a group laid out as its parent, is not there.
          paragraph: ((p) => [p.left, p.top, p.width, p.height].map(round))(block.getBoundingClientRect()),
          hidden: !own.getClientRects().length || r.width > 0 && r.height > 0 && (right <= left || bottom <= top),
          rect: [round(left), round(top), round(right - left), round(bottom - top)] };
      }`,
    });
    const info = result.value;
    if (info.hidden) continue;
    const entry = { role };
    const control = role !== 'text';
    if (info.id) entry.id = info.id;
    if (node.name?.value) entry.label = String(node.name.value);
    if (role === 'textbox') entry.value = String(node.value?.value ?? '');
    const selected = props.selected ?? info.selected;
    if (selected != null) entry.selected = selected;
    if (control) {
      entry.enabled = !props.disabled;
      entry.focused = props.focused === true;
    }
    if (off) entry.enabled = false;
    entry.rect = info.rect;
    list.push({ entry, order: info.order, block: node.role.value === 'StaticText' ? info.block : null, paragraph: info.paragraph });
  }
  // A paragraph in several styles is one to Flutter, and read as one.
  const whole = [];
  for (const node of list.sort((a, b) => a.order - b.order)) {
    const before = whole.at(-1);
    if (node.block === null || before?.block !== node.block) {
      whole.push(node);
      continue;
    }
    // Flutter's box of it is the paragraph's own.
    before.entry.label += node.entry.label;
    before.entry.rect = node.paragraph;
  }
  return whole.map(({ entry }) => entry);
}

async function settle(page) {
  await page.js(`(async () => {
    await document.fonts.ready;
    const frame = () => new Promise((r) => requestAnimationFrame(() => r()));
    for (let i = 0; i < 400; i++) {
      await frame();
      await frame();
      // Only what runs by the clock moves by itself: a scroll view's is driven
      // by where it is scrolled to.
      const timed = document.getAnimations().filter((a) => a.timeline === document.timeline);
      // What turns for ever is pictured where it starts, the same every run.
      for (const a of timed) if (a.effect.getTiming().iterations === Infinity) { a.pause(); a.currentTime = 0; }
      if (timed.every((a) => a.playState !== 'running')) return;
    }
  })()`);
}

async function frame(page, run, name, theme, at) {
  await settle(page);
  // What opens under a resting pointer changes what is hovered without a mouse
  // event; Chromium finds out on a timer, so say it now.
  await page.mouse('mouseMoved', at.x, at.y, { button: at.down ? 'left' : 'none', buttons: at.down ? 1 : 0 });
  await settle(page);
  const shot = `shots/${run.component}/${run.spec.name}.${theme}.${name.replace(/[^A-Za-z0-9._-]+/g, '-')}.png`;
  const log = page.log.splice(0).filter((l) => l.startsWith('log: ')).map((l) => l.slice(5));
  const sem = await semantics(page);
  const paint = await page.js(`(${paintOf})(${extractPaint})`);
  fs.mkdirSync(path.dirname(path.join(recordingDir, shot)), { recursive: true });
  await page.shot(path.join(recordingDir, shot), false);
  return { frame: name, theme, log, semantics: sem, paint, shot };
}

/** One step, with real input events, and its name as the Flutter recorder names it. */
async function step(page, at, s) {
  const [kind, arg] = Object.entries(s)[0];
  const move = async (x, y, more) => {
    at.x = x;
    at.y = y;
    await page.mouse('mouseMoved', x, y, { button: at.down ? 'left' : 'none', ...more });
  };
  const target = async (key) => {
    const found = await page.js(`(${find})(${JSON.stringify(key)})`);
    if (!found) throw new Error(`No control ${key}`);
    await move(found.x, found.y);
  };
  const button = async (down) => {
    at.down = down;
    await page.mouse(down ? 'mousePressed' : 'mouseReleased', at.x, at.y, { button: 'left', buttons: down ? 1 : 0, clickCount: 1 });
  };
  switch (kind) {
    case 'tap':
      await target(arg);
      await button(true);
      await button(false);
      return `tap ${arg}`;
    // By the stage's own pixels, where there is no control to name.
    case 'tapAt':
      await move(...arg);
      await button(true);
      await button(false);
      return `tapAt ${arg}`;
    case 'pressAt':
      await move(...arg);
      await button(true);
      await sleep(150);
      return `pressAt ${arg}`;
    case 'moveAt':
      await move(...arg);
      return `moveAt ${arg}`;
    case 'wait':
      await sleep(arg);
      return `wait ${arg}`;
    case 'hover':
      if (arg === null) await move(-10, -10);
      else await target(arg);
      return `hover ${arg ?? 'off'}`;
    case 'press':
      await target(arg);
      await button(true);
      await sleep(150);
      return `press ${arg}`;
    case 'release':
      await button(false);
      return 'release';
    case 'type': {
      const [key, text] = arg;
      await page.js(`(() => { const e = document.getElementById(${code(key)}); e.focus(); e.select(); })()`);
      // Typed text replaces the selection, as the recorder's replaces the value.
      if (text === '') await page.key('Backspace');
      else await page.send('Input.insertText', { text });
      return `type ${key}`;
    }
    case 'key': {
      const parts = arg.split('+'), name = parts.pop();
      const held = parts.reduce((bits, m) => bits | { Alt: 1, Ctrl: 2, Meta: 4, Shift: 8 }[m], 0);
      await page.key(name === 'Space' ? ' ' : name, held);
      return `key ${arg}`;
    }
    default:
      throw new Error(`Unknown step ${kind}`);
  }
}

fs.rmSync(recordingDir, { recursive: true, force: true });
fs.mkdirSync(recordingDir, { recursive: true });
const server = await serve(path.resolve(out));
const browser = await chrome();
let broken = false;
// The pages the web refused to build, each by what it said.
const refused = JSON.parse(fs.readFileSync(path.join(out, 'parity/refused.json'), 'utf8'));
const skipped = [];
try {
  for (const component of compared) {
    const scenario = JSON.parse(fs.readFileSync(path.join(repo, 'parity/scenarios', `${component}.json`), 'utf8'));
    const recording = { component, cases: {} };
    for (const spec of scenario.cases) {
      const [width, height] = spec.stage ?? [400, 300];
      const themes = spec.themes ?? allThemes;
      const starts = [], steps = [];
      const at = { x: -10, y: -10, down: false };
      // A case may name a parameter the web refuses: it then has to be refused
      // by that name, and any other refusal is a failure.
      const pages = themes.map((theme) => `${component}.${spec.name}.${theme.startsWith('pawth') ? 'pawth' : 'standard'}`);
      const said = pages.map((p) => refused[p]).find((m) => m !== undefined);
      if (spec.refused !== undefined || said !== undefined) {
        if (said === undefined) {
          broken = true;
          console.log(`${component}/${spec.name}: marked as refused (${spec.refused}), but the web builds it: remove the mark so it is compared`);
        } else if (spec.refused === undefined || !said.includes(spec.refused)) {
          broken = true;
          console.log(`${component}/${spec.name}: the web refuses this case: ${said}`);
        } else {
          console.log(`${component}/${spec.name}: refused, as marked: ${said}`);
        }
        skipped.push([component, spec.name]);
        continue;
      }
      try {
        for (const [i, theme] of themes.entries()) {
          const touch = theme === 'touch';
          const page = await browser.page({ width, height, phone: touch, dark: theme.endsWith('dark'), still: true });
          await page.send('Page.addScriptToEvaluateOnNewDocument', { source: `addEventListener('DOMContentLoaded', () => { const s = document.createElement('style'); s.textContent = '*{caret-color:transparent!important;scrollbar-width:none}'; document.head.append(s); });` });
          await page.go(`${server.url}parity/${component}.${spec.name}.${theme.startsWith('pawth') ? 'pawth' : 'standard'}.html`, 100, '#app > *');
          // The pointer stays where the steps left it, as in the Flutter recorder.
          await page.mouse('mouseMoved', at.x, at.y);
          starts.push(await frame(page, { component, spec }, 'start', theme, at));
          if (i === 0) {
            for (const [n, s] of (spec.steps ?? []).entries()) {
              const name = `${n + 1}:${await step(page, at, s)}`;
              steps.push(await frame(page, { component, spec }, name, theme, at));
            }
          }
          for (const line of page.log) if (line.startsWith('exception')) { console.log(`${component}/${spec.name}: ${line}`); broken = true; }
          await page.close();
        }
      } catch (e) {
        broken = true;
        console.log(`${component}/${spec.name}: ${e.message}`);
      }
      recording.cases[spec.name] = [...starts, ...steps];
    }
    fs.writeFileSync(path.join(recordingDir, `${component}.json`), JSON.stringify(recording, null, 2) + '\n');
  }
} finally {
  await browser.close();
  server.close();
}

// Where the Flutter recording is known to be wrong, or the web differs on
// purpose, a copy is changed by corrections.json, so the web is still held to
// the value there and to the recording everywhere else.
const corrected = path.join(recordingDir, 'reference');
fs.cpSync(path.resolve(reference), corrected, { recursive: true });
// What is refused has nothing to compare with.
for (const [component, name] of skipped) {
  const file = path.join(corrected, `${component}.json`);
  if (!fs.existsSync(file)) continue;
  const recording = JSON.parse(fs.readFileSync(file, 'utf8'));
  delete recording.cases[name];
  fs.writeFileSync(file, JSON.stringify(recording));
}
// A correction that finds nothing is a failure, said beside the comparison.
let stale = false;
for (const fix of JSON.parse(fs.readFileSync(path.join(here, 'corrections.json'), 'utf8'))) {
  const file = path.join(corrected, `${fix.component}.json`);
  const recording = fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : { cases: {} };
  const fade = (hex) => hex.slice(0, 7) + Math.round(parseInt(hex.slice(7), 16) * fix.paint.alpha).toString(16).padStart(2, '0');
  const web = JSON.parse(fs.readFileSync(path.join(recordingDir, `${fix.component}.json`), 'utf8')).cases[fix.case] ?? [];
  let count = 0;
  for (const f of recording.cases[fix.case] ?? []) {
    if (fix.frames && !fix.frames.includes(f.frame) || fix.themes && !fix.themes.includes(f.theme)) continue;
    count++;
    if (fix.log) f.log = fix.log;
    // Names the web says otherwise, each by the one Flutter gives.
    // Nodes the web reads in another order: each goes after the one named.
    for (const [label, after] of Object.entries(fix.after ?? {})) {
      const from = f.semantics.findIndex((n) => n.label === label);
      if (from < 0) continue;
      const [node] = f.semantics.splice(from, 1);
      f.semantics.splice(f.semantics.findIndex((n) => n.label === after) + 1, 0, node);
    }
    // Nodes the web has on purpose and Flutter does not: taken as the web's.
    // Nodes Flutter has and the web has none for, on purpose.
    if (fix.drops) f.semantics = f.semantics.filter((n) => !fix.drops.includes(n.label));
    const shown = web.find((w) => w.frame === f.frame && w.theme === f.theme);
    for (const label of fix.keeps ?? []) {
      const at = shown.semantics.findIndex((n) => n.label === label);
      if (at >= 0) f.semantics.splice(at, 0, shown.semantics[at]);
    }
    // A box that is filled otherwise on purpose, found by its corner.
    for (const entry of fix.fill ? f.paint : []) {
      if (entry.kind === 'box' && entry.fill && String(entry.rect.slice(0, 2)) === String(fix.fill.at)) entry.fill = fix.fill.to;
    }
    for (const node of fix.relabel ? f.semantics : []) node.label = fix.relabel[node.label?.replaceAll('\n', ' ')] ?? node.label;
    for (const entry of fix.relabel ? f.paint : []) if (entry.text) entry.text = fix.relabel[entry.text] ?? entry.text;
    // A border the browser draws at another width.
    for (const entry of fix.borders ? f.paint : []) {
      for (const side of Object.values(entry.borders ?? {})) if (side.width === fix.borders.from) side.width = fix.borders.to;
    }
    // Where a node stands, by its name, where Flutter says it wrongly.
    for (const node of fix.rects ? f.semantics : []) node.rect = fix.rects[node.label] ?? node.rect;
    for (const node of fix.semantics ? f.semantics : []) {
      if (node.role === 'button' && (fix.node === undefined || node.label === fix.node)) Object.assign(node, fix.semantics);
    }
    for (const entry of fix.paint ? f.paint : []) {
      for (const key of ['fill', 'color']) if (entry[key]) entry[key] = fade(entry[key]);
      if (entry.border?.color) entry.border.color = fade(entry.border.color);
    }
  }
  if (!count) {
    console.log(`corrections.json matches no frame: ${fix.component}/${fix.case}`);
    stale = true;
    continue;
  }
  fs.writeFileSync(file, JSON.stringify(recording));
  console.log(`corrected ${fix.component}/${fix.case} (${count} frames): ${fix.why}`);
}

// A case marked open is a difference that is known and not closed yet. It is
// compared by itself and said on every run, and fails once it matches.
const comparer = path.join(repo, 'packages/bb_web/parity/compare.mjs');
let closed = false;
for (const component of compared) {
  const { cases } = JSON.parse(fs.readFileSync(path.join(repo, 'parity/scenarios', `${component}.json`), 'utf8'));
  for (const { name, open } of cases.filter((c) => c.open !== undefined)) {
    const alone = path.join(recordingDir, 'open', `${component}.${name}`);
    const [expected, got] = [[corrected, 'reference'], [recordingDir, 'recording']].map(([from, side]) => {
      const to = path.join(alone, side), file = path.join(from, `${component}.json`);
      const all = JSON.parse(fs.readFileSync(file, 'utf8'));
      fs.cpSync(path.join(from, 'shots'), path.join(to, 'shots'), { recursive: true });
      fs.writeFileSync(path.join(to, `${component}.json`), JSON.stringify({ ...all, cases: { [name]: all.cases[name] } }));
      delete all.cases[name];
      fs.writeFileSync(file, JSON.stringify(all, null, 2) + '\n');
      return to;
    });
    const result = spawnSync(process.execPath, [comparer, '--only', component, '--reference', expected, '--recording', got], { encoding: 'utf8' });
    const differs = /(\d+) differences/.exec(result.stdout)?.[1];
    if (differs) console.log(`${component}/${name}: open, known (${differs} differences): ${open}`);
    else {
      closed = true;
      console.log(`${component}/${name}: marked as open, but ${result.status === 0 ? 'it matches now: remove the mark' : `it was not compared:\n${result.stdout}${result.stderr}`}`);
    }
  }
}

let failed = broken || stale || closed;
for (const component of compared) {
  const result = spawnSync(process.execPath, [comparer, '--only', component, '--reference', corrected, '--recording', recordingDir], { stdio: 'inherit' });
  if (result.status !== 0) failed = true;
}
process.exit(failed ? 1 : 0);
