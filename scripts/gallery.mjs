#!/usr/bin/env node
// Opens the catalog without Flutter: fetches the web build the `ci` workflow
// publishes (artifact `primitives-gallery-web`) and serves it on this machine.
//
//   node scripts/gallery.mjs              newest successful run on main
//   node scripts/gallery.mjs --run <id>   a given run (a pull request's, say)
//   node scripts/gallery.mjs --port 8765  another port
//
// Needs Node 18+ and a logged-in `gh`. No packages, no hosting: the build is
// kept in the temp folder and served on 127.0.0.1 only.

import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, statSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { extname, join, normalize, sep } from 'node:path';

const repo = 'BubbleBuffer/bb-ui';
const artifact = 'primitives-gallery-web';

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const at = args.indexOf(name);
  return at >= 0 ? args[at + 1] : fallback;
};
const port = Number(option('--port', '8765'));

const gh = (...a) =>
  execFileSync('gh', a, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] }).trim();

let run = option('--run');
if (!run) {
  run = gh(
    'run', 'list', '--repo', repo, '--workflow', 'ci.yml', '--branch', 'main',
    '--status', 'success', '--limit', '1', '--json', 'databaseId',
    '--jq', '.[0].databaseId',
  );
  if (!run) {
    console.error('No successful ci run on main found.');
    process.exit(1);
  }
}

const root = join(tmpdir(), 'bb-ui-gallery', String(run));
if (!existsSync(join(root, 'index.html'))) {
  mkdirSync(root, { recursive: true });
  console.log(`Downloading ${artifact} of run ${run}...`);
  gh('run', 'download', run, '--repo', repo, '--name', artifact, '--dir', root);
}

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json',
  '.wasm': 'application/wasm',
  '.css': 'text/css',
  '.png': 'image/png',
  '.ico': 'image/x-icon',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.map': 'application/json',
};

createServer((request, response) => {
  const path = decodeURIComponent(new URL(request.url, 'http://x').pathname);
  let file = normalize(join(root, path));
  if (file !== root && !file.startsWith(root + sep)) {
    response.writeHead(403).end();
    return;
  }
  if (existsSync(file) && statSync(file).isDirectory()) file = join(file, 'index.html');
  if (!existsSync(file)) {
    response.writeHead(404).end();
    return;
  }
  response.writeHead(200, {
    'content-type': types[extname(file)] ?? 'application/octet-stream',
    'cross-origin-opener-policy': 'same-origin',
    'cross-origin-embedder-policy': 'credentialless',
  });
  response.end(readFileSync(file));
}).listen(port, '127.0.0.1', () => {
  console.log(`Catalog of run ${run}: http://127.0.0.1:${port}/`);
  console.log('Deep links: #/buttons, #/MenuItem, #/scene/search. Ctrl+C stops.');
});
