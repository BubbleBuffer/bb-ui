# Moving to 0.46

Every corner has one straight cut, and the four corners of a box differ
everywhere. No call has to change unless the app names one of the constants
below, but most pictures do.

| What an app sees | What to do |
|---|---|
| Golden pictures differ at the corners of cards, menus, dialogs, bubbles, code blocks, rows and tooltips | refresh them after a look |
| Ears of a dialog or card stand 4 to 5 px closer to the corners | nothing |
| Its own box with `BorderRadius.circular(Radii.md)` looks even next to the kit | a shape of the theme (`context.shape.panel`, `.field` or `.ctl`), or `Radii.uneven(Radii.md)` |
| Its own `Pressable` or `Hover` with a `radius` has uneven corners | nothing; `borderRadius` still takes four sizes as they are |
| Its own ring or fill around a `Pressable` with a `radius` | the same `Radii.uneven(radius)`, or both take one `borderRadius` |
| `Blocks.twoCuts`, `Blocks.wide` or `Blocks.middle` does not resolve | delete the use: a corner reaches as far as its radius says |

Cards that used one size of 10 px (a stack card, the history cards) now have the
corners of a panel, up to 18 px at the top right. Text or a picture that an app
puts within about 9 px of both edges of such a corner needs more padding.

Small marks stay even: checkboxes, switch and slider knobs, dots, avatars, pills
and thin bars.
