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

const roleOf = { button: 'button', textbox: 'textbox', searchbox: 'textbox', dialog: 'dialog', StaticText: 'text' };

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
      if (['button', 'textbox', 'searchbox'].includes(p.role?.value)) return true;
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
        const el = this.nodeType === 3 ? this.parentElement : this;
        const range = document.createRange();
        let r;
        if (this.nodeType === 3) { range.selectNodeContents(this); r = range.getBoundingClientRect(); } else r = el.getBoundingClientRect();
        const round = (n) => Math.round(n * 10) / 10;
        return { id: el.id || el.getAttribute('data-intent') || null, password: el instanceof HTMLInputElement && el.type === 'password',
          rect: [round(r.left), round(r.top), round(r.width), round(r.height)], text: this.nodeType === 3 ? this.textContent : null };
      }`,
    });
    const info = result.value;
    if (role === 'text' && !String(node.name?.value ?? '').trim()) continue;
    const entry = { role };
    const control = role === 'button' || role === 'textbox';
    if (control && info.id) entry.id = info.id;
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
    out.push(entry);
  }
  return out;
}

async function frame(page, cdp, state, name, theme, shotPath) {
  await settle(page);
  const log = await page.evaluate(() => window.bbParity.drain());
  const sem = await semantics(page, cdp);
  const paint = await page.evaluate(extractPaint, { skip: ['stage'] });
  const abs = path.join(outDir, shotPath);
  fs.mkdirSync(path.dirname(abs), { recursive: true });
  await page.screenshot({ path: abs });
  return { frame: name, theme, log, semantics: sem, paint, shot: shotPath.replaceAll('\\', '/') };
}

const keyName = { Space: 'Space' };

async function step(page, s) {
  const [kind, arg] = Object.entries(s)[0];
  const target = async (key) => {
    const found = await page.evaluate(findControl, key);
    if (!found) throw new Error(`No control ${key}`);
    return found;
  };
  switch (kind) {
    case 'tap': {
      const c = await target(arg);
      await page.mouse.click(c.x, c.y);
      break;
    }
    case 'tapAt':
      await page.mouse.click(arg[0], arg[1]);
      break;
    case 'hover': {
      if (arg === null) await page.mouse.move(-20, -20);
      else {
        const c = await target(arg);
        await page.mouse.move(c.x, c.y);
      }
      break;
    }
    case 'press': {
      const c = await target(arg);
      await page.mouse.move(c.x, c.y);
      await page.mouse.down();
      break;
    }
    case 'release':
      await page.mouse.up();
      break;
    case 'type': {
      const [key, text] = arg;
      const c = await target(key);
      await page.mouse.click(c.x, c.y);
      await page.keyboard.press('Control+A');
      if (text === '') await page.keyboard.press('Backspace');
      else await page.keyboard.insertText(text);
      break;
    }
    case 'key':
      await page.keyboard.press(keyName[arg] ?? arg);
      break;
    case 'wait':
      await page.waitForTimeout(arg);
      break;
    default:
      throw new Error(`Unknown step ${kind}`);
  }
}

async function main() {
  const server = await createServer({ root, server: { host: '127.0.0.1', port: 0, strictPort: false }, logLevel: 'error' });
  await server.listen();
  const address = server.httpServer.address();
  const url = `http://127.0.0.1:${address.port}/parity/index.html`;
  const browser = await chromium.launch({ headless: true });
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
        const shot = (frameName, theme) => `shots/${scenario.component}/${spec.name}.${theme}.${frameName.replace(':', '-')}.png`;
        try {
          for (const theme of themes) {
            await page.mouse.move(-20, -20);
            await page.evaluate(([s, t]) => window.bbParity.mount(s, t), [spec, theme]);
            frames.push(await frame(page, cdp, null, 'start', theme, shot('start', theme)));
          }
          const first = themes[0];
          await page.mouse.move(-20, -20);
          await page.evaluate(([s, t]) => window.bbParity.mount(s, t), [spec, first]);
          await settle(page);
          let n = 0;
          for (const s of spec.steps ?? []) {
            n++;
            await step(page, s);
            const name = `${n}:${Object.keys(s)[0]}`;
            frames.push(await frame(page, cdp, null, name, first, shot(name, first)));
          }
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
