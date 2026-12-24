# Migrating to bb_ui 0.26

The agent kit packages `agent_kit`, `agent_kit_core` and `agent_kit_bubblepaw`
are folded into `bb_ui`. Their code now lives in the `chat`, `chat_model` and
`bubblepaw` libraries of `bb_ui`, under `lib/chat`, `lib/chat_model` and
`lib/bubblepaw`.

The migrate tool rewrites the imports, these and the ones under "Library
layout":

```sh
dart run bb_lints:migrate /path/to/app --only imports
```

It makes these replacements:

| Old import | New import |
| --- | --- |
| `package:agent_kit/agent_kit.dart` | `package:bb_ui/chat.dart` |
| `package:agent_kit_core/agent_kit_core.dart` | `package:bb_ui/chat_model.dart` |
| `package:agent_kit_bubblepaw/agent_kit_bubblepaw.dart` | `package:bb_ui/bubblepaw.dart` (gone after 0.35: the adapter lives in BubblePaw Desktop) |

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

One public name is gone: `chromeTooltip`; use `AppTooltip`. All others are the
same. `chat.dart` also exports the models of `chat_model.dart`, which
`agent_kit.dart` did not, so a name an app shares with them can become
ambiguous: hide it in one of the two imports.

`package:bb_ui/bb_ui.dart` has the components only. The chat stays its own
import, so its many general names (`Question`, `Usage`, `Outline`) don't reach
apps without a chat. `package:bb_ui/bubblepaw.dart` is separate because it
uses `dart:io`.

## Library layout

`lib/` is sorted into one folder per component group, with the shared base in
`lib/foundation/`. Import only the public libraries; files inside
`lib/<group>/` may move. The public libraries are the files at the root of
`lib/`: `bb_ui.dart`, `tokens.dart`, `chat.dart`, `chat_model.dart`,
`chat_fake.dart`, `chat_testing.dart`, `bubblepaw.dart`, `search.dart`,
`palette.dart`, `actions.dart`, `canvas.dart`, `viewport.dart`, `devices.dart`,
`pairing.dart` and `session.dart`.

The single-component libraries that used to be at the root (`buttons.dart`,
`menu.dart`, `hover.dart` and so on) are gone; import
`package:bb_ui/bb_ui.dart`, which exports the same names. An app library that
re-exported one of them now passes on all of `bb_ui.dart`: `hide` the names the
app defines itself, or list what it needs with `show`.

## Looks that changed

- Danger rows (`MenuItem`, `ListRow`, `SheetItem`) use the danger ink instead of the inline-code colour.
- A `Keycap` with a `color` draws its box in that colour; a plain one uses the thread colour, so it stays visible in dark.
- `Button` keeps its key hint out of the screen-reader label: "Approve", not "Approve 1".
- The chat's buttons are the kit's `Button`, at the sizes they had.
- A `Pressable` without an intent is plain content to a screen reader, not a disabled button. `expanded` and `toggled` report those states.
- The chat's tappable areas are `Pressable`s, so each one is a button to a screen reader.

A control inventory of a chat view may report `look-alike` for buttons the chat
repeats per item, such as "Cancel" on each running agent. Allowlist them by
label (`look-alike Cancel`) and drop an old `identity-intent RunIntent` entry.
