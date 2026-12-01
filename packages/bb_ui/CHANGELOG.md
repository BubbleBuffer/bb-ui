# Changelog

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
