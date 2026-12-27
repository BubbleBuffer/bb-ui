# Test artworks

A lantern that has what the icons do not: a view box that is neither square nor
at zero, colours of its own, a part with a line and a fill, path data with
relative commands and arcs, every easing, and a loop.

| File | Holds |
| --- | --- |
| `lantern.motion.json` | The source, for the design tool. |
| `lantern.json` | What the design tool makes of it, and what a player reads. |
| `lantern.samples.json` | Where its parts have to be, by the design tool: each state and each action alone. |
| `lantern.together.samples.json` | The same for a loop, two changes of state and an action at once, by `samples.mjs`. |
| `lantern-tassel.*` | A smaller lantern with a cord and a tassel on a chain of springs, and a loop that swings it: source, result and samples by the design tool, the angles under the loop by `samples.mjs`. |
| `lantern-fold.*` | A lantern of outlines that folds flat, turns to its sides and goes into a box, with every field for outlines, orders, edges and transitions: source, result and samples by the design tool. |

In `lantern-fold.samples.json` a change has `at` and one of `state`, `action`,
`loop` (`null` ends it), `poke` (`chain`, `x`, `y`, `force`) and `jump`, a state
that is there at once, as with reduced motion. A sample is the frame at `t`,
after the changes up to `t`:

- `passing`: whether other states still come first.
- `parts`: by part only what differs: channels that are not neutral, and
  `strokeWidth`, `pivot` and `fill` (red, green, blue; within 1) that are not
  those of the part, and `hidden` when `hideBelow` hides it. A part or channel
  that is missing is neutral.
- `points`: the numbers of a part's outline as drawn, with its `span`, the extra
  points of a curve and the bend of its chain.
- `edges`: for each edge the `y` where it cuts, or `null` when it is open.
- `order`: the name of the order, or `null` for the order of the parts.

Both players are tested against all sample files (`motion_art_test.dart`,
`motion-art.test.ts`). After a change to `lantern.json` or `lantern-tassel.json`,
run `node parity/motion/samples.mjs`; CI runs it with `--check`.
