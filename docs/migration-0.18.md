# Moving to bb_ui 0.18

One breaking change (`OutlineButton.icon`). Three changes alter how an app
looks, and two layouts that relied on a stretch need a line.

## OutlineButton.icon is an Ico

`OutlineButton.icon` is an `Ico?`, as on `PrimaryButton`, `SecondaryButton` and
`TextBtn`. The button draws it at the size and in the colour of its label,
disabled included.

```dart
// Before
OutlineButton(
  label: 'Export',
  icon: Icon20(Ico.download, color: context.colors.textPrimary),
  intent: const ExportIntent(),
)

// After
OutlineButton(label: 'Export', icon: Ico.download, intent: const ExportIntent())
```

An app that passed another widget (an image, a badge) as the icon has no
replacement on the button; leave the icon out or put the widget beside it.

## Disabled controls look disabled (changes the look)

A control whose Intent no enabled Action answers was inert but looked live
for these controls. They are now drawn as disabled, like the buttons:

- `Toggle`, `StacksCheckbox`, `SwatchButton` and `PanelRow` at half strength
  (`Alpha.muted`). On or off, checked or not, and a swatch's colour stay
  readable.
- `MenuItem` with its label and icon in `textDisabled`, as `enabled: false`
  already drew it.
- `IconBtn` and `TextBtn` with their icon and label in `textDisabled`. An
  explicit `color` greys out too: a `TextBtn` or `IconBtn` given a colour no
  longer keeps it while nothing answers its Intent.
- `MarkedRow`, `ReferenceChip`, `SheetItem`, `FooterAction`, `SearchResultRow`,
  the chips of `SearchTypeChips`, `DeviceRow`, `EdgeTab` and `EdgeStripButton`
  at half strength (`Alpha.muted`).

An app that showed a control inert on purpose, without a command behind it,
should say so in the control: `StacksCheckbox`, `PanelRow` and `SwatchButton`
without an `intent` are display only and keep their normal look, as do a
`MarkedRow`, `ReferenceChip` and `DeviceRow` without one. `MenuItem`
requires an `intent`, so a row nothing answers is disabled. If menus in your
app have rows whose Action is placed only while a document is open, expect
them to turn grey while it is closed; that is the point.

## TextBtn takes its content's width (changes the look)

`TextBtn` stretched to the width it was offered (a `Center` without
`widthFactor`), so in a `Column` with loose width, an `Expanded` or a `SizedBox`
it was as wide as the space. It is now as wide as its label, icon and padding;
its minimum height is unchanged. It is also as tall as its content when the
height offered is bounded (it filled that too). Where a layout relied on the
stretch, say so:

```dart
SizedBox(width: double.infinity, child: TextBtn('Show more', intent: ...))
// or, in a Column, crossAxisAlignment: CrossAxisAlignment.stretch
```

## ZoomControl takes its own height (changes the look)

`ZoomControl` stretched to the height it was offered when that was bounded
(a `Center` without `heightFactor` around the readout). It is now as tall as
its buttons. A layout that relied on the stretch should align it, or give it
the height it wants with a `SizedBox`.

## Popovers in an offset Navigator

No change to make. `showPopover`, `PopoverRoute`, `showColorPicker` and
`SelectButton` take the anchor as a global rectangle, as before, and now
convert it to the coordinates of the Navigator's overlay. A popover opened in a
Navigator that does not start at the window's corner (a pane, a dialog, a
scaled preview) lands under its anchor and keeps clear of that Navigator's
edges. An app that shifted the rectangle by the Navigator's offset to work
around it must remove the shift, or the popover will be off by that offset.

## SearchPanel.autofocus

`SearchPanel(autofocus: false)` leaves the focus where it is when the panel
opens. The default, `true`, is the behaviour of 0.17.

## After 0.17.0

These were fixed on main after 0.17.0 and ship in 0.18.0:

- Tab reaches the text of a `FieldFrame` (so also `SearchField` and
  `ObscuredField`) in one step. Before, the frame was a Tab stop of its own that
  drew the focus ring and took no typing. A test that pressed Tab twice for a
  field now needs one.
- `IconBtn`, `TextBtn`, `MenuItem` and `DialogButton` report the button role and
  whether they are enabled to assistive tech, as `PrimaryButton` already did.
- A `PlainField` or `ObscuredField` that gets the focus back reports it to
  assistive tech.
