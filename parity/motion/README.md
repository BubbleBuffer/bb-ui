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
| `lantern-tassel.*` | A smaller lantern with a cord and a tassel on a chain of springs, and a loop that swings it: source, result and samples, all by the design tool. |

Both players are tested against all sample files (`motion_art_test.dart`,
`motion-art.test.ts`). After a change to the artwork, run
`node parity/motion/samples.mjs`; CI runs it with `--check`.
