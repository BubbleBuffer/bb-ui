# Parity between the Flutter and the web kit

`bb_ui` (Flutter) and `bb_web` (SolidJS) are two kits with one design. This
folder holds what keeps them the same: scenarios that both run, a recording of
what the Flutter kit did in them, and the checks that compare the web kit with
that recording. Flutter is the reference.

| Path | Holds |
| --- | --- |
| `scenarios/<Component>.json` | What to build and which steps to take. Both kits read the same file. |
| `reference/tokens.json` | Every resolved token of the Flutter kit. `bb_web` generates its CSS from it. |
| `reference/<Component>.json` | What the Flutter kit showed after every step. Recorded by CI, never edited. |
| `reference/shots/` | A screenshot per recorded frame. |
| `tolerance.json` | How far the web kit may be off, per kind of value. |
| `exceptions.json` | Components and props only one kit has, each with a reason. |
| `backlog.json` | Flutter components the web kit does not have yet. It can only get shorter. |
| `icons/` | The icons of both kits, how they move and where their parts must be at given times. |
| `motion/` | An artwork both motion players are tested with, beyond what icons need. |

## Scenarios

```json
{
  "component": "PrimaryButton",
  "cases": [
    {
      "name": "basic",
      "stage": [320, 120],
      "themes": ["light", "dark"],
      "disabled": ["Save"],
      "child": { "PrimaryButton": { "key": "save", "label": "Save", "intent": "Save" } },
      "opens": { "Open": { "showConfirm": { "title": "Delete?", "confirmLabel": "Delete" } } },
      "steps": [{ "tap": "save" }]
    }
  ]
}
```

- `stage` is the window in logical pixels, default `[400, 300]`, at device
  pixel ratio 1. The child sits at the top left, 24 px in from both edges, on
  `bgPrimary`, with loose constraints (it takes its own size, at most the rest
  of the stage in width). Its height is not limited: a child taller than the
  stage runs past the bottom edge and the shot clips it.
- `open` gives the reason of a difference the new web builder has not closed
  yet. Its run (`packages/bb_web_trial/parity/run.mjs`) says the case and its
  reason every time without failing, and fails once the case matches.
- `themes` are the themes the first frame is recorded in; the steps run only in
  the first one. Default: `light`, `dark`, `touch`, `pawth`, `pawth-dark`.
  `touch` is the standard light profile at touch density; the others are at
  pointer density.
- A node is an object with one key, the component, and its props as the value.
  Props have the names of the Dart constructor, positional ones included. Enum
  values, icons (`Ico`) and colour roles (`AppColors` field) are their names.
  `key` is the control's `ValueKey<String>` / `id`.
- `child` and `children` hold nodes. Any other prop that takes a widget or
  component holds a node too.
- Layout-only nodes that are not components: `Text` `{text}` (type `ui`, colour
  `textPrimary`), `Box` `{width?, height?, child?}`, `Column` and `Row`
  `{gap?, children}` (start-aligned, shrink-wrapped), `Scroll` `{child}`.
- An `intent` is a string `X`. Both kits send `ProbeIntent(X)`, a value intent.
  Its handler logs `X`, then runs the entry of `opens` for `X`. An intent in
  `disabled` has no enabled handler. `pick:V` is `PickIntent(V)`; it has no
  handler of its own, and what the route answered is logged as `result V`.
  For a value control the scenario still gives its `intent` as `X`; the
  harnesses build the value intent `X:V` for a value `V` and log `X:V`. An
  entry `X` in `disabled` disables the whole control, while `X:V` disables
  only that value.
- `opens` shows a route: `showPopover` `{child}` (anchored to the control that
  was tapped last), `showModalPanel` `{width?, height?, shrink?, child}` or
  `showConfirm` `{...}`. When it closes, the log gets `result <value>`, with
  `null` for none.
- Callbacks (`onChanged`, `onSubmitted`, `onDone`, `onHover`) are given as
  `true` and log `<name> <value>`.
- A field is given `text` for its starting value instead of a controller and
  focus node. `style` is the name of a `TypeScale` role, default `ui`, in
  `textPrimary`.
- `padding` is one number for all four sides, except on `FieldFrame`, where it
  is the horizontal padding.
- The command `probe` has the shortcut Ctrl+K. No other command exists.

Steps, each taking one action and then waiting until nothing moves:

| Step | Does |
| --- | --- |
| `{"tap": K}` | Clicks the middle of the control with key `K`. |
| `{"tapAt": [x, y]}` | Clicks a point of the stage. |
| `{"hover": K}` | Moves the mouse onto `K`; `null` moves it off the stage. |
| `{"press": K}` | Holds the button down on `K`, until `{"release": true}`. |
| `{"type": [K, text]}` | Focuses field `K` and replaces its text, as a user would. |
| `{"key": chord}` | Presses `Tab`, `Shift+Tab`, `Enter`, `Space`, `Escape`, `Backspace`, `Home`, `End` or an `Arrow…` key. |
| `{"wait": ms}` | Lets time pass, for delays such as a tooltip's. |

`K` is a key, or `label:Text` for the node with that label.

## Recording

One frame per theme, named `start`, then one per step, named `<n>:<step name>`:

```json
{
  "component": "PrimaryButton",
  "cases": {
    "basic": [
      {
        "frame": "start",
        "theme": "light",
        "log": [],
        "semantics": [
          { "role": "button", "id": "save", "label": "Save", "enabled": true, "focused": false, "rect": [24, 24, 80, 44] }
        ],
        "paint": [
          { "kind": "box", "rect": [24, 24, 80, 44], "fill": "#rrggbbaa", "radius": [10, 10, 10, 10] },
          { "kind": "text", "text": "Save", "rect": [36, 36, 30, 20], "color": "#rrggbbaa", "family": "Atkinson Hyperlegible Next", "size": 14, "weight": 720, "line": 20 }
        ],
        "shot": "shots/PrimaryButton/basic.light.start.png"
      }
    ]
  }
}
```

- Rects are `[left, top, width, height]` on the stage, after transforms,
  rounded to 0.1.
- `log` holds what was logged since the previous frame.
- `semantics` lists, in reading order, every node a screen reader would stop
  at. `role` is `button`, `textbox`, `dialog` (a modal or popover route) or
  `text`. `id` is left out when there is none. `value` is a field's text,
  `obscured` is true for a password field (its value is then left out),
  `selected` is there when the node has that state. A field's label is its name;
  its placeholder is not repeated.
- Content behind an open route that a screen reader cannot reach is left out.
- `paint` lists what is visible, in paint order, with opacity multiplied into
  the colour. Fully transparent things are left out.
  - `box`: `fill`, `radius` (top left, top right, bottom right, bottom left),
    `border` `{"width", "color"}` when all four sides are equal, else
    `borders` `{"top": {...}}`, `shadow` `[{color, x, y, blur, spread}]`
    without the fully transparent ones. Absent values are left out. A line is a
    box.
  - `ring`: a focus ring, `rect` along the middle of its stroke, `width`,
    `color`, `radius`.
  - `text`: one entry per paragraph or field. `rect` bounds the glyph boxes
    (font ascent to descent, not the line box), clipped to what is visible.
    `weight` is the `wght` axis where there is one.
  - `icon`: `name` (the `Ico`), `rect` (its square), `color`.
- Text cursors and selections are not recorded.

## Recorder notes (Flutter side)

What the recording does where the contract left a choice. The web side matches
these readings.

- Frame names are `<n>:<verb> <arg>` (`1:hover save`); the first frame of each
  theme is `start`. All `start` frames come first, then the step frames
  (steps run in the first theme only). A shot is
  `shots/<Component>/<case>.<theme>.<frame>.png`, the frame with every run of
  characters other than `A-Za-z0-9._-` replaced by `-` (Windows has no `:`).
- A text entry may also carry `runs` (the styled pieces of a multi-style
  paragraph, each `text`, `color`, `weight`), `tracking` (letter spacing in
  px), `italic` and `ellipsis: true` (the text was cut with an ellipsis).
- The text of an obscured field is bullets (U+2022); its semantics value is
  omitted and `obscured: true` is set.
- `onHover` is logged without a value; a callback with an empty value logs the
  name and a trailing space (`onChanged `).
- `pick:V` intents are answered only by popovers in the kit; inside
  `showModalPanel` they are disabled and log nothing.
- `Enter` on a focused field also delivers the text input action (submit).
- A semantics `id` is the control's key; the kit's fallback of an intent type
  name is dropped. A disabled menu item, dialog button, text button or icon button
  keeps role `button` with `enabled: false`.
- A tooltip case waits 400 ms of real time first, because the kit's warm-up
  skip reads the wall clock.

## Every component in both kits

`node parity/pairs.mjs` reads both kits' source and fails when:

- a public widget or `show…` function of one kit is missing in the other, or a
  prop is;
- no scenario sets a shared prop, uses a value of its enum, or shows a control
  hovered, pressed, focused and disabled;
- an entry in `exceptions.json` or `backlog.json` is no longer true.

A new component therefore lands in both kits, with a scenario, in one pull
request. The message names the file to add.

In a pull request the check also compares the lists with the base branch:

- `backlog.json` may only lose entries. There is no override.
- `exceptions.json` and `tolerance.json` may only change when the pull request
  has the label `parity-exception-approved`. The owner sets it; an agent asks.
  GitHub lets everyone with write access set labels, so this is a rule people
  keep, not a lock.

An exception says why the other platform cannot or should not have the thing.
"Not built yet" is not a reason. The file has three sections:

- `components`: a component only one kit has (`flutter` or `web`).
- `props`: a prop only one kit has, or one with another name on the other side
  (Dart's `controller` is `value` on the web).
- `scenarios`: a shared prop that no scenario can set, such as a builder.

The checks `both kits have every component`, `web kit matches the recording` and
`parity recording (flutter)` are required on `main`, without a bypass: a pull
request cannot merge until all three are green. Renaming one of these jobs means
renaming it in the ruleset `parity-checks-on-main` too, or no pull request can
merge.

## Changing a component

1. Change both kits and the scenario.
2. Push. `parity-flutter` fails and uploads the new recording as
   `parity-reference`. Look at its screenshots, then commit it to
   `parity/reference/`.
3. In `packages/bb_web`, `npm run parity` and `npm run parity:compare` show what
   the web kit does differently. This part runs on any machine with Node.
