// AppTooltip: the one tooltip for icon-only buttons. Mirrors tooltip.dart.
//
// Pointer: shows after the hover delay, on keyboard focus at once; hides on
// leave, press, Escape or scroll. Touch: shows on a long press and hides
// shortly after release.
import { createSignal, Show } from 'solid-js';
import { Portal } from '@solidjs/web';
import type { JSX } from '@solidjs/web';
import { placeBelow } from '../behavior/placement.ts';
import { commandShortcutLabel } from '../behavior/shortcuts.ts';
import { Motion, Space } from '../generated/tokens.ts';
import { listen, measure } from './dom.ts';

export interface AppTooltipProps {
  /** The text; use the button's semantic label. */
  label: string;
  /** A shortcut hint for buttons that do not run a registered command. */
  shortcut?: string;
  /** The command the button runs; its first shortcut becomes the hint. */
  command?: string;
  child: JSX.Element;
}

/** The tooltip that is showing, and when the last one went away (to skip the delay between neighbours). */
let shown: { hide(): void } | null = null;
let lastHidden = 0;

export function AppTooltip(props: AppTooltipProps) {
  const [open, setOpen] = createSignal(false);
  const [anchor, setAnchor] = createSignal<DOMRect>();
  const [pos, setPos] = createSignal<{ x: number; y: number }>();
  let timer: ReturnType<typeof setTimeout> | undefined;
  let wrapper: HTMLElement | undefined;
  const self = { hide };

  const hint = () => props.shortcut ?? (props.command === undefined ? undefined : commandShortcutLabel(props.command));

  function show() {
    clearTimeout(timer);
    if (open()) return;
    const target = wrapper?.firstElementChild;
    if (!target) return;
    if (shown && shown !== self) shown.hide();
    shown = self;
    setAnchor(target.getBoundingClientRect());
    setPos(undefined);
    setOpen(true);
  }
  function hide() {
    clearTimeout(timer);
    if (shown === self) shown = null;
    if (open()) {
      lastHidden = Date.now();
      setOpen(false);
    }
  }
  function schedule(delay: number) {
    clearTimeout(timer);
    if (delay === 0 || Date.now() - lastHidden < Motion.warm) show();
    else timer = setTimeout(show, delay);
  }

  listen(document, 'keydown', (e) => {
    if (e.key === 'Escape') hide();
  });
  listen(document, 'scroll', hide, true);

  return (
    <span
      class="bb-tooltip-anchor"
      ref={(el) => (wrapper = el)}
      onPointerEnter={(e) => e.pointerType === 'mouse' && schedule(Motion.hoverDelay)}
      onPointerLeave={hide}
      onPointerDown={(e) => {
        if (e.pointerType === 'mouse') hide();
        else timer = setTimeout(show, Motion.hoverDelay);
      }}
      onPointerUp={(e) => {
        if (e.pointerType !== 'mouse' && open()) timer = setTimeout(hide, Motion.linger);
        else clearTimeout(timer);
      }}
      onFocusIn={(e) => (e.target as HTMLElement).matches(':focus-visible') && schedule(0)}
      onFocusOut={hide}
    >
      {props.child}
      <Show when={open()}>
        <Portal mount={document.body}>
          <div
            class="bb-tooltip bb-type-ui-small"
            aria-hidden="true"
            data-tooltip=""
            style={{
              left: `${pos()?.x ?? 0}px`,
              top: `${pos()?.y ?? 0}px`,
              visibility: pos() ? 'visible' : 'hidden',
            }}
            ref={measure((box) => {
              const a = anchor();
              if (a) setPos(placeBelow(a, box, { width: innerWidth, height: innerHeight }, Space.sm, Space.xs));
            })}
          >
            <span>{props.label}</span>
            <Show when={hint()}>{(text) => <span class="bb-tooltip-hint bb-type-ui-small">{`  ${text()}`}</span>}</Show>
          </div>
        </Portal>
      </Show>
    </span>
  );
}
