// The text input shared by PlainField, SearchField and ObscuredField: an
// <input> with a placeholder drawn under it when empty.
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
  inputRef?: (el: HTMLInputElement) => void;
  onText(text: string): void;
  onSubmitted?(text: string): void;
}

export function PlainInput(props: PlainInputProps): JSX.Element {
  let input: HTMLInputElement | undefined;
  const focusFirst = whenAttached(() => props.autofocus && input?.focus({ preventScroll: true }));
  return (
    <div class="bb-plain" data-cover={props.cover ? '' : undefined} data-lead={props.leading ? '' : undefined} style={{ '--bb-lead-size': `var(--bb-icon-${props.leadingSize ?? 'sm'})` }}>
      <Show when={props.leading}>
        {(icon) => (
          <span class="bb-plain-lead">
            <Glyph icon={icon()} size={props.leadingSize ?? 'sm'} />
          </span>
        )}
      </Show>
      <div
        class={['bb-plain-box', `bb-type-${kebab(props.role)}`, props.weight ? `bb-w-${kebab(props.weight)}` : '']}
        style={{ '--bb-plain-line': `var(--bb-type-${kebab(props.role)}-line)` }}
        ref={focusFirst}
      >
        <Show when={props.text === ''}>
          <span class="bb-plain-placeholder" aria-hidden="true">
            {props.placeholder}
          </span>
        </Show>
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
          enterkeyhint={props.enterKeyHint as 'search' | undefined}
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
      </div>
    </div>
  );
}
