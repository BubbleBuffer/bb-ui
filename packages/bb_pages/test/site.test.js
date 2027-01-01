import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';
import { run } from '../src/cli.js';
import { PagesError, renderSite } from '../src/index.js';

/** Renders `{path: text}` and gives the finished files by path. */
function site(contents, config = {}, more = {}) {
  const pages = Object.entries(contents).map(([file, text]) => ({ path: file, text }));
  const files = [...Object.keys(contents), ...(more.files ?? [])];
  return Object.fromEntries(renderSite({ ...more, pages, files, config }).map((output) => [output.path, output.html ?? output.from]));
}

/** The problems of a site that must not build, as `file:line message`. */
function problems(contents, config, more) {
  try {
    site(contents, config, more);
  } catch (error) {
    assert.ok(error instanceof PagesError, error.stack);
    return error.message;
  }
  return assert.fail('it built');
}

test('wrong front matter stops the build with the file, the line and what is allowed', () => {
  const cases = [
    ['blog/a.md', 'titel: A', /^blog\/a\.md:2: unknown field "titel"; a post page has: template, title, description, date, tags, published$/],
    ['blog/a.md', 'title: A\ndate: 31.05.2026', /^blog\/a\.md:3: "date" must be a date written as 2026-05-31$/],
    ['blog/a.md', 'date: 2026-02-30', /"date" must be/],
    ['projects/a.md', 'tint: "#ff0000"', /:2: "tint" must be one of: sky, lilac/],
    ['projects/a.md', 'published: "no"', /:2: "published" must be true or false/],
    ['wiki/a.md', 'order: first', /:2: "order" must be a number/],
    ['wiki/a.md', 'template: page', /:2: "template" must be one of: home, project, post, wiki/],
    ['wiki/a.md', 'title: "A', /^wiki\/a\.md:\d: not valid YAML/],
  ];
  for (const [file, front, expected] of cases) assert.match(problems({ [file]: `---\n${front}\n---\n` }), expected);
});

test('a plain file works: template from its folder, title from its heading or name', () => {
  const out = site({ 'index.md': '# Us', 'projects/box-finder.md': 'Text', 'blog/a.md': '# First *post*\n\nText', 'wiki/README.md': '# Home' });
  assert.match(out['index.html'], /<body class="bbp-home">[\s\S]*Box finder/);
  assert.match(out['blog/a.html'], /<body class="bbp-post">[\s\S]*<h1 id="first-post">First <em>post<\/em><\/h1>/);
  assert.match(out['blog/index.html'], /First post/);
  assert.match(out['wiki/index.html'], /<body class="bbp-wiki">/);
});

test('front matter and raw HTML are shown as text', () => {
  const bad = '<img src=x onerror=alert(1)>"\'';
  const front = JSON.stringify(bad);
  const out = site({
    'projects/a.md': `---\ntitle: ${front}\ntagline: ${front}\nstage: ${front}\nlinks:\n  ${front}: https://a.example/?"><script>\n---\n${bad}\n\n<script>alert(1)</script>`,
    'blog/b.md': `---\ntitle: ${front}\ndescription: ${front}\ntags: [${front}]\n---\n`,
    'wiki/c.md': `---\ntitle: ${front}\n---\n## ${bad}\n\n## Two\n\n\`\`\`${bad}\n${bad}\n\`\`\``,
  }, { url: 'https://a.example' });
  for (const [file, html] of Object.entries(out)) {
    if (/\.(html|xml)$/.test(file)) assert.doesNotMatch(html, /<img src=x|<script>/i, file);
  }
  assert.match(site({ 'wiki/a.md': '<b class="x">hi</b>' }, { html: true })['wiki/a.html'], /<b class="x">hi<\/b>/);
});

test('javascript: and data: addresses are refused wherever a link can be', () => {
  const part = (body) => `\`\`\`part ${body}\n\`\`\``;
  for (const text of [
    '[x](javascript:alert(1))', '[x](<java&#9;script:alert(1)>)', '[x](JAVASCRIPT:alert(1))', '<javascript:alert(1)>',
    '[x][y]\n\n[y]: data:text/html,hi', '![x](data:image/svg+xml,hi)',
    part('cards\n- {title: x, link: "javascript:alert(1)"}'), part('gallery\npictures: [{src: "data:x", alt: ""}]'),
  ]) assert.match(problems({ 'wiki/a.md': `Hi\n\n${text}` }, {}), /^wiki\/a\.md:\d+: (javascript|data): addresses are not allowed/, text);
  assert.match(problems({ 'projects/a.md': '---\nlinks:\n  Go: "java\\nscript:alert(1)"\n---\n' }), /^projects\/a\.md:2: javascript:/);
});

test('wiki links lead to the finished pages, and pages know who links to them', () => {
  const out = site({
    'wiki/README.md': '# Start\n\n[a](sub/a.md#part-two) [[Beta]] [[beta|second]] [file](notes.txt)',
    'wiki/sub/a.md': '---\nmenu: Short\n---\n# Alpha\n\n## Part two\n\n[up](../README.md) [folder](../)',
    'wiki/sub/beta.md': '# Beta',
  }, {}, { files: ['wiki/notes.txt'] });
  assert.match(out['wiki/index.html'], /<a href="sub\/a\.html#part-two">a<\/a> <a href="sub\/beta\.html">Beta<\/a> <a href="sub\/beta\.html">second<\/a> <a href="notes\.txt">/);
  assert.match(out['wiki/sub/a.html'], /<a href="\.\.\/index\.html">up<\/a> <a href="\.\.\/index\.html">folder<\/a>/);
  assert.match(out['wiki/sub/beta.html'], /Linked from<\/h2><ul><li><a href="\.\.\/index\.html">Start<\/a>/);
  assert.equal(out['wiki/notes.txt'], 'wiki/notes.txt');
  assert.match(out['wiki/sub/a.html'], /<nav aria-label="Pages">[\s\S]*>Short<\/a>/);
  assert.match(out['wiki/sub/a.html'], /<h1[^>]*>Alpha<\/h1>/);
});

test('broken links are errors with file and line, and warnings with loose', () => {
  const contents = {
    'wiki/a.md': '---\ntitle: A\n---\n\nHello\n[x](gone.md)\n\n| t |\n| - |\n| [x](b.md#nope) |\n\n[[Nobody]] ![p](p.png)\n[out](../../secret.md)',
    'wiki/b.md': '# B',
  };
  const text = problems(contents);
  for (const [line, what] of [[6, /gone\.md/], [10, /no heading "#nope"/], [12, /Nobody/], [12, /p\.png/], [13, /outside the content folder/]]) {
    assert.ok(text.split('\n').some((problem) => problem.startsWith(`wiki/a.md:${line}:`) && what.test(problem)), `${line} ${what} in\n${text}`);
  }
  const warnings = [];
  site(contents, { loose: true }, { onWarn: (problem) => warnings.push(problem) });
  assert.equal(warnings.length, 5);
});

test('an unknown part names the file and the line; a site can bring its own', () => {
  const contents = { 'blog/a.md': 'Hi\n\n```part clock\nzone: UTC\n```' };
  assert.match(problems(contents), /^blog\/a\.md:3: unknown part "clock"; there is: gallery, cards$/);
  const out = site(contents, { parts: { clock: ({ zone }, { escape }) => `<x-clock zone="${escape(zone)}"></x-clock>` } });
  assert.match(out['blog/a.html'], /<x-clock zone="UTC">/);
});

test('only the wiki and pages with code ship a script', () => {
  const out = site({ 'index.md': 'Hi', 'projects/a.md': 'Hi', 'blog/a.md': 'Hi', 'blog/code.md': '    code' });
  for (const file of ['index.html', 'projects/a.html', 'blog/index.html', 'blog/a.html']) assert.doesNotMatch(out[file], /<script/, file);
  assert.match(out['blog/code.html'], /<script defer src="\.\.\/assets\/copy\.js/);
});

test('what is not published is nowhere in the site, also after a build with drafts', async (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'bb-pages-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  t.mock.method(console, 'log', () => {});
  const content = path.join(dir, 'content');
  const out = path.join(dir, 'out');
  fs.mkdirSync(path.join(content, 'blog'), { recursive: true });
  fs.mkdirSync(path.join(content, 'projects'), { recursive: true });
  fs.writeFileSync(path.join(content, 'blog/open.md'), '# Open');
  fs.writeFileSync(path.join(content, 'blog/secret.md'), '---\npublished: false\n---\n# Secret');
  fs.writeFileSync(path.join(content, 'projects/hidden.md'), '---\npublished: false\n---\n# Secret');
  const all = () => fs.readdirSync(out, { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile())
    .map((entry) => entry.name + fs.readFileSync(path.join(entry.parentPath, entry.name), 'utf8')).join('\n');

  assert.equal(await run(['build', content, '--out', out, '--drafts']), 0);
  assert.match(all(), /Secret/);
  assert.equal(await run(['build', content, '--out', out]), 0);
  assert.match(all(), /Open/);
  assert.doesNotMatch(all(), /secret|hidden\.html/i);
  assert.match(problems({ 'blog/a.md': '[x](b.md)', 'blog/b.md': '---\npublished: false\n---\n' }), /^blog\/a\.md:1: .*not published/);
});

test('the corners are cut, a different size at each one', () => {
  const css = site({ 'index.md': 'Hi' })['assets/pages.css'];
  for (const shape of ['panel', 'ctl']) {
    const sizes = ['tl', 'tr', 'br', 'bl'].map((corner) => new RegExp(`--bb-${shape}-${corner}: (\\d+)px`).exec(css)?.[1]);
    assert.equal(new Set(sizes).size, 4, `${shape}: ${sizes}`);
    for (const corner of ['tl', 'tr', 'br', 'bl']) assert.match(css, new RegExp(`--${corner}: var\\(--bb-${shape}-${corner}\\)`));
  }
  assert.match(css, /--outer: polygon\(\s*var\(--tl\) 0, calc\(100% - var\(--tr\)\) 0, 100% var\(--tr\), 100% calc\(100% - var\(--br\)\),\s*calc\(100% - var\(--br\)\) 100%, var\(--bl\) 100%, 0 calc\(100% - var\(--bl\)\), 0 var\(--tl\)\)/);
});
