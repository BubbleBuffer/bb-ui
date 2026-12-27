#!/usr/bin/env node
// Serves a mockup board on this machine, or writes pictures of it.
//
//   node apps/mockups/serve.mjs <board folder> [--port 8890] [--app <folder>]
//   node apps/mockups/serve.mjs <board folder> --shot <folder>
//        [--size phone|desktop] [--theme light|dark] [--browser <file>]
//
// The folder holds board.json. The page loads it again when it changes, and
// comments go to comments.json beside it: the one file this server writes. Of
// the rest of the folder it serves the pictures only.
// --app is the built app, by default build/web here. Needs Node 22 and no
// packages. It listens on 127.0.0.1 only. See docs/mockups.md.

import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { existsSync, watch } from 'node:fs';
import { mkdir, mkdtemp, readFile, realpath, rename, rm, stat, unlink, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, extname, join, normalize, resolve, sep } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const largestBody = 4 * 1024 * 1024;

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.css': 'text/css',
  '.png': 'image/png',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
};

const pictures = {
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
};
const pictureType = (file) => pictures[extname(file).toLowerCase()];

/// Starts the server and resolves to { port, close } once it listens.
export async function serve({ board, app, port = 0 }) {
  const comments = join(board, 'comments.json');
  const listeners = new Set();
  let hosts = [];

  const server = createServer(async (request, response) => {
    const answer = (status, body, type = 'text/plain; charset=utf-8') => {
      response.writeHead(status, {
        'content-type': type,
        'cache-control': 'no-store',
        'x-content-type-options': 'nosniff',
      });
      response.end(body);
    };
    try {
      // Another site must not reach the board through this browser, by its own
      // address or by a name that points here.
      const { host, origin } = request.headers;
      if (!hosts.includes(host)) return answer(403, 'Unknown host');
      if (origin !== undefined && !hosts.some((h) => origin === `http://${h}`)) {
        return answer(403, 'Unknown origin');
      }
      const path = decodeURIComponent(new URL(request.url, 'http://x').pathname);
      if (path === '/api/comments.json' && request.method === 'PUT') {
        if (!/^application\/json\b/.test(request.headers['content-type'] ?? '')) {
          return answer(415, 'Comments have to be JSON');
        }
        const text = await body(request);
        if (text === null) return answer(413, 'Too large');
        if (!isComments(text)) return answer(400, 'Not a list of comments');
        await writeWhole(comments, text);
        return answer(204);
      }
      if (request.method !== 'GET' && request.method !== 'HEAD') {
        return answer(405, 'Only reading is possible here');
      }
      if (path === '/api/changes') {
        response.writeHead(200, {
          'content-type': 'text/event-stream',
          'cache-control': 'no-store',
        });
        response.write(':\n\n');
        listeners.add(response);
        request.on('close', () => listeners.delete(response));
        return;
      }
      if (path === '/api/board.json') {
        const text = await readOr(join(board, 'board.json'), null);
        return text === null
          ? answer(404, 'There is no board.json in the folder')
          : answer(200, text, types['.json']);
      }
      if (path === '/api/comments.json') {
        const none = '{"v":1,"comments":[]}\n';
        return answer(200, await readOr(comments, none), types['.json']);
      }
      if (path.startsWith('/api/pictures/')) {
        const file = await pictureIn(board, path.slice('/api/pictures/'.length));
        return file === null
          ? answer(404, 'There is no such picture in the folder')
          : answer(200, await readFile(file), pictureType(file));
      }
      const file = normalize(join(app, path === '/' ? 'index.html' : path));
      if (!file.startsWith(app + sep)) return answer(403, 'Outside the app');
      const bytes = await readOr(file, null, null);
      return bytes === null
        ? answer(404, 'Not found')
        : answer(200, bytes, types[extname(file)] ?? 'application/octet-stream');
    } catch (error) {
      if (!response.headersSent) answer(500, error.message);
      else response.end();
    }
  });

  // Editors save in several steps, so wait for a quiet moment.
  let quiet;
  const watcher = watch(board, { recursive: true }, (_, name) => {
    if (name !== 'board.json' && name !== 'comments.json' && !pictureType(name ?? '')) return;
    clearTimeout(quiet);
    quiet = setTimeout(() => {
      for (const listener of listeners) listener.write('data: changed\n\n');
    }, 100);
  });

  await new Promise((done, fail) => {
    server.once('error', fail);
    server.listen(port, '127.0.0.1', done);
  });
  const at = server.address().port;
  hosts = [`127.0.0.1:${at}`, `localhost:${at}`];
  return {
    port: at,
    close: () => {
      clearTimeout(quiet);
      watcher.close();
      for (const listener of listeners) listener.end();
      server.closeAllConnections();
      return new Promise((done) => server.close(done));
    },
  };
}

// The picture's own file, or null for anything else: a path or a link that
// leads out of the folder, and a file or a link's target of another type.
async function pictureIn(board, name) {
  const file = resolve(board, name);
  if (!file.startsWith(board + sep) || !pictureType(file)) return null;
  try {
    const [folder, target] = await Promise.all([realpath(board), realpath(file)]);
    const inside = target.startsWith(folder + sep) && pictureType(target);
    return inside && (await stat(target)).isFile() ? target : null;
  } catch (error) {
    if (['ENOENT', 'ENOTDIR', 'ELOOP', 'ERR_INVALID_ARG_VALUE'].includes(error.code)) return null;
    throw error;
  }
}

async function readOr(file, fallback, encoding = 'utf8') {
  try {
    return await readFile(file, encoding);
  } catch (error) {
    if (['ENOENT', 'EISDIR', 'ENOTDIR'].includes(error.code)) return fallback;
    throw error;
  }
}

async function body(request) {
  const parts = [];
  let size = 0;
  for await (const part of request) {
    size += part.length;
    if (size > largestBody) return null;
    parts.push(part);
  }
  return Buffer.concat(parts).toString('utf8');
}

function isComments(text) {
  try {
    return Array.isArray(JSON.parse(text)?.comments);
  } catch {
    return false;
  }
}

// Whole or not at all: a reader never sees half a file.
async function writeWhole(file, text) {
  const draft = `${file}.${randomUUID()}.tmp`;
  try {
    await writeFile(draft, text, { flag: 'wx' });
    await rename(draft, file);
  } catch (error) {
    await unlink(draft).catch(() => {});
    throw error;
  }
}

// --- Pictures ---------------------------------------------------------------

const browsers = [
  ...['ProgramFiles', 'ProgramFiles(x86)', 'LOCALAPPDATA']
    .filter((name) => process.env[name])
    .flatMap((name) => [
      join(process.env[name], 'Google/Chrome/Application/chrome.exe'),
      join(process.env[name], 'Microsoft/Edge/Application/msedge.exe'),
    ]),
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
  '/usr/bin/microsoft-edge',
];

const patience = 30_000;
const pictureWidth = { phone: 1300, desktop: 1900 };

async function shoot({ board, app, out, sizes, themes, browser }) {
  const exe = browser ?? browsers.find((file) => existsSync(file));
  if (!exe) throw new Error('No Chrome or Edge found. Name one with --browser.');
  const { versions, screens } = readable(await readOr(join(board, 'board.json'), ''));
  await mkdir(out, { recursive: true });
  const server = await serve({ board, app });
  const profile = await mkdtemp(join(tmpdir(), 'mockups-'));
  const child = spawn(
    exe,
    [
      '--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
      '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', 'about:blank',
    ],
    { stdio: ['ignore', 'ignore', 'pipe'] },
  );
  const gone = new Promise((done) => child.once('exit', done));
  let page;
  try {
    page = await connect(await debugAddress(child));
    for (const size of sizes) {
      for (const theme of themes) {
        const end = `${size}-${theme}.png`;
        const view = (more) =>
          `http://127.0.0.1:${server.port}/?${new URLSearchParams({ shot: '1', size, theme, ...more })}`;
        await picture(page, view({}), join(out, `board-${end}`), pictureWidth[size]);
        for (const version of versions) {
          for (const screen of screens) {
            const name = [version, screen].map((id) => id.replace(/[^\w-]/g, '_')).join('-');
            await picture(page, view({ version, screen }), join(out, `${name}-${end}`), pictureWidth[size]);
          }
        }
      }
    }
  } finally {
    await page?.send('Browser.close').catch(() => {});
    const stop = setTimeout(() => child.kill(), 5000);
    await gone;
    clearTimeout(stop);
    await server.close();
    await rm(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }).catch(() => {});
  }
}

// The ids to take pictures of; a broken board still gets its board picture.
function readable(text) {
  try {
    const board = JSON.parse(text);
    const ids = (list) =>
      (Array.isArray(list) ? list : []).map((item) => item?.id).filter((id) => typeof id === 'string' && id);
    return { versions: ids(board?.versions), screens: ids(board?.screens) };
  } catch {
    return { versions: [], screens: [] };
  }
}

async function picture(page, url, file, width) {
  const set = (w, h) =>
    page.send('Emulation.setDeviceMetricsOverride', {
      width: w, height: h, deviceScaleFactor: 1, mobile: false,
    });
  await set(width, 1000);
  await page.send('Page.navigate', { url: 'about:blank' });
  await page.send('Page.navigate', { url });
  const [w, h] = await ready(page, url);
  // One screen is cut to its own size, a board keeps the page's width.
  await set(url.includes('version=') ? w : width, h);
  await page.evaluate(
    'new Promise((done) => setTimeout(() => requestAnimationFrame(() => requestAnimationFrame(done)), 300))',
  );
  const { data } = await page.send('Page.captureScreenshot', { format: 'png' });
  await writeFile(file, Buffer.from(data, 'base64'));
  console.log(file);
}

async function ready(page, url) {
  const end = Date.now() + patience;
  while (Date.now() < end) {
    const size = await page
      .evaluate("document.documentElement?.getAttribute('data-ready')")
      .catch(() => null);
    if (size) return size.split('x').map(Number);
    await new Promise((done) => setTimeout(done, 100));
  }
  throw new Error(`The page did not get ready: ${url}`);
}

function debugAddress(child) {
  return new Promise((done, fail) => {
    let text = '';
    const late = setTimeout(() => fail(new Error('The browser did not start.')), patience);
    child.once('error', fail);
    child.stderr.on('data', (part) => {
      text += part;
      const found = /DevTools listening on (ws:\S+)/.exec(text);
      if (found) {
        clearTimeout(late);
        done(found[1]);
      }
    });
  });
}

// One tab of the browser, over its debugging protocol.
async function connect(address) {
  const socket = new WebSocket(address);
  await new Promise((done, fail) => {
    socket.onopen = done;
    socket.onerror = () => fail(new Error('No connection to the browser.'));
  });
  const waiting = new Map();
  let last = 0;
  let session;
  socket.onmessage = ({ data }) => {
    const { id, result, error } = JSON.parse(data);
    const waiter = waiting.get(id);
    if (!waiter) return;
    waiting.delete(id);
    if (error) waiter.fail(new Error(error.message));
    else waiter.done(result);
  };
  socket.onclose = () => {
    for (const { fail } of waiting.values()) fail(new Error('The browser is gone.'));
  };
  const send = (method, params = {}) =>
    new Promise((done, fail) => {
      const id = ++last;
      waiting.set(id, { done, fail });
      const own = method.startsWith('Browser.') || method.startsWith('Target.');
      socket.send(JSON.stringify({ id, method, params, sessionId: own ? undefined : session }));
    });
  const { targetInfos } = await send('Target.getTargets');
  const { targetId } = targetInfos.find((target) => target.type === 'page');
  session = (await send('Target.attachToTarget', { targetId, flatten: true })).sessionId;
  return {
    send,
    evaluate: async (expression) =>
      (await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })).result.value,
  };
}

// --- Command line -----------------------------------------------------------

async function main(args) {
  const options = {};
  let folder;
  for (let i = 0; i < args.length; i++) {
    if (args[i].startsWith('--')) options[args[i].slice(2)] = args[++i];
    else folder ??= args[i];
  }
  const known = ['port', 'app', 'shot', 'size', 'theme', 'browser'];
  const wrong = Object.keys(options).find((name) => !known.includes(name) || options[name] === undefined);
  if (!folder || wrong) {
    throw new Error(
      `${wrong ? `Unknown or empty option --${wrong}.\n` : ''}` +
        'Usage: node serve.mjs <board folder> [--port 8890] [--app <folder>] [--shot <folder>]',
    );
  }
  const board = resolve(folder);
  const app = resolve(options.app ?? join(dirname(fileURLToPath(import.meta.url)), 'build/web'));
  if (!existsSync(join(board, 'board.json'))) throw new Error(`No board.json in ${board}`);
  if (!existsSync(join(app, 'index.html'))) {
    throw new Error(`No built app in ${app}. Run "flutter build web" in apps/mockups, or name one with --app.`);
  }
  const pick = (name, all) => {
    if (options[name] === undefined) return all;
    if (!all.includes(options[name])) throw new Error(`--${name} is one of ${all.join(', ')}`);
    return [options[name]];
  };
  const sizes = pick('size', ['phone', 'desktop']);
  const themes = pick('theme', ['light', 'dark']);
  if (options.shot !== undefined) {
    await shoot({ board, app, out: resolve(options.shot), sizes, themes, browser: options.browser });
    return;
  }
  const { port } = await serve({ board, app, port: Number(options.port ?? 8890) });
  console.log(`http://127.0.0.1:${port}/`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main(process.argv.slice(2)).catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
