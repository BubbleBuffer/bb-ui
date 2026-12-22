// One icon as an svg. Mirrors Icon20 (icons.dart): a square of the icon size,
// in one colour, or in ink with apricot details from 20 px up.
import { createSignal } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { whenAttached } from '../components/dom.ts';
import { icoDrawings, iconDetail, regularStrokes, smallStrokes, type Ico, type IconStrokes } from '../generated/icons.ts';
import { IconSize } from '../generated/tokens.ts';
import type { IconSizeName } from './names.ts';

export interface GlyphProps {
  icon: Ico;
  /** A step of the icon scale, or a size the theme's metrics choose (`metricIcon`, `metricIconSmall`). */
  size?: IconSizeName | 'metricIcon' | 'metricIconSmall';
}

const group = (cls: string, strokes: IconStrokes) =>
  `<g class="${cls}">${strokes.map(([w, d, bean]) => `<path d="${d}" ${w ? `stroke-width="${w}"${bean ? ` stroke="${iconDetail}"` : ''}` : `stroke="none" fill="${bean ? iconDetail : 'currentColor'}"`}/>`).join('')}</g>`;

/** Both drawings from 20 px up: the styles pick one by the control's ink (components.css). */
function markup(icon: Ico, px: number): string {
  const drawing = icoDrawings[icon];
  const one = group('bb-icon-one', smallStrokes[drawing] ?? []);
  return px < IconSize.lg ? one : one + group('bb-icon-two', regularStrokes[drawing] ?? []);
}

const metricVar = { metricIcon: '--bb-metric-icon', metricIconSmall: '--bb-metric-icon-small' } as const;

export function Glyph(props: GlyphProps): JSX.Element {
  const size = () => props.size ?? 'lg';
  // A theme-dependent size is read from the page once the icon is in it.
  const [measured, setMeasured] = createSignal<number>();
  const px = () => {
    const s = size();
    return s === 'metricIcon' || s === 'metricIconSmall' ? (measured() ?? IconSize.lg) : IconSize[s];
  };
  const attached = whenAttached((el) => {
    const s = size();
    if (s === 'metricIcon' || s === 'metricIconSmall') setMeasured(el.getBoundingClientRect().width);
  });
  return (
    <svg
      class="bb-icon"
      aria-hidden="true"
      viewBox="0 0 24 24"
      data-icon={props.icon}
      data-two-tone={px() < IconSize.lg ? undefined : ''}
      ref={attached}
      style={{ '--bb-icon-size': size().startsWith('metric') ? `var(${metricVar[size() as keyof typeof metricVar]})` : `var(--bb-icon-${size()})` }}
      innerHTML={markup(props.icon, px())}
    />
  );
}
