# Migrating to bb_ui 0.26

The agent kit packages `agent_kit`, `agent_kit_core` and `agent_kit_bubblepaw`
are folded into `bb_ui`. Their code now lives in the `chat`, `chat_model` and
`bubblepaw` libraries of `bb_ui`, under `lib/chat`, `lib/chat_model` and
`lib/bubblepaw`.

Replace the imports:

| Old import | New import |
| --- | --- |
| `package:agent_kit/agent_kit.dart` | `package:bb_ui/chat.dart` (or `package:bb_ui/bb_ui.dart`) |
| `package:agent_kit_core/agent_kit_core.dart` | `package:bb_ui/chat_model.dart` |
| `package:agent_kit_bubblepaw/agent_kit_bubblepaw.dart` | `package:bb_ui/bubblepaw.dart` |

The scripted fake backend moves from `package:agent_kit_core/fake.dart` to
`package:bb_ui/chat_fake.dart`, and the test font loader moves from
`package:agent_kit/testing.dart` to `package:bb_ui/chat_testing.dart`.

In `pubspec.yaml`, remove the three old dependencies and keep `bb_ui`:

```diff
 dependencies:
-  agent_kit:
-    git: ...
-  agent_kit_core:
-    git: ...
-  agent_kit_bubblepaw:
-    git: ...
   bb_ui:
     git:
       url: https://github.com/BubbleBuffer/bb-ui.git
       ref: <tag or commit>
       path: packages/bb_ui
```

No public names changed. `package:bb_ui/bb_ui.dart` also exports
`chat.dart`, so it brings the chat widgets and their models too.
`package:bb_ui/bubblepaw.dart` stays a separate import because it uses
`dart:io`.

## Library layout

`lib/` is sorted into one folder per component group, with the shared base in
`lib/foundation/`. Import only the public libraries; files inside
`lib/<group>/` may move. The public libraries are the files at the root of
`lib/`: `bb_ui.dart`, `tokens.dart`, `chat.dart`, `chat_model.dart`,
`chat_fake.dart`, `chat_testing.dart`, `bubblepaw.dart`, `search.dart`,
`palette.dart`, `actions.dart`, `canvas.dart`, `viewport.dart`, `devices.dart`,
`pairing.dart` and `session.dart`.

The `hover.dart` root library is gone; `package:bb_ui/bb_ui.dart` still
exports `Hover`. No other public names changed.

## Looks that changed

- Danger rows (`MenuItem`, `ListRow`, `SheetItem`) use the danger ink instead of the inline-code colour.
- A `Keycap` with a `color` draws its box in that colour; a plain one uses the thread colour, so it stays visible in dark.
- `Button` keeps its key hint out of the screen-reader label: "Approve", not "Approve 1".
- The chat's buttons are the kit's `Button`, at the sizes they had.
- A `Pressable` without an intent is plain content to a screen reader, not a disabled button. `expanded` and `toggled` report those states.
- The chat's tappable areas are `Pressable`s, so each one is a button to a screen reader.
