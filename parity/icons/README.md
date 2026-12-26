# Icons

Every icon of the kits as data, format version 1: its drawing for 24 px and up,
the one for below, and how it moves. A still icon is one with a single state and
nothing to play. `copy-check` is the way between two icons that have drawings of
their own.

`node parity/icons.mjs` writes both kits' drawings and motions from these files.
CI runs it with `--check`.

A `.samples.json` file holds where the parts of an icon have to be at given
times. Both players are tested against all of them (`icon_motion_test.dart`,
`motion-art.test.ts`).

The design repository writes these files (`kit/` next to its icon set), except
`copy-check`, which is kept here.

An artwork with what no icon has, a loop for one, is in `../motion`.
