import type { JSX } from '@solidjs/web';

export interface FrameProps {
  /** CSS lengths (token variables). */
  height?: string;
  padding?: string;
  child: JSX.Element;
}

/** The bordered box of a field; FieldFrame is its public face (numbers in px). */
export function Frame(props: FrameProps): JSX.Element {
  return (
    <div class="bb-field-frame" style={{ '--bb-frame-h': props.height, '--bb-frame-pad': props.padding }}>
      {props.child}
    </div>
  );
}
