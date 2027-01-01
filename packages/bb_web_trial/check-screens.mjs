// The sample app of screens, dialogs, panels, menus and a toast, driven as a
// person would.
//
//   node check-screens.mjs <out> [pictures]
//
// <out> is the folder of a build, of a site or of the parity pages
// (`--parity`). Pictures of each state are written into [pictures] at 390 and
// 1200 px, light and dark.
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
const url = `${server.url}screens/index.html`;

// What of the page is shown: its text, without what is behind.
const words = `document.getElementById('app').innerText`;
const dialogs = `document.querySelectorAll('dialog:modal').length`;
const popovers = `document.querySelectorAll('[popover]:popover-open').length`;
const focused = `(() => { const e = document.activeElement; return !e || e === document.body ? '' : (e.getAttribute('aria-label') || e.textContent || e.tagName).trim().slice(0, 40); })()`;
/** The sizes of what is painted in the dialog on top. */
const painted = `(() => { const all = document.querySelectorAll('dialog:modal'); return [...all[all.length - 1].querySelectorAll('*')].filter((e) => getComputedStyle(e).backgroundColor !== 'rgba(0, 0, 0, 0)').map((e) => { const r = e.getBoundingClientRect(); return [Math.round(r.width), Math.round(r.height)]; }); })()`;
const inDialog = `(() => { const all = document.querySelectorAll('dialog:modal'), top = all[all.length - 1]; return !!top && (top === document.activeElement || top.contains(document.activeElement)); })()`;

async function open({ width = 1200, dark = false, still = false } = {}) {
  const tab = await browser.page({ width, height: 800, dark, still });
  await tab.go(url, 0);
  for (let i = 0; i < 200 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
  await sleep(500);
  /** What [expression] gives once it gives something. */
  tab.until = async (expression, otherwise) => {
    for (const end = Date.now() + 20000; ;) {
      const got = await tab.js(expression);
      if (got) return got;
      if (Date.now() > end) throw new Error(otherwise);
      await sleep(50);
    }
  };
  /** Presses the control named [label] that is on top. */
  tab.press = async (label) => {
    const find = `(() => {
      const label = ${JSON.stringify(label)};
      const named = [...document.querySelectorAll('button,[role=button],[role=menuitem],[role=option]')].filter((e) => {
        const name = (e.getAttribute('aria-label') || e.innerText || '').trim().split('\\n')[0];
        if (name !== label) return false;
        e.scrollIntoView({ block: 'nearest', behavior: 'instant' });
        const r = e.getBoundingClientRect();
        const hit = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2);
        // Not an ancestor of it: a press there is not one on the control.
        return !!hit && (e === hit || e.contains(hit));
      });
      const e = named[named.length - 1];
      if (!e) return null;
      const r = e.getBoundingClientRect();
      return [r.x + r.width / 2, r.y + r.height / 2];
    })()`;
    const at = await tab.until(find, `nothing to press named ${label}`);
    await tab.tap(...at);
    await sleep(250);
  };
  tab.esc = async () => { await tab.key('Escape'); await sleep(500); };
  tab.back = async () => { await tab.js('history.back()'); await sleep(700); };
  /** Presses where there is nothing: the barrier beside a dialog or a menu. */
  tab.outside = async () => { await tab.tap(6, 6); await sleep(500); };
  tab.says = async (text) => (await tab.js(words)).includes(text);
  return tab;
}

try {
  const tab = await open();
  const count = async (what) => tab.js(what);
  const result = async (what, text) => check(await tab.says(text), what, (await count(words)).split('\n')[1]);

  console.log('\nscreens, 1200 px');
  // A dialog with a value.
  await tab.press('Rename');
  check((await count(dialogs)) === 1, 'a dialog opens as a modal <dialog>');
  check(await count(inDialog), 'its field has the focus', await count(focused));
  let stayed = true;
  for (let i = 0; i < 8; i++) {
    await tab.key('Tab');
    stayed &&= await count(inDialog);
  }
  check(stayed, 'Tab stays inside it');
  await tab.esc();
  check((await count(dialogs)) === 0, 'Escape closes it');
  await result('its result arrives', 'Rename was closed');
  check((await count(focused)) === 'Rename', 'the focus returns to what opened it', await count(focused));

  await tab.press('Rename');
  await tab.send('Input.insertText', { text: 'Lighthouse' });
  await tab.key('Enter');
  await sleep(500);
  await result('a value comes back from the dialog', 'Renamed to Lighthouse');

  // Outside.
  await tab.press('Delete');
  await tab.outside();
  check((await count(dialogs)) === 0, 'a press outside closes it');
  await result('and it answers no', 'Kept');
  await tab.press('Delete');
  await tab.press('Delete');
  await sleep(400);
  await result('its button answers yes', 'Deleted');

  // Dialogs over dialogs, and Back.
  await tab.press('Settings');
  await sleep(400);
  const foot = await count(`Math.round([...document.querySelectorAll('dialog:modal button')].find((e) => e.innerText.trim() === 'Save').getBoundingClientRect().bottom)`);
  check(foot > 700, 'the panel at the side reaches down the window, its buttons at its foot', String(foot));
  await tab.press('Advanced');
  await tab.press('Reset');
  check((await count(dialogs)) === 3, 'a question stands over a dialog over a panel', String(await count(dialogs)));
  await tab.esc();
  check((await count(dialogs)) === 2, 'Escape closes the top one only', String(await count(dialogs)));
  await tab.back();
  check((await count(dialogs)) === 1, 'Back closes the next', String(await count(dialogs)));
  check((await count(focused)) === 'Advanced', 'the focus returns inside the panel', await count(focused));
  await tab.back();
  check((await count(dialogs)) === 0, 'Back closes the panel');
  await result('the panel answers', 'Settings closed');
  await tab.press('Settings');
  await tab.press('Save');
  await sleep(400);
  await result('Save comes back from the panel', 'Settings saved');

  // Screens.
  await tab.press('Open project');
  await sleep(300);
  check(await tab.says('All saved'), 'a screen opens');
  check(!(await tab.says('Nothing yet')) && !(await tab.says('Settings saved')), 'the screen below is not shown');
  await tab.back();
  await result('Back closes the screen', 'The project screen returned nothing');
  check((await count(focused)) === 'Open project', 'the focus returns from the screen', await count(focused));
  await tab.press('Open project');
  await tab.press('Done');
  await sleep(300);
  await result('the screen returns a value', 'The project screen returned done');
  await tab.press('Open project');
  await tab.press('Change');
  await tab.back();
  // The screen is one dialog, the question over it the other.
  check((await count(dialogs)) === 2 && (await tab.says('Leave without saving?')), 'PopScope asks before Back leaves');
  await tab.press('Cancel');
  await sleep(300);
  check(await tab.says('Changes not saved'), 'and stays on Cancel');
  await tab.back();
  await tab.press('Leave');
  await sleep(500);
  await result('and leaves on Leave', 'The project screen returned left');
  await tab.press('Open project');
  await tab.press('About');
  await tab.press('Back to start');
  await sleep(500);
  check((await count(dialogs)) === 0, 'popUntil closes the dialog');
  await result('and the screen', 'The project screen returned nothing');
  check(await count('location.pathname.endsWith("/screens/index.html")'), 'the page stays');

  // Menu.
  await tab.press('More');
  check((await count(popovers)) >= 1 && (await tab.says('Archive')), 'a menu opens as a popover');
  const under = await count(`(() => { const named = (text) => [...document.querySelectorAll('button')].find((e) => (e.getAttribute('aria-label') || e.innerText).trim() === text).getBoundingClientRect(); const button = named('More'), row = named('Pin'); return [row.top - button.bottom, Math.abs(row.left - button.left)].map(Math.round); })()`);
  check(under[0] >= 0 && under[0] < 100 && under[1] < 20, 'the menu is under its button', under.join(' '));
  await tab.esc();
  check((await count(popovers)) === 0, 'Escape closes the menu');
  check((await count(focused)) === 'More', 'the focus returns to the menu button', await count(focused));
  await tab.press('More');
  await tab.outside();
  check((await count(popovers)) === 0, 'a press outside closes the menu');
  await tab.press('More');
  await tab.press('Pin');
  await sleep(400);
  await result('a menu row answers', 'Pinned');
  await tab.press('More');
  await tab.press('Rename');
  await sleep(400);
  check((await count(popovers)) === 0 && (await count(dialogs)) === 1, 'closesMenu closes the menu and opens the dialog');
  await tab.esc();

  // Command palette.
  await tab.press('Commands');
  await sleep(300);
  check(await count(inDialog), 'the palette takes the focus');
  // The widest painted box is the scrim; the palette is the next.
  const across = await count(`(() => { const all = [...document.querySelector('dialog:modal').querySelectorAll('*')].filter((e) => getComputedStyle(e).backgroundColor !== 'rgba(0, 0, 0, 0)').map((e) => e.getBoundingClientRect()).filter((r) => r.width > 300 && r.width < 900); return [Math.round(all[0].left), Math.round(innerWidth - all[0].right)]; })()`);
  check(Math.abs(across[0] - across[1]) <= 1, 'the palette is in the middle', across.join(' and '));
  const lines = await count(painted);
  check(lines.some(([w, h]) => w > 200 && h > 0 && h <= 3) && lines.some(([w, h]) => w > 0 && w <= 3 && h > 20), 'the field and the chosen row are marked with their lines');
  await tab.send('Input.insertText', { text: 'del' });
  await sleep(300);
  await tab.key('Enter');
  await sleep(500);
  await result('Enter runs the command found', 'Chose Delete project');
  await tab.press('Commands');
  await tab.key('ArrowDown');
  await tab.key('Enter');
  await sleep(500);
  await result('the arrows choose a command', 'Chose Rename project');

  // Toast.
  await tab.press('Notify');
  await sleep(500);
  check(await tab.says('Note saved'), 'a toast shows');
  await tab.press('Undo');
  await sleep(500);
  await result('its action runs', 'Undone');
  check(!(await tab.says('Note saved')), 'and the toast leaves');

  // Nothing is left behind.
  await tab.send('Performance.enable');
  const left = async () => {
    // Counted once every route closed is gone: one leaves when its way out has
    // run, which no fixed time covers.
    await tab.until(`!document.querySelector('dialog,[data-route]:not([data-overlay])')`, 'a route closed stays');
    await sleep(800);
    for (let i = 0; i < 3; i++) await tab.send('HeapProfiler.collectGarbage');
    const metrics = Object.fromEntries((await tab.send('Performance.getMetrics')).metrics.map((m) => [m.name, m.value]));
    return { elements: await count('document.querySelectorAll("*").length'), listeners: metrics.JSEventListeners, history: await count('history.length') };
  };
  const round = async () => {
    await tab.press('Delete');
    await tab.esc();
    await tab.press('More');
    await tab.esc();
    await tab.press('Open project');
    await tab.back();
    await tab.press('Settings');
    await tab.press('Advanced');
    await tab.esc();
    await tab.esc();
  };
  // As in Flutter, what is behind a dialog on its way out takes a press at once.
  await tab.press('Delete');
  const behind = await tab.js(`(async () => {
    const dialog = document.querySelector('dialog:modal');
    const button = [...document.querySelectorAll('button')].find((e) => e.innerText.trim() === 'Rename');
    document.activeElement.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true, cancelable: true }));
    await new Promise(requestAnimationFrame);
    const r = button.getBoundingClientRect();
    return [dialog.isConnected, button.contains(document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2))];
  })()`);
  check(JSON.stringify(behind) === '[true,true]', 'what is behind a leaving dialog takes a press', JSON.stringify(behind));
  await tab.until(`!document.querySelector('dialog')`, 'the dialog stays');
  await round();
  const before = await left();
  for (let i = 0; i < 30; i++) await round();
  const after = await left();
  check(after.elements === before.elements, 'no element is left after 30 openings', `${before.elements} -> ${after.elements}`);
  // Chrome keeps the listeners of one screen gone by, or none; a leak grows
  // with every opening.
  check(after.listeners - before.listeners < 30, 'no opening leaves a listener', `${before.listeners} -> ${after.listeners}`);
  check(after.history <= before.history + 1, 'the history does not grow', `${before.history} -> ${after.history}`);
  // Chrome's note that a dialog's field asked for the focus while something had it: showModal gives it.
  const errors = tab.log.filter((line) => /^(exception|error|log):/.test(line) && !line.includes('Autofocus processing was blocked'));
  check(!errors.length, 'no errors', errors.slice(0, 3).join(' | '));
  await tab.close();

  // Back on the first screen leaves the page.
  const leaving = await open();
  await leaving.go(`${url}?before`, 500);
  await leaving.go(url, 1500);
  await leaving.press('Open project');
  await leaving.back();
  await leaving.back();
  check(await leaving.js('location.search === "?before"'), 'Back on the first screen leaves the page', await leaving.js('location.href'));
  await leaving.close();

  // A narrow window: the panel is a sheet at the bottom.
  const narrow = await open({ width: 390 });
  await narrow.press('Settings');
  await sleep(600);
  const sheet = await narrow.js(`(() => { const d = document.querySelector('dialog:modal'); const boxes = [...d.querySelectorAll('*')].map((e) => [e, getComputedStyle(e)]).filter(([e, s]) => s.backgroundColor !== 'rgba(0, 0, 0, 0)' && e.getBoundingClientRect().width > 300); const r = boxes[0][0].getBoundingClientRect(); return [Math.round(r.left), Math.round(r.width), Math.round(r.bottom), innerHeight]; })()`);
  check(sheet[0] === 0 && sheet[1] === 390 && sheet[2] === sheet[3], 'on a narrow window the panel is a sheet', sheet.join(' '));
  await narrow.esc();
  // A sheet as tall as what it holds: nothing to scroll, so nothing of the
  // focus ring around its field is cut.
  await narrow.press('Rename');
  await sleep(600);
  const rename = await narrow.js(`(() => { const d = document.querySelector('dialog:modal'); const ring = [...d.querySelectorAll('[data-ring]')].find((e) => e.getClientRects().length); const r = ring.getBoundingClientRect(); let cut = 0; const scrolls = []; for (let e = ring.parentElement; e !== d; e = e.parentElement) { const s = getComputedStyle(e); if (s.display === 'contents') continue; if (s.overflowY !== 'visible') { const b = e.getBoundingClientRect(), past = s.overflowY === 'clip' ? parseFloat(s.overflowClipMargin) || 0 : 0; cut = Math.max(cut, b.top - past - r.top, r.bottom - b.bottom - past, b.left - past - r.left, r.right - b.right - past); if (/auto|scroll/.test(s.overflowY)) scrolls.push(e.scrollHeight - e.clientHeight, e.scrollWidth - e.clientWidth); } } return { cut: Math.round(cut), more: Math.max(0, ...scrolls), scrolls: scrolls.length }; })()`);
  check(rename.scrolls > 0 && rename.cut <= 0 && rename.more === 0, 'the ring in a sheet is whole and nothing scrolls', JSON.stringify(rename));
  await narrow.esc();
  await narrow.press('Notify');
  await narrow.until(`[...document.querySelectorAll('button')].some((e) => e.innerText.trim() === 'Undo')`, 'no toast');
  await sleep(600);
  const toast = await narrow.js(`(() => { const r = [...document.querySelectorAll('button')].find((e) => e.innerText.trim() === 'Undo').closest('[style*="max-width"], [class]').getBoundingClientRect(); const words = [...document.querySelectorAll('*')].find((e) => !e.children.length && e.textContent === 'Note saved').getBoundingClientRect(); return [words.left, innerWidth - r.right].map(Math.round); })()`);
  check(toast[0] >= 16 && toast[1] >= 16, 'a toast stays inside a narrow window', toast.join(' '));
  await sleep(1500);
  // Its line of the time left, by how far it is from either side of the window.
  const time = await narrow.js(`(() => { const lines = [...document.querySelectorAll('#app *')].map((e) => [e, e.getBoundingClientRect()]).filter(([e, r]) => r.height === 2 && r.width > 0 && getComputedStyle(e).backgroundColor !== 'rgba(0, 0, 0, 0)'); const r = lines[lines.length - 1][1]; return [r.left, innerWidth - r.right].map(Math.round); })()`);
  check(time[0] <= 30 && time[1] > time[0] + 20, "a toast's time runs out towards its start", time.join(' '));
  await narrow.close();

  // Reduced motion: a dialog is in place at once and gone at once.
  const still = await open({ still: true });
  await still.press('Delete');
  // A scroll view's animation is driven by its scroll, not by the clock.
  check((await still.js('document.getAnimations().filter((a) => a.timeline === document.timeline).length')) === 0, 'with reduced motion nothing moves');
  await still.close();

  if (pictures) {
    fs.mkdirSync(pictures, { recursive: true });
    const states = {
      home: [],
      dialog: ['Rename'],
      confirm: ['Delete'],
      panel: ['Settings'],
      stacked: ['Settings', 'Advanced', 'Reset'],
      screen: ['Open project'],
      menu: ['More'],
      palette: ['Commands'],
      toast: ['Notify'],
    };
    for (const width of [390, 1200]) {
      for (const dark of [false, true]) {
        for (const [name, presses] of Object.entries(states)) {
          const shot = await open({ width, dark });
          for (const label of presses) await shot.press(label);
          await sleep(900);
          await shot.shot(path.join(pictures, `${name}-${width}-${dark ? 'dark' : 'light'}.png`), false);
          await shot.close();
        }
      }
    }
    console.log(`pictures in ${pictures}`);
  }
} catch (e) {
  failed++;
  console.log(`FAIL ${e.stack}`);
} finally {
  await browser.close();
  server.close();
}
process.exit(failed ? 1 : 0);
