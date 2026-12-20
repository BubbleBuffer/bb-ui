// The system bars: pads its child clear of the status bar and the gesture bar
// and paints the strips in the surface colour. Mirrors
// packages/bb_ui/lib/layout/system_insets.dart.
import type { JSX } from '@solidjs/web';
import { roleColor } from '../internal/names.ts';

export interface SystemInsetsProps {
  /** A colour role of the kit: the colour of the surface next to the bars. */
  color: string;
  child: JSX.Element;
}

export function SystemInsets(props: SystemInsetsProps): JSX.Element {
  return (
    <div class="bb-system-insets" style={{ '--bb-insets-color': roleColor(props.color) }}>
      {props.child}
    </div>
  );
}
