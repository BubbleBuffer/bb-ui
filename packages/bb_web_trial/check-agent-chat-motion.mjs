// The movement of the chat sample: the pulsing dots, the fade over the end of
// the transcript, and the place kept when the list stops following.
//
//   node check-agent-chat-motion.mjs <out>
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

/** How far the transcript is from its end. */
const place = (tab) => tab.js(`(() => { const e = [...document.querySelectorAll('[data-list]')].find((e) => e.scrollHeight > 10000); return Math.round(e.scrollHeight - e.clientHeight - e.scrollTop); })()`);
const button = (tab, label) => tab.js(`(() => {
  const b = [...document.querySelectorAll('button')].find((b) => b.innerText.trim().startsWith(${JSON.stringify(label)}));
  const r = b.getBoundingClientRect();
  return [r.x + r.width / 2, r.y + r.height / 2];
})()`);
const jump = (tab) => tab.js(`(() => {
  const b = [...document.querySelectorAll('button')].find((b) => b.innerText.trim() === 'Jump to latest');
  if (!b) return null;
  const r = b.getBoundingClientRect();
  return [r.x + r.width / 2, r.y + r.height / 2];
})()`);
const pulses = (tab) => tab.js(`document.getAnimations().filter((a) => a.animationName === 'bbpulse' && a.playState === 'running').length`);

try {
  console.log('\n1200, mouse');
  const tab = await open(1200);
  check((await pulses(tab)) > 0, 'the running dots pulse', `${await pulses(tab)}`);
  // The dock gives the transcript its room.
  for (const label of ['Approve', 'Skip']) {
    await tab.tap(...(await button(tab, label)));
    await sleep(700);
  }
  const slant = await tab.js(`getComputedStyle(document.body).fontSynthesisStyle`);
  check(slant === 'auto', 'the browser may slant italics', slant);

  await tab.mouse('mouseWheel', 600, 400, { deltaX: 0, deltaY: -300 });
  await sleep(900);
  const away = await place(tab);
  check(away > 200 && away < 450, 'one step of the wheel leaves the end by that step', `${away}`);
  const at = await jump(tab);
  const faded = await tab.js(`[...document.querySelectorAll('div')].some((e) => getComputedStyle(e).maskImage.startsWith('linear-gradient'))`);
  check(at !== null && faded, 'the words fade under the way back', `${faded}`);
  await tab.tap(...at);
  await sleep(1500);
  check((await place(tab)) <= 2 && (await jump(tab)) === null, 'and it leads to the end', `${await place(tab)}`);

  console.log('\n390, touch, reduced motion');
  const still = await open(390, { still: true });
  check((await pulses(still)) === 0, 'nothing pulses', `${await pulses(still)}`);

  const errors = tabs.flatMap((t) => t.log).filter((l) => /^exception|^error/i.test(l));
  check(errors.length === 0, 'no errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
  server.close();
}
console.log(failed ? `\n${failed} failed` : '\nall ok');
process.exit(failed ? 1 : 0);
