// The frame of the chat sample: its header, rows and docks, by mouse, finger
// and keys.
//
//   node check-agent-chat-frame.mjs <out>
//
// <out> is a site built with --agent-chat.
import { chrome, serve, sleep } from './chrome.mjs';

const [out] = process.argv.slice(2);
let failed = 0;
const check = (ok, what, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${detail && ` (${detail})`}`);
};

const server = await serve(out);
const browser = await chrome();
const tabs = [];

async function open(width, more = {}) {
  const tab = await browser.page({ width, height: 800, ...more });
  tabs.push(tab);
  await tab.go(`${server.url}agent_chat/index.html`, 0);
  for (let i = 0; i < 200 && !(await tab.js('document.getElementById("app").hasAttribute("data-ready")')); i++) await sleep(50);
  await sleep(1200);
  return tab;
}

/** The middle of the button that says [label]. */
const button = (tab, label) => tab.js(`(() => {
  const b = [...document.querySelectorAll('button')].find((b) => b.innerText.trim().startsWith(${JSON.stringify(label)}));
  const r = b.getBoundingClientRect();
  return [r.x + r.width / 2, r.y + r.height / 2];
})()`);
const drawn = (tab, words) => tab.js(`document.getElementById('app').innerHTML.includes(${JSON.stringify(words)})`);

try {
  console.log('\n390, touch');
  let tab = await open(390);
  // The approval buttons: each its own width and a share of the rest, thirds
  // only where the widest fits in each.
  const actions = () => tab.js(`[...document.querySelector('[data-inline=each]').children].map((c) => Math.round(c.getBoundingClientRect().width))`);
  const narrow = await actions();
  const title = await tab.js(`(() => {
    const e = [...document.querySelectorAll('span')].find((e) => e.textContent === 'Quota bar flickers on reconnect');
    const r = e.getBoundingClientRect();
    return [Math.round(r.x), Math.round(r.y)];
  })()`);
  check(title[0] <= 12 && title[1] <= 24, 'the header keeps no padding of the loading screen', title.join(', '));
  const card = await tab.js(`(() => {
    const e = [...document.querySelectorAll('[data-scroll]')].find((e) => e.innerText.startsWith('Needs approval'));
    return [e.scrollHeight, e.clientHeight];
  })()`);
  check(card[0] <= card[1] + 1, 'the approval card shows all of itself', card.join(' of '));

  // The room around a small control presses it.
  const beside = await tab.js(`(() => {
    const b = [...document.querySelectorAll('[data-touch] button')].find((b) => b.getBoundingClientRect().height < 30);
    if (!b) return null;
    const r = b.getBoundingClientRect(), x = r.x + r.width / 2, y = r.y + r.height / 2;
    return [r.height, document.elementFromPoint(x, y + 15)?.closest('button') === b];
  })()`);
  check(beside?.[1] === true, 'a press beside a small control reaches it', JSON.stringify(beside));

  // A note makes the card taller; the longer question under it gives way.
  await tab.tap(...(await button(tab, 'Add note')));
  await sleep(700);
  const note = await tab.js(`(() => {
    const view = [...document.querySelectorAll('[data-scroll]')].find((e) => e.innerText.startsWith('Needs approval'));
    const field = view.querySelector('input, textarea').getBoundingClientRect();
    return [getComputedStyle(view).overflowX, view.scrollHeight - view.clientHeight, Math.round(field.height)];
  })()`);
check(note[0] === 'hidden' && note[1] <= 1, 'the card with a note shows all of itself', note.join(', '));
  const apart = await tab.js(`(() => {
    const between = [...document.querySelectorAll('[data-gap]')].find((e) => e.previousElementSibling?.innerText?.startsWith('Needs approval') && e.nextElementSibling?.innerText?.startsWith('Question'));
    return between?.getBoundingClientRect().height ?? null;
  })()`);
  check(apart === 8, 'the cards stand apart', String(apart));
  await tab.tap(...(await button(tab, 'Remove note')));
  await sleep(500);

  for (const label of ['Approve', 'Skip']) {
    await tab.tap(...(await button(tab, label)));
    await sleep(700);
  }
  const fill = await tab.js(`(() => {
    const share = [...document.querySelectorAll('[data-share]')].find((e) => e.getBoundingClientRect().y < 60);
    const box = share?.firstElementChild?.firstElementChild;
    const r = box?.getBoundingClientRect();
    return r ? [Math.round(r.width), Math.round(r.height), Math.round(r.x), Math.round(r.y)] : null;
  })()`);
  check(fill !== null && fill[0] > 4 && fill[1] > 0, 'the context meter shows how full it is', JSON.stringify(fill));

  // A finger held on the meter says what it is, and lifted leaves it a while.
  const at = { x: fill[2] + 10, y: fill[3] + 1 };
  await tab.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [at] });
  await sleep(900);
  const held = await drawn(tab, '>Context: ');
  await tab.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  await sleep(200);
  const lingers = await drawn(tab, '>Context: ');
  await sleep(3000);
  const gone = !(await drawn(tab, '>Context: '));
  check(held && lingers && gone, 'a held finger shows the tooltip', `${held} ${lingers} ${gone}`);

  tab = await open(420);
  const wide = await actions();
  check(narrow[1] - narrow[0] > 10 && narrow[0] - narrow[2] > 10, 'where thirds would not fit, each button keeps its width', narrow.join(' '));
  check(Math.max(...wide) - Math.min(...wide) <= 1, 'with room for the widest, the buttons are thirds', wide.join(' '));

  console.log('\n600, mouse');
  tab = await open(600, { phone: false });
  const strip = () => tab.js(`(() => {
    const e = [...document.querySelectorAll('[data-scroll=x]')].find((e) => e.innerText.includes('Read the quota widget tests'));
    const r = e.getBoundingClientRect();
    return [e.scrollLeft, r.x, r.y + r.height / 2, e.scrollWidth - e.clientWidth];
  })()`);
  const [, x, y, over] = await strip();
  await tab.mouse('mouseMoved', x + 400, y);
  await tab.mouse('mousePressed', x + 400, y, { button: 'left', buttons: 1, clickCount: 1 });
  for (let i = 1; i <= 8; i++) {
    await tab.mouse('mouseMoved', x + 400 - 30 * i, y, { button: 'left', buttons: 1 });
    await sleep(40);
  }
  await tab.mouse('mouseReleased', x + 60, y, { button: 'left', clickCount: 1 });
  await sleep(900);
  const [moved] = await strip();
  check(over > 0 && moved > 100, 'a mouse drags the crew strip sideways', `${moved} of ${over}`);

  console.log('\n1200, mouse and keys');
  tab = await open(1200);
  const ear = await tab.js(`(() => {
    const words = [...document.querySelectorAll('span')].find((e) => e.textContent === 'Go on, and say what changed.');
    const bubble = words?.closest('[data-box]');
    const r = bubble?.querySelector('[data-paint] span span')?.getBoundingClientRect();
    return r ? [Math.round(r.width), Math.round(r.height)] : null;
  })()`);
  check(ear !== null && ear[0] > 0 && ear[1] > 0, 'the sent bubble wears its ear', JSON.stringify(ear));
  // The middle of the transcript's column and of the composer's card, each the
  // first box round a part of it that is nearly the content's width.
  const middles = await tab.js(`(() => {
    const middle = (e) => {
      while (e.getBoundingClientRect().width < 700) e = e.parentElement;
      const r = e.getBoundingClientRect();
      return Math.round(r.x + r.width / 2);
    };
    const prose = [...document.querySelectorAll('span')].find((e) => e.textContent.startsWith('The figure now stays'));
    return [middle(prose), middle(document.querySelector('[aria-label=Send]'))];
  })()`);
  check(middles[0] === middles[1], 'the transcript stands over the composer', middles.join(' '));
  const label = await tab.js(`(() => {
    const e = [...document.querySelectorAll('span')].find((e) => e.textContent === '31% context');
    const r = e.getBoundingClientRect();
    return [r.x + r.width / 2, r.y + r.height / 2];
  })()`);
  await tab.mouse('mouseMoved', ...label);
  await sleep(1500);
  const shown = await drawn(tab, '>Context: ');
  await tab.mouse('mouseMoved', 600, 400);
  await sleep(700);
  check(shown && !(await drawn(tab, '>Context: ')), 'a resting mouse shows the tooltip', `${shown}`);

  const answer = () => tab.js(`document.activeElement?.closest('[role=radio]')?.getAttribute('aria-label') ?? ''`);
  const first = await tab.js(`(() => {
    const r = document.querySelector('[role=radio]').getBoundingClientRect();
    return [r.x + r.width / 2, r.y + r.height / 2];
  })()`);
  await tab.tap(...first);
  const from = await answer();
  await tab.key('ArrowDown');
  const to = await answer();
  await tab.key('ArrowUp');
  const back = await answer();
  check(from.startsWith('Only on hover') && to === 'Always' && back === from, 'the arrows move between the answers', `${from} | ${to} | ${back}`);

  const errors = tabs.flatMap((t) => t.log).filter((l) => /^exception|^error/i.test(l));
  check(errors.length === 0, 'no errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
  server.close();
}
console.log(failed ? `\n${failed} failed` : '\nall ok');
process.exit(failed ? 1 : 0);
