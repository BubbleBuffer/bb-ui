import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

const pkg = path.resolve(import.meta.dirname, '..');
const reference = path.resolve(pkg, '../../parity/reference/tokens.json');

const check = (file: string) =>
  spawnSync(process.execPath, [path.join(pkg, 'scripts/tokens.mjs'), file, '--check'], { encoding: 'utf8' });

test('tokens --check passes on the reference and fails when a token changes', { skip: !fs.existsSync(reference) }, () => {
  assert.equal(check(reference).status, 0);
  const tokens = JSON.parse(fs.readFileSync(reference, 'utf8'));
  tokens.themes.light.colors.accent = '#123456ff';
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'bb-tokens-'));
  const changed = path.join(dir, 'tokens.json');
  fs.writeFileSync(changed, JSON.stringify(tokens));
  try {
    assert.equal(check(changed).status, 1);
  } finally {
    fs.rmSync(dir, { recursive: true });
  }
});
