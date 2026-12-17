# Moving to bb_ui 0.19

Additive. Defaults keep today's look; nothing needs to change unless you want
the new options or have an exhaustive `switch` over `StatusKind`.

## Keyboard

- `showModalPanel` and `ScreenScaffold` read `MediaQuery.viewInsets`: the panel
  ends above the keyboard. A panel that wraps its content (`shrink`) scrolls
  while the keyboard is up. A fixed-height panel keeps its own layout, so give
  its body a scrollable if the content can outgrow it.
- `SystemInsets(color: ..., child: ...)` is for a pane that draws behind the
  system bars: top padding for the status bar, bottom padding for the
  navigation bar or the keyboard, whichever is larger. There is no minimum
  width or height. Remove a hand-made `phone_insets` wrapper for it.

## Fields

- `PlainField(maxLines: 4)` grows to four lines and then scrolls, without a
  scrollbar for now;
  `minLines` sets the starting height; `readOnly` takes focus and selection
  but no typing. `textInputAction` defaults to search for one line and newline
  for several.
- `SettingsField(label: ..., error: ..., trailing: ...)` replaces a
  hand-built labelled field with an error line.

## Rows and settings

- `SettingsHeading(action: TextBtn(...))`, `KeyValueRow(copyable: true,
  trailing: ...)`, `Toggle(label: ..., pending: true)`.

## Choices

- `SelectButton(value: null, placeholder: 'Choose')` and `Segmented(value:
  null)` for a value that is not known yet. Every segment answers a tap then.
  `Segmented(reselect: true)` makes the selected segment answer again.
- `MenuItem(detail: ...)` adds a second line.

## Feedback

- `ProgressBar(height, trackColor, borderRadius)`, `EmptyState` without an
  icon, `NoticeBanner(compact: true)`, `StatusKind.positive`.

## Buttons

- `keyHint: 'Ctrl+S'` on `PrimaryButton`, `SecondaryButton`, `OutlineButton`
  and `TextBtn`.

## New controls

- `TabStrip<T>(value, tabs, intent)`: one Tab stop; Left, Right, Home and End
  move between the tabs and send the Intent for the new one.
- `ResizeHandle(axis, onDragUpdate, onNudge, onEven)`: it reports distances
  and leaves the layout to you. Drag distances are measured from where the
  drag began.

## Icons

- New `Ico` entries for the glyphs apps used to declare by hand; they come from
  the Lucide set.

## 0.19.1

Additive; nothing needs to change.

- `TextBtn(size: ControlSize.xs)` draws the label in the small type with a
  14 px icon, to sit in a row of small text. Any `TextBtn` at `xs` is smaller
  than before; the other sizes are unchanged. A label wider than the button
  ends in an ellipsis.
- `SelectButton(menuHeader: 'Model', detailOf: (o) => o.note)` adds a header
  above the options and a second line under each option (null or empty for
  none). `SheetItem(detail: ...)` is the same in a sheet.
