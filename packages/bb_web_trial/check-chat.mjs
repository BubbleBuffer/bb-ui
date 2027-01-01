// The chat page in numbers, run by check.mjs: its size, what one message and
// one letter cost, what attaching and loading do, what a person does before the
// script runs, and what a rebuild leaves alone.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { sleep } from './chrome.mjs';

// A list mounts the rows near the view, with empty boxes for the others, and
// says how many it has.
const rowsOf = (list) => `${list}.querySelectorAll(':scope > :not([data-space])')`;
const counted = `Number(document.querySelector('[data-list]').dataset.count)`;

// Before any script of the page: what changes under #app, long tasks, and the
// time from an event's arrival until everything it asked for is done.
const watch = `
  window.probe = { added: 0, removed: 0, blocking: 0, longest: 0, ms: null, records: [] };
  new PerformanceObserver((list) => {
    for (const e of list.getEntries()) {
      probe.blocking += Math.max(0, e.duration - 50);
      probe.longest = Math.max(probe.longest, e.duration);
    }
  }).observe({ type: 'longtask', buffered: true });
  const elements = (nodes) => [...nodes].reduce((n, e) => n + (e.nodeType === 1 ? 1 + e.querySelectorAll('*').length : 0), 0);
  window.take = (records) => {
    for (const m of records) {
      probe.added += elements(m.addedNodes);
      probe.removed += elements(m.removedNodes);
      probe.records.push(m);
    }
  };
  document.addEventListener('readystatechange', () => {
    if (document.readyState !== 'interactive') return;
    window.watcher = new MutationObserver(take);
    watcher.observe(document.getElementById('app'), { subtree: true, childList: true, attributes: true, characterData: true });
  });
  let from = 0;
  for (const type of ['click', 'input']) {
    addEventListener(type, () => (from = performance.now()), true);
    addEventListener(type, () => queueMicrotask(() => (probe.ms = performance.now() - from)));
  }`;

const result = `(() => {
  take(watcher.takeRecords());
  const list = document.querySelector('[data-list]');
  const now = new Set(${rowsOf('list')});
  const touched = new Set(), elements = new Set();
  for (const m of probe.records) {
    let e = m.target.nodeType === 1 ? m.target : m.target.parentElement;
    elements.add(e);
    while (e && e.parentElement !== list) e = e.parentElement;
    if (e && rows.has(e) && now.has(e)) touched.add(e);
  }
  return {
    ms: probe.ms, added: probe.added, removed: probe.removed, touched: elements.size,
    rowsAdded: [...now].filter((r) => !rows.has(r)).length,
    rowsRemoved: [...rows].filter((r) => !now.has(r)).length,
    otherRows: touched.size,
  };
})()`;

// Starts a measurement: forgets what changed and notes the rows there are.
const reset = `(() => {
  take(watcher.takeRecords());
  Object.assign(probe, { added: 0, removed: 0, ms: null, records: [] });
  window.rows = new Set(${rowsOf(`document.querySelector('[data-list]')`)});
})()`;

// Resolves after the frame that shows what the last click or letter asked for.
const shown = `new Promise((done) => {
  const wait = () => (probe.ms == null ? setTimeout(wait, 1) : requestAnimationFrame(() => setTimeout(done)));
  wait();
})`;

const ready = async (tab) => {
  for (let i = 0; i < 600 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
};

// Every element under #app as it looks: where it is and how it is drawn. Of a
// list, only the rows in view: which others are mounted depends on how the
// list got there.
const looks = `[...document.querySelectorAll('#app *')].filter((e) => {
  const list = e.parentElement.closest('[data-list]');
  if (!list) return true;
  let row = e;
  while (row.parentElement !== list) row = row.parentElement;
  const view = list.getBoundingClientRect(), box = row.getBoundingClientRect();
  return !row.hasAttribute('data-space') && box.bottom > view.top && box.top < view.bottom;
}).map((e) => {
  const s = getComputedStyle(e), r = e.getBoundingClientRect();
  // With no box of its own, only what it hands down shows.
  if (s.display === 'contents') return [e.tagName, s.display, s.color, s.fontSize, s.fontWeight, s.visibility].join(' ');
  return [e.tagName, ...[r.x, r.y, r.width, r.height].map(Math.round), s.display, s.position, s.color, s.backgroundColor,
    s.borderColor, s.clipPath, s.fontSize, s.fontWeight, s.flexGrow, s.padding, s.margin, s.visibility, s.opacity, s.transform].join(' ');
})`;

const median = (values) => {
  const s = [...values].sort((a, b) => a - b);
  return (s[(s.length - 1) >> 1] + s[s.length >> 1]) / 2;
};

export async function checkChat({ out, server, browser, pictures }) {
  let failed = 0;
  const check = (ok, what, detail = '') => {
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${detail && ` (${detail})`}`);
  };
  const url = `${server.url}chat/index.html`;
  const composer = 'textarea', filter = 'input';

  const open = async ({ slow = true, width = 390, dark = false } = {}) => {
    const tab = await browser.page({ width, height: 800, dark });
    await tab.send('Page.addScriptToEvaluateOnNewDocument', { source: watch });
    if (slow) await tab.send('Emulation.setCPUThrottlingRate', { rate: 4 });
    return tab;
  };
  const press = async (tab, selector, text = '') => {
    const [x, y] = await tab.at(selector, text);
    await tab.tap(x, y);
  };
  const focus = async (tab, selector) => {
    await press(tab, selector);
    await sleep(200);
  };
  const type = (tab, text) => tab.send('Input.insertText', { text });

  console.log('\nchat, 390 px, CPU 4 times slower, touch, median of 10 (least-most)');
  const runs = { load: [], send: [], composer: [], filter: [] };
  let attached;
  for (let i = 0; i < 10; i++) {
    const tab = await open();
    await tab.send('Performance.enable');
    const busy = async () => Object.fromEntries((await tab.send('Performance.getMetrics')).metrics.map((m) => [m.name, m.value * 1000]));
    await tab.go(url, 0);
    await ready(tab);
    await sleep(500);
    runs.load.push(await tab.js('({ blocking: probe.blocking, longest: probe.longest })'));
    attached ??= await tab.js('(take(watcher.takeRecords()), { added: probe.added, removed: probe.removed, records: probe.records.length })');
    const measure = async (name, act) => {
      await tab.js(reset);
      const from = await busy();
      await act();
      await tab.js(shown);
      const to = await busy();
      const r = await tab.js(result);
      r.script = to.ScriptDuration - from.ScriptDuration;
      r.style = to.RecalcStyleDuration - from.RecalcStyleDuration;
      r.layout = to.LayoutDuration - from.LayoutDuration;
      r.frame = r.script + r.style + r.layout;
      runs[name].push(r);
      await sleep(400);
    };
    await focus(tab, composer);
    await measure('composer', () => type(tab, 'e'));
    const [x, y] = await tab.at('button', 'Send');
    await measure('send', async () => {
      await tab.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
      await tab.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    });
    await sleep(900);
    await focus(tab, filter);
    await measure('filter', () => type(tab, 'e'));
    if (i === 0) check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
    await tab.close();
  }

  const spread = (name, key) => {
    const all = runs[name].map((r) => r[key] ?? NaN);
    return { mid: median(all), text: `${median(all).toFixed(1)} (${Math.min(...all).toFixed(1)}-${Math.max(...all).toFixed(1)})` };
  };
  check(attached.added === 0 && attached.removed === 0, 'attaching replaces no element', JSON.stringify(attached));
  console.log(`     loading: blocking ${spread('load', 'blocking').text} ms, longest task ${spread('load', 'longest').text} ms`);
  // About twice what a busy PC measures: these limits catch a step back, they
  // are not the goal.
  check(spread('load', 'blocking').mid < 800, 'loading blocks under 800 ms in total', `${spread('load', 'blocking').mid.toFixed(0)} ms`);
  check(spread('load', 'longest').mid <= 600, 'no task while loading is over 600 ms', `${spread('load', 'longest').mid.toFixed(0)} ms`);
  for (const [name, label] of [['send', 'one message appended to 200'], ['composer', 'one letter in the composer'], ['filter', 'one letter in the filter']]) {
    const m = Object.fromEntries(['added', 'removed', 'touched', 'rowsAdded', 'rowsRemoved', 'otherRows'].map((k) => [k, spread(name, k).mid]));
    console.log(`     ${label}: ${spread(name, 'ms').text} ms from the event to done; script ${spread(name, 'script').text}, style ${spread(name, 'style').text}, layout ${spread(name, 'layout').text}, together ${spread(name, 'frame').text} ms; elements added ${m.added}, removed ${m.removed}, touched ${m.touched}; rows added ${m.rowsAdded}, removed ${m.rowsRemoved}, others touched ${m.otherRows}`);
    if (name === 'send') {
      // Rows that are now far above go.
      check(m.rowsAdded === 1 && m.otherRows === 0, 'a message adds one row and touches no other');
      check(spread(name, 'script').mid < 100, 'a message takes under 100 ms of script', `${spread(name, 'script').mid.toFixed(1)} ms`);
      check(spread(name, 'frame').mid < 150, 'a message takes under 150 ms of script, style and layout', `${spread(name, 'frame').mid.toFixed(1)} ms`);
    }
    if (name === 'composer') check(spread(name, 'ms').mid < 5, 'a letter in the composer stays cheap', `${spread(name, 'ms').mid.toFixed(1)} ms`);
    if (name === 'filter') check(spread(name, 'ms').mid < 100, 'a letter in the filter takes under 100 ms', `${spread(name, 'ms').mid.toFixed(1)} ms`);
  }

  console.log('\nchat, pressed and typed before the script runs');
  for (const slow of [false, true]) {
    const tab = await open({ slow, width: slow ? 390 : 1200 });
    const held = await tab.hold('*/chat.????????????.js');
    await tab.send('Page.navigate', { url });
    await held.paused;
    for (let i = 0; i < 200 && !(await tab.js('!!document.querySelector("textarea")').catch(() => false)); i++) await sleep(100);
    await sleep(500);
    await focus(tab, composer);
    await type(tab, 'typed early');
    await press(tab, 'button', 'Send');
    await focus(tab, filter);
    await type(tab, 'ok');
    const before = await tab.js(`({ rows: ${counted}, ready: document.getElementById('app').hasAttribute('data-ready') })`);
    await held.release();
    await sleep(slow ? 3000 : 1800);
    const after = await tab.js(`(() => {
      const list = document.querySelector('[data-list]');
      return { rows: ${counted}, composer: document.querySelector('textarea').value,
        filter: document.querySelector('input').value,
        sent: list.textContent.includes('typed early'),
        ok: [...${rowsOf('list')}].every((r) => r.textContent.toLowerCase().includes('ok')) };
    })()`);
    const what = slow ? '390 px, 4 times slower' : '1200 px';
    check(!before.ready, `${what}: the page is used before the script`);
    check(after.filter === 'ok' && after.ok, `${what}: the early filter text stays and filters`, `filter "${after.filter}", ${after.rows} rows`);
    check(after.composer === '', `${what}: the early press on Send sends the early text`, `composer "${after.composer}", ${before.rows} rows before`);
    check(tab.log.length === 0, `${what}: no console errors or warnings`, tab.log.join(' / '));
    await tab.close();
  }

  // An icon inside a button, and a menu item, which also closes its menu.
  {
    const tab = await open({ slow: false, width: 1200 });
    const held = await tab.hold('*/chat.????????????.js');
    await tab.send('Page.navigate', { url });
    await held.paused;
    for (let i = 0; i < 200 && !(await tab.js('!!document.querySelector("textarea")').catch(() => false)); i++) await sleep(100);
    await sleep(500);
    await press(tab, '[data-list] > :nth-last-child(2) button[aria-label="Remove message"]');
    await press(tab, 'button', 'Everyone');
    await press(tab, '[popover] button', 'Answers');
    await held.release();
    await sleep(1800);
    const rows = await tab.js(counted);
    check(rows === 99, 'the early press on an icon removes and the early menu choice filters', `${rows} of 99 rows`);
    check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
    await tab.close();
  }

  console.log('\nchat, rebuilt under the reader');
  {
    const tab = await open({ slow: false, width: 1200 });
    await tab.go(url, 0);
    await ready(tab);
    const field = () => tab.js(`(() => { const f = document.querySelector('textarea'); return { value: f.value, from: f.selectionStart, to: f.selectionEnd, focused: document.activeElement === f, same: f === window.field, rows: ${counted} }; })()`);
    const undo = () => tab.send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: 'z', code: 'KeyZ', windowsVirtualKeyCode: 90, modifiers: 2, commands: ['undo'] });
    // The answer to a message rebuilds the chat a moment later.
    const send = async () => {
      await focus(tab, composer);
      await type(tab, 'first');
      await press(tab, 'button', 'Send');
      await tab.js('window.field = document.querySelector("textarea")');
    };
    await send();
    await type(tab, 'hello');
    await tab.js('document.querySelector("textarea").setSelectionRange(1, 3)');
    const before = await field();
    await sleep(900);
    const after = await field();
    await undo();
    const undone = await field();
    check(after.rows === before.rows + 1 && after.value === 'hello' && after.from === 1 && after.to === 3 && after.focused && after.same, 'the field keeps its caret and selection through a rebuild', JSON.stringify(after));
    check(undone.value === '', 'and what was typed can still be undone', `"${undone.value}"`);

    await send();
    await tab.js(`window.composing = []; for (const t of ['compositionstart', 'compositionend']) field.addEventListener(t, () => composing.push(t));`);
    const compose = (text) => tab.send('Input.imeSetComposition', { text, selectionStart: text.length, selectionEnd: text.length });
    const rows = (await field()).rows;
    await compose('にほ');
    await sleep(900);
    const amid = await field();
    await compose('にほん');
    await type(tab, '日本');
    const composed = await field(), events = await tab.js('composing.join()');
    check(amid.rows === rows + 1 && composed.value === '日本' && events === 'compositionstart,compositionend', 'composed input goes on through a rebuild', `"${composed.value}", ${events}`);
    check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
    await tab.close();
  }

  // Dark and back, wide and back: each as a page loaded that way looks.
  for (const [name, page] of [['chat', url], ['card', `${server.url}kit/index.html`]]) {
    const load = async (width, dark) => {
      const tab = await browser.page({ width, height: 800, dark, still: true, phone: false });
      await tab.go(page, 0);
      await ready(tab);
      await sleep(600);
      return tab;
    };
    const tab = await load(390, false);
    for (const [what, width, dark] of [['dark', 390, true], ['light again', 390, false], ['1200 px wide', 1200, false], ['390 px again', 390, false]]) {
      await tab.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: dark ? 'dark' : 'light' }, { name: 'prefers-reduced-motion', value: 'reduce' }] });
      await tab.size(width, 800);
      await sleep(900);
      const fresh = await load(width, dark);
      const here = await tab.js(looks), there = await fresh.js(looks);
      await fresh.close();
      const at = here.findIndex((e, i) => e !== there[i]);
      const differ = here.filter((e, i) => e !== there[i]).length;
      check(here.length === there.length && differ === 0, `the ${name}, ${what}, looks as loaded that way`, differ || here.length !== there.length ? `${differ} of ${here.length}/${there.length} differ, first: ${here[at]} | ${there[at]}` : '');
    }
    check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
    await tab.close();
  }

  if (pictures) {
    fs.mkdirSync(pictures, { recursive: true });
    for (const width of [390, 1200]) {
      for (const dark of [false, true]) {
        const tab = await open({ slow: false, width, dark });
        await tab.go(url, 1500);
        await tab.shot(path.join(pictures, `chat-${width}-${dark ? 'dark' : 'light'}.png`), false);
        await tab.close();
      }
    }
  }

  const bytes = fs.readFileSync(path.join(out, 'chat/index.html'));
  console.log(`chat/index.html ${bytes.length} bytes, ${zlib.gzipSync(bytes, { level: 9 }).length} gzip -9`);
  return failed;
}
