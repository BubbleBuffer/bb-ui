// The page the parity runner drives: mounts one scenario case in one theme.
import { render } from '@solidjs/web';
import {
  ActionsContext, rootScope, setCommandShortcuts, type ActionMap,
} from '../src/index.ts';
import { build, openRoute, type RunContext } from './specimens.tsx';

type Json = Record<string, any>;

const lines: string[] = [];
let dispose: (() => void) | undefined;
let pointed: Element | null = null;
const find = (key: string): Element | null => document.getElementById(key);

/** The control a route opens from: the one pointed at last, else the one with the keyboard focus. */
function opener(): Element {
  if (pointed?.isConnected) return pointed;
  const active = document.activeElement;
  return active && active !== document.body ? active : document.body;
}

import { discardRoutes } from '../src/internal/route.tsx';

// The one command the scenarios know: `probe` is Ctrl+K.
setCommandShortcuts((id) => (id === 'probe' ? [{ key: 'k', ctrl: true }] : undefined));

function unmount(): void {
  dispose?.();
  dispose = undefined;
  document.getElementById('stage')!.replaceChildren();
  discardRoutes();
  lines.length = 0;
}

function mount(spec: Json, theme: string): void {
  unmount();
  pointed = null;
  document.documentElement.dataset.theme = theme;
  const [width, height] = spec.stage ?? [400, 300];
  const stage = document.getElementById('stage')!;
  stage.style.cssText = `position:relative;box-sizing:border-box;width:${width}px;height:${height}px;padding:24px;overflow:hidden;background:var(--bb-bg-primary)`;
  const disabled = new Set<string>(spec.disabled ?? []);
  const opens: Json = spec.opens ?? {};
  const run: RunContext = {
    log: (line) => lines.push(line),
    disabled,
    opens,
    opener,
  };
  const actions: ActionMap = {
    ProbeIntent: {
      enabled: (intent) => {
        const name = String(intent.props?.[0]);
        const colon = name.indexOf(':');
        return !disabled.has(name) && !(colon > 0 && disabled.has(name.slice(0, colon)));
      },
      run: (intent) => {
        const name = String(intent.props?.[0]);
        run.log(name);
        const open = opens[name];
        if (open) openRoute(open, run);
      },
    },
  };
  const scope = rootScope.child(actions);
  dispose = render(() => <ActionsContext value={scope}>{build(spec.child, run)}</ActionsContext>, stage);
}

(window as any).bbParity = {
  mount,
  point: (key: string | null) => {
    pointed = key === null || key.startsWith('label:') ? null : find(key);
  },
  unmount,
  drain: () => lines.splice(0),
};
