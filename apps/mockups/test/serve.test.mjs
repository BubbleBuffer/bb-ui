// node --test apps/mockups/test/serve.test.mjs

import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readdir, readFile, rm, writeFile } from 'node:fs/promises';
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
  return { board, server, send };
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
