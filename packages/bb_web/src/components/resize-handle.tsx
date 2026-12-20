// A handle between two panes: drag it, double-click to even the panes out,
// or nudge it with the arrow keys. Mirrors
// packages/bb_ui/lib/layout/resize_handle.dart.
import { createSignal } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { listen } from './dom.ts';

/** ResizeHandle.step and ResizeHandle.bigStep in Dart. */
const step = 16;
const bigStep = 64;

export interface ResizeHandleProps {
  id?: string;
  /** The way the handle moves: horizontal for a vertical line between side-by-side panes, vertical for a horizontal line. */
  axis: 'horizontal' | 'vertical';
  onDragStart?: () => void;
  /** The distance moved along the axis since the drag began. */
  onDragUpdate?: (distance: number) => void;
  /** The drag ended; false when it was cancelled. */
  onDragEnd?: (ended: boolean) => void;
  /** An arrow key moved the handle by this distance along the axis. */
  onNudge?: (distance: number) => void;
  /** The panes should be made equal. */
  onEven?: () => void;
  /** The parent is moving the panes with this handle: keeps the line lit. */
  dragging?: boolean;
  semanticLabel?: string;
}

export function ResizeHandle(props: ResizeHandleProps): JSX.Element {
  const [active, setActive] = createSignal(false);
  let root: HTMLDivElement | undefined;
  let pointer: number | undefined;
  let last = 0;
  let fromX = 0;
  let fromY = 0;
  const horizontal = () => props.axis === 'horizontal';
  const along = (event: PointerEvent) => (horizontal() ? event.clientX - fromX : event.clientY - fromY);
  const cancel = (event: PointerEvent) => {
    if (event.pointerId !== pointer) return;
    pointer = undefined;
    if (root?.hasPointerCapture(event.pointerId)) root.releasePointerCapture(event.pointerId);
    setActive(false);
    props.onDragEnd?.(false);
  };
  listen(() => root, 'dblclick', () => props.onEven?.());
  listen(() => root, 'pointercancel', cancel);
  const onKeyDown = (event: KeyboardEvent) => {
    const amount = event.shiftKey ? bigStep : step;
    if (event.key === (horizontal() ? 'ArrowLeft' : 'ArrowUp')) {
      event.preventDefault();
      props.onNudge?.(-amount);
    } else if (event.key === (horizontal() ? 'ArrowRight' : 'ArrowDown')) {
      event.preventDefault();
      props.onNudge?.(amount);
    } else if (event.key === 'Enter') {
      event.preventDefault();
      props.onEven?.();
    }
  };
  return (
    <div
      id={props.id}
      class="bb-resize"
      ref={(el) => {
        root = el;
      }}
      role="separator"
      tabindex={0}
      // A separator's orientation is the line itself; the axis is the way it moves.
      aria-orientation={horizontal() ? 'vertical' : 'horizontal'}
      aria-label={props.semanticLabel ?? 'Resize panes'}
      data-axis={props.axis}
      data-dragging={props.dragging ? '' : undefined}
      data-active={active() ? '' : undefined}
      onKeyDown={onKeyDown}
      onPointerDown={(event) => {
        if (pointer !== undefined) return;
        pointer = event.pointerId;
        fromX = event.clientX;
        fromY = event.clientY;
        const target = event.currentTarget as HTMLElement;
        target.setPointerCapture(event.pointerId);
        target.focus({ preventScroll: true });
        setActive(true);
        last = 0;
        props.onDragStart?.();
      }}
      onPointerMove={(event) => {
        if (event.pointerId !== pointer) return;
        const distance = along(event);
        // A move that leaves the pointer where it was reports nothing, as the Flutter kit.
        if (distance === last) return;
        last = distance;
        props.onDragUpdate?.(distance);
      }}
      onPointerUp={(event) => {
        if (event.pointerId !== pointer) return;
        pointer = undefined;
        const target = event.currentTarget as HTMLElement;
        if (target.hasPointerCapture(event.pointerId)) target.releasePointerCapture(event.pointerId);
        setActive(false);
        props.onDragEnd?.(true);
      }}
    >
      <span class="bb-resize-line" />
    </div>
  );
}
