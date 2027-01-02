// node program/check.mjs <folder with note_page and fonts/>
// The compiled note program against what a request may throw at it; Chrome
// reads the page.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { chrome, serve } from '../chrome.mjs';

const folder = path.resolve(process.argv[2]);
const run = (input) => spawnSync(path.join(folder, 'note_page'), [], { input, maxBuffer: 1 << 28 });

// Text that ends what it stands in, with characters no page may hold.
const marks = '</style></title></textarea></script>"\'><script>window.pwn=1</script><img src=x onerror="window.pwn=1"><!-- data-follow &amp; font-family:x';
const text = `${marks} \u0000\u0001\u001b\ud800 end`;
const shown = `${marks} \ufffd end`;
const addresses = ['javascript:window.pwn=1', 'data:text/html,<script>1</script>', ' JavaScript:1', 'java\tscript:1', '//elsewhere.example/x', '/\\elsewhere.example/x', 'vbscript:1', 'file:///etc/hosts'];

const span = (url) => ({ text, bold: true, italic: true, strike: true, code: true, underline: true, color: text, url, page: true, icon: text, date: true });
const cells = (url) => [[span(url)], [span(url)]];
const kinds = ['paragraph', 'heading1', 'heading2', 'heading3', 'bulleted', 'numbered', 'todo', 'quote', 'divider', 'toc', 'toggle', 'toggleheading1', 'toggleheading2', 'toggleheading3', 'callout', 'code', 'image', 'file', 'bookmark', 'page', 'table', 'database', 'columns', 'column', text];
const block = (kind, url) => ({ kind, spans: [span(url)], color: text, start: text, checked: text, icon: text, text, language: text, url, width: text, name: text, size: text, title: text, total: text, head: cells(url), rows: [cells(url)], align: [text], children: [{ kind: 'paragraph', spans: [span(url)] }] });
let deep = { kind: 'toggle', spans: [{ text: 'deepest' }] };
for (let i = 0; i < 200; i++) deep = { kind: i % 2 ? 'bulleted' : 'toggle', spans: [{ text: 'level' }], children: [deep] };
const request = (url) => JSON.stringify({
  version: 1,
  note: { title: text, icon: text, properties: [{ name: text, value: text }], blocks: [...kinds.map((k) => block(k, url)), deep, 7, null, { kind: 7, spans: 'no' }] },
  page: { description: text, icon: url, fonts: url, from: { label: text, url }, meta: [{ name: text, content: text }, { property: 'og:title', content: text }, {}], preview: { url, site: text, image: { url, width: text, height: 1e999, alt: text }, icon: { url, width: 192, height: 192, alt: text } } },
});
const plain = JSON.stringify({ version: 1, note: { title: text, blocks: [{ kind: 'paragraph', spans: [{ text }] }] }, page: { fonts: 'fonts', icon: '/icon.png', meta: [{ name: 'robots', content: 'noindex' }] } });

for (const broken of ['{"note":{"title":"SECRET"', '["SECRET"]', Buffer.from([0x7b, 0xff, 0x7d]), '']) {
  const out = run(broken);
  assert.notEqual(out.status, 0, `accepted ${broken}`);
  assert.equal(out.stdout.length, 0);
  assert.ok(!String(out.stderr).includes('SECRET'), String(out.stderr));
}

const pages = [plain, ...addresses.map(request), request('https://example.org/a'), request('/a?b=1#c')].map((input) => {
  const out = run(input);
  assert.equal(out.status, 0, String(out.stderr));
  return out.stdout;
});
for (const [input, first] of [[plain, pages[0]], [request('https://example.org/a'), pages.at(-2)]]) {
  assert.ok(run(input).stdout.equals(first), 'a second run wrote other bytes');
}

// The italic face is declared, and left for the browser to ask for.
const head = pages[0].toString();
assert.match(head, /@font-face\{font-family:"Atkinson Hyperlegible Next";src:url\(fonts\/atkinson-italic\.woff2\);font-weight:200 800;font-style:italic\}/);
assert.doesNotMatch(head, /rel="preload"[^>]*atkinson-italic/);

const server = await serve(folder), browser = await chrome();
try {
  const tab = await browser.page();
  for (const [i, html] of pages.entries()) {
    fs.writeFileSync(path.join(folder, 'check.html'), html);
    await tab.go(`${server.url}check.html`, 100);
    const found = await tab.js(`(() => {
      const all = [...document.querySelectorAll('*')];
      const bad = (v) => { const u = new URL(v, location.href); return !['http:', 'https:', 'mailto:'].includes(u.protocol) || !/^[a-z][a-z0-9+.-]*:/i.test(v) && u.host !== location.host; };
      return {
        scripts: document.scripts.length,
        ran: window.pwn ?? null,
        handlers: all.flatMap((e) => e.getAttributeNames().filter((n) => n.startsWith('on'))),
        addresses: all.flatMap((e) => ['href', 'src', 'srcset'].map((n) => e.getAttribute(n)).filter((v) => v !== null && v !== 'data:,' && bad(v))),
        previews: [...document.querySelectorAll('meta[property="og:url"],meta[property="og:image"]')].map((e) => e.content).filter((v) => !/^https?:/i.test(v)),
        injected: all.filter((e) => e.getAttribute('src') === 'x').length,
        title: document.title,
        deepest: document.body.textContent.includes('deepest'),
        heading: document.querySelector('h1,[role=heading][aria-level="1"]')?.textContent,
        metas: [...document.querySelectorAll('head > meta')].length,
        strays: [...document.querySelectorAll('head > *')].filter((e) => !['META', 'TITLE', 'LINK', 'STYLE'].includes(e.tagName)).length,
      };
    })()`);
    const squeezed = (s) => s.replace(/\s+/g, ' ').trim();
    assert.deepEqual(
      { ...found, title: squeezed(found.title), heading: squeezed(found.heading), metas: undefined },
      // The note's icon stands before its title in the heading; only the first page has none.
      { scripts: 0, ran: null, handlers: [], addresses: [], previews: [], injected: 0, title: squeezed(shown), heading: squeezed(i ? `${shown} ${shown}` : shown), deepest: i > 0, metas: undefined, strays: 0 },
      `page ${i}`,
    );
    assert.ok(found.metas >= 3, `page ${i}: ${found.metas} meta tags`);
  }
  // The fonts beside the program are ones a browser reads.
  fs.writeFileSync(path.join(folder, 'check.html'), pages[0]);
  await tab.go(`${server.url}check.html`, 100);
  for (const family of ['Atkinson Hyperlegible Next', 'Bricolage Grotesque', 'Fragment Mono']) {
    assert.deepEqual(await tab.js(`document.fonts.load('16px "${family}"', 'a').then((f) => f.map((f) => f.status))`), ['loaded'], family);
  }
  assert.deepEqual(await tab.js(`document.fonts.load('italic 16px "Atkinson Hyperlegible Next"', 'a').then((f) => f.map((f) => [f.style, f.status]))`), [['italic', 'loaded']]);
} finally {
  await browser.close();
  server.close();
  fs.rmSync(path.join(folder, 'check.html'), { force: true });
}
console.log(`ok: ${pages.length} pages`);
