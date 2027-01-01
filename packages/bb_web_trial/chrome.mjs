// chrome.mjs: a folder on a local port, and a headless Chrome of its own, told it
// has a mouse, to look at it with. Both end with close().
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { spawn } from 'node:child_process';

const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.png': 'image/png', '.webp': 'image/webp' };
const chromes = [process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe', '/usr/bin/google-chrome', '/usr/bin/chromium'];
/** [value] as it may stand in a script. */
export const code = (value) => JSON.stringify(value).replace(/[<>\u2028\u2029]/g, (c) => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0'));
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

export async function serve(dir) {
  const root = path.resolve(dir) + path.sep;
  const server = http.createServer((q, r) => {
    const file = path.resolve(root, '.' + decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html'));
    if (!file.startsWith(root)) { r.writeHead(404); r.end(); return; }
    fs.readFile(file, (e, b) => { const zip = !e && /\.(html|js|css|json|svg)$/.test(file) && (q.headers['accept-encoding'] ?? '').includes('gzip'); r.writeHead(e ? 404 : 200, { 'content-type': types[path.extname(file)] ?? 'application/octet-stream', ...(zip && { 'content-encoding': 'gzip' }) }); r.end(zip ? zlib.gzipSync(b) : b); });
  });
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  return { url: `http://127.0.0.1:${server.address().port}/`, close: () => server.close() };
}

export async function chrome() {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'webc-'));
  const child = spawn(chromes.find((c) => c && fs.existsSync(c)), ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`, '--no-first-run', '--disable-gpu', '--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--disable-background-timer-throttling', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  // Whatever ends the script ends its browser.
  const end = () => child.kill();
  process.once('exit', end);
  for (const sign of ['SIGINT', 'SIGTERM']) process.once(sign, () => process.exit(1));
  const address = await new Promise((r, no) => {
    let s = '';
    child.stderr.on('data', (d) => { s += d; const m = s.match(/ws:\/\/\S+/); if (m) r(m[0]); });
    setTimeout(() => no(new Error('Chrome did not start: ' + s.slice(0, 300))), 30000).unref();
  });
  const ws = new WebSocket(address);
  await new Promise((r) => { ws.onopen = r; });
  let id = 0;
  const waits = new Map(), pages = new Map(), ears = new Map();
  ws.onmessage = (m) => {
    const d = JSON.parse(m.data);
    if (d.id) { const answer = waits.get(d.id); waits.delete(d.id); if (typeof answer === 'function') answer(d); return; }
    const ear = ears.get(d.sessionId + d.method);
    if (typeof ear === 'function') ear(d.params);
    const log = pages.get(d.sessionId);
    if (d.method === 'Runtime.exceptionThrown') log?.push('exception: ' + (d.params.exceptionDetails.exception?.description ?? d.params.exceptionDetails.text).slice(0, 600));
    if (d.method === 'Runtime.consoleAPICalled') log?.push(`${d.params.type}: ` + d.params.args.map((a) => a.value ?? a.description).join(' ').slice(0, 600));
    if (d.method === 'Log.entryAdded') log?.push('log: ' + d.params.entry.text + ' ' + (d.params.entry.url ?? ''));
  };
  const raw = (method, params, sessionId) => new Promise((ok, no) => {
    const mine = ++id, late = setTimeout(() => no(new Error(`${method}: no answer`)), 25000);
    waits.set(mine, ({ error, result }) => { clearTimeout(late); error ? no(new Error(JSON.stringify(error))) : ok(result); });
    ws.send(JSON.stringify({ id: mine, method, params, sessionId }));
  });

  /** A tab of [width] by [height]; under 700 wide it is a phone with touch. */
  async function page({ width = 1440, height = 900, dark = false, still = false, script = true, forced = false, phone = width < 700, scale = 1 } = {}) {
    const { targetId } = await raw('Target.createTarget', { url: 'about:blank', newWindow: true });
    const { sessionId } = await raw('Target.attachToTarget', { targetId, flatten: true });
    const send = (m, p = {}) => raw(m, p, sessionId), log = [];
    pages.set(sessionId, log);
    for (const d of ['Page', 'Runtime', 'Log', 'Accessibility', 'DOM']) await send(`${d}.enable`);
    await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: scale, mobile: phone });
    if (phone) {
      await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
      await send('Emulation.setUserAgentOverride', { userAgent: 'Mozilla/5.0 (Linux; Android 16; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Mobile Safari/537.36', platform: 'Linux armv81' });
    }
    if (!script) await send('Emulation.setScriptExecutionDisabled', { value: true });
    await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: dark ? 'dark' : 'light' }, { name: 'prefers-reduced-motion', value: still ? 'reduce' : 'no-preference' }, ...(forced ? [{ name: 'forced-colors', value: 'active' }] : [])] });
    const js = async (expression) => {
      const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true, userGesture: true });
      if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
      return r.result.value;
    };
    const mouse = (type, x, y, more = {}) => send('Input.dispatchMouseEvent', { type, x, y, ...more });
    const codes = { PageDown: 34, Backspace: 8, Tab: 9, Enter: 13, ' ': 32, Escape: 27, ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Home: 36, End: 35 };
    return {
      send, js, log, phone, mouse,
      /** Holds back every request whose address fits [pattern]. */
      hold: async (pattern) => {
        const ids = [];
        let first;
        const paused = new Promise((r) => (first = r));
        ears.set(sessionId + 'Fetch.requestPaused', ({ requestId }) => { ids.push(requestId); first(); });
        await send('Fetch.enable', { patterns: [{ urlPattern: pattern }] });
        return { paused, release: async () => { for (const requestId of ids.splice(0)) await send('Fetch.continueRequest', { requestId }); await send('Fetch.disable'); } };
      },
      /** Calls [fn] for every event [method] of this tab. */
      on: (method, fn) => ears.set(sessionId + method, fn),
      /** Opens [url]; [there] is a selector to wait for before [wait] starts. */
      go: async (url, wait = 1500, there) => {
        await send('Page.navigate', { url });
        for (let i = 0; there && i < 200 && !(await js(`!!document.querySelector(${JSON.stringify(there)})`).catch(() => false)); i++) await sleep(100);
        // On a busy PC the page's own code can take longer than any fixed wait.
        for (let i = 0; i < 300 && (await js('document.readyState').catch(() => '')) !== 'complete'; i++) await sleep(50);
        await sleep(wait);
      },
      size: (w, h, s = 1) => send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: s, mobile: phone }),
      shot: async (file, full = true) => {
        const h = full ? Math.min(await js('Math.max(innerHeight, document.scrollingElement.scrollHeight)'), 6000) : height;
        const { data } = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: full, clip: { x: 0, y: 0, width, height: h, scale: 1 } });
        const bytes = Buffer.from(data, 'base64');
        if (file) fs.writeFileSync(file, bytes);
        return { data, height: h };
      },
      key: async (key, modifiers = 0) => {
        const text = key === 'Enter' ? '\r' : key.length === 1 ? key : undefined, p = { key, code: key === ' ' ? 'Space' : key, windowsVirtualKeyCode: codes[key], modifiers };
        await send('Input.dispatchKeyEvent', { type: text ? 'keyDown' : 'rawKeyDown', text, ...p });
        await send('Input.dispatchKeyEvent', { type: 'keyUp', ...p });
        await sleep(120);
      },
      tap: async (x, y, more = {}) => {
        if (phone) {
          await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
          await sleep(40);
          await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
        } else {
          await mouse('mouseMoved', x, y);
          await mouse('mousePressed', x, y, { button: 'left', clickCount: 1, ...more });
          await mouse('mouseReleased', x, y, { button: 'left', clickCount: 1, ...more });
        }
        await sleep(450);
      },
      /** The middle of the first element [selector] finds that contains [text], scrolled to. */
      at: (selector, text = '') => js(`(() => { const e = [...document.querySelectorAll(${code(selector)})].find(e => (e.textContent + '|' + (e.getAttribute('aria-label') ?? '')).includes(${code(text)})); if (!e) throw new Error('nothing for ' + ${code(selector + ' ' + text)}); e.scrollIntoView({block:'center', behavior:'instant'}); const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`),
      /** The accessibility tree as the browser hands it to a screen reader. */
      tree: async () => {
        const { nodes } = await send('Accessibility.getFullAXTree'), by = new Map(nodes.map((n) => [n.nodeId, n])), out = [];
        const props = ['checked', 'disabled', 'expanded', 'level', 'pressed', 'selected', 'invalid', 'url'];
        const walk = (n, d) => {
          const role = n.role?.value, show = !n.ignored && !['none', 'generic', 'InlineTextBox', 'StaticText'].includes(role);
          if (show) out.push({ depth: d, role, name: n.name?.value ?? '', value: n.value?.value, description: n.description?.value, focusable: n.properties?.some((p) => p.name === 'focusable'), ...Object.fromEntries((n.properties ?? []).filter((p) => props.includes(p.name)).map((p) => [p.name, p.value.value])), ...Object.fromEntries((n.properties ?? []).filter((p) => ['valuemin', 'valuemax', 'valuetext', 'live'].includes(p.name)).map((p) => [p.name, p.value.value])) });
          for (const c of n.childIds ?? []) if (by.has(c)) walk(by.get(c), d + (show ? 1 : 0));
        };
        walk(nodes[0], 0);
        return out;
      },
      close: () => raw('Target.closeTarget', { targetId }),
    };
  }
  return { page, close: async () => { await raw('Browser.close', {}).catch(() => {}); await new Promise((r) => { child.exitCode !== null ? r() : child.once('exit', r); setTimeout(() => { child.kill(); r(); }, 3000).unref(); }); ws.close(); await sleep(300); try { fs.rmSync(profile, { recursive: true, force: true }); } catch {} } };
}
