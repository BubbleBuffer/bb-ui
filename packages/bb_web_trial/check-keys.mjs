// The sample app of selection and keys, driven by the mouse and the keyboard.
//
//   node check-keys.mjs <out> [pictures]
//
// <out> is the folder of a build, of a site or of the parity pages. The keys
// and what each does are keys.json, which the Flutter test of the same sample
// presses too. Pictures at 390 and 1200 px go into [pictures].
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

async function open(width) {
  const tab = await browser.page({ width, height: 900 });
  await tab.go(`${server.url}keys/index.html`, 0);
  for (let i = 0; i < 200 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
  await sleep(500);
  return tab;
}

try {
  if (pictures) {
    fs.mkdirSync(pictures, { recursive: true });
    for (const width of [390, 1200]) {
      const tab = await open(width);
      await tab.shot(path.join(pictures, `keys-${width}.png`));
      await tab.close();
    }
  }

  let tab = await open(1200);
  await tab.send('Browser.grantPermissions', { permissions: ['clipboardReadWrite', 'clipboardSanitizedWrite'] }).catch(() => {});
  const log = () => tab.js(`[...document.querySelectorAll('span')].map((e) => e.textContent).find((t) => t.startsWith('Log: ')).slice(5).split(', ').filter(Boolean)`);
  const selected = async () => (await tab.js('getSelection().toString()')).split(/\n+/).filter(Boolean);
  /** The box of the text [words]: its first element's own letters. */
  const box = (words) => tab.js(`(() => {
    const e = [...document.querySelectorAll('span')].find((e) => e.textContent === ${code(words)});
    e.scrollIntoView({ block: 'nearest', behavior: 'instant' });
    const range = document.createRange();
    range.selectNodeContents(e);
    const r = range.getBoundingClientRect();
    return { left: r.left, right: r.right, y: r.top + r.height / 2 };
  })()`);
  const drag = async (from, to) => {
    await tab.mouse('mouseMoved', ...from);
    await tab.mouse('mousePressed', ...from, { button: 'left', buttons: 1, clickCount: 1 });
    for (let i = 1; i <= 8; i++) await tab.mouse('mouseMoved', from[0] + ((to[0] - from[0]) * i) / 8, from[1] + ((to[1] - from[1]) * i) / 8, { button: 'left', buttons: 1 });
    await tab.mouse('mouseReleased', ...to, { button: 'left', clickCount: 1 });
    await sleep(300);
  };
  const press = async (words) => {
    const at = await box(words);
    await tab.tap((at.left + at.right) / 2, at.y);
  };
  // A press away from any text, so the next one is not a double click.
  const clear = async () => { await tab.js('getSelection().removeAllRanges()'); await sleep(600); };

  console.log('\nselection');
  const first = await box('The first block of an answer.'), last = await box('The last block.');
  await drag([first.left + 1, first.y], [last.right - 1, last.y]);
  const words = ['The first block of an answer.', 'Open the notes', 'The second block ends it.', 'The last block.'];
  check(JSON.stringify(await selected()) === JSON.stringify(words), 'a drag selects across blocks, without controls and what is not to be copied', JSON.stringify(await selected()));
  await tab.send('Input.dispatchKeyEvent', { type: 'rawKeyDown', key: 'c', code: 'KeyC', windowsVirtualKeyCode: 67, modifiers: 2, commands: ['copy'] });
  await tab.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'c', code: 'KeyC', windowsVirtualKeyCode: 67, modifiers: 2 });
  await sleep(300);
  const copied = await tab.js('navigator.clipboard.readText()');
  check(JSON.stringify(copied.split(/\r?\n/).filter(Boolean)) === JSON.stringify(words), 'what is copied has a line for each block and nothing only read aloud', JSON.stringify(copied));
  await clear();
  const outside = await box('Outside the selection');
  await drag([outside.left + 1, outside.y], [outside.right - 1, outside.y]);
  check((await selected()).length === 0, 'an app\'s text outside a selection area is not selected', JSON.stringify(await selected()));
  await clear();
  const alone = await box('Selected on its own');
  await drag([alone.left + 1, alone.y], [alone.right - 1, alone.y]);
  check((await selected()).join() === 'Selected on its own', 'a SelectableText is selected', JSON.stringify(await selected()));
  await clear();

  console.log('\npress and drag');
  await press('Open the notes');
  check((await log()).join() === 'link', 'a press on a link presses it', JSON.stringify(await log()));
  await clear();
  const link = await box('Open the notes');
  await drag([link.left + 1, link.y], [link.right - 1, link.y]);
  check((await selected()).join() === 'Open the notes', 'a drag on a link selects its words', JSON.stringify(await selected()));
  check((await log()).join() === 'link', 'and presses nothing', JSON.stringify(await log()));
  await clear();
  await press('Open the notes');
  check((await log()).join() === 'link,link', 'a press after a selection presses', JSON.stringify(await log()));
  await clear();

  console.log('\nkeys');
  // A page nothing was pressed on: the first step needs the autofocus.
  await tab.close();
  tab = await open(1200);
  // Whether the page kept the last key from the browser.
  await tab.js(`addEventListener('keydown', (e) => { if (!['Control', 'Shift', 'Meta'].includes(e.key)) window.taken = e.defaultPrevented; })`);
  let want = await log();
  const codes = { Enter: ['Enter', 13], Escape: ['Escape', 27], '?': ['Slash', 191] };
  for (const step of JSON.parse(fs.readFileSync(new URL('./keys.json', import.meta.url)))) {
    if (step.at === 'Note') {
      const [x, y] = await tab.js(`(() => { const e = document.querySelector('input'); e.scrollIntoView({ block: 'nearest', behavior: 'instant' }); const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
      await tab.tap(x, y);
    } else if (step.at === 'empty') {
      await tab.tap(900, 300);
    } else if (step.at) {
      await press(step.at);
    }
    if (step.at === 'Ask') await sleep(500);
    if (!step.key) continue;
    const [key, vk] = codes[step.key] ?? [`Key${step.key.toUpperCase()}`, step.key.toUpperCase().charCodeAt(0)];
    const modifiers = (step.control ? 2 : 0) | (step.meta ? 4 : 0) | (step.shift ? 8 : 0);
    const typed = step.control || step.meta || step.key === 'Escape' ? undefined : step.key === 'Enter' ? '\r' : step.shift && step.key.length === 1 ? step.key.toUpperCase() : step.key;
    const event = { key: step.shift && step.key.length === 1 ? step.key.toUpperCase() : step.key, code: key, windowsVirtualKeyCode: vk, modifiers };
    for (let i = 0; i <= (step.repeats ?? 0); i++) await tab.send('Input.dispatchKeyEvent', { type: typed ? 'keyDown' : 'rawKeyDown', text: typed, autoRepeat: i > 0, ...event });
    await tab.send('Input.dispatchKeyEvent', { type: 'keyUp', ...event });
    await sleep(250);
    want = [...want, ...step.log];
    const got = await log();
    const name = `${step.at ?? 'nothing pressed'}: ${['control', 'meta', 'shift'].filter((m) => step[m]).map((m) => `${m}+`).join('')}${step.key}`;
    check(JSON.stringify(got) === JSON.stringify(want), name, got.slice(want.length - step.log.length).join() || 'nothing');
    if (step.taken === false) check((await tab.js('window.taken')) === false, `${name} is left to the browser`);
    want = got;
  }
  check((await tab.js(`document.querySelector('input').value`)) === 'j', 'a letter typed into a field stays there', await tab.js(`document.querySelector('input').value`));

  console.log('\nstack');
  const corners = await tab.js(`['stateless corner', 'animated corner'].map((l) => { const e = document.querySelector('[aria-label="' + l + '"]'); const r = e.getBoundingClientRect(), s = e.closest('[data-stack]').getBoundingClientRect(); return [Math.round(r.x - s.x), Math.round(r.y - s.y), Math.round(r.width), Math.round(s.width), Math.round(s.height)]; })`);
  check(JSON.stringify(corners) === '[[0,0,16,240,64],[224,48,16,240,64]]', 'a Positioned below other widgets stands where it says', JSON.stringify(corners));

  const errors = tab.log.filter((l) => /exception|error/i.test(l));
  check(errors.length === 0, 'no errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
  server.close();
}
console.log(failed ? `\n${failed} failed` : '\nall ok');
process.exit(failed ? 1 : 0);
