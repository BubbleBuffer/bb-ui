# Changelog

## 0.15.3

Nothing breaking; additive.

- `EdgeStrip` no longer overflows a narrow window. A strip that fits keeps its
  size; one that does not fills the space and scrolls sideways, with arrow
  buttons at both ends, the mouse wheel and touch drag, and keyboard focus
  scrolls the focused control into view.
- `ProgressBar`: a thin bar, determinate (`value` 0 to 1) or indeterminate
  (`value` null, a sliding segment that rests with reduced motion), reporting
  its percentage and `semanticLabel` through semantics.

## 0.15.2

Nothing breaking; additive.

- `MobileNavigationGesture`: arena-safe horizontal drag recognizer that yields
  to inner horizontal scrollers, drag handlers, mostly-vertical drags,
  covered routes, and active text selection / selection handles.
- `pageRoute` and `pushScreen`: slide routes on touch density now support
  interactive swipe-back by default (`swipeBack: true`), with optional
  `fromLeft` and `bidirectional` directions while keeping settled routes
  `opaque: true`.

## 0.15.1

Nothing breaking; additive.

- `BbPart.tapPoint` (optional `Offset`, same coordinates as `rect`): where
  `bb tap` presses the part, for concave shapes whose centre lies outside.
- `bb_agent` 0.2.0: hot reload and restart (`bb attach`, `bb reload`,
  `bb restart`, `bb detach`; debug builds), the VM service URI in the info
  file, `bb submit` (the focused field's text input action; `bb key enter`
  stays a raw key event), and taps now hover and let one frame pass before
  the pointer goes down, so rows that rebuild on hover no longer swallow them.

## 0.15.0

Nothing breaking, and no behaviour changes for an app that uses none of the
new API. Controls now carry a stable id in the semantics tree for tools.

- Every control that takes an `intent` sets the Semantics `identifier` of its
  node: its `ValueKey<String>` when it has one, else the Intent's type name.
  It adds no node and changes no layout or painting. `ControlMark` is no
  longer a `const` constructor.
- `BbParts` and `BbPart` (optional): a custom-painted widget lists named parts
  (identifier, label, rect, value) and they appear in the semantics tree.
- New package `bb_agent` 0.1.0 (debug bridge and CLI for operating a running
  app); see `docs/testing.md`, "Operating a running app".

## 0.14.0

Nothing breaking. An app that uses none of the new APIs behaves as before,
with one exception: a control in the content of a popover, modal panel or
sheet that was disabled only because the Actions it needs sit below the
Navigator (above the context that opened the route) is now enabled.

- `IntentAction<T>` is an `Action` that runs a closure with the typed Intent
  and the invoking context, with an optional `enabled(intent)` guard: a local
  command with no Action class. A control draws disabled while the guard is
  false.
- `ValueIntent` is a base class for Intents with value equality: list the
  fields in `props` and `==` and `hashCode` follow.
- `PickIntent<T>(value)`: in a popover opened with `showPopover`, a control
  that sends it pops the popover with `value`, so
  `MenuItem(intent: PickIntent(x))` needs no Action.
- Content of `showPopover`, `showModalPanel` and `showSheet` routes finds the
  Actions visible at the context that opened the route: `intentHandler` and
  `valueHandler` look an Intent that nothing in the route answers up at the
  opener (`RouteOpener`, which the routes place; `PopoverRoute`,
  `ModalPanelRoute` and `SheetRoute` take an optional `opener`). An opener that
  is no longer mounted answers nothing.
- `bb_ui_testing`: the control inventory has an `identity-intent` rule for
  unequal Intents of one type that hash by identity.
- `bb_lints` 0.10.1: `dart run bb_lints:migrate --dry-run` prints
  `would change <file>` instead of `migrated <file>`.

## 0.13.0

- `StatusPill` takes an optional leading `icon`, and its quiet kinds (online,
  offline, active, neutral) fill with a veil of the ink colour so the pill
  stays visible on dark bars.
- `Toggle` takes a `semanticLabel`.
- `SecondaryButton` is as wide as its content under loose constraints, as
  `PrimaryButton` already was, and takes `expand` to fill. A `SecondaryButton`
  placed where it used to stretch to the full loose width (a plain `Column`
  with start or centre alignment, a `Wrap`, an `Align`) is now narrower; pass
  `expand: true` or use a stretching parent to keep the old width.
- `showConfirm` and `ConfirmBox` take `sideBySide`: cancel and confirm share a
  row when the box is wide enough for both, and stack otherwise.
- `PlainField` takes an optional `leading` icon, for a search field.
- `Ico` gains `scanLine`, `scanEye`, `scan`, `camera`, `power`, `split`,
  `crosshair`, `minimize2`, `wifiOff`, `unplug`, `tv`, `clipboardPaste`,
  `ban`, `penTool`, `hexagon`, `focus`, `pin` and `pinOff` (Lucide glyphs from
  the bundled font). Code that switches over `Ico` exhaustively needs the new
  cases.
