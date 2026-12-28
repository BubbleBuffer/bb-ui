# bb-web

The web twin of the Flutter kit bb_ui, written in SolidJS 2. It has the same
components, the same prop names and the same looks; `parity/` in the repo root
holds the scenarios both kits play and the checks that keep them equal.

Components: `IconBtn`, `PrimaryButton`, `SecondaryButton`, `TextBtn`,
`AppTooltip`, `PlainField`, `FieldFrame`, `SearchField`, `ObscuredField`,
`InputBox`, `MenuSurface`, `MenuHeader`, `MenuItem`, `MenuSeparator`,
`MenuList`, `TabStrip`, `ResizeHandle`, `ConfirmBox`, `DialogButton`, and the route functions
`showPopover`, `showModalPanel`, `showConfirm`.

## Use

```tsx
import { PrimaryButton, valueIntent, ActionsContext, createActionScope } from 'bb-web';

function Save() {
  const scope = createActionScope({ Save: { run: () => save() } });
  return (
    <div data-theme="light">
      <ActionsContext value={scope}>
        <PrimaryButton label="Save" intent={valueIntent('Save')} />
      </ActionsContext>
    </div>
  );
}
```

- Importing `bb-web` brings the styles. Put `data-theme` (`light`, `dark`,
  `touch`, `pawth`, `pawth-dark`) on an ancestor.
- A control takes an `intent` and runs the nearest enabled action above it;
  without one it is disabled. Inside a route, an intent nothing answers is
  looked up again from the control that opened the route, and a `PickIntent`
  closes a popover with its value.
- Names and props are the Dart ones. `key` is `id`; enum values are string
  unions with the Dart names. A control's `id` and its intent type are on the
  element as `id` and `data-intent`.
- Fonts are not part of the package: serve Atkinson Hyperlegible Next,
  Bricolage Grotesque and Fragment Mono (`apps/gallery/assets/fonts`) and
  declare them as in `parity/fonts.css`.

## Layout

- `src/behavior/` is plain TypeScript with no Solid: intents and action
  scopes, popover placement, command shortcuts.
- `src/components/` holds the components, one `export function Name(props: NameProps)`
  and `export interface NameProps` each, one property per line.
- `src/motion/motion-art.ts` is the motion engine: springs, delays and actions
  for artwork made of named parts, and the svg that shows them. It has no
  imports and is also built on its own as `dist/motion-art.js`, so a plain page
  can carry it. `src/motion/arts.ts` says which icons move; their
  drawings are in `src/generated/motions.ts`, from `parity/icons/`. Icons use
  `createIconArt`, so that a page of icons does not carry the code for chains,
  outlines and touch.
- `src/mascots/` holds Bubbles, Baron and LilBub, built on their own as
  `dist/mascots.js`. The files in `art/` are copies of those in
  `packages/bb_mascots/lib/art`, written by `scripts/sync-shared-sources.sh`.
- `src/internal/` holds helpers the components share.
- `src/styles/components.css` holds every look; `src/generated/` is written by
  `npm run tokens` and `npm run icons` and is never edited.
- `parity/` holds the page and runner that play the scenarios in Chromium, and
  the comparison with the Flutter recording.

## House rules

- Hover, pressed, focus and disabled looks are CSS only. The order is pressed,
  selected, hover, background; hover lifts a control by 1px; motion respects
  `prefers-reduced-motion`.
- No effects in components except through the helpers of `src/components/dom.ts`.
- Derived values are plain functions. `createMemo` needs a comment that starts
  with `measured:` on the line above. Props are never destructured; `untrack`
  is not used.
- No design value is written by hand: colours, sizes, radii and motion come
  from the tokens.
- Native `<button>` and `<input>`; dialogs are focus-trapped elements with
  `role="dialog"`, rendered through a Portal, and the page behind them is
  `inert` while they are open.
- The markup is native elements and correct ARIA, never shaped to please the
  recording. A disabled control is a `<button disabled>`, a dialog keeps
  `role="dialog"` and its name. Where Flutter describes a control worse, fix
  Flutter or normalise in `parity/compare.mjs` (with a comment), never degrade
  the markup.
- Icons are the Flutter kit's own: both come from `parity/icons/`.

`npm run lint` checks the rules on `src/components`.

## Moving artwork

```ts
import { createMotionArt } from 'bb-web';

const icon = createMotionArt(host, art, { state: 'rest' });
icon.to('done'); // from wherever the parts are, at the speed they have
icon.play('ring'); // on top of the state
icon.loop('sway'); // repeats until it is given another loop, or null; they cross over in 0.25 s
icon.destroy();
```

Parts that hang, such as a ribbon, can be on a chain of springs. A loop swings
it, and so does a poke:

```ts
host.addEventListener('pointerdown', (event) => {
  const { chain, x, y } = icon.touchAt(event); // the topmost part too, as `part`
  if (chain) icon.poke(chain, x, y); // in view box units
});
```

Parts can also be drawn from `outlines`, whose shapes go over into each other
from state to state. Then a state can have its own paint and paint `order`,
`transitions` say how to go from one state to another (states on the way, shapes
and poses to head for first), and `edges` hide what goes below them. All of that
is in the file; the calls are the same. Outlines that clip a part together
should run the same way round, or they leave a hole where they overlap.
`parity/motion/lantern-fold.motion.json` uses every field.

`icon.shift(['eye-left', 'eye-right'], 2, 0)` moves parts by view box units on
top of everything else, softly and until the next shift. `icon.passing()` says
whether other states still come before the one asked for, `icon.playing()`
whether an action plays or waits.

`MotionArt` describes the data. `reduced` follows the system's setting unless
it is given, also when that changes; with it states switch at once and actions,
loops and pokes do nothing.

## Bubbles, Baron and LilBub

The house cats have an entry of their own, which needs no Solid and no styles. A
page that does not import it carries nothing of it, and a cat's artwork is loaded
when it is shown.

```ts
import { createMascot } from 'bb-web/mascots';

const cat = createMascot(host, { label: true, follow: true }); // fills host, a square
// sitting, drowsy, asleep, peeking, hidden, thinking, confused, waving, standing or walking
cat.pose = 'thinking';
cat.facing = 'right'; // standing and walking
cat.trick();
cat.happy(); // the same, shorter
await cat.walkTo(320); // pixels right of where the page put it; false when something came between
cat.mascot = null; // looks again which one fits, after the page changed its colours
cat.destroy();
```

`label: true` has a screen reader say the name of the cat shown; a text says that
instead, and without `label` it is decoration.

Without `mascot`, Baron shows where the CSS `color-scheme` is dark and Bubbles
elsewhere. A tap makes it react, holding it pets it, and its tail and ears
wobble; `interactive: false` turns that off. From the side it reaches a third
further to both sides, so leave room where it walks. The bottom edge of the box
is the edge it sits on, 7 of its 200 units up. With less motion it changes pose
at once, is there at once after `walkTo`, and is still otherwise.

LilBub, a calico with a dark screen for a face, mint eyes and a light at the tip
of its tail, is shown only when asked for by name.

The Flutter twin is [`bb_mascots`](../bb_mascots/README.md).

## Commands

| Command | Does |
| --- | --- |
| `npm run dev` | Starts the dev server; the parity page is at `/parity/index.html`. |
| `npm run tokens` | Writes `src/generated/tokens.*` from `parity/reference/tokens.json`. |
| `npm run tokens:check` | Fails when the generated tokens are stale. |
| `npm run icons` | Writes the icons of both kits from `parity/icons/`. |
| `npm run typecheck` | Type-checks source, tests and parity. |
| `npm run lint` | Checks the house rules. |
| `npm test` | Runs the tests: action scopes, popover placement, motion, token staleness. |
| `npm run build` | Builds `dist/` (library, CSS, declarations). |
| `npm run parity` | Plays the scenarios in headless Chromium and writes `build/parity/`. `--only <Component>` plays one. |
| `npm run parity:compare` | Compares `build/parity/` with `parity/reference/` under `parity/tolerance.json`; prints one line per difference, writes `build/parity/report.html`, exits 1 on a difference. `--only`, `--reference <dir>`. |

The runner needs Chromium: `npx playwright install chromium`.
