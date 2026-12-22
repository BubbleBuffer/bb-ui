// Menus: the elevated surface, header, item and separator rows.
// Mirrors packages/bb_ui/lib/menus/menu.dart.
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
  /** A second line under the label, quieter than it: a path, a model, a status. One line, cut with an ellipsis. */
  detail?: string;
  /** What a tap does. With no enabled action for it the row is inert and drawn disabled. */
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
  /** False draws the row disabled and does not run the intent, whatever it would resolve to. */
  enabled?: boolean;
  /** Closes the popover the row is in, then runs the intent. Outside a popover it just runs it. */
  closesMenu?: boolean;
}

export function MenuItem(props: MenuItemProps): JSX.Element {
  const scope = useScope();
  const enabled = () => props.enabled ?? true;
  const run = (): (() => void) | null => {
    const found = enabled() ? intentHandler(scope, props.intent) : null;
    const route = scope.nearestRoute();
    if (found && props.closesMenu && props.intent.type !== 'PickIntent' && route?.answersPick) {
      return () => {
        route.close();
        found();
      };
    }
    return found;
  };
  // A row nothing answers, or the app disabled, is drawn disabled.
  const dim = () => !run();
  const common = () => ({
    id: props.id,
    class: 'bb-hover bb-menu-item bb-type-item',
    'data-intent': props.intent.type,
    'data-selected': props.selected ? '' : undefined,
    'data-first-line': props.firstLine ? '' : undefined,
    'data-detail': props.detail === undefined ? undefined : '',
    'data-dim': dim() ? '' : undefined,
    'data-tinted': props.danger ? '' : undefined,
    style: {
      '--bb-menu-ink': props.danger ? roleColor('inlineCodeText') : undefined,
      '--bb-menu-icon': props.danger ? roleColor('inlineCodeText') : undefined,
    },
    onPointerEnter: () => props.onHover?.(),
  });
  const content = () => (
    <>
      <Show when={props.leading} fallback={<Show when={props.icon}>{(icon) => <Glyph icon={icon()} size="metricIcon" />}</Show>}>
        {props.leading}
      </Show>
      <span class="bb-menu-text">
        <span class="bb-menu-label bb-type-item bb-w-regular">{props.label}</span>
        <Show when={props.detail}>{(text) => <span class="bb-menu-detail bb-type-ui-small bb-w-regular">{text()}</span>}</Show>
      </span>
      {props.trailing}
    </>
  );
  return (
    <button type="button" {...common()} disabled={!run()} onMouseDown={keepFocus} onClick={() => run()?.()}>
      {content()}
    </button>
  );
}

export interface MenuSeparatorProps {
  id?: string;
}

export function MenuSeparator(props: MenuSeparatorProps): JSX.Element {
  return <div id={props.id} class="bb-menu-separator" role="presentation">
      <div />
    </div>;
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
