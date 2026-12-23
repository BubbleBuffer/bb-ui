// One icon as an svg. Mirrors Icon20 (icons.dart): a square of the icon size,
// with its own chunkier drawing below 24 px. In plain ink its details are apricot.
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

/** The details' colour: apricot where the control around the icon says its ink is plain (components.css). */
const detail = `var(--bb-icon-detail, currentColor)`;
const isSmall = (px: number) => px < IconSize.xl;

function markup(icon: Ico, px: number): string {
  const strokes: IconStrokes = (isSmall(px) ? smallStrokes : regularStrokes)[icoDrawings[icon]] ?? [];
  return strokes.map(([w, d, bean]) => `<path d="${d}" ${w ? `stroke-width="${w}"${bean ? ` stroke="${detail}"` : ''}` : `stroke="none" fill="${bean ? detail : 'currentColor'}"`}/>`).join('');
}

const metricVar = { metricIcon: '--bb-metric-icon', metricIconSmall: '--bb-metric-icon-small' } as const;

/** An icon that moves: to its other drawing when the icon changes, and when the control around it is pressed. */
function MovingGlyph(props: GlyphProps & { art: MotionArt; small: boolean; svg: (inner: (el: SVGElement) => void) => JSX.Element }): JSX.Element {
  let root: SVGElement | undefined;
  let drawn: MotionArtHandle | undefined;
  const draw = (el: SVGElement, small: boolean) => {
    drawn?.destroy();
    const group = el.ownerDocument.createElementNS('http://www.w3.org/2000/svg', 'g');
    el.replaceChildren(group);
    drawn = createMotionArt(group, props.art, { state: icoMotions[props.icon]!.state, accent: detail, small });
  };
  onSettled(() => {
    const el = root;
    if (!el) return;
    const { action } = icoMotions[props.icon]!;
    if (!drawn) draw(el, props.small);
    const control = action === undefined ? null : el.closest('button');
    const play = () => drawn?.play(action!);
    control?.addEventListener('click', play);
    return () => {
      control?.removeEventListener('click', play);
      drawn?.destroy();
      drawn = undefined;
    };
  });
  // A size that is measured can turn out to need the other drawing.
  createEffect(
    () => props.small,
    (small, before) => {
      if (root && before !== undefined && small !== before) draw(root, small);
    },
  );
  createEffect(
    () => icoMotions[props.icon]?.state,
    (state, before) => {
      if (state !== undefined && before !== undefined && state !== before) drawn?.to(state);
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
      ref={(el) => {
        attached(el);
        inner?.(el);
      }}
      style={{ '--bb-icon-apricot': iconDetail, '--bb-icon-size': size().startsWith('metric') ? `var(${metricVar[size() as keyof typeof metricVar]})` : `var(--bb-icon-${size()})` }}
      innerHTML={inner ? undefined : markup(props.icon, px())}
    />
  );
  return (
    <Show when={icoMotions[props.icon]?.art} keyed fallback={svg()}>
      {(art) => <MovingGlyph icon={props.icon} art={art} small={isSmall(px())} svg={svg} />}
    </Show>
  );
}
