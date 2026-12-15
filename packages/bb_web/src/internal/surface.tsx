import type { JSX } from '@solidjs/web';

export interface SurfaceProps {
  id?: string;
  /** CSS lengths. */
  radius?: string;
  padding?: string;
  width?: string;
  child: JSX.Element;
}

/** The elevated surface of menus and panels: `bgElevated`, `seamHover`, the panel shape. */
export function Surface(props: SurfaceProps): JSX.Element {
  return (
    <div
      id={props.id}
      class="bb-menu-surface"
      style={{ '--bb-surface-w': props.width, '--bb-surface-pad': props.padding, '--bb-surface-radius': props.radius }}
    >
      <div class="bb-menu-clip">{props.child}</div>
    </div>
  );
}
