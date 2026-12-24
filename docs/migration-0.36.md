# Moving to 0.36

The chat no longer knows an app's protocol, and every long list is an
`AnchoredList`. Most apps only change the version.

| What an app has | What to do |
|---|---|
| `import 'package:bb_ui/bubblepaw.dart'` | keep the adapter in the app, or feed the chat through `LocalChat` or an `AgentBackend` |
| `icoDrawings[ico]` | `ico.drawing` |
| `import 'package:bb_ui/actions.dart'` for `CommandPaletteActions` | import `palette.dart`, or `bb_ui.dart` |
| `pinTop` | leave it out |
| `scroll.offset` compared with 0 or `maxScrollExtent` in a chat | `position.extentBefore` and `position.extentAfter` |
| A jump to the start or end of a chat | `minScrollExtent` and `maxScrollExtent`, not 0 |
| A test that finds the outline by the type `AnchoredList` | the plain transcript is one too; look for `TranscriptList` |

Pictures of a chat can differ in the scroll bar: it does not show up by itself
when a chat opens, and its length is an estimate until the rows are laid out.
