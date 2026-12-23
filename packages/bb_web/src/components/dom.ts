// The only place of src/components that touches effects or the DOM lifecycle:
// focus trap and return, listeners on the document, measuring. Components use
// these as `ref` directives so they stay free of effects themselves.
import { onSettled } from 'solid-js';

/** Runs `handler` for events of `type` on `target` while the owner lives. */
export function listen<K extends keyof DocumentEventMap>(
  target: Document | Window | (() => HTMLElement | undefined),
  type: K,
  handler: (event: DocumentEventMap[K]) => void,
  capture = false,
): void {
  onSettled(() => {
    const node = typeof target === 'function' ? target() : target;
    if (!node) return;
    node.addEventListener(type, handler as EventListener, capture);
    return () => node.removeEventListener(type, handler as EventListener, capture);
  });
}

const tabbable =
  'button:not(:disabled), input:not(:disabled), [href], select, textarea, [tabindex]:not([tabindex="-1"])';

/**
 * A ref directive: keeps Tab inside the element, optionally focuses it first,
 * and gives focus back to where it was when the owner is disposed.
 */
export function focusTrap(options: { focusSelf?: boolean } = {}): (el: HTMLElement) => void {
  let root: HTMLElement | undefined;
  onSettled(() => {
    const node = root;
    if (!node) return;
    const before = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    if (options.focusSelf) node.focus({ preventScroll: true });
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== 'Tab') return;
      const items = [...node.querySelectorAll<HTMLElement>(tabbable)].filter((e) => e.offsetParent !== null || e === document.activeElement);
      if (items.length === 0) {
        event.preventDefault();
        return;
      }
      const first = items[0]!;
      const last = items[items.length - 1]!;
      const active = document.activeElement;
      // In a modal, past either end focus rests on the dialog itself for one step, then wraps (as Flutter's route scope does); a popover wraps at once.
      const rest = options.focusSelf === true;
      if (event.shiftKey && rest && active === node) {
        event.preventDefault();
        last.focus();
      } else if (event.shiftKey && (active === first || active === node)) {
        event.preventDefault();
        if (rest) node.focus({ preventScroll: true });
        else last.focus();
      } else if (!event.shiftKey && active === last) {
        event.preventDefault();
        if (rest) node.focus({ preventScroll: true });
        else first.focus();
      } else if (!node.contains(active)) {
        event.preventDefault();
        first.focus();
      }
    };
    document.addEventListener('keydown', onKey, true);
    return () => {
      document.removeEventListener('keydown', onKey, true);
      if (before && before.isConnected) before.focus({ preventScroll: true });
    };
  });
  return (el) => {
    root = el;
  };
}

/** A ref directive: reports the element's box now and whenever it changes. */
export function measure(report: (box: { width: number; height: number; left: number; top: number }) => void): (el: HTMLElement) => void {
  let node: HTMLElement | undefined;
  onSettled(() => {
    if (!node) return;
    const target = node;
    const read = () => {
      const r = target.getBoundingClientRect();
      report({ width: r.width, height: r.height, left: r.left, top: r.top });
    };
    read();
    const observer = new ResizeObserver(read);
    observer.observe(target);
    return () => observer.disconnect();
  });
  return (el) => {
    node = el;
  };
}

/** A ref directive: calls `fn` with the element once it is in the document. */
export function whenAttached(fn: (el: HTMLElement | SVGElement) => void): (el: HTMLElement | SVGElement) => void {
  let node: HTMLElement | SVGElement | undefined;
  onSettled(() => {
    if (node) fn(node);
  });
  return (el) => {
    node = el;
  };
}

/**
 * A ref directive for the mark of a choice: each element it is given slides
 * there from where the one before it was. Places count from `frame`.
 */
export function slidingMark(frame: string): (el: HTMLElement) => void {
  let before: { left: number; width: number } | undefined;
  return (el) =>
    onSettled(() => {
      const from = before;
      const { left: at, width } = el.getBoundingClientRect();
      const left = at - (el.closest(frame)?.getBoundingClientRect().left ?? 0);
      before = { left, width };
      if (!from || !width || (from.left === left && from.width === width)) return;
      if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
      const style = getComputedStyle(el);
      el.animate(
        [{ transformOrigin: 'left', transform: `translateX(${from.left - left}px) scaleX(${from.width / width})` }, { transformOrigin: 'left', transform: 'none' }],
        { duration: parseFloat(style.getPropertyValue('--bb-slide')), easing: style.getPropertyValue('--bb-slide-spring') },
      );
    });
}
