# Moving to 0.29

The kit has a new shape. Corners are cut instead of rounded, buttons and cards
are outlined and show their side, and a button sinks when it is pressed. No
call has to change, but every picture does.

| What an app sees | What to do |
|---|---|
| Golden pictures differ everywhere | refresh them after a look |
| Its own `BoxDecoration` with a radius looks round next to the kit | use `BlockDecoration`, same arguments |
| Its own `ClipRRect` | `BlockClip(borderRadius: ...)` |
| A `drawRRect` in a painter | `canvas.drawBlock(rrect, paint)` |
| Its own `Pressable` that should press like a button | `depth: Blocks.depth` |
| A row or bubble that belongs to the user | `patch: context.colors.attnBg` |

A button keeps its height: the outline and the side are inside it. Approval and
question cards and dialogs have ears that stand above the card, so a layout
that places one at the very top of a clipped area leaves `Blocks.earRise` free
above it. A composer card with less height than `Blocks.earsFrom` is flat and
has no ears.

With reduced motion buttons move without the spring and ears are simply there.
