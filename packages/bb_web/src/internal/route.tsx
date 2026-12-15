// Routes: a popover or a modal panel shown above the page through a Portal.
// Mirrors PopoverRoute (menu.dart) and ModalPanelRoute (modal.dart).
import { createSignal } from 'solid-js';
import { Portal, render } from '@solidjs/web';
import type { JSX } from '@solidjs/web';
import { ActionScope, lastRunScope, rootScope, type RouteInfo } from '../behavior/intents.ts';
import { placePopover } from '../behavior/placement.ts';
import { focusTrap, listen, measure } from '../components/dom.ts';
import { Motion, Space } from '../generated/tokens.ts';
import { ActionsContext } from './scope.ts';
import { Surface } from './surface.tsx';

/** What a route's content can do. */
export interface RouteHandle<T> {
  /** Closes the route; the promise of the show function completes with `result`. */
  close(result?: T): void;
}

export interface RouteOptions<T> {
  kind: 'popover' | 'modal';
  /** The element a popover sits under. */
  anchor?: Element;
  builder: (route: RouteHandle<T>) => JSX.Element;
  /** Modal: width in px (default `Widths.content`), height in px (default `Heights.dialog`) and whether it is as tall as its content. */
  width?: number;
  height?: number;
  shrink?: boolean;
}

const open = new Set<() => void>();

/** Drops every open route at once, without the closing animation and without an answer (a host that replaces the whole page). */
export function discardRoutes(): void {
  for (const teardown of [...open]) teardown();
}

let titleCount = 0;

/** A dialog is named by the title its content marks, when there is one. */
function nameFromTitle(dialog: HTMLElement): void {
  const title = dialog.querySelector('[data-dialog-title]');
  if (!title) return;
  title.id ||= `bb-dialog-title-${++titleCount}`;
  dialog.setAttribute('aria-labelledby', title.id);
}

export function openRoute<T>(options: RouteOptions<T>): Promise<T | undefined> {
  const opener = lastRunScope() ?? rootScope;
  const anchorRect = options.anchor?.getBoundingClientRect();
  const [closing, setClosing] = createSignal(false);
  const [pos, setPos] = createSignal<{ x: number; y: number }>();
  const host = document.createElement('div');
  let done = false;
  let finish: (value: T | undefined) => void = () => {};
  const result = new Promise<T | undefined>((resolve) => (finish = resolve));
  let dispose: () => void = () => {};

  // The page behind a route is out of reach of keyboard and screen reader until it closes.
  const behind = [...document.body.children].filter((e) => !e.classList.contains('bb-route-host') && !e.hasAttribute('inert'));
  for (const e of behind) e.setAttribute('inert', '');

  const teardown = () => {
    open.delete(teardown);
    if (!done) {
      done = true;
      for (const e of behind) e.removeAttribute('inert');
    }
    dispose();
    host.remove();
  };
  open.add(teardown);

  const close = (value?: T) => {
    if (done) return;
    done = true;
    for (const e of behind) e.removeAttribute('inert');
    finish(value);
    const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
    setClosing(true);
    setTimeout(() => {
      open.delete(teardown);
      dispose();
      host.remove();
    }, reduced ? 0 : Motion.fast);
  };
  const info: RouteInfo = { opener, answersPick: options.kind === 'popover', close: (v) => close(v as T | undefined) };
  const scope: ActionScope = opener.child({ DismissIntent: { run: () => close() } }, info);
  const popover = options.kind === 'popover';

  dispose = render(
    () => {
      const trap = focusTrap({ focusSelf: !popover });
      const place = measure((box) => {
        if (popover && anchorRect) {
          setPos(placePopover(anchorRect, box, { width: innerWidth, height: innerHeight }, Space.sm, Space.xxs));
        }
      });
      listen(document, 'keydown', (e) => e.key === 'Escape' && close());
      return (
      <Portal mount={document.body}>
        <div class="bb-route-host">
          <div
            class="bb-barrier"
            data-closing={closing() ? '' : undefined}
            style={{ '--bb-barrier': popover ? undefined : 'var(--bb-overlay)' }}
            onClick={() => close()}
          />
          <div
            class="bb-route"
            role="dialog"
            tabindex="-1"
            data-popover={popover ? '' : undefined}
            data-modal={popover ? undefined : ''}
            data-shrink={options.shrink ? '' : undefined}
            data-unplaced={popover && !pos() ? '' : undefined}
            data-closing={closing() ? '' : undefined}
            style={{
              left: popover ? `${pos()?.x ?? 0}px` : undefined,
              top: popover ? `${pos()?.y ?? 0}px` : undefined,
              '--bb-panel-w': options.width === undefined ? undefined : `${options.width}px`,
              '--bb-panel-max-h': options.height === undefined ? undefined : `${options.height}px`,
            }}
            ref={[trap, place, nameFromTitle]}
          >
            <ActionsContext value={scope}>
              {popover ? options.builder({ close }) : <Surface child={options.builder({ close })} />}
            </ActionsContext>
          </div>
        </div>
      </Portal>
      );
    },
    host,
  );
  return result;
}
