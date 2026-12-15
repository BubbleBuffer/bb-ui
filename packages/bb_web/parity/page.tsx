// The page the parity runner drives: mounts one scenario case in one theme.
import { render } from '@solidjs/web';
import {
  ActionsContext, rootScope, setCommandShortcuts, type ActionMap,
} from '../src/index.ts';
import { build, openRoute, type RunContext } from './specimens.tsx';

type Json = Record<string, any>;

const lines: string[] = [];
let opener: Element = document.body;
let dispose: (() => void) | undefined;

// The control that was activated last is where a route opens from.
document.addEventListener(
  'click',
  (e) => {
    const target = (e.target as Element | null)?.closest('button, input');
    if (target) opener = target;
  },
  true,
);

// The one command the scenarios know: `probe` is Ctrl+K.
setCommandShortcuts((id) => (id === 'probe' ? [{ key: 'k', ctrl: true }] : undefined));

function unmount(): void {
  dispose?.();
  dispose = undefined;
  document.getElementById('stage')!.replaceChildren();
  for (const host of document.querySelectorAll('.bb-route-host')) host.remove();
  lines.length = 0;
}

function mount(spec: Json, theme: string): void {
  unmount();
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
    opener: () => opener,
  };
  const actions: ActionMap = {
    ProbeIntent: {
      enabled: (intent) => !disabled.has(String(intent.props?.[0])),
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
  unmount,
  drain: () => lines.splice(0),
};
