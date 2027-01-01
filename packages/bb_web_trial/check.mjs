// Checks the built card in a headless Chrome with real pointer events:
//
//   node check.mjs <out folder> [picture folder] [page of today to stand beside it]
//
// The out folder is the build's; the pictures are of the card at 390 and 1200
// wide, light and dark.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { checkChat } from './check-chat.mjs';
import { chrome, serve, sleep } from './chrome.mjs';

const [out, pictures, today] = process.argv.slice(2);
if (!out) throw new Error('usage: node check.mjs <out folder> [picture folder] [today.html]');

let failed = 0;
const check = (ok, what, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${detail && ` (${detail})`}`);
};

// Watches, before any script of the page runs, what attaching does to the
// page and how often a new frame is asked for.
const watch = `
  window.seen = { added: 0, removed: 0, texts: 0, attributes: 0, frames: 0 };
  const soon = window.queueMicrotask.bind(window);
  window.queueMicrotask = (run) => { seen.frames++; soon(run); };
  document.addEventListener('readystatechange', () => {
    if (document.readyState !== 'interactive') return;
    window.watcher = new MutationObserver((all) => {
      for (const m of all) {
        if (m.target.closest?.('#app') == null && m.target.parentElement?.closest('#app') == null) continue;
        if (m.type === 'attributes') seen.attributes++;
        else if (m.type === 'characterData') seen.texts++;
        else for (const [list, key] of [[m.addedNodes, 'added'], [m.removedNodes, 'removed']])
          for (const n of list) n.nodeType === 1 ? seen[key]++ : seen.texts++;
      }
    });
    watcher.observe(document.getElementById('app'), { subtree: true, childList: true, attributes: true, characterData: true });
  });`;

/** What the card shows, read from the page. */
const state = `(() => {
  const app = document.getElementById('app');
  const button = (name) => [...app.querySelectorAll('button')].find((b) => b.textContent.startsWith(name) || b.getAttribute('aria-label') === name);
  const press = button('Press') ?? button('Pressed');
  const range = app.querySelector('input[type=range]');
  const sw = app.querySelector('[role=switch]');
  const paint = (e) => [...e.querySelectorAll('span,div')].map((s) => { const c = getComputedStyle(s); return c.backgroundColor + c.clipPath + c.top + c.bottom + c.transform + c.display; }).join('|') + getComputedStyle(e).transform;
  return {
    label: press.textContent,
    colour: app.querySelector('[role=radio][aria-checked=true]')?.getAttribute('aria-label'),
    accent: paint(press),
    value: range.value,
    spoken: range.getAttribute('aria-valuetext'),
    night: sw.getAttribute('aria-checked'),
    card: [...app.querySelectorAll('[role=radiogroup]')].map((g) => getComputedStyle(g).getPropertyValue('--bgPrimary'))[0],
    corners: paint(app.querySelector('[data-eased]')).slice(0, 2000),
  };
})()`;

const server = await serve(out);
const browser = await chrome();

async function open({ width, dark = false, slow = false, hold = '' }) {
  const tab = await browser.page({ width, height: 900, dark });
  await tab.send('Page.addScriptToEvaluateOnNewDocument', { source: watch });
  if (slow) await tab.send('Emulation.setCPUThrottlingRate', { rate: 4 });
  let release = null;
  if (hold) {
    const held = await tab.hold(hold);
    await tab.send('Page.navigate', { url: `${server.url}kit/` });
    await held.paused;
    for (let i = 0; i < 100 && !(await tab.js('!!document.querySelector("#app button")').catch(() => false)); i++) await sleep(100);
    await sleep(300);
    release = async () => {
      await held.release();
      await sleep(slow ? 2500 : 1200);
    };
  } else {
    await tab.go(`${server.url}kit/`, slow ? 2500 : 800);
  }
  const read = () => tab.js(state);
  const press = async (selector, text) => {
    const [x, y] = await tab.at(selector, text);
    await tab.tap(x, y);
    if (slow) await sleep(600);
  };
  return { tab, read, press, release };
}

for (const { width, slow } of [{ width: 1200, slow: false }, { width: 390, slow: true }]) {
  console.log(`\n${width} px${slow ? ', CPU 4 times slower, touch' : ''}`);
  const { tab, read, press } = await open({ width, slow });
  const seen = await tab.js('({ ...seen })');
  check(seen.added === 0 && seen.removed === 0, 'attaching adds and removes no element', JSON.stringify(seen));
  const start = await read();

  await press('button', 'Press me');
  await press('button', 'Pressed');
  check((await read()).label === 'Pressed 2×', 'the first button counts each press', (await read()).label);

  await press('[role=radio]', 'Blue');
  let now = await read();
  check(now.colour === 'Blue' && now.accent !== start.accent, 'a colour is chosen and recolours the button', now.colour);

  // A press near the end of the track, then the keys.
  const [x, y, w] = await tab.js(`(() => { const r = document.querySelector('input[type=range]'); r.scrollIntoView({ block: 'center' }); const b = r.getBoundingClientRect(); return [b.x, b.y + b.height / 2, b.width]; })()`);
  await tab.tap(x + w * 0.1, y);
  if (slow) await sleep(600);
  now = await read();
  check(Number(now.value) < 5 && now.spoken === now.value && now.corners !== start.corners, 'a press on the slider moves it and reshapes the corners', `value ${now.value}`);
  if (!tab.phone) {
    const before = Number(now.value);
    await tab.key('ArrowRight');
    await sleep(300);
    now = await read();
    check(Number(now.value) === before + 1, 'an arrow key moves the slider one step', `${before} to ${now.value}`);
    await tab.mouse('mouseMoved', x + w * 0.2, y);
    await tab.mouse('mousePressed', x + w * 0.2, y, { button: 'left', clickCount: 1 });
    await tab.mouse('mouseMoved', x + w * 0.8, y, { button: 'left', buttons: 1 });
    await tab.mouse('mouseReleased', x + w * 0.8, y, { button: 'left', clickCount: 1 });
    await sleep(300);
    now = await read();
    check(Number(now.value) > 13, 'the slider drags', `value ${now.value}`);
  }

  await press('[role=switch]', 'Night');
  now = await read();
  check(now.night === 'true' && now.card !== start.card, 'the switch turns the card dark', `--bgPrimary ${start.card} to ${now.card}`);
  await press('span', 'Night');
  now = await read();
  check(now.night === 'false', 'a press on the name "Night" flips the switch too', now.night);
  await press('[role=switch]', 'Night');

  await press('button', 'Reset');
  now = await read();
  const same = ['label', 'colour', 'value', 'night', 'accent', 'card'].filter((k) => now[k] !== start[k]);
  check(same.length === 0, 'reset puts every control back', same.map((k) => `${k} is ${now[k]}`).join(', '));

  if (!tab.phone) {
    await tab.mouse('mouseMoved', 5, 5);
    await sleep(400);
    for (const [name, selector, text] of [['button', 'button', 'Reset'], ['slider', 'input[type=range]', ''], ['switch', '[role=switch]', 'Night'], ['colour', '[role=radio]', 'Green']]) {
      const [hx, hy] = await tab.at(selector, text);
      const look = `(() => { const e = [...document.querySelectorAll('${selector}')].find((e) => (e.textContent + e.getAttribute('aria-label')).includes('${text}')); const box = e.tagName === 'INPUT' ? e.parentElement : e; return [...box.querySelectorAll('span')].map((s) => { const c = getComputedStyle(s); return c.backgroundColor + c.top; }).join('|') + getComputedStyle(box).transform; })()`;
      // A control that changed builds its other states at the first contact.
      await tab.mouse('mouseMoved', hx, hy);
      await sleep(350);
      await tab.mouse('mouseMoved', 5, 5);
      await sleep(350);
      const rest = await tab.js(look);
      const frames = await tab.js('seen.frames');
      await tab.mouse('mouseMoved', hx, hy);
      await sleep(350);
      const over = await tab.js(look);
      const rebuilt = (await tab.js('seen.frames')) - frames;
      // Some controls of the kit look the same under a pointer.
      const expected = name === 'button' || name === 'slider';
      check(rebuilt === 0 && (!expected || over !== rest), `hover over the ${name}: ${over === rest ? 'same look' : 'another look'}, ${rebuilt} rebuilds`);
    }
    const frames = await tab.js('seen.frames');
    await press('button', 'Press me');
    check((await tab.js('seen.frames')) > frames, 'a press does ask for a rebuild (the counter counts)');
    await tab.key('Tab');
    const ring = await tab.js(`(() => { const e = document.activeElement; return e.tagName + ' ' + [...e.querySelectorAll('span')].some((s) => s.parentElement === e && getComputedStyle(s).display !== 'none'); })()`);
    check(ring === 'BUTTON true', 'the keyboard shows a focus ring', ring);
  }
  check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
  await tab.close();
}

// A press made while the script is still on its way.
for (const { width, slow } of [{ width: 1200, slow: false }, { width: 390, slow: true }]) {
  console.log(`\n${width} px, pressed while the script is on its way${slow ? ', CPU 4 times slower' : ''}`);
  const { tab, read, press, release } = await open({ width, slow, hold: '*/kit.????????????.js' });
  check(!(await tab.js('document.getElementById("app").hasAttribute("data-ready")')) && (await read()).label === 'Press me', 'the page is shown before the script');
  await press('button', 'Press me');
  await press('[role=radio]', 'Pink');
  await release();
  const now = await read();
  check(now.label === 'Pressed 1×', 'the early press counts once', now.label);
  check(now.colour === 'Pink', 'the early colour press counts', now.colour);
  check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
  await tab.close();
}

if (pictures) {
  fs.mkdirSync(pictures, { recursive: true });
  const old = today ? await serve(path.dirname(today)) : null;
  for (const [name, url] of [['card', `${server.url}kit/`], ...(old ? [['today', old.url + path.basename(today)]] : [])]) {
    for (const width of [390, 1200]) {
      for (const dark of [false, true]) {
        const tab = await browser.page({ width, height: 900, dark });
        await tab.go(url, 1200);
        await tab.shot(path.join(pictures, `${name}-${width}-${dark ? 'dark' : 'light'}.png`));
        await tab.close();
      }
    }
  }
  old?.close();
}

if (fs.existsSync(path.join(out, 'chat/index.html'))) failed += await checkChat({ out, server, browser, pictures });

await browser.close();
server.close();

console.log('');
for (const name of ['kit', 'chat']) {
  for (const [, file] of fs.readFileSync(path.join(out, name, 'index.html'), 'utf8').matchAll(/href="\.\.\/([^"]+)" as="script"/g)) {
    const script = fs.readFileSync(path.join(out, file));
    console.log(`${name}: ${file} ${script.length} bytes, ${zlib.gzipSync(script, { level: 9 }).length} gzip -9`);
  }
}
console.log(failed ? `${failed} checks failed` : 'all checks passed');
process.exit(failed ? 1 : 0);
