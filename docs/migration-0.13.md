# Migrating to bb_ui 0.13

0.13 changes one thing that can move pixels in an existing app: the width of
`SecondaryButton`. The other changes (a leading icon on `StatusPill` and
`PlainField`, `Toggle.semanticLabel`, `showConfirm(sideBySide:)`, new `Ico`
glyphs) add options and change nothing until you use them; the full list is in
the [changelog](../packages/bb_ui/CHANGELOG.md).

## SecondaryButton is as wide as its content

Until 0.12 a `SecondaryButton` filled whatever width its parent allowed. Since
0.13 it is as wide as its label and icon, as `PrimaryButton` already was, and
takes `expand: true` to fill.

What matters is the constraint the parent passes down:

| Parent | Width of a `SecondaryButton` |
| --- | --- |
| Gives a tight width: a `Column` with `crossAxisAlignment: stretch`, an `Expanded` or `Flexible(fit: tight)` in a `Row`, a `SizedBox` with a width | Fills it, as before. No change is needed. |
| Gives a loose width: a plain `Column` (start or centre alignment), a `Wrap`, an `Align`, a `Center` | Narrower than before: the width of its content. |

So `expand: true` is needed only in a parent that does not constrain the width
tightly, when the button should still fill the row:

```dart
// A Column that centres its children: the button used to fill the width.
Column(
  children: [
    SecondaryButton(label: 'Cancel', intent: cancel, expand: true),
  ],
)
```

Find the affected buttons by looking at each `SecondaryButton` whose parent is
not a stretched `Column` or an `Expanded`. Goldens that contain such a button
change; check the new width, then update the baseline.
