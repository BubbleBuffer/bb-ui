// Menus: the elevated surface, header, item and separator rows.
// Mirrors packages/bb_ui/lib/menu.dart.
import { Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { intentHandler, type Intent } from '../behavior/intents.ts';
import type { Ico } from '../generated/icons.ts';
import { Glyph } from '../internal/glyph.tsx';
import { keepFocus, roleColor } from '../internal/names.ts';
import { useScope } from '../internal/scope.ts';
import { Surface } from '../internal/surface.tsx';

export interface MenuSurfaceProps {
  id?: string;
  child: JSX.Element;
  /** A uniform corner radius in px; default the profile's panel shape. */
  radius?: number;
  /** Padding in px on every side. */
  padding?: number;
  /** Width in px. */
  width?: number;
}

export function MenuSurface(props: MenuSurfaceProps): JSX.Element {
  const px = (n: number | undefined) => (n === undefined ? undefined : `${n}px`);
  return <Surface id={props.id} radius={px(props.radius)} padding={px(props.padding)} width={px(props.width)} child={props.child} />;
}

export interface MenuHeaderProps {
  id?: string;
  text: string;
}

export function MenuHeader(props: MenuHeaderProps): JSX.Element {
  return (
    <div id={props.id} class="bb-menu-header bb-type-ui-small">
      {props.text}
    </div>
  );
}

export interface MenuItemProps {
  id?: string;
  label: string;
  /** What a tap does. With no enabled action for it the row is inert. */
  intent: Intent;
  icon?: Ico;
  /** Any element before the label, instead of an icon. */
  leading?: JSX.Element;
  trailing?: JSX.Element;
  selected?: boolean;
  /** Draws the row in the destructive colour. */
  danger?: boolean;
  onHover?: () => void;
  /** The label stands in for a missing page title: tertiary italics. */
  firstLine?: boolean;
}

export function MenuItem(props: MenuItemProps): JSX.Element {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  return (
    <button
      type="button"
      id={props.id}
      class="bb-hover bb-menu-item bb-type-item bb-w-regular"
      data-intent={props.intent.type}
      disabled={!run()}
      data-selected={props.selected ? '' : undefined}
      data-first-line={props.firstLine ? '' : undefined}
      style={{
        '--bb-menu-ink': props.danger ? roleColor('inlineCodeText') : undefined,
        '--bb-menu-icon': props.danger ? roleColor('inlineCodeText') : undefined,
      }}
      onMouseDown={keepFocus}
      onPointerEnter={() => props.onHover?.()}
      onClick={() => run()?.()}
    >
      <Show when={props.leading} fallback={<Show when={props.icon}>{(icon) => <Glyph icon={icon()} size="metricIcon" />}</Show>}>
        {props.leading}
      </Show>
      <span class="bb-menu-label">{props.label}</span>
      {props.trailing}
    </button>
  );
}

export interface MenuSeparatorProps {
  id?: string;
}

export function MenuSeparator(props: MenuSeparatorProps): JSX.Element {
  return <div id={props.id} class="bb-menu-separator" role="presentation" />;
}

export interface MenuListProps {
  id?: string;
  children: JSX.Element;
  /** Width in px; default `Widths.menu`. */
  width?: number;
  header?: string;
}

export function MenuList(props: MenuListProps): JSX.Element {
  return (
    <Surface
      id={props.id}
      width={props.width === undefined ? 'var(--bb-width-menu)' : `${props.width}px`}
      padding="var(--bb-space-xs)"
      child={
        <div class="bb-menu-list">
          <Show when={props.header}>{(text) => <MenuHeader text={text()} />}</Show>
          {props.children}
        </div>
      }
    />
  );
}
