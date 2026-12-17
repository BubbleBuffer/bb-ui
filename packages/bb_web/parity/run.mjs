// Plays the parity scenarios (../../parity/scenarios) in headless Chromium
// against the parity page and writes a recording in the format of
// parity/README.md to build/parity/. Usage: node parity/run.mjs [--only Name] [--out dir]
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';
import { createServer } from 'vite';
import { extractPaint, findControl } from './extract.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const args = process.argv.slice(2);
const option = (name) => {
  const i = args.indexOf(name);
  return i >= 0 ? args[i + 1] : undefined;
};
const only = option('--only');
const outDir = path.resolve(option('--out') ?? path.join(root, 'build/parity'));
const scenarioDir = path.resolve(root, '../../parity/scenarios');
const allThemes = ['light', 'dark', 'touch', 'pawth', 'pawth-dark'];

const roleOf = {
  button: 'button', textbox: 'textbox', searchbox: 'textbox', dialog: 'dialog', StaticText: 'text',
  tab: 'tab', tablist: 'tablist', separator: 'separator',
};

/** Waits until fonts are loaded and no animation or transition runs. */
async function settle(page) {
  await page.evaluate(async () => {
    await document.fonts.ready;
    const frame = () => new Promise((r) => requestAnimationFrame(() => r()));
    for (let i = 0; i < 400; i++) {
      await frame();
      await frame();
      if (document.getAnimations().length === 0) return;
    }
  });
}

/** What a screen reader would stop at, from Chromium's accessibility tree. */
async function semantics(page, cdp) {
  const { nodes } = await cdp.send('Accessibility.getFullAXTree');
  const out = [];
  const byId = new Map(nodes.map((n) => [n.nodeId, n]));
  // Text inside a control is read as the control's name, not on its own.
  const insideControl = (n) => {
    for (let p = byId.get(n.parentId); p; p = byId.get(p.parentId)) {
      if (['button', 'textbox', 'searchbox', 'tab'].includes(p.role?.value)) return true;
    }
    return false;
  };
  for (const node of nodes) {
    const role = roleOf[node.role?.value];
    if (!role || node.ignored || node.backendDOMNodeId === undefined) continue;
    if (role === 'text' && insideControl(node)) continue;
    const props = Object.fromEntries((node.properties ?? []).map((p) => [p.name, p.value?.value]));
    const { object } = await cdp.send('DOM.resolveNode', { backendNodeId: node.backendDOMNodeId });
    const { result } = await cdp.send('Runtime.callFunctionOn', {
      objectId: object.objectId,
      returnByValue: true,
      functionDeclaration: `function () {
        const own = this.nodeType === 3 ? this.parentElement : this;
        // Text of a control that is plain text (disabled) belongs to that control: its id and box.
        const el = this.nodeType === 3 ? own.closest('[data-intent][id]') ?? own : own;
        let r;
        const px = (v) => parseFloat(v) || 0;
        if (this.nodeType === 3 && !el.id) {
          // A text's node is its paragraph: the content box of the nearest block around it (Flutter's Text box).
          let block = own;
          while (block.parentElement && getComputedStyle(block).display === 'inline') block = block.parentElement;
          const b = block.getBoundingClientRect();
          const cs = getComputedStyle(block);
          r = { left: b.left + px(cs.borderLeftWidth) + px(cs.paddingLeft), top: b.top + px(cs.borderTopWidth) + px(cs.paddingTop),
            width: b.width - px(cs.borderLeftWidth) - px(cs.borderRightWidth) - px(cs.paddingLeft) - px(cs.paddingRight),
            height: b.height - px(cs.borderTopWidth) - px(cs.borderBottomWidth) - px(cs.paddingTop) - px(cs.paddingBottom) };
        } else r = el.getBoundingClientRect();
        const round = (n) => Math.round(n * 10) / 10;
        // The AX tree does not list nodes in reading order; the document does.
        const order = [...document.querySelectorAll('*')].indexOf(own);
        return { order, id: el.id || null, password: el instanceof HTMLInputElement && el.type === 'password',
          rect: [round(r.left), round(r.top), round(r.width), round(r.height)], text: this.nodeType === 3 ? this.textContent : null };
      }`,
    });
    const info = result.value;
    if (['text', 'tablist', 'separator'].includes(role) && !String(node.name?.value ?? '').trim()) continue;
    const entry = { role };
    const control = role === 'button' || role === 'textbox' || role === 'tab';
    if ((control || role === 'text') && info.id) entry.id = info.id;
    if (node.name?.value) entry.label = String(node.name.value);
    if (role === 'textbox') {
      if (info.password) entry.obscured = true;
      else entry.value = String(node.value?.value ?? '');
    }
    if (props.selected !== undefined) entry.selected = props.selected;
    if (control) {
      entry.enabled = !props.disabled;
      entry.focused = props.focused === true;
    }
    entry.rect = info.rect;
    out.push({ entry, order: info.order });
  }
  return out.map((o, i) => [o, i]).sort((a, b) => a[0].order - b[0].order || a[1] - b[1]).map(([o]) => o.entry);
}

async function frame(page, cdp, state, name, theme, shotPath) {
  // A route that closes under a resting pointer changes what is hovered without a mouse event; Chromium finds out on a timer, so say it now.
  await settle(page);
  await page.waitForFunction(() => !document.querySelector('[data-closing]'));
  if (page.lastMouse) await page.mouse.move(page.lastMouse.x, page.lastMouse.y);
  await settle(page);
  const log = await page.evaluate(() => window.bbParity.drain());
  const sem = await semantics(page, cdp);
  const paint = await page.evaluate(extractPaint, { skip: ['stage'] });
  const abs = path.join(outDir, shotPath);
  fs.mkdirSync(path.dirname(abs), { recursive: true });
  await page.screenshot({ path: abs });
  return { frame: name, theme, log, semantics: sem, paint, shot: shotPath.replaceAll('\\', '/') };
}

/** Runs one step and returns its name for the frame, as the Flutter recorder names it. */
async function step(page, s) {
  const [kind, arg] = Object.entries(s)[0];
  const target = async (key) => {
    const found = await page.evaluate(findControl, key);
    if (!found) throw new Error(`No control ${key}`);
    await page.evaluate((k) => window.bbParity.point(k), key);
    return found;
  };
  switch (kind) {
    case 'tap': {
      const c = await target(arg);
      await page.mouse.move(c.x, c.y);
      await page.mouse.down();
      await page.mouse.up();
      return `tap ${arg}`;
    }
    case 'tapAt':
      await page.evaluate(() => window.bbParity.point(null));
      await page.mouse.move(arg[0], arg[1]);
      await page.mouse.down();
      await page.mouse.up();
      return `tapAt ${arg[0]},${arg[1]}`;
    case 'hover': {
      if (arg === null) {
        await page.evaluate(() => window.bbParity.point(null));
        await page.mouse.move(-10, -10);
      } else {
        const c = await target(arg);
        await page.mouse.move(c.x, c.y);
      }
      return `hover ${arg ?? 'off'}`;
    }
    case 'press': {
      const c = await target(arg);
      await page.mouse.move(c.x, c.y);
      await page.mouse.down();
      await page.waitForTimeout(150);
      return `press ${arg}`;
    }
    case 'release':
      await page.mouse.up();
      return 'release';
    case 'type': {
      const [key, text] = arg;
      await target(key);
      // The Flutter recorder enters text without a pointer: focus the field, leave the mouse where it is.
      await page.evaluate((k) => document.getElementById(k)?.focus(), key);
      await page.keyboard.press('Control+A');
      if (text === '') await page.keyboard.press('Backspace');
      else await page.keyboard.insertText(text);
      return `type ${key}`;
    }
    case 'key':
      await page.evaluate(() => {
        window.bbParity.point(null);
        // With nothing focused Flutter's Tab starts at the first control; Chromium would continue from the last click. Reset its starting point.
        if (document.activeElement === document.body) {
          getSelection()?.removeAllRanges();
          document.body.tabIndex = -1;
          document.body.focus();
          document.body.removeAttribute('tabindex');
        }
      });
      await page.keyboard.press(arg);
      return `key ${arg}`;
    case 'wait':
      await page.waitForTimeout(arg);
      return `wait ${arg}`;
    default:
      throw new Error(`Unknown step ${kind}`);
  }
}

async function main() {
  fs.rmSync(outDir, { recursive: true, force: true });
  const server = await createServer({ root, server: { host: '127.0.0.1', port: 0, strictPort: false }, logLevel: 'error' });
  await server.listen();
  const address = server.httpServer.address();
  const url = `http://127.0.0.1:${address.port}/parity/index.html`;
  // On Linux, Chromium's font hinting rounds every letter to whole pixels; Flutter's does not.
  const browser = await chromium.launch({ headless: true, args: ['--font-render-hinting=none', '--enable-font-subpixel-positioning'] });
  let failed = false;
  try {
    const files = fs.readdirSync(scenarioDir).filter((f) => f.endsWith('.json')).sort();
    for (const file of files) {
      const scenario = JSON.parse(fs.readFileSync(path.join(scenarioDir, file), 'utf8'));
      if (only && scenario.component !== only) continue;
      const recording = { component: scenario.component, cases: {} };
      for (const spec of scenario.cases) {
        const [w, h] = spec.stage ?? [400, 300];
        const context = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
        const page = await context.newPage();
        const move = page.mouse.move.bind(page.mouse);
        page.mouse.move = (x, y, o) => ((page.lastMouse = { x, y }), move(x, y, o));
        page.on('pageerror', (e) => console.error(`${scenario.component}/${spec.name}: ${e.message}`));
        await page.addInitScript(() => {
          addEventListener('DOMContentLoaded', () => {
            const style = document.createElement('style');
            style.textContent = '*{caret-color:transparent!important}';
            document.head.append(style);
          });
        });
        await page.goto(url);
        await page.waitForFunction(() => window.bbParity);
        const cdp = await context.newCDPSession(page);
        await cdp.send('Accessibility.enable');
        await cdp.send('DOM.enable');
        const themes = spec.themes ?? allThemes;
        const frames = [];
        const shot = (frameName, theme) => `shots/${scenario.component}/${spec.name}.${theme}.${frameName.replace(/[^A-Za-z0-9._-]+/g, '-')}.png`;
        try {
          const starts = [];
          const stepFrames = [];
          for (let i = 0; i < themes.length; i++) {
            // The pointer stays where the steps left it, as in the Flutter recorder.
            if (i === 0) await page.mouse.move(-10, -10);
            await page.evaluate(([s, t]) => window.bbParity.mount(s, t), [spec, themes[i]]);
            starts.push(await frame(page, cdp, null, 'start', themes[i], shot('start', themes[i])));
            if (i > 0) continue;
            for (const [n, s] of (spec.steps ?? []).entries()) {
              const name = `${n + 1}:${await step(page, s)}`;
              stepFrames.push(await frame(page, cdp, null, name, themes[0], shot(name, themes[0])));
            }
          }
          frames.push(...starts, ...stepFrames);
        } catch (e) {
          failed = true;
          console.error(`${scenario.component}/${spec.name}: ${e.stack ?? e}`);
        }
        recording.cases[spec.name] = frames;
        await context.close();
      }
      fs.mkdirSync(outDir, { recursive: true });
      fs.writeFileSync(path.join(outDir, `${scenario.component}.json`), JSON.stringify(recording, null, 2) + '\n');
      console.log(`${scenario.component}: ${Object.values(recording.cases).reduce((n, f) => n + f.length, 0)} frames`);
    }
  } finally {
    await browser.close();
    await server.close();
  }
  if (failed) process.exitCode = 1;
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
