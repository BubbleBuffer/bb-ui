// One icon as an svg. Mirrors Icon20 (icons.dart): a square of the icon size,
// in one colour, or in ink with apricot details from 20 px up.
import { createEffect, createSignal, onSettled, Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { whenAttached } from '../components/dom.ts';
import { icoDrawings, iconDetail, regularStrokes, smallStrokes, type Ico, type IconStrokes } from '../generated/icons.ts';
import { IconSize } from '../generated/tokens.ts';
import { icoMotions } from '../motion/arts.ts';
import { createMotionArt, type MotionArt, type MotionArtHandle } from '../motion/motion-art.ts';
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

/** An icon that moves: to its other drawing when the icon changes, and when the control around it is pressed. */
function MovingGlyph(props: GlyphProps & { art: MotionArt; svg: (inner: (el: SVGElement) => void) => JSX.Element }): JSX.Element {
  let root: SVGElement | undefined;
  let drawn: MotionArtHandle[] = [];
  onSettled(() => {
    const el = root;
    if (!el) return;
    const { state, action } = icoMotions[props.icon]!;
    const draw = (cls: string, small: boolean) => {
      const group = el.ownerDocument.createElementNS('http://www.w3.org/2000/svg', 'g');
      group.setAttribute('class', cls);
      el.append(group);
      drawn.push(createMotionArt(group, props.art, small ? { state, small } : { state, accent: iconDetail }));
    };
    draw('bb-icon-one', true);
    draw('bb-icon-two', false);
    const control = action === undefined ? null : el.closest('button');
    const play = () => drawn.forEach((d) => d.play(action!));
    control?.addEventListener('click', play);
    return () => {
      control?.removeEventListener('click', play);
      drawn.forEach((d) => d.destroy());
      drawn = [];
    };
  });
  createEffect(
    () => icoMotions[props.icon]?.state,
    (state, before) => {
      if (state !== undefined && before !== undefined && state !== before) drawn.forEach((d) => d.to(state));
    },
  );
  return props.svg((el) => (root = el));
}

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
  const svg = (inner?: (el: SVGElement) => void) => (
    <svg
      class="bb-icon"
      aria-hidden="true"
      viewBox="0 0 24 24"
      data-icon={props.icon}
      data-two-tone={px() < IconSize.lg ? undefined : ''}
      ref={(el) => {
        attached(el);
        inner?.(el);
      }}
      style={{ '--bb-icon-size': size().startsWith('metric') ? `var(${metricVar[size() as keyof typeof metricVar]})` : `var(--bb-icon-${size()})` }}
      innerHTML={inner ? undefined : markup(props.icon, px())}
    />
  );
  return (
    <Show when={icoMotions[props.icon]?.art} keyed fallback={svg()}>
      {(art) => <MovingGlyph icon={props.icon} art={art} svg={svg} />}
    </Show>
  );
}
