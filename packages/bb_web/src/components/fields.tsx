// Text inputs: a single-line field with a placeholder, the search pill and a
// framed field for passphrases. Mirrors packages/bb_ui/lib/fields/fields.dart.
import { createSignal, Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import { localActions, localIntent } from '../behavior/intents.ts';
import type { Ico } from '../generated/icons.ts';
import { Frame } from '../internal/frame.tsx';
import { Glyph } from '../internal/glyph.tsx';
import type { TypeRole } from '../internal/names.ts';
import { PlainInput } from '../internal/plain.tsx';
import { ActionsContext, createActionScope } from '../internal/scope.ts';
import { IconBtn } from './buttons.tsx';

export type TextInputAction = 'none' | 'done' | 'go' | 'search' | 'send' | 'next' | 'previous' | 'newline';
export type TextCapitalization = 'none' | 'words' | 'sentences' | 'characters';

const capitalization: Record<TextCapitalization, string> = { none: 'off', words: 'words', sentences: 'sentences', characters: 'characters' };
const enterKeyHint = (action: TextInputAction): string => (action === 'newline' ? 'enter' : action);

export interface PlainFieldProps {
  id?: string;
  /** The text the field starts with. */
  value?: string;
  /** Called with the element, to focus it or read its selection. */
  inputRef?: (el: HTMLInputElement | HTMLTextAreaElement) => void;
  /** A TypeScale role; the text is in `textPrimary`. */
  style?: TypeRole;
  placeholder: string;
  onChanged?: (text: string) => void;
  onSubmitted?: (text: string) => void;
  autofocus?: boolean;
  textInputAction?: TextInputAction;
  /** Rewrites each edit, for example to upper-case or group a code. */
  inputFormatters?: ReadonlyArray<(text: string) => string>;
  textCapitalization?: TextCapitalization;
  /** False for identifiers and codes: no suggestions or corrections. */
  autocorrect?: boolean;
  /** The kind of text typed: `number`, `email`, `url`, `tel` or `text`. */
  keyboardType?: string;
  /** The field's name for screen readers; defaults to the placeholder. */
  semanticLabel?: string;
  /** A glyph before the text, for example a magnifier on a search field. */
  leading?: Ico;
  /** Lines the field takes while its text is shorter; default 1. */
  minLines?: number;
  /** Most lines the field grows to; text scrolls beyond. Default 1. */
  maxLines?: number;
  /** Focusable and selectable, but not editable. */
  readOnly?: boolean;
}

export function PlainField(props: PlainFieldProps): JSX.Element {
  const [text, setText] = createSignal(props.value ?? '');
  const multiline = () => (props.maxLines ?? 1) !== 1;
  return (
    <PlainInput
      id={props.id}
      text={text()}
      role={props.style ?? 'ui'}
      placeholder={props.placeholder}
      label={props.semanticLabel ?? props.placeholder}
      autofocus={props.autofocus}
      enterKeyHint={enterKeyHint(props.textInputAction ?? (multiline() ? 'newline' : 'search'))}
      minLines={props.minLines}
      maxLines={props.maxLines ?? 1}
      readOnly={props.readOnly}
      autocapitalize={capitalization[props.textCapitalization ?? 'none']}
      autocorrect={props.autocorrect ?? true}
      inputMode={props.keyboardType}
      leading={props.leading}
      inputRef={props.inputRef}
      onText={(raw) => {
        const formatted = (props.inputFormatters ?? []).reduce((t, f) => f(t), raw);
        setText(formatted);
        props.onChanged?.(formatted);
      }}
      onSubmitted={props.onSubmitted}
    />
  );
}

export interface SearchFieldProps {
  id?: string;
  /** The text the field starts with. */
  value?: string;
  inputRef?: (el: HTMLInputElement | HTMLTextAreaElement) => void;
  onChanged: (text: string) => void;
  placeholder?: string;
  /** The id of the text input inside the pill. */
  fieldId?: string;
}

/** The narrowest window that is not compact (SizeClass.mediumWidth). */
const mediumWidth = 600;

export function SearchField(props: SearchFieldProps): JSX.Element {
  const [text, setText] = createSignal(props.value ?? '');
  const localScope = createActionScope(localActions);
  let input: HTMLInputElement | HTMLTextAreaElement | undefined;
  const clear = localIntent(() => {
    setText('');
    input?.focus({ preventScroll: true });
    props.onChanged('');
  });
  return (
    <Frame
      height="var(--bb-metric-field)"
      padding="var(--bb-metric-pad-x)"
      child={
        <div class="bb-search">
          <span class="bb-search-lead">
            <Glyph icon="search" size="metricIconSmall" />
          </span>
          <PlainInput
            id={props.fieldId ?? props.id}
            text={text()}
            role="item"
            weight="regular"
            placeholder={props.placeholder ?? (innerWidth < mediumWidth ? 'Search' : 'Search pages…')}
            label={props.placeholder ?? (innerWidth < mediumWidth ? 'Search' : 'Search pages…')}
            inputRef={(el) => {
              input = el;
              props.inputRef?.(el);
            }}
            onText={(next) => {
              setText(next);
              props.onChanged(next);
            }}
          />
          <Show when={text() !== ''}>
            <ActionsContext value={localScope}>
              <IconBtn icon="close" intent={clear} size="xs" glyph="xs" color="iconTertiary" semanticLabel="Clear search" />
            </ActionsContext>
          </Show>
        </div>
      }
    />
  );
}

export interface FieldFrameProps {
  id?: string;
  child: JSX.Element;
  /** The frame's height in px; default: the content's. */
  height?: number;
  /** Horizontal padding in px; default `Space.sm`. */
  padding?: number;
}

export function FieldFrame(props: FieldFrameProps): JSX.Element {
  return (
    <Frame
      height={props.height === undefined ? undefined : `${props.height}px`}
      padding={props.padding === undefined ? undefined : `${props.padding}px`}
      child={props.child}
    />
  );
}

export interface ObscuredFieldProps {
  id?: string;
  /** The text the field starts with. */
  value?: string;
  inputRef?: (el: HTMLInputElement | HTMLTextAreaElement) => void;
  /** Default `Passphrase`. */
  placeholder?: string;
  autofocus?: boolean;
  onChanged?: (text: string) => void;
  onSubmitted?: (text: string) => void;
  textInputAction?: TextInputAction;
  /** Read out by screen readers; defaults to the placeholder. */
  semanticLabel?: string;
}

export function ObscuredField(props: ObscuredFieldProps): JSX.Element {
  const [text, setText] = createSignal(props.value ?? '');
  const placeholder = () => props.placeholder ?? 'Passphrase';
  return (
    <Frame
      height="var(--bb-metric-list-row)"
      padding="var(--bb-space-md)"
      child={
        <PlainInput
          id={props.id}
          cover
          text={text()}
          role="body"
          obscured
          placeholder={placeholder()}
          label={props.semanticLabel ?? placeholder()}
          autofocus={props.autofocus}
          enterKeyHint={enterKeyHint(props.textInputAction ?? 'done')}
          autocorrect={false}
          inputMode="text"
          inputRef={props.inputRef}
          onText={(next) => {
            setText(next);
            props.onChanged?.(next);
          }}
          onSubmitted={props.onSubmitted}
        />
      }
    />
  );
}
