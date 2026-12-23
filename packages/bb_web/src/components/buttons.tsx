// Buttons: square icon buttons, the accent button and plain text buttons.
// Mirrors packages/bb_ui/lib/buttons/buttons.dart.
import { Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { intentHandler, type Intent } from '../behavior/intents.ts';
import type { Ico } from '../generated/icons.ts';
import { Radii } from '../generated/tokens.ts';
import { Glyph } from '../internal/glyph.tsx';
import { keepFocus, roleColor, type ControlSizeName, type IconSizeName } from '../internal/names.ts';
import { useScope } from '../internal/scope.ts';
import { AppTooltip } from './tooltip.tsx';

/** The corner style of a control: the profile's shape, or a round radius when one is given. */
function radiusStyle(radius: number | undefined): Record<string, string> {
  return radius === undefined || radius === Radii.md ? {} : { '--bb-hover-radius': `${radius}px` };
}

/** A small key label after a button's label: the shortcut, in the label's ink colour. */
function Keycap(props: { label: string }): JSX.Element {
  return <span class="bb-keycap">{props.label}</span>;
}

export interface IconBtnProps {
  id?: string;
  icon: Ico;
  /** What a tap does. With no enabled action for it the button is disabled. */
  intent: Intent;
  size?: ControlSizeName;
  glyph?: IconSizeName;
  radius?: number;
  /** A wider hit area than the size, in px. */
  width?: number;
  /** A colour role of the kit, such as `accentText`. */
  color?: string;
  selected?: boolean;
  semanticLabel?: string;
  /** Tooltip text; defaults to semanticLabel. */
  tooltip?: string;
  /** The registered command this button runs; the tooltip shows its shortcut. */
  command?: string;
}

/** The colour roles in which an icon keeps its apricot details. */
const plainInk = new Set(['textPrimary', 'textSecondary', 'iconPrimary', 'iconSecondary']);

export function IconBtn(props: IconBtnProps) {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  const tip = () => props.tooltip ?? props.semanticLabel;
  const button = (
    <button
      type="button"
      id={props.id}
      class="bb-hover bb-iconbtn"
      data-intent={props.intent.type}
      aria-label={props.semanticLabel ?? props.tooltip ?? props.icon}
      disabled={!run()}
      data-selected={props.selected ? '' : undefined}
      data-tinted={props.color && !plainInk.has(props.color) ? '' : undefined}
      style={{
        '--bb-ib-h': `var(--bb-control-${props.size ?? 'sm'})`,
        '--bb-ib-w': props.width === undefined ? undefined : `${props.width}px`,
        '--bb-ib-color': roleColor(props.color),
        '--bb-hover-bg-selected': 'var(--bb-bg-pressed)',
        ...radiusStyle(props.radius),
      }}
      onMouseDown={keepFocus}
      onClick={() => run()?.()}
    >
      <Glyph icon={props.icon} size={props.glyph ?? 'lg'} />
    </button>
  );
  return (
    <Show when={tip()} fallback={button}>
      {(label) => (
        <AppTooltip label={label()} command={props.command} child={button} />
      )}
    </Show>
  );
}

export interface PrimaryButtonProps {
  id?: string;
  label: string;
  /** What a tap does. With no enabled action for it the button is drawn disabled. */
  intent: Intent;
  size?: ControlSizeName;
  icon?: Ico;
  /** Fills the available width. */
  expand?: boolean;
  /** The shortcut that does the same, shown after the label as a key cap. */
  keyHint?: string;
}

export function PrimaryButton(props: PrimaryButtonProps) {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  return (
    <button
      type="button"
      id={props.id}
      class="bb-hover bb-btn bb-btn-primary"
      data-intent={props.intent.type}
      disabled={!run()}
      data-expand={props.expand ? '' : undefined}
      style={{ '--bb-btn-h': `var(--bb-control-${props.size ?? 'xl'})` }}
      onMouseDown={keepFocus}
      onClick={() => run()?.()}
    >
      <Show when={props.icon}>{(icon) => <Glyph icon={icon()} size="md" />}</Show>
      <span class="bb-btn-label bb-type-ui bb-w-strong">{props.label}</span>
      <Show when={props.keyHint}>{(hint) => <Keycap label={hint()} />}</Show>
    </button>
  );
}

export interface SecondaryButtonProps {
  id?: string;
  label: string;
  /** What a tap does. With no enabled action for it the button is drawn disabled. */
  intent: Intent;
  size?: ControlSizeName;
  icon?: Ico;
  /** Colours the label and border for a destructive step. */
  danger?: boolean;
  /** Fills the available width. */
  expand?: boolean;
  /** The shortcut that does the same, shown after the label as a key cap. */
  keyHint?: string;
}

export function SecondaryButton(props: SecondaryButtonProps) {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  return (
    <button
      type="button"
      id={props.id}
      class="bb-hover bb-btn bb-btn-secondary"
      data-intent={props.intent.type}
      disabled={!run()}
      data-danger={props.danger ? '' : undefined}
      data-expand={props.expand ? '' : undefined}
      style={{ '--bb-btn-h': `var(--bb-control-${props.size ?? 'xl'})` }}
      onMouseDown={keepFocus}
      onClick={() => run()?.()}
    >
      <Show when={props.icon}>{(icon) => <Glyph icon={icon()} size="md" />}</Show>
      <span class="bb-btn-label bb-type-ui bb-w-strong">{props.label}</span>
      <Show when={props.keyHint}>{(hint) => <Keycap label={hint()} />}</Show>
    </button>
  );
}

export interface TextBtnProps {
  id?: string;
  label: string;
  intent: Intent;
  size?: ControlSizeName;
  /** A colour role of the kit; `accent` is drawn as `accentText`. */
  color?: string;
  /** A leading icon, drawn in the label's colour. */
  icon?: Ico;
  /** The shortcut that does the same, shown after the label as a key cap. */
  keyHint?: string;
}

export function TextBtn(props: TextBtnProps): JSX.Element {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  const ink = () => roleColor(props.color === 'accent' ? 'accentText' : props.color);
  // `xs` is the compact form: small type and a small icon.
  const compact = () => props.size === 'xs';
  const common = () => ({
    id: props.id,
    class: `bb-hover bb-textbtn ${compact() ? 'bb-type-ui-small' : 'bb-type-ui'}`,
    'data-intent': props.intent.type,
    'data-tinted': props.color && !plainInk.has(props.color) ? '' : undefined,
    style: { '--bb-btn-h': `var(--bb-control-${props.size ?? 'sm'})`, '--bb-textbtn-ink': ink() },
  });
  const content = () => (
    <>
      <Show when={props.icon}>{(icon) => <Glyph icon={icon()} size={compact() ? 'xs' : 'md'} />}</Show>
      <span class="bb-textbtn-label">{props.label}</span>
      <Show when={props.keyHint}>{(hint) => <Keycap label={hint()} />}</Show>
    </>
  );
  return (
    <button type="button" {...common()} disabled={!run()} onMouseDown={keepFocus} onClick={() => run()?.()}>
      {content()}
    </button>
  );
}
