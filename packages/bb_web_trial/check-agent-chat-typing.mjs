// The composer of the kit's chat, typed into with real keys, mouse and touch.
//
//   node check-agent-chat-typing.mjs <out> [pictures]
//
// <out> is the folder of a build made with --agent-chat. Pictures at 390 and
// 1200 px, light and dark, go into [pictures].
import fs from 'node:fs';
import path from 'node:path';
import { chrome, code, serve, sleep } from './chrome.mjs';

const [out, pictures] = process.argv.slice(2);
let failed = 0;
const check = (ok, what, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${detail && ` (${detail})`}`);
};

const server = await serve(out);
const browser = await chrome();
const url = `${server.url}agent_chat/index.html`;

const box = `document.querySelector('textarea[aria-label="Message to the agent"]')`;
// A list mounts the rows near the view, and says how many it has.
const rows = `Number(document.querySelector('[data-list]').dataset.count)`;
const list = `document.querySelector('[data-list]')`;
const cards = `document.body.textContent.includes('Needs approval') && document.body.textContent.includes('Should a stale figure')`;

async function open(width, more = {}) {
  const tab = await browser.page({ width, height: 800, ...more });
  await tab.go(url, 0);
  for (let i = 0; i < 300 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
  await sleep(800);
  return tab;
}

const field = (tab) => tab.js(`(() => { const t = ${box}; return { value: t.value, start: t.selectionStart, end: t.selectionEnd, height: t.getBoundingClientRect().height, line: parseFloat(getComputedStyle(t).lineHeight), scroll: t.scrollHeight, client: t.clientHeight, top: t.scrollTop, focused: document.activeElement === t, same: t === window.T }; })()`);
const type = async (tab, text) => { for (const c of text) await tab.key(c); };
const put = async (tab, text) => { await tab.send('Input.insertText', { text }); await sleep(120); };
const into = async (tab) => {
  await tab.tap(...(await tab.js(`(() => { const r = ${box}.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`)));
  await tab.js(`window.T = ${box}`);
};
/** Presses the first button whose words or name are [label]. */
const press = async (tab, label) => {
  const at = await tab.js(`(() => { const b = [...document.querySelectorAll('button,[role=button]')].find((b) => (b.getAttribute('aria-label') ?? b.textContent.trim()) === ${code(label)}); if (!b) return null; const r = b.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
  if (at) await tab.tap(...at);
  return !!at;
};
const clear = async (tab) => {
  await tab.send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 2, commands: ['selectAll'] });
  await tab.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 2 });
  await tab.key('Backspace');
};
/** The text of the last row of the chat. */
const last = (tab) => tab.js(`(() => { const r = [...${list}.querySelectorAll(':scope > :not([data-space])')]; return r.at(-1).textContent; })()`);
const below = (tab) => tab.js(`(() => { const l = ${list}; return Math.round(l.scrollHeight - l.scrollTop - l.clientHeight); })()`);

try {
  if (pictures) {
    fs.mkdirSync(pictures, { recursive: true });
    for (const width of [390, 1200]) for (const dark of [false, true]) {
      const tab = await open(width, { dark });
      const name = `${width}-${dark ? 'dark' : 'light'}`;
      await tab.shot(path.join(pictures, `typing-empty-${name}.png`), false);
      await into(tab);
      await put(tab, 'Why does the bar flicker?\nIt happens on every reconnect, ');
      await type(tab, 'also on @');
      await sleep(400);
      await tab.shot(path.join(pictures, `typing-menu-${name}.png`), false);
      await clear(tab);
      await put(tab, Array.from({ length: 14 }, (_, i) => `Line ${i + 1} of a long draft`).join('\n'));
      await sleep(400);
      await tab.shot(path.join(pictures, `typing-full-${name}.png`), false);
      await tab.close();
    }
  }

  // With an approval waiting, 1 approves from the empty composer only: in any
  // other field it is text.
  for (const [what, focus] of [
    [`an approval's note`, (tab) => press(tab, 'Add note')],
    [`a question's own answer`, async (tab) => tab.tap(...(await tab.at('input', 'Other answer')))],
  ]) {
    const tab = await open(1200);
    await focus(tab);
    await sleep(300);
    await tab.key('1');
    await sleep(300);
    const typed = await tab.js('document.activeElement.value');
    check(typed === '1' && (await tab.js(cards)), `a digit typed into ${what} stays text`, JSON.stringify(typed));
    await tab.close();
  }
  {
    const tab = await open(1200);
    await into(tab);
    await tab.key('1');
    await sleep(400);
    const f = await field(tab);
    const left = await tab.js(`document.body.textContent.includes('Needs approval')`);
    check(!left && f.value === '', '1 in the empty composer approves', JSON.stringify({ left, value: f.value }));
    await tab.close();
  }

  let tab = await open(1200);
  await into(tab);
  await type(tab, 'hi');
  let f = await field(tab);
  check(f.value === 'hi' && f.focused && f.same, 'typing goes into the one field, which keeps the focus', JSON.stringify(f));

  const one = f.height, count = await tab.js(rows);
  await tab.key('Enter', 8);
  await type(tab, 'there');
  f = await field(tab);
  check(f.value === 'hi\nthere' && Math.abs(f.height - one - f.line) < 1 && (await tab.js(rows)) === count, 'Shift+Enter breaks the line, the field grows and nothing is sent', JSON.stringify(f));

  await put(tab, '\n1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n13\n14\n15');
  f = await field(tab);
  check(f.scroll > f.client && f.height < 12 * f.line && f.top + f.client >= f.scroll - 2, 'a full field scrolls, with the caret in view', JSON.stringify({ ...f, value: '' }));

  const full = f.value;
  await tab.send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: 'z', code: 'KeyZ', windowsVirtualKeyCode: 90, modifiers: 2, commands: ['undo'] });
  await tab.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'z', code: 'KeyZ', windowsVirtualKeyCode: 90, modifiers: 2 });
  await sleep(200);
  f = await field(tab);
  check(f.value.length < full.length && full.startsWith(f.value), 'undo is the browser\'s own', JSON.stringify(f.value));

  await clear(tab);
  f = await field(tab);
  check(f.value === '' && Math.abs(f.height - one) < 1, 'an emptied field is one line again', JSON.stringify(f));

  await type(tab, 'a123');
  const waiting = await tab.js(cards);
  f = await field(tab);
  check(f.value === 'a123' && waiting, 'digits typed into the composer answer no card', JSON.stringify(f.value));
  await clear(tab);

  // The run the sample starts with, out of the way.
  check(await press(tab, 'Stop'), 'the run has a Stop button');
  await sleep(500);
  f = await field(tab);
  check(f.focused && f.same, 'Stop leaves the focus in the composer', JSON.stringify(f));

  // Send, and what follows.
  const before = await tab.js(rows);
  await type(tab, 'ok');
  await tab.key('Enter');
  await sleep(200);
  f = await field(tab);
  check((await tab.js(rows)) > before && f.value === '' && f.focused && f.same, 'Enter sends: a new row, an empty draft, the focus stays', JSON.stringify(f));
  const early = await last(tab);

  // An input method composes while the answer streams.
  await tab.js(`(() => { window.seen = []; for (const t of ['compositionstart', 'compositionend']) ${box}.addEventListener(t, () => seen.push(t)); })()`);
  await tab.send('Input.imeSetComposition', { text: 'にほ', selectionStart: 2, selectionEnd: 2 });
  await sleep(600);
  const later = await last(tab);
  check(later.length > early.length, 'the answer streams', `${early.length} then ${later.length}`);
  check((await below(tab)) < 24, 'the list follows the answer', `${await below(tab)}px below`);
  const held = await tab.js(rows);
  // The Enter that ends a composition, as Safari sends it.
  await tab.send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: 'Enter', code: 'Enter', windowsVirtualKeyCode: 229 });
  await tab.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'Enter', code: 'Enter', windowsVirtualKeyCode: 229 });
  await sleep(200);
  f = await field(tab);
  let seen = await tab.js('seen.join()');
  check(f.value === 'にほ' && f.same && seen === 'compositionstart' && (await tab.js(rows)) === held, 'a composition lives through rebuilds, and its Enter sends nothing', `${f.value} ${seen}`);
  await put(tab, '日本');
  f = await field(tab);
  seen = await tab.js('seen.join()');
  check(f.value === '日本' && f.start === 2 && seen === 'compositionstart,compositionend', 'what was composed stays once it is taken', `${f.value} ${seen}`);
  await clear(tab);

  // The Send button.
  const sent = await tab.js(rows);
  await type(tab, 'go');
  await press(tab, 'Send');
  f = await field(tab);
  check((await tab.js(rows)) > sent && f.value === '' && f.focused && f.same, 'the Send button sends and leaves the focus in the composer', JSON.stringify(f));
  await sleep(200);
  check(await press(tab, 'Stop'), 'a streaming answer has a Stop button');
  await sleep(200);
  const stopped = await last(tab);
  await sleep(500);
  check((await last(tab)) === stopped, 'Stop stops the answer', `${stopped.length} characters`);

  // The mention menu, by the keys.
  const unsent = await tab.js(rows);
  await type(tab, 'see @');
  await sleep(300);
  const offered = await tab.js(`document.body.textContent.includes('Quota design note')`);
  await tab.key('ArrowDown');
  await tab.key('Enter');
  await sleep(300);
  f = await field(tab);
  check(offered && f.value.includes('store.ts') && f.start === f.value.length && f.focused && (await tab.js(rows)) === unsent, 'the mention menu is chosen from by arrows and Enter, and nothing is sent', JSON.stringify(f.value));
  check(tab.log.length === 0, 'the page logs nothing', tab.log.slice(0, 5).join(' | '));
  await tab.close();

  // A phone: touch.
  tab = await open(390);
  await into(tab);
  await put(tab, 'from a phone');
  await press(tab, 'Stop');
  await sleep(300);
  const here = await tab.js(rows);
  await press(tab, 'Send');
  await sleep(200);
  f = await field(tab);
  check((await tab.js(rows)) > here && f.value === '' && f.focused && f.same, 'a touch on Send sends and the keyboard stays', JSON.stringify(f));
  await tab.close();
} finally {
  await browser.close();
  server.close();
}
process.exit(failed ? 1 : 0);
