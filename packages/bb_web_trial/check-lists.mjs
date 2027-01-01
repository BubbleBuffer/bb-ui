// The sample app of long lists, driven in a browser: only rows near the view
// are there, and what is read stays where it is; and of a list that follows its
// end until the person scrolls up.
//
//   node check-lists.mjs <out> [pictures]
//
// <out> is the folder of a build, of a site or of the parity pages
// (`--parity`). Pictures of the top, the middle and the end are written into
// [pictures] at 390 and 1200 px.
import fs from 'node:fs';
import path from 'node:path';
import { chrome, serve, sleep } from './chrome.mjs';

const [out, pictures] = process.argv.slice(2);
let failed = 0;
const check = (ok, what, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${detail && ` (${detail})`}`);
};

const server = await serve(out);
const browser = await chrome();
const url = `${server.url}lists/index.html`;

// In the page: the list, its rows, and where the one at the top stands.
const helpers = `window.t = {
  list: () => document.querySelector('[data-window]') ?? document.querySelector('[data-list]'),
  box: () => { const l = t.list(); return l.matches('[data-rows]') ? l : l.querySelector('[data-rows]'); },
  rows: () => [...t.box().children].filter((c) => !c.hasAttribute('data-space')),
  id: (row) => Number(row.textContent.match(/Row (-?\\d+)/)[1]),
  row: (id) => t.rows().find((r) => t.id(r) === id),
  y: (row) => row.getBoundingClientRect().top - t.list().getBoundingClientRect().top,
  top: () => t.rows().find((r) => r.getBoundingClientRect().bottom > t.list().getBoundingClientRect().top + 1),
  at: () => ({ id: t.id(t.top()), y: t.y(t.top()) }),
  end: () => { const l = t.list(); return l.scrollHeight - l.clientHeight - l.scrollTop; },
  press: (label) => [...document.querySelectorAll('button')].find((b) => b.innerText.trim() === label).click(),
  // Two frames: one for the scroll event, one for what it asks for.
  frames: () => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => setTimeout(done)))),
  // How much of the view no row covers.
  blank: () => { const view = t.list().getBoundingClientRect(); let covered = 0; for (const r of t.rows()) { const b = r.getBoundingClientRect(); covered += Math.max(0, Math.min(b.bottom, view.bottom) - Math.max(b.top, view.top)); } return view.height - covered; },
  screens: () => t.rows().reduce((sum, r) => sum + r.offsetHeight, 0) / t.list().clientHeight,
};`;

async function open({ width = 1200, script = true } = {}) {
  const tab = await browser.page({ width, height: 800, script });
  await tab.go(url, 0);
  if (script) {
    for (let i = 0; i < 300 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
    await sleep(600);
    await tab.js(helpers);
  }
  tab.press = async (label) => {
    await tab.js(`t.press(${JSON.stringify(label)})`);
    await sleep(350);
  };
  return tab;
}

let most = 0;
const bounded = async (tab, where) => {
  const screens = await tab.js('t.screens()');
  most = Math.max(most, screens);
  check(screens < 4, `${where}: about three screens of rows are there`, `${screens.toFixed(1)} screens, ${await tab.js('t.rows().length')} rows`);
};
const held = (what, before, after) => check(before.id === after.id && Math.abs(before.y - after.y) <= 1, what, `row ${before.id} at ${before.y.toFixed(1)}, then row ${after.id} at ${after.y.toFixed(1)}`);

// Scrolls up in steps and says how far the row at the top ever moved other
// than by the step.
const upwards = (steps, by) => `(async () => {
  let worst = 0, blank = 0;
  for (let i = 0; i < ${steps}; i++) {
    const row = t.top(), y = t.y(row), from = t.list().scrollTop;
    t.list().scrollBy({ top: -${by}, behavior: 'instant' });
    const went = from - t.list().scrollTop;
    for (let frame = 0; frame < 2; frame++) {
      await t.frames();
      worst = Math.max(worst, Math.abs(t.y(row) - y - (frame ? went : went)));
    }
    blank = Math.max(blank, t.blank());
  }
  return { worst, blank, id: t.id(t.top()) };
})()`;

for (const width of [390, 1200]) {
  console.log(`\n${width} px`);
  const plain = await open({ width, script: false });
  const written = await plain.send('Runtime.evaluate', { expression: '1' }).then(() => plain.send('DOM.getDocument', { depth: -1 })).then(() => plain.send('DOM.getOuterHTML', { nodeId: 1 })).catch(() => null);
  await plain.close();
  const html = written?.outerHTML ?? fs.readFileSync(path.join(out, 'lists', 'index.html'), 'utf8');
  check(/>Row 0</.test(html) && />Row 15</.test(html) && !/>Row 200</.test(html), 'the written page has the first screenful');

  const tab = await open({ width });
  const shot = async (name) => { if (pictures) await tab.shot(path.join(pictures, `${name}-${width}.png`), false); };
  await bounded(tab, 'at the top');
  await shot('top');

  await tab.press('Go to 2500');
  let now = await tab.js('t.at()');
  check(now.id === 2500 && Math.abs(now.y) <= 1, 'go to row 2500 lands on it', `row ${now.id} at ${now.y.toFixed(1)}`);
  await bounded(tab, 'in the middle');
  await shot('middle');

  const up = await tab.js(upwards(60, 130));
  check(up.worst <= 1, 'no jump while scrolling up through unseen rows', `worst ${up.worst.toFixed(2)} px over 60 steps, now at row ${up.id}`);
  check(up.blank < 20, 'rows cover the view while scrolling', `${up.blank.toFixed(0)} px bare`);
  await bounded(tab, 'after scrolling up');

  let before = await tab.js('t.at()');
  await tab.press('Add older');
  held('older rows added: the top row keeps its place', before, await tab.js('t.at()'));

  before = await tab.js('t.at()');
  const grown = await tab.js('t.rows().filter((r) => t.y(r) < -t.list().clientHeight / 4).length');
  await tab.press('Grow above');
  held(`rows above grow: the top row keeps its place`, before, await tab.js('t.at()'));
  before = await tab.js('t.at()');
  await tab.js(`t.rows()[0].firstElementChild.style.paddingBottom = '300px'`);
  await sleep(200);
  held('a row above grows by itself: the top row keeps its place', before, await tab.js('t.at()'));
  check(grown > 0, 'and there were rows above to grow', String(grown));

  // Focus: a button of a row, far away and back.
  await tab.press('Go to 2500');
  const marked = await tab.js(`(() => { const b = t.rows().flatMap((r) => [...r.querySelectorAll('button')])[0]; window.marked = b; b.focus({ preventScroll: true }); return b.innerText; })()`);
  await tab.press('Go to the end');
  check(await tab.js('document.activeElement === window.marked && window.marked.isConnected'), 'the focused row stays, far away', marked);
  check((await tab.js('t.end()')) <= 1, 'go to the end lands on it', `${await tab.js('t.end()')} px short`);
  await bounded(tab, 'at the end');
  await shot('end');
  for (let i = 0; i < 3; i++) await tab.press('Stream');
  check((await tab.js('t.end()')) <= 1, 'the list stays at its end while the last row grows', `${await tab.js('t.end()')} px short`);
  await tab.press('Go to 2500');
  check(await tab.js('document.activeElement === window.marked && window.marked.isConnected'), 'focus survives scrolling away and back');
  await tab.js('document.activeElement.blur()');

  await tab.press('Go to the end');
  await tab.js(`t.list().scrollBy({ top: -500, behavior: 'instant' })`);
  await sleep(300);
  before = await tab.js('t.at()');
  for (let i = 0; i < 3; i++) await tab.press('Stream');
  held('scrolled away, streaming leaves the view alone', before, await tab.js('t.at()'));

  // The scrollbar dragged far.
  await tab.js('t.list().scrollTop = t.list().scrollHeight / 4');
  await sleep(500);
  check((await tab.js('t.blank()')) < 20, 'rows are there wherever the scrollbar is dragged', `row ${await tab.js('t.id(t.top())')}`);
  await bounded(tab, 'after a drag');

  // A list opened at a row, which reports its top row and still answers its
  // controller.
  await tab.press('Open at 1200');
  now = await tab.js('t.at()');
  const said = () => tab.js(`document.getElementById('app').innerText.match(/top (\\d+)/)[1]`);
  check(now.id === 1200 && Math.abs(now.y) <= 1 && (await said()) === '1200', 'a list opens at initialIndex and reports its top row', `row ${now.id} at ${now.y.toFixed(1)}, reported ${await said()}`);
  await tab.press('Go to 2500');
  now = await tab.js('t.at()');
  check(now.id === 2500 && (await said()) === '2500', 'and its controller still moves it', `row ${now.id}, reported ${await said()}`);

  // A selection in a row, far away and back: dragged over its words, as a
  // person does. With the mouse at both widths, as headless Chrome selects
  // nothing under a held finger.
  // The page may lay itself out again for a mouse: before anything is measured.
  const touch = async (enabled) => {
    if (width >= 700) return;
    await tab.send('Emulation.setTouchEmulationEnabled', { enabled, maxTouchPoints: 5 });
    await sleep(350);
  };
  await touch(false);
  const [from, to] = await tab.js(`(() => {
    const row = t.rows().find((r) => t.y(r) >= 0);
    window.picked = row;
    // Its two texts: the button some rows have is not selectable.
    const texts = document.createTreeWalker(row, NodeFilter.SHOW_TEXT);
    const lines = [];
    for (let i = 0; i < 2; i++) {
      const words = document.createRange();
      words.selectNodeContents(texts.nextNode());
      lines.push(...words.getClientRects());
    }
    const first = lines[0], last = lines[lines.length - 1];
    return [[first.left + 1, first.top + first.height / 2], [last.right - 1, last.top + last.height / 2]];
  })()`);
  const mouse = (type, [x, y]) => tab.send('Input.dispatchMouseEvent', { type, x, y, button: 'left', buttons: type === 'mouseReleased' ? 0 : 1, clickCount: 1 });
  await mouse('mousePressed', from);
  await mouse('mouseMoved', to);
  await mouse('mouseReleased', to);
  await touch(true);
  const picked = await tab.js('String(getSelection())');
  check(picked.includes('Row '), 'a row\'s words are selected by a drag', JSON.stringify(picked.slice(0, 30)));
  await tab.press('Go to the end');
  check(await tab.js(`window.picked.isConnected && String(getSelection()) === ${JSON.stringify(picked)}`), 'a row with a selection stays, far away');
  await tab.js('getSelection().removeAllRanges()');

  await tab.press('ListView');
  await sleep(300);
  await bounded(tab, 'ListView');
  await tab.js('t.list().scrollTop = t.list().scrollHeight / 2');
  await sleep(600);
  check((await tab.js('t.blank()')) < 20, 'ListView: rows cover the view in the middle', `row ${await tab.js('t.id(t.top())')}`);
  const plainUp = await tab.js(upwards(30, 130));
  check(plainUp.worst <= 1, 'ListView: no jump while scrolling up', `worst ${plainUp.worst.toFixed(2)} px`);
  await bounded(tab, 'ListView after scrolling');

  await tab.press('Remove list');
  await sleep(300);
  const left = await tab.js(`document.querySelectorAll('[data-list], [data-window], [data-rows], [data-space]').length`);
  check(left === 0 && !(await tab.js('document.getElementById("app").innerText.includes("Row ")')), 'nothing is left of a removed list', String(left));
  check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
  await tab.close();
}

// A list that follows its end until the person scrolls up, told by scroll
// notifications as the kit's transcript list is.
for (const width of [390, 1200]) {
  console.log(`\nfollowing, ${width} px`);
  const tab = await browser.page({ width, height: 800 });
  await tab.go(`${server.url}follow/index.html`, 0);
  for (let i = 0; i < 300 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
  await sleep(600);
  await tab.js(helpers);
  const said = () => tab.js(`document.getElementById('app').innerText.match(/(following|away), turned (\\w+), ended (\\d+)/)[0]`);
  const end = () => tab.js('t.end()');
  const there = () => tab.js('({ id: t.top().textContent.slice(0, 12), y: t.y(t.top()) })');
  const offered = () => tab.js(`[...document.querySelectorAll('button')].some((b) => b.textContent.includes('Jump to latest'))`);
  const stream = async () => { for (let i = 0; i < 3; i++) { await tab.js(`t.press('Stream')`); await sleep(250); } };
  const follows = async (what) => {
    await stream();
    check((await end()) <= 1 && (await said()).startsWith('following') && !(await offered()), what, `${await end()} px short, ${await said()}`);
  };
  const stopped = async (what) => {
    check((await end()) > 24 && (await said()).startsWith('away, turned forward') && (await offered()), `${what}: the list lets go and offers the way back`, `${await end()} px from the end, ${await said()}`);
    const before = await there();
    await stream();
    held(`${what}: streaming then leaves the view alone`, before, await there());
  };
  const latest = async () => {
    await tab.tap(...(await tab.at('button', 'Jump to latest')));
    await sleep(900);
    check((await end()) <= 1 && (await said()).startsWith('following, turned forward'), 'the way back goes to the end, and is not taken for the person', `${await end()} px short, ${await said()}`);
  };
  const middle = () => tab.js('(() => { const r = t.list().getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()');
  const wheel = async (deltaY) => {
    await tab.mouse('mouseWheel', ...(await middle()), { deltaX: 0, deltaY });
    await sleep(700);
  };
  check((await said()) === 'following, turned idle, ended 0', 'it opens following', await said());
  await follows('it follows while the answer streams in');
  await wheel(-400);
  await stopped('scrolled up by wheel');
  await latest();
  await follows('and follows again');
  await tab.tap(...(await middle()));
  for (let i = 0; i < 4; i++) await tab.key('ArrowUp');
  await sleep(700);
  await stopped('scrolled up by keys');
  await wheel(100000);
  check((await said()).startsWith('following, turned reverse') && !(await offered()), 'scrolled back down by hand, it follows', await said());
  await follows('and stays there');
  check(tab.log.length === 0, 'no console errors or warnings', tab.log.join(' / '));
  await tab.close();
}

await browser.close();
server.close();
console.log(`\nmost rows at once: ${most.toFixed(1)} screens`);
console.log(failed ? `${failed} failed` : 'all passed');
process.exit(failed ? 1 : 0);
