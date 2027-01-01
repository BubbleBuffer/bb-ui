import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fingerprint } from './cache.mjs';

const build = (font, part = 'one') => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'cache-'));
  for (const [file, text] of Object.entries({
    'index.html': '<link href="site.css"><script src="app.js"></script> see x.js',
    'posts/index.html': '<link href="../site.css">',
    'site.css': 'a { src: url("fonts/a.woff2") }',
    'app.js': 'load("data/cat.json","app.js_1.part.js")',
    'app.js_1.part.js': part,
    'based/index.html': '<base href="../"><style>a{src:url(fonts/a.woff2)}</style>',
    'data/cat.json': '{}',
    'fonts/a.woff2': font,
    'unused.svg': '<svg/>',
  })) {
    fs.mkdirSync(path.dirname(path.join(root, file)), { recursive: true });
    fs.writeFileSync(path.join(root, file), text);
  }
  const names = fingerprint(root);
  const read = (file) => fs.readFileSync(path.join(root, file), 'utf8');
  const result = { names, home: read('index.html'), posts: read('posts/index.html'), css: read(names.get('site.css')), app: read(names.get('app.js')), based: read('based/index.html'), files: fs.readdirSync(root, { recursive: true }).map((f) => f.replaceAll('\\', '/')) };
  fs.rmSync(root, { recursive: true });
  return result;
};

test('every named file gets its content into its name, and a change reaches all who name it', () => {
  const one = build('one'), two = build('two');
  assert.ok(one.home.includes(`"${one.names.get('site.css')}"`) && one.home.includes(`"${one.names.get('app.js')}"`));
  assert.ok(one.home.endsWith('see x.js'));
  assert.ok(one.posts.includes(`"../${one.names.get('site.css')}"`));
  assert.ok(one.css.includes(one.names.get('fonts/a.woff2')) && one.app.includes(one.names.get('data/cat.json')));
  assert.ok(one.files.includes('unused.svg') && !one.files.includes('app.js'));
  assert.notEqual(one.names.get('site.css'), two.names.get('site.css'));
  assert.equal(one.names.get('app.js'), two.names.get('app.js'));
  assert.ok(one.based.includes(`url(${one.names.get('fonts/a.woff2')})`));
});

test("a script's part file is renamed, in the script too, which is then renamed", () => {
  const one = build('one'), two = build('one', 'two');
  assert.match(one.names.get('app.js_1.part.js'), /^app\.js_1\.part\.[0-9a-f]{12}\.js$/);
  assert.ok(one.app.includes(`"${one.names.get('app.js_1.part.js')}"`));
  assert.notEqual(one.names.get('app.js'), two.names.get('app.js'));
});
