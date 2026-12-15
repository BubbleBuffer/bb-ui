import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  ActionScope, intentHandler, pickIntent, rootScope, valueIntent, type ActionHandler, type RouteInfo,
} from '../src/behavior/intents.ts';

const open = valueIntent('Open', 'a');
const handler = (calls: string[], name: string, enabled = true): ActionHandler => ({
  enabled: () => enabled,
  run: () => calls.push(name),
});

test('an intent runs the nearest enabled action above the control', () => {
  const calls: string[] = [];
  const outer = rootScope.child({ Open: handler(calls, 'outer') });
  const disabled = outer.child({ Open: handler(calls, 'disabled', false) });
  const inner = disabled.child({});
  intentHandler(inner, open)?.();
  assert.deepEqual(calls, ['outer']);
  assert.equal(intentHandler(rootScope, open), null);
});

test('inside a route, an intent nothing answers is looked up again from the opener', () => {
  const calls: string[] = [];
  const opener = rootScope.child({ Open: handler(calls, 'opener') });
  const route: RouteInfo = { opener, answersPick: false, close: () => calls.push('closed') };
  const inside = rootScope.child({}, route).child({});
  intentHandler(inside, open)?.();
  assert.deepEqual(calls, ['opener']);
});

test('a PickIntent nothing answers closes a popover with its value, but not a modal', () => {
  const closed: unknown[] = [];
  const popover: RouteInfo = { opener: rootScope, answersPick: true, close: (v) => closed.push(v) };
  const modal: RouteInfo = { opener: rootScope, answersPick: false, close: (v) => closed.push(v) };
  intentHandler(new ActionScope(null, {}, popover), pickIntent('x'))?.();
  assert.deepEqual(closed, ['x']);
  assert.equal(intentHandler(new ActionScope(null, {}, modal), pickIntent('x')), null);
});

test('an action the route placed answers even when disabled, without handing over to the opener', () => {
  const calls: string[] = [];
  const opener = rootScope.child({ Open: handler(calls, 'opener') });
  const route: RouteInfo = { opener, answersPick: false, close: () => {} };
  const inside = rootScope.child({}, route).child({ Open: handler(calls, 'inside', false) });
  assert.equal(intentHandler(inside, open), null);
});
