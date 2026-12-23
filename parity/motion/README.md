# Moving artwork

The kit's moving icons as data, format version 1, and sample values that both
players must give (`icon_motion_test.dart`, `motion-art.test.ts`).
`packages/bb_ui/lib/icons/motions.g.dart` and
`packages/bb_web/src/generated/motions.ts` are written from these files by
`node parity/motions.mjs`; CI runs it with `--check`.

The design repository writes the files of the icons that only play an action
(`kit/` next to its icon set), except `bell`, `heart`, `refresh` and `trash`,
which are kept here.
