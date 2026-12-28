# Moving to 0.47

Most of 0.47 is new parts. An app has something to do only where one of these
rows fits it.

| What an app sees | What to do |
|---|---|
| A `switch` over `SurfaceNode` no longer compiles | add the cases `grid`, `split`, `stat` and `tile` |
| A `shrink` panel of `showModalPanel` with a `ListView`, `Expanded` or `Flexible` directly in it fails to lay out | `DialogFrame`, or a panel of a fixed size |
| A panel's own title and buttons scroll away with its content | `DialogFrame`: only its body scrolls |
| A test finds a button by a text that is gone, such as "Retry …" or "Show … messages" | the new text, or the semantic label, which still has the full words |
| Golden pictures differ: swatches, sliders, status pills, removed diff lines, toasts, settings rows on touch | refresh them after a look |
| On a narrow window a rail or a side column is closed that used to be open | nothing; it comes back with the room. See [Layout](layout.md) |
| Dialog buttons of the app's own do not fit on a phone | `DialogButtons`, which puts them under each other |

`expectSurvivesResize` from `bb_ui_testing` shows whether a page of the app loses
text, focus or its place when the window is resized.
