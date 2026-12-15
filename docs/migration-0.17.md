# Moving to bb_ui 0.17

Additive, with one behaviour change.

## Menu rows

- `MenuItem(label: l, intent: PickIntent(x), enabled: valid)` draws a pick row
  disabled and neither picks nor closes the menu.
- `MenuItem(label: 'Change folder…', intent: const ChooseFolderIntent(),
  closesMenu: true)` closes the popover, then runs the command, with the Action
  only at the widget that opened the menu. Resolve, pop, invoke: a dialog or
  file chooser the command opens runs with the menu already gone. The row is
  disabled while no enabled Action answers.

## A disabled Action inside a route wins

An Action you place inside the content of `showPopover`, `showModalPanel` or
`showSheet` is the answer for its Intent, enabled or not. If it is disabled the
control is disabled; the `PickIntent` fallback and the opener's Actions no
longer step in. If you relied on that fall-through, leave the Intent out of the
route's `Actions` instead of mapping a disabled Action. Actions above the
navigator are not inside the route: a disabled one there does not block the
fallbacks. See [0.12](migration-0.12.md) and [0.14](migration-0.14.md) for the
single rule.
