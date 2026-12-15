// Names of the token steps, and how a colour role name becomes a CSS value.
import type { ControlSize, IconSize, Space } from '../generated/tokens.ts';
import type { themeNames } from '../generated/tokens.ts';

export type ControlSizeName = keyof typeof ControlSize;
export type IconSizeName = keyof typeof IconSize;
export type SpaceName = keyof typeof Space;
export type ThemeName = (typeof themeNames)[number];

/** The TypeScale roles (`ui`, `uiSmall`, `h3`, ...). */
export type TypeRole =
  | 'pageTitle' | 'display' | 'h1' | 'h2' | 'h3' | 'title' | 'body'
  | 'item' | 'ui' | 'uiSmall' | 'caption' | 'micro' | 'code' | 'codeSmall';

/** `bgPrimary` becomes `bg-primary`. */
export const kebab = (name: string): string => name.replace(/([a-z0-9])([A-Z])/g, '$1-$2').toLowerCase();

/** The CSS value of a colour role of the kit (`accentText`, `iconTertiary`), or undefined. */
export function roleColor(role: string | undefined): string | undefined {
  return role ? `var(--bb-${kebab(role)})` : undefined;
}

/** Keeps focus where it is when a control is pressed with the pointer, as the Flutter kit does. */
export function keepFocus(event: MouseEvent): void {
  event.preventDefault();
}
