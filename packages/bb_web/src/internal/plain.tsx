// The text input shared by PlainField, SearchField and ObscuredField: an
// <input> (or a <textarea> for a multi-line field) with a placeholder drawn
// under it when empty.
import { Show } from 'solid-js';
import type { JSX } from '@solidjs/web';
import type { Ico } from '../generated/icons.ts';
import { whenAttached } from '../components/dom.ts';
import { Glyph } from './glyph.tsx';
import { kebab, type IconSizeName, type TypeRole } from './names.ts';

export interface PlainInputProps {
  id?: string;
  text: string;
  role: TypeRole;
  /** A weight of the kit (`regular`, `strong`, ...) instead of the role's own. */
  weight?: string;
  placeholder: string;
  label: string;
  obscured?: boolean;
  autofocus?: boolean;
  enterKeyHint?: string;
  autocapitalize?: string;
  autocorrect?: boolean;
  inputMode?: string;
  /** The input covers the whole frame (its accessible box), the text keeping its place. */
  cover?: boolean;
  leading?: Ico;
  leadingSize?: IconSizeName;
  /** A multi-line field wraps and grows from `minLines` to `maxLines`, scrolling beyond. */
  minLines?: number;
  maxLines?: number;
  readOnly?: boolean;
  inputRef?: (el: HTMLInputElement | HTMLTextAreaElement) => void;
  onText(text: string): void;
  onSubmitted?(text: string): void;
}

export function PlainInput(props: PlainInputProps): JSX.Element {
  let input: HTMLInputElement | HTMLTextAreaElement | undefined;
  const focusFirst = whenAttached(() => props.autofocus && input?.focus({ preventScroll: true }));
  const multiline = () => props.maxLines !== undefined && props.maxLines !== 1;
  return (
    <div
      class="bb-plain"
      data-cover={props.cover ? '' : undefined}
      data-lead={props.leading ? '' : undefined}
      data-multiline={multiline() ? '' : undefined}
      style={{ '--bb-lead-size': `var(--bb-icon-${props.leadingSize ?? 'sm'})` }}
    >
      <Show when={props.leading}>
        {(icon) => (
          <span class="bb-plain-lead">
            <Glyph icon={icon()} size={props.leadingSize ?? 'sm'} />
          </span>
        )}
      </Show>
      <div
        class={['bb-plain-box', `bb-type-${kebab(props.role)}`, props.weight ? `bb-w-${kebab(props.weight)}` : '']}
        style={{
          '--bb-plain-line': `var(--bb-type-${kebab(props.role)}-line)`,
          '--bb-plain-min-lines': multiline() ? String(props.minLines ?? 1) : undefined,
          '--bb-plain-max-lines': multiline() ? String(props.maxLines) : undefined,
        }}
        ref={focusFirst}
      >
        <Show when={props.text === ''}>
          <span class="bb-plain-placeholder" aria-hidden="true">
            {props.placeholder}
          </span>
        </Show>
        <Show
          when={multiline()}
          fallback={
            <input
              ref={(el) => {
                input = el;
                props.inputRef?.(el);
              }}
              id={props.id}
              class="bb-plain-input"
              type={props.obscured ? 'password' : 'text'}
              aria-label={props.label}
              value={props.text}
              readonly={props.readOnly}
              enterkeyhint={props.enterKeyHint as 'search' | 'enter' | undefined}
              autocapitalize={props.autocapitalize as 'off'}
              autocorrect={props.autocorrect === false ? 'off' : undefined}
              spellcheck={props.autocorrect === false ? false : undefined}
              autocomplete="off"
              inputmode={props.inputMode as 'text' | undefined}
              onInput={(e) => props.onText(e.currentTarget.value)}
              onCopy={(e) => props.obscured && e.preventDefault()}
              onCut={(e) => props.obscured && e.preventDefault()}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  props.onSubmitted?.(e.currentTarget.value);
                  e.currentTarget.blur();
                }
              }}
            />
          }
        >
          <textarea
            ref={(el) => {
              input = el;
              props.inputRef?.(el);
            }}
            id={props.id}
            class="bb-plain-input"
            aria-label={props.label}
            value={props.text}
            readonly={props.readOnly}
            enterkeyhint={props.enterKeyHint as 'search' | 'enter' | undefined}
            autocapitalize={props.autocapitalize as 'off'}
            autocorrect={props.autocorrect === false ? 'off' : undefined}
            spellcheck={props.autocorrect === false ? false : undefined}
            autocomplete="off"
            inputmode={props.inputMode as 'text' | undefined}
            onInput={(e) => props.onText(e.currentTarget.value)}
            onCopy={(e) => props.obscured && e.preventDefault()}
            onCut={(e) => props.obscured && e.preventDefault()}
          />
        </Show>
      </div>
    </div>
  );
}
