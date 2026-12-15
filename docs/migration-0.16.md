# Moving to bb_ui 0.16

0.16 is additive: nothing breaks, and no change is required.

- `BbViewport` and `BbCanvas` replace app-side pan and zoom code. See
  [canvas](canvas.md).
- `ZoomControl` takes a fit icon, labels, shortcuts and a plain readout.
  Defaults are unchanged.
- `bb journey` runs journey files against a running app. See
  [testing](testing.md).
- From 0.16.1, `EdgeStrip(pinLast: true, groups: [...])` keeps the last group
  (the leave action) in view while the groups before it scroll. Without
  `pinLast` a narrow strip scrolls everything, so a leave action in the last
  group can leave the view; set `pinLast` to prevent that.
