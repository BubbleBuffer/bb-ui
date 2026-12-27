// node --test apps/mockups/test/serve.test.mjs

import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readdir, readFile, rm, symlink, writeFile } from 'node:fs/promises';
import { request } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { serve } from '../serve.mjs';

const comments = '{"v":1,"comments":[]}\n';

async function started(t) {
  const root = await mkdtemp(join(tmpdir(), 'mockups-test-'));
  const board = join(root, 'board');
  const app = join(root, 'app');
  await mkdir(board);
  await mkdir(app);
  await writeFile(join(board, 'board.json'), '{"v":1}');
  await writeFile(join(app, 'index.html'), 'the app');
  const server = await serve({ board, app });
  t.after(async () => {
    await server.close();
    await rm(root, { recursive: true });
  });
  const send = (method, path, headers = {}, body) =>
    new Promise((done, fail) => {
      const call = request({ host: '127.0.0.1', port: server.port, method, path, headers }, (answer) => {
        answer.resume();
        answer.on('end', () => done(answer.statusCode));
      });
      call.on('error', fail);
      call.end(body);
    });
  return { root, board, server, send };
}

const json = { 'content-type': 'application/json' };

test('a foreign host or origin is refused', async (t) => {
  const { board, server, send } = await started(t);
  const own = `127.0.0.1:${server.port}`;
  assert.equal(await send('GET', '/api/board.json', { origin: `http://${own}` }), 200);
  for (const headers of [
    { host: `evil.example:${server.port}` },
    { origin: 'http://evil.example' },
    { origin: 'null' },
  ]) {
    assert.equal(await send('GET', '/api/board.json', headers), 403);
    assert.equal(await send('PUT', '/api/comments.json', { ...json, ...headers }, comments), 403);
  }
  assert.deepEqual(await readdir(board), ['board.json']);
});

test('only comments.json is written, and only with comments', async (t) => {
  const { board, send } = await started(t);
  assert.equal(await send('PUT', '/api/board.json', json, comments), 405);
  assert.equal(await send('PUT', '/api/..%2fother.json', json, comments), 405);
  assert.equal(await send('PUT', '/api/comments.json', json, '{"v":1,'), 400);
  assert.deepEqual(await readdir(board), ['board.json']);
  assert.equal(await send('PUT', '/api/comments.json', json, comments), 204);
  assert.deepEqual((await readdir(board)).sort(), ['board.json', 'comments.json']);
  assert.equal(await readFile(join(board, 'comments.json'), 'utf8'), comments);
  assert.equal(await readFile(join(board, 'board.json'), 'utf8'), '{"v":1}');
  assert.equal(await send('GET', '/..%2fboard%2fboard.json'), 403);
});

test('pictures come from the folder and its subfolders', async (t) => {
  const { board, send } = await started(t);
  await mkdir(join(board, 'faces'));
  for (const name of ['a.png', 'b.JPG', 'c.jpeg', 'faces/d e.webp']) {
    await writeFile(join(board, name), 'bytes');
    assert.equal(await send('GET', `/api/pictures/${encodeURI(name)}`), 200, name);
  }
  assert.equal(await send('GET', '/api/pictures/gone.png'), 404);
  assert.equal(await send('GET', '/api/pictures/faces'), 404);
});

test('no path leads to a picture outside the folder', async (t) => {
  const { root, send } = await started(t);
  await writeFile(join(root, 'secret.png'), 'bytes');
  const absolute = encodeURIComponent(join(root, 'secret.png'));
  for (const path of ['..%2fsecret.png', '..%5csecret.png', 'x%2f..%2f..%2fsecret.png', absolute]) {
    assert.equal(await send('GET', `/api/pictures/${path}`), 404, path);
  }
});

test('no link leads to a picture outside the folder', async (t) => {
  const { root, board, send } = await started(t);
  await mkdir(join(root, 'private'));
  await writeFile(join(root, 'private', 'secret.png'), 'bytes');
  // A junction, which Windows makes without special rights.
  await symlink(join(root, 'private'), join(board, 'faces'), 'junction');
  assert.equal(await readFile(join(board, 'faces', 'secret.png'), 'utf8'), 'bytes');
  assert.equal(await send('GET', '/api/pictures/faces/secret.png'), 404);
});

test('nothing but pictures is served, whatever a link calls itself', async (t) => {
  const { board, send } = await started(t);
  for (const name of ['drawing.svg', 'notes.txt', 'page.html', 'plain']) {
    await writeFile(join(board, name), 'bytes');
    assert.equal(await send('GET', `/api/pictures/${name}`), 404, name);
  }
  assert.equal(await send('GET', '/api/pictures/board.json'), 404);
  try {
    await symlink(join(board, 'drawing.svg'), join(board, 'link.png'));
  } catch (error) {
    // Windows without the right to make links.
    if (error.code === 'EPERM') return;
    throw error;
  }
  assert.equal(await send('GET', '/api/pictures/link.png'), 404);
});
