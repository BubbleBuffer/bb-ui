import type { JSX } from '@solidjs/web';

export interface SurfaceProps {
  id?: string;
  /** CSS lengths. */
  radius?: string;
  padding?: string;
  width?: string;
  /** The texts inside are read as one, as the Flutter kit merges a modal panel's. */
  readsAsText?: boolean;
  child: JSX.Element;
}

/** The elevated surface of menus and panels: `bgElevated`, `seamHover`, the panel shape. */
export function Surface(props: SurfaceProps): JSX.Element {
  return (
    <div
      id={props.id}
      class="bb-menu-surface"
      role={(props.readsAsText ? 'text' : undefined) as never} // ARIA 1.3 `text`, not yet in the JSX typings
      style={{ '--bb-surface-w': props.width, '--bb-surface-pad': props.padding, '--bb-surface-radius': props.radius }}
    >
      <div class="bb-menu-clip">{props.child}</div>
    </div>
  );
}
