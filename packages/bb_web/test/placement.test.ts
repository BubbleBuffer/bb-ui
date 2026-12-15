import assert from 'node:assert/strict';
import { test } from 'node:test';
import { placeBelow, placePopover } from '../src/behavior/placement.ts';

const window = { width: 400, height: 300 };

test('a popover sits under its anchor and flips above when there is no room below', () => {
  const child = { width: 100, height: 80 };
  assert.deepEqual(placePopover({ left: 50, top: 20, width: 60, height: 30 }, child, window, 8, 4), { x: 50, y: 54 });
  assert.deepEqual(placePopover({ left: 50, top: 250, width: 60, height: 30 }, child, window, 8, 4), { x: 50, y: 166 });
});

test('a popover stays inside the window margin sideways', () => {
  const p = placePopover({ left: 380, top: 20, width: 20, height: 20 }, { width: 100, height: 40 }, window, 8, 4);
  assert.equal(p.x, 292);
});

test('a tooltip is centred under its anchor, flips above when there is no room, and is clamped to the window', () => {
  const p = placeBelow({ left: 0, top: 10, width: 20, height: 20 }, { width: 80, height: 24 }, window, 8, 6);
  assert.deepEqual(p, { x: 8, y: 36 });
  const low = placeBelow({ left: 100, top: window.height - 30, width: 20, height: 20 }, { width: 80, height: 24 }, window, 8, 6);
  assert.equal(low.y, window.height - 30 - 6 - 24);
});
