// One Lucide icon as an svg. Mirrors Icon20 (icons.dart): a square of the
// icon size, the stroke weight chosen so lines stay even across sizes.
import { createSignal } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { whenAttached } from '../components/dom.ts';
import { lucideWeight } from '../behavior/icons.ts';
import { icoNodes, type Ico } from '../generated/icons.ts';
import { IconSize, Stroke } from '../generated/tokens.ts';
import type { IconSizeName } from './names.ts';

export interface GlyphProps {
  icon: Ico;
  /** A step of the icon scale, or a size the theme's metrics choose (`metricIcon`, `metricIconSmall`). */
  size?: IconSizeName | 'metricIcon' | 'metricIconSmall';
  /** Line weight in px; default Stroke.regular. */
  stroke?: number;
}

function markup(icon: Ico): string {
  return icoNodes[icon]
    .map(([tag, attrs]) => `<${tag} ${Object.entries(attrs).map(([k, v]) => `${k}="${v}"`).join(' ')}/>`)
    .join('');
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
  const weight = () => lucideWeight(px(), props.stroke ?? Stroke.regular);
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
      data-stroke={weight()}
      stroke-width={weight()}
      ref={attached}
      style={{ '--bb-icon-size': size().startsWith('metric') ? `var(${metricVar[size() as keyof typeof metricVar]})` : `var(--bb-icon-${size()})` }}
      innerHTML={markup(props.icon)}
    />
  );
}
