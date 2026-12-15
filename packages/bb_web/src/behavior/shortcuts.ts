// Shortcut labels and the host-supplied command lookup (AppTooltip.commandShortcuts).

export interface Shortcut {
  readonly key: string;
  readonly ctrl?: boolean;
  readonly meta?: boolean;
  readonly alt?: boolean;
  readonly shift?: boolean;
}

/** "Ctrl+Shift+F" for a shortcut. */
export function shortcutLabel(s: Shortcut): string {
  return [s.ctrl && 'Ctrl', s.meta && 'Cmd', s.alt && 'Alt', s.shift && 'Shift', s.key.length === 1 ? s.key.toUpperCase() : s.key]
    .filter(Boolean)
    .join('+');
}

let lookup: (id: string) => readonly Shortcut[] | undefined = () => undefined;

/** The host points this at its command registry; by default no command has a shortcut. */
export function setCommandShortcuts(fn: (id: string) => readonly Shortcut[] | undefined): void {
  lookup = fn;
}

/** The first shortcut of command `id` as text, or undefined. */
export function commandShortcutLabel(id: string): string | undefined {
  const list = lookup(id);
  return list && list.length > 0 ? shortcutLabel(list[0]!) : undefined;
}
