// Routes and dialogs: a popover under an anchor, a centred modal panel, the
// confirm box and its buttons. Mirrors menu.dart (PopoverRoute) and modal.dart.
import { createSignal, Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { intentHandler, localActions, localIntent, type Intent } from '../behavior/intents.ts';
import { Space, Widths } from '../generated/tokens.ts';
import { Frame } from '../internal/frame.tsx';
import { keepFocus, roleColor } from '../internal/names.ts';
import { openRoute, type RouteHandle } from '../internal/route.tsx';
import { ActionsContext, createActionScope, useScope } from '../internal/scope.ts';
import { measure } from './dom.ts';

export type { RouteHandle };

export interface ShowPopoverProps {
  /** The element the popover sits under (above when there is no room). */
  anchor: Element;
  /**
   * The content. Controls inside see the actions visible where the popover was
   * opened, and a PickIntent they send closes the popover with its value.
   */
  builder: (route: RouteHandle<unknown>) => JSX.Element;
}

/** Shows the popover; completes with what it closes with, or undefined. */
export function showPopover<T = unknown>(props: ShowPopoverProps): Promise<T | undefined> {
  return openRoute<T>({ kind: 'popover', anchor: props.anchor, builder: props.builder as (r: RouteHandle<T>) => JSX.Element });
}

export interface ShowModalPanelProps<T = unknown> {
  builder: (route: RouteHandle<T>) => JSX.Element;
  /** The widest the panel gets, in px; default `Widths.content`. */
  width?: number;
  /** The tallest the panel gets, in px; default `Heights.dialog`. */
  height?: number;
  /** Makes the panel as tall as its content. */
  shrink?: boolean;
}

/** Shows `builder` in a centred panel over the dimmed page. Escape and a press on the page close it. */
export function showModalPanel<T = unknown>(props: ShowModalPanelProps<T>): Promise<T | undefined> {
  return openRoute<T>({ kind: 'modal', builder: props.builder, width: props.width, height: props.height, shrink: props.shrink });
}

export interface ShowConfirmProps {
  title: string;
  message?: string;
  confirmLabel: string;
  cancelLabel?: string;
  /** Colours the confirm button as a destructive step. */
  danger?: boolean;
  /** Puts the two buttons in one row when the dialog is wide enough for both. */
  sideBySide?: boolean;
}

/** Asks to confirm an action. Completes with true when confirmed. */
export async function showConfirm(props: ShowConfirmProps): Promise<boolean> {
  const answer = await showModalPanel<boolean>({
    builder: (route) => (
      <ConfirmBox
        title={props.title}
        message={props.message}
        confirmLabel={props.confirmLabel}
        cancelLabel={props.cancelLabel}
        danger={props.danger}
        sideBySide={props.sideBySide}
        onDone={(v) => route.close(v)}
      />
    ),
    width: Widths.dialog,
    shrink: true,
  });
  return answer ?? false;
}

export interface ConfirmBoxProps {
  id?: string;
  title: string;
  message?: string;
  confirmLabel: string;
  onDone: (confirmed: boolean) => void;
  cancelLabel?: string;
  danger?: boolean;
  /** Put the buttons in one row when the box is wide enough for both. */
  sideBySide?: boolean;
}

/** The narrowest a button gets before the pair stacks instead. */
const minButtonWidth = 120;

export function ConfirmBox(props: ConfirmBoxProps): JSX.Element {
  const scope = createActionScope(localActions);
  const [width, setWidth] = createSignal(Infinity);
  const row = () => props.sideBySide === true && width() >= 2 * minButtonWidth + Space.sm;
  const ok = () => (
    <DialogButton
      id="confirm-ok"
      label={props.confirmLabel}
      color={props.danger ? 'inlineCodeText' : 'accent'}
      filled
      intent={localIntent(() => props.onDone(true))}
    />
  );
  const cancel = () => (
    <DialogButton id="confirm-cancel" label={props.cancelLabel ?? 'Cancel'} intent={localIntent(() => props.onDone(false))} />
  );
  return (
    <ActionsContext value={scope}>
      <div id={props.id} class="bb-confirm">
        <div class="bb-confirm-title bb-display-h3 bb-w-display">{props.title}</div>
        <Show when={props.message}>{(text) => <div class="bb-confirm-message bb-type-ui-small bb-w-regular">{text()}</div>}</Show>
        <div class="bb-confirm-buttons" data-row={row() ? '' : undefined} ref={measure((box) => setWidth(box.width))}>
          <Show when={row()} fallback={<>{ok()}{cancel()}</>}>
            {cancel()}
            {ok()}
          </Show>
        </div>
      </div>
    </ActionsContext>
  );
}

export interface DialogButtonProps {
  id?: string;
  label: string;
  intent: Intent;
  /** A colour role of the kit for a filled button; default `accent`. */
  color?: string;
  /** Fills the button with its colour; otherwise it is outlined. */
  filled?: boolean;
  /** Minimum height in px; default the theme's control height. */
  height?: number;
}

export function DialogButton(props: DialogButtonProps): JSX.Element {
  const scope = useScope();
  const run = () => intentHandler(scope, props.intent);
  const accent = () => props.color === undefined || props.color === 'accent';
  const common = () => ({
    id: props.id,
    class: 'bb-hover bb-dialog-btn bb-type-ui bb-w-strong',
    'data-intent': props.intent.type,
    'data-filled': props.filled ? '' : undefined,
    'data-accent': accent() ? '' : undefined,
    'data-color': accent() ? undefined : '',
    style: { '--bb-dlg-color': roleColor(props.color), '--bb-dlg-h': props.height === undefined ? undefined : `${props.height}px` },
  });
  // A button nothing answers is plain text with its look, as in the Flutter kit.
  return (
    <Show
      when={run()}
      fallback={<div {...common()} data-disabled="">{props.label}</div>}
    >
      {(go) => (
        <button type="button" {...common()} onMouseDown={keepFocus} onClick={() => go()()}>
          {props.label}
        </button>
      )}
    </Show>
  );
}

export interface InputBoxProps {
  id?: string;
  child: JSX.Element;
  /** Height in px; default the theme's field height. */
  height?: number;
}

export function InputBox(props: InputBoxProps): JSX.Element {
  return (
    <Frame height={props.height === undefined ? 'var(--bb-metric-field)' : `${props.height}px`} child={props.child} />
  );
}

