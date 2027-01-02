# Changelog

## Unreleased

- `package:bb_ui/notes.dart` shows a note to be read: `Note.fromJson`, `NoteBlocks` and `NotePage`, with web versions of its parts.
- `AppColors.contentText`, `contentFill` and `contentCallout` give the nine content colours (`ContentColor`), and `NoteSizes` the measures of a note.
- `AgentChatPane`: the cards above the composer share its height fairly, so a short approval no longer cuts off the buttons of the question below it. An approval or a question keeps its buttons in place down to 160 px (times the text scale), and several that do not fit scroll together. What the queue does not need goes to the cards, and a card with more to scroll to fades at that edge.
- `package:bb_ui/pages.dart` adds the pages a site is made of: `ProjectHome`, `ProjectPage`, `PostPage`, `PostsPage`, `WikiPage`, `ProjectCard` and their parts.
- `PackedColumns` lays out blocks in weighted columns.
- `AppColors.forPage`, `TypeScale.page` and `PageSizes` give the look and measures of a page people read.
- Web pages draw italic words with the font's own italic, not a slanted upright one.
- `TextStyle.withWeight` sets a variable font's weight too; bold in Markdown is now the font's own bold.
- Ordered Markdown lists end their numbers on one line and are as wide as the widest.
- Inline code in Markdown that is a link can be pressed; `MarkdownText` takes `textAlign` and `paragraph`, and `MarkdownList` is public.
- `MotionArtView.fingerReach`: a finger a little beside a drawing still touches it.
- A mascot is petted by stroking it, with a finger or a mouse; a stroke that begins beside it scrolls what is around.
- `MotionArt.reading` leaves the page time to answer while it reads on the web.
- A swatch that can be chosen has an ink outline without gaps in its corners.
- `PhraseButton` keeps its face under the hover and press tints, and can be read from its first frame.
- `TextLink.selected` marks the current link of a set; a quiet link is underlined when focused.
- `Pressable.link` marks a control that is a link with no address, and its builder's state says `focused`.
- `TreeRow` takes `linkUrl` and `maxLines`, and says itself whether it is expanded.
- On a raised face the hover and press tints lie on its own colour.
- A large block button takes its side padding from the metrics.
- `TreeRow`'s chevron tells a screen reader when it has the keyboard focus.
- A `Pressable` with a `semanticLabel` tells a screen reader when it has the focus; `Hover.onFocusChanged` reports it.
- `AnchoredList` on the web mounts only the rows near the view, and has `initialIndex`, `initialY`, `onTopIndexChanged` and the whole of its controller.
- Fixed: with an empty composer, typing 1, 2 or 3 in another text field, such as a question's own answer, decided the waiting approval.
- A streaming answer in `AgentChatPane` builds the transcript alone, and in it the growing row's last block.
- Fixed: on the web each touch area wrote a style element, so that every press and every new look laid the whole page out again and loaded its fonts anew.

## 0.52.1

- `DeviceRow`: the icon on an `accent` tile keeps one colour, so in the light
  theme its details no longer disappear into the tile.

## 0.52.0

Nothing changes without a call.

- `EdgeStrip.docked(labelled: true)` shows each button's label under its icon in equally wide items; `above` puts a widget over the controls on the same surface.
- `DeviceRow.framed` draws the row as a bordered block, `accent` marks its icon tile and border in the accent colour, and `semanticLabel` is read instead of the title.
- `SheetSurface.title` adds a title and a close button that stay in view while the content scrolls. `showPickerSheet(title:)` does the same on a phone and shows a `DialogFrame` with that title on a wider window.

## 0.51.1

- `SectionHeader` without a subtitle centers its title beside a taller action.

## 0.51.0

- An `EdgeStripButton` without a label shows its `semanticLabel` as a tooltip, on touch after a long press.
- `MetricsPanel.intent` gives the panel a close button.
- `DialogFrame.footer` is optional.

## 0.50.0

- `CodeEditor` turns off keyboard suggestions and auto-capitalisation.
- `NoticeBanner.message` is optional; without a message the title and actions share a wrapping row.
- `RailLayout.backCloses` (default false) makes system Back close a rail sheet that lies over the page; `AgentWorkbench` passes true to close its compact workspace and rail sheets before the route pops, and wide layouts leave Back alone.
- `AgentChatPane` passes `TranscriptActions.onPathTap` on, so a path pressed in a chat reaches the app.
- `FileBrowser` shows an Up button before the crumbs when `up` is given, disabled at the top.

## 0.49.0

- `WorkspaceController.show()` and `hide()` ask the attached `AgentWorkbench` to show or hide the workspace.
- `WorkspaceController.updateTab` renames a tab or marks it unsaved; `WorkspaceTab.unsaved` shows an accent dot and reads "unsaved" to a screen reader.
- `TranscriptActions.onPathTap` makes inline code that is a file path pressable, calling it with the path and line.

## 0.48.0

Nothing changes without a call.

- `package:bb_ui/files.dart`: `FileBrowser`, `CrumbBar`, `Crumb` and `FileItem` list a folder's contents with a filter, crumbs, keys and sizes.
- `ListRow.quiet` draws a row in the quiet text colour, and `ListRow.semanticLabel` is read instead of its label.

## 0.47.0

Nothing changes without a call, except the last twenty points.
What an app may have to do is in the [0.47 migration
guide](../../docs/migration-0.47.md).

- `MotionArt.reading` reads an artwork a piece at a time, for a page that has
  other things to do in between.
- `TextLink`, and `OpenLinkIntent` for where it leads. The app opens the address.
- `PhraseButton` is a small flat button for a short phrase: a question to ask, or
  the blank in a sentence.
- `LabelledRow` puts a control's name in a column before it, or above it where
  there is no room. A press on the name acts on the control.
- `StacksCheckbox.label` puts a text beside the box that can be pressed too.
- `SwatchGrid` takes `names` for its colours and tells a screen reader that one of
  them is chosen; `Pressable` has `linkUrl` and `oneOfMany`; `BbSlider` tells its
  range.
- Bold in Markdown is the font's own bold; until now its letters were only
  thickened. `TextStyle.withWeight` sets a weight and the font's axis together.
- Markdown marks headings, lists and links for a screen reader.
  `LeanMarkdownRenderer.body` sets the text style.
- `AppColors.withAccent` puts another accent in a theme's colours.
- `Overhang` lets a press reach what hangs out of a `Stack`.
- `bb_mascots`: a mascot that can be tapped takes the keyboard's focus.
  `MascotController.walkTo` takes it somewhere on foot, and `MascotView.day`
  leaves its pose to itself: it dozes off, wakes, and walks where it has room.
- Colour as an option: `Tone` is neutral and six pastels, in light and dark.
  `Tile`, `PartTile`, `TitledCard`, `BlockCard`, `StatusPill` and a
  `Destination` take a `tone`, `Button` a `fillTone`. `ToneScope` gives any other
  surface readable quiet text. The status colours are not tones and stay.
- `AppFrame`: an app's main places from one list, as a bar below the page on a
  phone and a rail beside it on a wide window.
- `TileGrid`, `Tile`, `PartTile` and `AddTile`: blocks with a picture, a status
  and a menu, in a grid with no holes.
- `CardRows`: cards of any height in rows of one, two or three by the room there
  is, without a hole. A card keeps its state when the width changes. `TileGrid`
  stays for tiles of one height.
- `Surface` parts that use the room: `grid`, `split`, `stat` and `tile`, and a
  `tone` on a `card`. `stat`s next to each other stand up to four in a row, and
  two on a phone. The version stays 1; an older app draws the `fallback` of
  a part it does not know. A `switch` over `SurfaceNode` needs the new cases.
- `TitledCard` and `SliderRow`.
- `showPanel`: a sheet on a phone, beside the page or in the middle of it on a
  wide window, also while it is open. A field with `autofocus` gets the focus.
  `askName` asks for a name in one.
- `bb_ui_testing` has `expectSurvivesResize`: it drags a page from 1600 px wide
  to 320 and back and through low windows, and fails on an overflow, on typed
  text, a focus or a scroll position that gets lost, and on a control that gets
  out of reach. The rules are in [Layout](../../docs/layout.md).
- `DialogButtons`: the buttons of a dialog, a panel or a sheet. One row with the
  main one last and an optional `leading` on the other side; when the labels do
  not fit, under each other at full width with the main one on top.
- `DialogFrame`: the inside of a dialog in `showModalPanel`. A title with an
  optional step and a close button, a body that alone scrolls, and a footer. It
  is part of the dialog's own widget, so its buttons follow the state there and
  their Intents reach an `Actions` around it.
- `showActionToast`: a toast with one button, such as Undo. It waits while it is
  in use, and F6 reaches it. `ToastCard.action` is the place for the button.
- `package:bb_ui/code_editor.dart`: `CodeEditor`, `CodeView` to write in. It
  indents, closes brackets and quotes, turns lines into comments, finds and
  replaces, undoes word by word, and shows errors at their lines. The app can
  give suggestions. By touch it has handles and a row of keys for the signs a
  phone's keyboard hides. Typing in 20,000 lines costs the same as in twenty.
- `CodeLanguage.typing` says how a language is typed: its comment signs, its
  quotes, and what the next line is indented after.
- `package:bb_ui/graph.dart`, a library of its own: `GraphEditor` edits boxes
  with arrows between them by mouse, touch and keyboard, with undo and a way to
  try the graph. See `docs/graph.md`.
- `BbSlider`'s track fills its width, so it lines up with the controls above and
  below it. It used to start half a thumb further in.
- A chosen `SwatchButton` has a ring on its edge and a gap before the colour, so
  it stands out on every colour, black too.
- On touch a `SwatchButton` takes presses in an area of 44 px, and looks as it
  did. The swatches of a `SwatchGrid` stand further apart there, so that each has
  its own; `spacing` still sets the gap.
- A press on the name of a `SliderRow` puts the focus on its slider.
- A `MotionArtView` whose loop only breathes draws a few frames a second, not
  sixty. What moves by less than a quarter of a pixel is not drawn, and a slow
  move is drawn half as often as the screen can. A quick one keeps every frame.
- A toast has the whole theme of the page that shows it (corners and type too),
  not only its colours.
- On touch a `SettingsRow` with a `Toggle` is as tall as its touch target (44, was
  60) and no longer stands out among the rows around it.
- `StatusPill` words are readable: at least 4.5:1 on their own fill, for every
  kind, in light and dark and on every tone. The words of `danger`, `positive` and
  `offline` changed; marks and icons did not. `colors.onDanger` and `colors.onOk`
  are the new inks, for a word on those two fills.
- A field with `autofocus` in `showModalPanel` gets the focus, as in `showPanel`.
  The feedback sheet opens ready to type in; on touch it does so only with
  `autofocus: true`.
- Tabs in `CodeBlock` and `DiffView` reach the next tab stop, as in `CodeView`.
- A removed line in `DiffView` is struck through from its first character on, not
  through its indent.
- A resized window loses less. `RailLayout` keeps the state of its rail and its
  page across every width, and of a closed rail. `AgentWorkspace` keeps its panes
  when it becomes a row of tabs. `AgentWorkbench` keeps the text and the focus of
  its composer and the place in its transcript below 600 px, and when the side
  column comes or goes. `ContextPane` keeps the place in its lists. `showPanel`
  keeps how far it is scrolled when it becomes a sheet; `SheetSurface.scroll`
  takes a controller.
- The chat in `AgentWorkbench` is never covered by itself. An open workspace and
  the chat need 600 px together: below 840 px the session rail gives way to them,
  below 600 px the workspace too, unless the focus is in it. Both come back with
  the room; opened by hand they go over the chat until then. A phone that starts
  with `initialWorkspaceShown` shows the chat first. `RailLayout.childMinWidth`
  gives any page this room, and a `RailController` that is `open` closes when the
  rail is a column again.
- In `showConfirm` everything above the buttons scrolls, so a long message or
  large text no longer pushes them out of a low window. `sideBySide` stacks when
  a label does not fit, not below a fixed width. The button of `askName` stays in
  view below its field. With a keyboard open the buttons of `showConfirm` stay
  above it too, and a panel of `showModalPanel` uses more of the height left.
- A `shrink` panel of `showModalPanel` scrolls when its content is taller than
  the room, with or without a keyboard; it overflowed on a phone on its side.
  Its content can no longer be a `ListView` or have an `Expanded` in it, and a
  title and buttons of the app's own scroll with the rest: use `DialogFrame`, or
  a panel of a fixed size.
- A `Button` with `expand` puts a label that does not fit on two lines and grows
  with it, instead of cutting it off. In a row it stays on one line.
- Buttons say the verb alone: Add and Remove in the `GraphEditor`, Send in an
  answer to a child, Show messages in a summary, Retry in `ProviderSettings`. A
  screen reader still hears the full words. A test that finds a button by the old
  text needs the new one. How to word a dialog is in
  [Layout](../../docs/layout.md).
- A mouse press in `CodeView` or `CodeEditor` takes the focus from a text field;
  it was lost before. On the web `CodeEditor` also takes typing with the
  accessibility tree on.
- `ContextPane` keeps how far its detail is scrolled when the window becomes
  narrow and wide again.
- `Segmented` puts its segments under each other at the full width when their
  labels do not fit in one row, and a label longer than the width takes two
  lines.

## 0.46.0

No call has to change, but most pictures do. What an app sees and what to look
at is in the [0.46 migration guide](../../docs/migration-0.46.md).

- Every corner has one straight cut. Corners of 12 px and more had two, which
  looked like a curve made of few lines.
- A box has four different corners everywhere, not only where it used a shape of
  the theme. Cards, bubbles, code blocks, option rows and tooltips now take
  `context.shape`, so a theme profile changes them too.
- `Radii.uneven(size)` gives four different corners around one size. The
  `radius` of `Pressable`, `Hover`, `Button.icon` and `MenuSurface` is read this
  way, and the focus ring and the outline of a failed action follow it.
- The dashed outlines in the chat have cut corners as well.
- `package:bb_ui/code.dart`: `CodeView` shows a file with line numbers. It
  searches, goes to a line, wraps, copies without the numbers and shows errors,
  warnings and changes at their lines. Only what is on screen is drawn and
  coloured, so 20,000 lines open and scroll like twenty.
- `package:bb_ui/code_languages.dart`: Dart, Rust, Lua, JavaScript, TypeScript,
  JSON, YAML, TOML, Markdown, shell, PowerShell, Python, C, C++, Kotlin, HTML and
  CSS. An app gives the ones it wants with `CodeLanguages` and carries only those.
- `CodeBlock` and `DiffView` below a `CodeLanguages` are coloured. Without one
  the text looks as before.

Breaking:

- `Blocks.twoCuts`, `Blocks.wide` and `Blocks.middle` are gone. Nothing replaces
  them: a corner reaches as far as its radius says.

## 0.45.0

Nothing changes without a call.

- `EdgeStrip.docked`: a flat bar along the bottom edge that fills the width. Its
  icons get narrower before it scrolls, and `below` puts a row of keys under
  them.
- `EdgeStripButton.semanticLabel` is read instead of the label when it has both.
- `showPopover` and `PopoverRoute` take `above` (open over the anchor, for a bar
  at the bottom) and `keepFocus` (the text field keeps the focus and the
  on-screen keyboard stays open).
- On-screen keys: `KeyButton`, `LatchKey` (off, for the next key, locked),
  `KeyPad` and `ArrowPad`, whose arrows repeat while they are held.

## 0.44.0

Nothing changes without a call.

- `TranscriptActions.awaiting` draws something at the end of the chat from a
  message until the first words of its answer, such as a mascot that thinks.
- `EmptyState.picture` takes any widget in place of the icon, and
  `AgentWorkbench.emptyPicture` gives one to its empty chat list and to one that
  could not be read.

## 0.43.0

- `bb_mascots`: the poses `thinking`, `confused` and `waving`, and
  `MascotController.happy()`, a short moment of joy. `thinking` can stand in for
  a loading animation.
- `MascotView(named: true)` has a screen reader say the name of the cat shown,
  also when the theme picks it. `Mascot.label` is that name.
- `bb-web/mascots` has the same poses, `happy()`, and `label: true` for the name.

## 0.42.0

Nothing changes without a call.

- New package `bb_mascots`: Bubbles and Baron. `MascotView` shows one that sits,
  sleeps, peeks, stands or walks, answers a tap, is petted while it is held and
  does a trick. Bubbles fits a light theme and Baron a dark one.
- The web kit has the same as `bb-web/mascots`, where `walkTo` also takes a
  mascot along an edge.
- `MotionArtController.shift` moves parts softly on top of everything else, such
  as eyes that follow a pointer. `passing` and `playing` say whether an artwork
  is still on its way or in an action. The web kit's `createMotionArt` has them
  too.

## 0.41.0

What changes without a call: one loop fades into the next, and into none, in
0.25 s.

- `MotionArt` draws parts from the `outlines` of a file, whose shapes change with
  the state. A state can also have its own paint and paint order.
- Parts can be clipped by outlines, cut off by an edge or hidden once their
  outline is flat. `MotionArtView.onTouch` passes over what an edge hides.
- `transitions` say how to go from one state to another: by way of other states,
  with shapes and poses to head for first. An action can wait until the artwork
  has nearly arrived.
- The web kit's `createMotionArt` does the same.

## 0.40.0

Nothing changes without a call.

- `MotionArt` plays the `chains` of a file: parts such as a ribbon or a tassel
  that hang on a curve whose joints are springs. A loop can drive a chain.
- `MotionArtController.poke` pushes a chain away from a point beside it.
- `MotionArtView.onTouch` says where a pointer came down, and which part and
  chain are painted there (`MotionArtTouch`). Taps and drags still reach what is
  around the view.
- The web kit's `createMotionArt` does the same with `poke` and `touchAt`.

## 0.39.0

What changes without a call: Esc in a `SearchField`, what happens when a keyboard
opens over a sheet or a panel, and the output of the migrate tool.

- `Button` takes `open`, on every preset: a chevron at the end for a button that
  opens a menu or folds something, turned up while it is open.
- `Button.icon` takes `tone`, `fill` and `outline`. With a fill or an outline it
  is as tall as a `Field`.
- `Run.open` is for opening a panel, a dialog or a menu. The control does not
  stay busy until that closes, and still says so when opening fails.
- `showConfirm` and `ConfirmBox` take a `body` between the text and the buttons.
- `Labelled` puts the label, hint and error of a `Field` around another control.
- `Field.keepHint` leaves the hint in place beside an error, and `Field.invalid`
  turns the frame red without a text.
- `Field.clearOnEscape` empties the field on Esc. `SearchField` does it by
  default; `clearOnEscape: false` turns it off. In an empty field Esc goes on to
  what is around it.
- `SelectButton` takes a `size`, and `context.blockSize` is exported: the height
  of a `Field` or a filled button beside it.
- `bb_lints:migrate` writes `w is Button` once where it stood for several old
  buttons, and keeps `show` lists in order.
- The docs say that `StacksCheckbox` and `SelectButton` take up the target height
  by touch, so a row needs no padding of its own for that.
- `package:bb_ui/feedback_sheet.dart`: `showFeedbackSheet` opens the sheet a
  person writes feedback in, a bottom sheet on a phone and a dialog elsewhere.
  It takes the screenshot as bytes and the text that goes along, shows exactly
  that text, and hands both to `onSend`. A kind and an attachment are optional.
- `showSheet` stands above the on-screen keyboard, which used to cover its lower
  part. What is inside sees no keyboard, so an app's own padding for it through
  the builder's context adds nothing and can go.
- `showModalPanel(shrink: true)` keeps the state of its contents, such as typed
  text, when the on-screen keyboard opens or closes.
- `showToast` also takes a navigator's own context, as `showSheet` does.
- `SheetSurface.footer` stays in view while the sheet scrolls.
- `Heights.preview`, `Heights.previewMin` and `Heights.log`.

## 0.38.2

- `redactText` finds the home folder in more places: after a slash, as in
  `file:///C:/Users/…` in a Windows stack trace, and percent encoded, as a space
  or umlaut is in a `file:` address. `sshkey=` is hidden in lower case too.
- `FilesException.toString()` ends with the `cause`, so an uncaught one says why
  in the log. On screen show `message`, which is unchanged.
- `Field` and `PlainField` take `maxLines: null`, also with `minLines`: the field
  grows with its text, without a limit.

## 0.38.1

`bb_app` hides more in logs and reports. No API changed.

- A secret no longer shows in part: in a URL after a `'`, in a URL inside a URL
  after a `;`, `,` or bracket, after a registered secret, and in broken or
  quoted JSON.
- An `Authorization` line loses everything after the colon, whatever the scheme.
  `myBearer abc` is hidden like `Bearer abc`.
- Names count however they are spelled: `passWord`, `to_ken`, `SSHKey`,
  `_token`, `2fa_token`, `key2`. Key codes and key ids are hidden (`keyCode`,
  `key_id`); only `keyboard` and `keyframe`, written as one word, stay. In a URL
  every parameter with `key` in its name is hidden.
- Command-line options are hidden: `--token=abc`, `--token abc`,
  `--password "a b"`.
- A registered secret of 1 to 3 characters is still ignored, since hiding every
  `a` would ruin the text. Debug builds now assert, so an app notices.

## 0.38.0

Moving an app: `docs/migration-0.38.md`.

- **Breaking:** one name for each control. `PrimaryButton`, `SecondaryButton`,
  `OutlineButton`, `TextBtn`, `IconBtn` and `DialogButton` are gone; use `Button`
  and its presets. `SettingsField` and `ObscuredField` are gone; use `Field`.
  `Button` no longer has `markAs` and `controlKey`.
- **Breaking:** one meaning for each colour name. In `AppColors`,
  accent-coloured text is `accentInk` (was `accentText`) and ink on an accent
  fill is `onAccent` (was `accentInk`), as in `BbTheme`. The shadows are
  `shadow`, `shadowHover` and `shadowStack`, and the rail that is dark in both
  themes is `darkRail…`. The variables of the web kit are renamed the same way.
  No colour value changed.
- `dart run bb_lints:migrate --only controls` moves an app to all of these. See
  [docs/migration-0.38.md](../../docs/migration-0.38.md).
- `Field` is the one framed text field: label, hint, error, leading icon,
  trailing widget, several lines, busy, disabled and a secret text with a button
  that shows it. It is as tall as a filled button, needs no controller, and
  calls `onBlur` with the text when the focus leaves.
- `DisplayPicker` and `BbSlider` follow a `Run`: a failure shows on both, and the
  picker shows a spinner on the picked row until it is done.
- A hidden text in a `Field` cannot be copied, and the frame of a wrong
  text is as thick as any other frame. A tap anywhere in the frame, a
  `SearchField`'s too, goes to the text.
- `PlainField` can be disabled (`enabled`) and hide its text (`obscured`,
  `revealed`). `FieldFrame` takes a `minHeight` to grow from, and `danger`.
- A `Button` without a `size` fits the density. Filled and outlined buttons are
  36 px high (they were 44) and 48 on a touch device; quiet and icon-only ones
  stay 28.
- By touch a quiet or icon-only button takes presses in an area of 44 that takes
  no room: rows keep their height and icons their place. `AppTheme` hands a
  press just beside such a button to it, outside the button's row too. Where two
  areas meet the nearer button gets it, and any other control keeps its own box.
  Your own `Pressable` does the same with `reachTarget`.
- `Run(download, id: file)` names an action. Two `Run`s with one `id` are the
  same action whatever their functions, and a tap runs the newest one. A control
  stays busy while its action keeps the `id`, and is free as soon as it shows
  another. The control inventory compares `Run`s by `id` too.
- `Toggle`, `StacksCheckbox`, `SelectButton` and `Segmented` follow a `Run` as
  a button does: busy while its future is at work, a danger outline when it
  fails, and disabled, for a screen reader too, without a function. On a touch
  device a checkbox and a select take taps at the full target height.
- A control that goes busy keeps the keyboard focus, and so does the segment
  just chosen, so the arrow keys go on from it.
- The kit's own widgets use `Run`. A chat callback that returns a future, such
  as an `async` `onTap`, now shows the button busy until it is done, and a small
  control in the chat no longer has the identifier `LocalIntent`.
- A message of the user in a chat ends at the right edge at every width. On a
  phone, and without "Rewind from here" beside it, it sat in the middle.
- While the rail covers the chat on a compact screen, the focus and a screen
  reader stay out of the chat. The focus comes back when the rail closes.
- By touch, a control fills a width its parent sets, as it does with a pointer.
- Eleven more icons, for tables and the properties of a page: `messageAlert`,
  `funnel`, `sort`, `status`, `letters` (Aa), `hash`, `select`, `phone` (a
  receiver; `smartphone` is the device), `arrowUpRight`, `sigma` and
  `clockPen` (time of the last edit).
- New package `bb_app`, for what an app needs besides its UI: redaction, a log
  buffer in memory, error hooks and the shake rule. It has no plugins.
- `dart run bb_lints:platform_check` keeps `dart:io`, `dart:ffi` and plugins in
  an app's `lib/platform/`, with a list of exceptions that can only shrink.
- New package `bb_files`: one way to pick and save files on Windows, Linux,
  Android and in a browser, with a fake for tests.

## 0.37.0

Nothing breaks: change the tag.

- A control whose `Run` fails shakes and wears a danger outline for a moment,
  and tells a screen reader. The error still reaches the app.
- A `Toggle` takes taps at the full target height on a touch device, and a tap
  anywhere on a `SettingsRow` throws the switch at its end.
- The text of a diff is drawn in the normal ink; the tint shows what changed.
- `FoldableStackCard` folds at once when the system asks for less motion.
- `TouchArea` reports its full size to parents that measure it first.
- A moving icon follows its easing exactly. It could be about a tenth of a
  degree off before.
- Still and moving icons come from one data file each, in `parity/icons`, and
  one script writes them for both kits. The drawings are the same. Both kits
  are tested against sample values for every motion, not only two.
- `package:bb_ui/motion.dart` shows artwork that moves: `MotionArt.fromJson`
  reads it, `MotionArtView` draws it and `MotionArtController` plays its
  actions. It has states, actions and loops, colours of its own and any view
  box. A loop rests while nobody can see it. It is the player of the kit's
  icons, which look and move as before.
- A loop of the web kit's `createMotionArt` stops when the system starts asking
  for less motion, and comes back after.
- The web kit's moving icons share their outlines with the still ones, which
  makes its bundle about a fifth smaller.

## 0.36.0

Moving an app: `docs/migration-0.36.md`.

- **Breaking:** `bubblepaw.dart` is gone. The BubblePaw adapter lives in
  BubblePaw Desktop, its only user. The chat knows no app's protocol: feed it
  through `LocalChat` or an `AgentBackend` of the app's own. The agent gallery
  has no live mode any more.
- **Breaking:** an app's build carries only the icons it names, not all of them.
  `icoDrawings` is gone: every `Ico` has its own `drawing`, `art` and `action`.
- **Breaking:** the scroll offsets of an `AnchoredList`, and so of the chat,
  count from any row. Use `extentBefore` and `extentAfter`. `pinTop` is gone:
  the list does that by itself.
- `LocalChat` shows a chat from plain calls, without a backend.
  `AgentBackendBase` leaves out what a host cannot do. `spawn` returns the
  subagent's own chat, to feed and open like any other.
- `AnchoredList` is for any long list, exported by `bb_ui.dart`. It opens at and
  jumps to any row exactly, with an `alignment` or an `offset`. `following`
  keeps it at its end. Its controller takes a host's scroll controller and lists
  the `visible` rows.
- The chat transcript, the outline and the context history are all an
  `AnchoredList`. The row being read stays in place when older rows load above
  it or a row changes its height, a chat opens at its end or a saved place at
  once, and opened rows stay open.
- `ListSearch` finds rows for a query, at once or later, and drops late answers.
  `ListCursor` is the active row and its keys, `ListReveal` scrolls to it. The
  command palette, the search panel and the composer's mentions share them: Up
  and Down go round at the ends unless held, Page Up and Page Down work, and the
  active row is always scrolled into view.
- `Run(save)` is an intent that carries its function, so a control needs no
  Action. A button or row shows busy while the function's future is at work.
- Tool buttons, swatches, chips, the edge strip's buttons and the zoom control
  are built on `Pressable`, so they press, focus and move their icons like
  every other button. `Toggle` takes focus, Enter and Space.
- `package:bb_ui/surface_model.dart` is the description of a surface
  without Flutter. A `ButtonNode` made in Dart is secondary unless told
  otherwise, as in JSON, and items of lists, facts, checklists and choices count
  towards the 2000 parts a page may have.
- `CommandPaletteActions` and its intent live in `palette.dart`, no longer in
  `actions.dart`; `bb_ui.dart` exports both. A button does not bring the palette.
- The web kit draws its moving icons with round line ends again, like the still
  ones. The Flutter kit always did.

## 0.35.0

- Icons below 24 px have a drawing of their own: thicker lines, fewer corners
  and no gap in the outline, so they stay clear at 14 to 20 px. From 24 px up
  nothing changes.
- An icon in plain ink has apricot details at every size, not only from 20 px
  up. An icon in any other colour stays in one colour.
- Moving icons have the small drawing's line width too (`MotionPart.smallWidth`,
  and `strokeWidth` under `sizes.small` in `parity/motion`).
- The web kit draws the same.

## 0.34.0

- 79 more icons move when the control around them is pressed, or when `playOn`
  changes: arrows nudge the way they point, checks draw themselves, clock hands
  go round. `icoMotions` lists them. Chevrons stay still.
- The web kit moves the same icons.

## 0.33.0

- Fourteen more icons move when the control around them is pressed, or when
  `playOn` changes: `search`, `home`, `star`, `settings`, `sendHorizontal`,
  `lock`, `eye`, `download`, `sparkles`, `mapPin`, `mail`, `paw`, `smile` and
  `wifi`. A filled star stays still.
- New icons `Ico.bubbles` and `Ico.baron`, two cats: one tilts its head and
  blinks, the other closes its eyes slowly.
- The web kit moves the same icons.

## 0.32.1

- Descriptions for `SurfaceView` are read more forgivingly: an unknown `tone`,
  `style`, `align` or `kind` draws the plain look instead of the "needs a
  newer version" line, and numbers are accepted where text is shown.
- `FieldNode.label` names a field, and the labels of a `facts` block share a
  column as wide as the longest one, up to a limit.
- `SurfaceView(buttonsSaveFields: true)` saves unsaved field drafts before a
  button press. Panels in a chat use it, and send their actions in order.
- A panel's title is larger than the section headings inside it.

## 0.32.0

- Copying twice within two seconds keeps the check for two seconds after the
  second press.
- `SurfaceView` draws `chart` (line or bars, with the new `Sparkline.bars`),
  `table` and `checklist` nodes; the checklist sends the same
  `SurfaceIntent(id, newChecked)` a toggle sends.
- Panels in the transcript: `PanelItem` (`panel:<id>`) draws `PanelCard`, a
  `BlockCard` with the panel title and a `SurfaceView`; its controls call
  `AgentBackend.actOnPanel` (`panel.act`) when the backend declares
  `KitCapability.panels`. BubblePaw projects `panel:<id>` host state into it.
- `SurfaceView` no longer stretches a button or a choice that stands alone.

## 0.31.0

- The rest of the kit has the block look: the command palette, toasts, notices,
  menus' select button, search chips, tabs, sliders, colour and number fields,
  stack cards, history cards, tool rail, zoom control, display picker, metrics
  panel and edge strip.
- The mark of `Segmented` and `TabStrip` slides to the chosen option, a
  `Toggle` throws its thumb against the end, and dialogs, menus and the command
  palette grow into place. With reduced motion they change at once.
- The trash can opens its lid, refresh spins and the heart beats when the
  control around them is pressed.
- `EdgeStrip` is 3 px taller, for its visible side.
- A ringing bell is no longer cut off at the edge of its icon.
- The composer cuts off a long model name instead of shrinking the whole button.

## 0.30.0

- The bell rings when the control around it is pressed, and when
  `Icon20.playOn` changes: a count of unread messages, for one.
- The web kit has the same motion engine. Its icons move from copy to check and
  back, and its bell rings. `createMotionArt` draws and moves any artwork made
  of named parts; it is also built as `motion-art.js`, one file without imports.

## 0.29.0

- The kit's block shape: cut corners, dark outlines, a visible side, and
  buttons that sink when pressed and spring back. `BlockDecoration`,
  `BlockCard`, `BlockClip`, `Blocks`, and `depth` on `Pressable` and `Hover`.
- Ears on cards and dialogs that wait for an answer, a fur patch on the user's
  own rows and messages.
- An `Icon20` that changes from copy to check moves there, and back.
- Moving an app: `docs/migration-0.29.md`.

## 0.28.0

Breaking: the kit draws only BubbleBuffer's own icons. Lucide, its fonts and
the `lucide_icons_flutter` dependency are gone. `docs/migration-0.28.md` lists
the removed names and what replaces them.

New `Ico` names: `attach`, `bell`, `bellOff`, `bookmark`, `calendar`, `heart`,
`help`, `layoutGrid`, `mail`, `mapPin`, `mic`, `paw`, `shield`, `smile`,
`stop`, `tag`, `unlock`, `user`, `users` and `wifi`. A `switch` over every `Ico` needs them.

## 0.27.0

New library `package:bb_ui/surface.dart`: `SurfaceView` draws a page from a
plain JSON description (`Surface`), built from the kit's own components, and
sends every user action back as one `SurfaceIntent`. The format is in
`docs/surface.md`.

By touch, a `Segmented` takes taps in a full tap target around it: a tap just
above or below an option picks that option. It looks the same but is laid out
at least that tall. `TouchArea` has an `inset` for controls with a frame.

## 0.26.2

"Jump to latest" counts only rows that arrived below since the view left the
end. A chat opened partway up no longer calls all its rows new, and older rows
loaded above no longer count.

## 0.26.1

A `Button` with `expand` (and `DialogButton`, which always expands) takes its
label's width in a plain `Row` again, instead of failing to lay out. In a
bounded width it fills it as before.

## 0.26.0

`Button.destructive` now fills with the danger ink colour instead of the inline-code text colour. Outlined and text-only danger buttons draw their label and border from the danger ink colour too.

`FooterAction` with `main` keeps its accent fill on hover and press, and `Button.destructive` changes its fill when pressed.

The primitive library is sorted into one folder per component group under
`lib/`, with the shared base in `lib/foundation/` and the public libraries at
the root of `lib/`. No public names, looks or behaviour change. Import only
the public libraries; files inside `lib/<group>/` may move.
The single-component libraries (`hover.dart`, `buttons.dart` and so on) are
gone; `bb_ui.dart` exports the same names.

The agent kit packages `agent_kit`, `agent_kit_core` and `agent_kit_bubblepaw`
are folded into `bb_ui`. Their code moves unchanged into `lib/chat_model`,
`lib/chat` and `lib/bubblepaw`. `bb_ui.dart` holds the components only; import
`chat.dart` for the chat.
See the [0.26 migration guide](../../docs/migration-0.26.md).

| Old import | New import |
| --- | --- |
| `package:agent_kit/agent_kit.dart` | `package:bb_ui/chat.dart` |
| `package:agent_kit_core/agent_kit_core.dart` | `package:bb_ui/chat_model.dart` |
| `package:agent_kit_bubblepaw/agent_kit_bubblepaw.dart` | `package:bb_ui/bubblepaw.dart` |

`package:agent_kit_core/fake.dart` is now `package:bb_ui/chat_fake.dart` and
`package:agent_kit/testing.dart` is now `package:bb_ui/chat_testing.dart`.

Breaking for direct `Button` callers (`ButtonKind` and `danger` are removed);
the forwards keep their looks except where noted under `OutlineButton` and
`DialogButton`.

- New `Pressable` base widget and `PressableState`: it resolves its `intent`,
  owns disabled and busy state, the `Hover` surface, `ControlMark`, the optional
  `AppTooltip`, one button semantics node and, on touch, the target-sized hit
  area. Its `builder` receives the state and only decides the look. `TouchArea`
  moves from agent_kit to bb_ui and is exported by `bb_ui.dart`.
- New `Button` widget built on `Pressable`, described by three properties:
  `tone` (`ButtonTone.neutral`, `accent` or `danger`), `fill` and `outline`,
  with the presets `Button.primary`, `Button.secondary`, `Button.quiet`,
  `Button.danger` and new `Button.destructive`, plus icon-only `Button.icon`,
  with `busy`, key hints, tooltips and the touch target. `ButtonKind` and the
  `danger` flag are removed; `color` overrides the ink on quiet and icon-only
  buttons only. `PrimaryButton`, `SecondaryButton`, `TextBtn` and `IconBtn`
  forward to the presets and look and behave as before.
  `Pressable.command` passes a command id to its tooltip.
- `OutlineButton` forwards to `Button.secondary` or `Button.danger` at
  `ControlSize.md` and gains button semantics through `Pressable`. Its label
  weight follows `Button`, and a disabled danger outline drops its danger
  tint for the `thread` border and `textDisabled` ink.
- `DialogButton` forwards to `Button`: filled without a colour is
  `Button.primary`, filled with any colour is `Button.destructive` (the
  colour value is no longer used) and outlined is `Button.secondary`. `height`
  maps to the nearest `ControlSize`, and null keeps the theme's control size
  (pointer md, touch xl). `ConfirmBox` passes a colour only for its danger
  confirm button. `DialogButton` keeps its full-width behaviour via `expand`.
- New `ListRow` widget built on `Pressable`: a menu row by default, or the
  48 px sheet row with `tall: true`, with optional icon or leading widget,
  detail, trailing, shortcut key cap, selected, danger and busy states.
  `MenuItem` and `SheetItem` forward to it and look and behave as before, except
  that a disabled tall row (a disabled `SheetItem`) now uses the
  `MenuItem` disabled look: label and icon in `textDisabled`, with the danger
  colour dropped, instead of `Alpha.muted` opacity. `Pressable` gains
  `enabled` and `wrapHandler` for the kit's own wrappers.
- `TreeRow`, `MarkedRow`, `PanelRow`, `DeviceRow` and `SearchResultRow` are
  built on `Pressable`. They gain one enabled/selected button semantics node;
  their layouts, looks and public constructors are unchanged. `TreeRow` keeps
  its modifier `intent` callback and its secondary-tap and long-press
  callbacks, which still work without an enabled tap Action.

## 0.19.1

Additive; defaults look as before.

- `TextBtn(size: ControlSize.xs)` is a compact form for a button in a row of
  small text: the label is set in the small type and the icon is 14 px. The
  label of every `TextBtn` now ends in an ellipsis instead of overflowing when
  the button is narrower than it.
- `SelectButton.menuHeader` (a quiet line above the options; on a compact
  screen it replaces `title` in the sheet) and `SelectButton.detailOf` (a
  second line under an option's label). `SheetItem.detail` is the second line
  in a sheet.

## 0.19.0

Additive: options on existing controls, two new controls and a pane helper.
Nothing changes for code that does not use them, except the notes below. See
[docs/migration-0.19.md](../../docs/migration-0.19.md).

- `showModalPanel` and `ScreenScaffold` make room for the on-screen keyboard
  (`viewInsets`): a panel shrinks above it, and a shrink-wrapped panel scrolls while it is up, so the focused field stays visible.
- `SystemInsets`: pads a pane by the system bars and the keyboard, with no
  minimum, and sets the bar icon brightness from the pane colour.
- `PlainField`: `minLines`, `maxLines` (default 1) and `readOnly`. A
  multi-line field takes the multiline keyboard and Enter inserts a newline.
  It scrolls beyond `maxLines` but shows no scrollbar yet.
- `SettingsField`: `label`, `error`, `trailing` and `readOnly`.
- `SettingsHeading.action`; `KeyValueRow.copyable` and `.trailing`;
  `Toggle.label` and `.pending`.
- `SelectButton.value` may be null, with a `placeholder`; `Segmented.value` may
  be null, and `Segmented.reselect` lets the selected segment answer again.
- `MenuItem.detail`: a second, quieter line.
- `ProgressBar.height`, `.trackColor` and `.borderRadius`; `EmptyState.icon` is
  optional; `NoticeBanner.compact`; `StatusKind.positive`.
- `keyHint` on `PrimaryButton`, `SecondaryButton`, `OutlineButton` and
  `TextBtn`: a key cap after the label.
- New `TabStrip` (underline tabs with an optional count; arrow keys move
  between tabs) and `ResizeHandle` (drag, double-click to even out, arrow
  keys, focus ring).
- `StatusKind` has a new value: an exhaustive `switch` over it needs a
  `positive` case.

## 0.18.0

One breaking change (`OutlineButton.icon`); several controls look different
(disabled controls, two layouts). See
[docs/migration-0.18.md](../../docs/migration-0.18.md).

- Breaking: `OutlineButton.icon` is an `Ico?`, as on the other buttons, drawn
  at `IconSize.md` in the label's colour. It took any widget.
- `Toggle`, `SwatchButton`, `StacksCheckbox` and `PanelRow` are drawn disabled
  (half strength, `Alpha.muted`) when their Intent has no enabled Action;
  on/off, checked or not, and a swatch's colour stay readable. `MenuItem` is
  drawn disabled in the same case (its label and icon in `textDisabled`), where
  it kept its look before. A `StacksCheckbox`, `PanelRow` or `SwatchButton`
  without an `intent` is display only and keeps its normal look.
- The same rule for the rest of the controls that took an Intent and kept their
  look when nothing answered it: `IconBtn` and `TextBtn` draw their icon and
  label in `textDisabled`, also over an explicit `color`; `MarkedRow` (with an
  `intent`), `ReferenceChip` (with an `intent`), `SheetItem`, `FooterAction`,
  `SearchResultRow`, `SearchTypeChips`' chips, `DeviceRow` (with an `intent`),
  `EdgeTab` and `EdgeStripButton` at half strength (`Alpha.muted`). A
  `MarkedRow`, `ReferenceChip` or `DeviceRow` without an `intent` is display
  only and keeps its look.
- `TextBtn` is as wide and as tall as its content under loose constraints; it
  filled the width and the height it was offered. Its minimum height is
  unchanged.
- `ZoomControl` is as tall as its content; it filled the height it was offered.
- `showPopover`, `PopoverRoute`, `showColorPicker` and `SelectButton` place the
  popover correctly when the Navigator is not at the window's origin or sits
  under a scale or rotation: the global anchor rectangle is converted to the
  coordinates of the Navigator's overlay, and the edges the popover keeps clear
  of, and flips at, are the overlay's, not the window's. `globalRectOf` returns
  the box as painted (its size scaled with a scaled ancestor).
- `SearchPanel.autofocus` (default true, today's behaviour): false leaves the
  focus where it is when the panel opens.
- Fixes carried from 0.17.0 (already on main): a `FieldFrame` is one Tab stop,
  its text (so also `SearchField` and `ObscuredField`); `IconBtn`, `TextBtn`,
  `MenuItem` and `DialogButton` report the button role and their enabled state
  to assistive tech; a `PlainField` or `ObscuredField` that gets the focus back
  reports it.

## 0.17.0

Additive, with one behaviour change in a rare case (the last item). See
[docs/migration-0.17.md](../../docs/migration-0.17.md).

- `MenuItem.enabled` (default true): false draws the row disabled, does not run
  its intent, and reports disabled to semantics and `ControlMark`, whatever the
  intent would resolve to. For a pick menu with invalid choices:
  `MenuItem(label: l, intent: PickIntent(x), enabled: valid)`.
- `MenuItem.closesMenu` (default false): a tap or keyboard activation closes
  the popover the row is in, then runs its intent, so a command that opens a
  dialog or file chooser runs with the menu already closed. The Action can sit
  only at the widget that opened the menu; the row is disabled when nothing
  enabled answers. Outside a popover it pops nothing.
- A disabled Action placed inside a route now wins: in `showPopover`,
  `showModalPanel` and `showSheet` content, an Action for the Intent inside
  the route is the answer, enabled or not. A disabled one disables the
  control; before, a `PickIntent` row still picked and other Intents fell
  through to the opener. Actions above the navigator are not inside the route
  and never block the pick or the opener's Actions.

## 0.16.1

Nothing breaking; additive. A strip without `pinLast` is unchanged.

- `EdgeStrip.pinLast`: the last group (the leave action) stays at the end of
  the strip and never scrolls; only the groups before it do, with the arrows
  between them and the pinned group. Keyboard and screen-reader order stay as
  drawn. If the pinned group leaves too little room to scroll, everything
  scrolls as before.
- `bb_agent` 0.3.1: pinning `bb_agent` and `bb_ui_testing` by the same tag
  failed pub's version solve in 0.16.0, because `bb_agent` depended on
  `bb_ui_testing` by path and pub then saw two different git sources. `bb_agent`
  no longer depends on it; the journey file parser is a generated copy
  (`scripts/sync-shared-sources.sh`). Pin `bb_ui`, `bb_ui_testing`, `bb_agent`
  and `bb_lints` by one tag. `bb_ui` still depends on `bb_tokens` by path, so
  pin only `bb_ui` and import the tokens through `package:bb_ui/tokens.dart`
  (or pin both by commit).

## 0.16.0

Nothing breaking; additive. No migration is needed. Apps that keep their own
pan and zoom code can move to the viewport and canvas at their own pace
(see [docs/canvas.md](../../docs/canvas.md)).

- `BbViewport`: a widget-free pan and zoom controller. Zoom, offset, limits,
  a bounds policy (`BbViewportBounds.free`, `cover`, `reachable`), `fit`,
  `reset`, zoom about a focal point, `panBy`, `centerOn`, `reveal`, and
  mapping of points, lengths and rects between screen and content.
- `BbCanvas`: a canvas widget on a viewport. Wheel and Ctrl+wheel zoom or pan
  (set per app with `BbCanvasInput`), trackpad pan and pinch, two-finger
  touch pan and zoom, middle-button and Space pan, pointer capture during a
  drag. Escape, a lost pointer or a lost window focus cancels a drag, and a
  second finger cancels a tool drag. An app-side `BbCanvasTool` receives
  content coordinates, device kind, buttons, modifiers and pressure. `parts`
  in content coordinates follow the viewport. `BbViewportTransform` paints a
  child through the viewport and `BbViewportActions` answers the zoom
  Intents.
- `ZoomControl`: optional `fitIcon`, `fitLabel`, `zoomInLabel`,
  `zoomOutLabel`, `readoutLabel`, shortcuts for each button, `readoutButton`
  (false draws a plain percentage). Part keys derive from the control's own
  key (`zc` gives `zc-in`, `zc-out`, `zc-fit`). Defaults are unchanged.
- `bb_agent` 0.3.0: `bb journey <file>...` runs the journey files of
  `bb_ui_testing` against a running debug or profile app, with the same step
  format, exit code, report and screenshots (`--report`, `--screenshots`,
  `--budgets`). New bridge command `back` and a `tooltip` field on tree
  nodes. See [docs/testing.md](../../docs/testing.md), "Journeys against a
  running app", for a `windows-latest` workflow recipe.

## 0.15.3

Nothing breaking; additive.

- `EdgeStrip` no longer overflows a narrow window. A strip that fits keeps its
  size; one that does not fills the space and scrolls sideways, with arrow
  buttons at both ends, the mouse wheel and touch drag, and keyboard focus
  scrolls the focused control into view.
- `ProgressBar`: a thin bar, determinate (`value` 0 to 1) or indeterminate
  (`value` null, a sliding segment that rests with reduced motion), reporting
  its percentage and `semanticLabel` through semantics.

## 0.15.2

Nothing breaking; additive.

- `MobileNavigationGesture`: arena-safe horizontal drag recognizer that yields
  to inner horizontal scrollers, drag handlers, mostly-vertical drags,
  covered routes, and active text selection / selection handles.
- `pageRoute` and `pushScreen`: slide routes on touch density now support
  interactive swipe-back by default (`swipeBack: true`), with optional
  `fromLeft` and `bidirectional` directions while keeping settled routes
  `opaque: true`.

## 0.15.1

Nothing breaking; additive.

- `BbPart.tapPoint` (optional `Offset`, same coordinates as `rect`): where
  `bb tap` presses the part, for concave shapes whose centre lies outside.
- `bb_agent` 0.2.0: hot reload and restart (`bb attach`, `bb reload`,
  `bb restart`, `bb detach`; debug builds), the VM service URI in the info
  file, `bb submit` (the focused field's text input action; `bb key enter`
  stays a raw key event), and taps now hover and let one frame pass before
  the pointer goes down, so rows that rebuild on hover no longer swallow them.

## 0.15.0

Nothing breaking, and no behaviour changes for an app that uses none of the
new API. Controls now carry a stable id in the semantics tree for tools.

- Every control that takes an `intent` sets the Semantics `identifier` of its
  node: its `ValueKey<String>` when it has one, else the Intent's type name.
  It adds no node and changes no layout or painting. `ControlMark` is no
  longer a `const` constructor.
- `BbParts` and `BbPart` (optional): a custom-painted widget lists named parts
  (identifier, label, rect, value) and they appear in the semantics tree.
- New package `bb_agent` 0.1.0 (debug bridge and CLI for operating a running
  app); see `docs/testing.md`, "Operating a running app".

## 0.14.0

Nothing breaking. An app that uses none of the new APIs behaves as before,
with one exception: a control in the content of a popover, modal panel or
sheet that was disabled only because the Actions it needs sit below the
Navigator (above the context that opened the route) is now enabled.

- `IntentAction<T>` is an `Action` that runs a closure with the typed Intent
  and the invoking context, with an optional `enabled(intent)` guard: a local
  command with no Action class. A control draws disabled while the guard is
  false.
- `ValueIntent` is a base class for Intents with value equality: list the
  fields in `props` and `==` and `hashCode` follow.
- `PickIntent<T>(value)`: in a popover opened with `showPopover`, a control
  that sends it pops the popover with `value`, so
  `MenuItem(intent: PickIntent(x))` needs no Action.
- Content of `showPopover`, `showModalPanel` and `showSheet` routes finds the
  Actions visible at the context that opened the route: `intentHandler` and
  `valueHandler` look an Intent that nothing in the route answers up at the
  opener (`RouteOpener`, which the routes place; `PopoverRoute`,
  `ModalPanelRoute` and `SheetRoute` take an optional `opener`). An opener that
  is no longer mounted answers nothing.
- `bb_ui_testing`: the control inventory has an `identity-intent` rule for
  unequal Intents of one type that hash by identity.
- `bb_lints` 0.10.1: `dart run bb_lints:migrate --dry-run` prints
  `would change <file>` instead of `migrated <file>`.

## 0.13.0

- `StatusPill` takes an optional leading `icon`, and its quiet kinds (online,
  offline, active, neutral) fill with a veil of the ink colour so the pill
  stays visible on dark bars.
- `Toggle` takes a `semanticLabel`.
- `SecondaryButton` is as wide as its content under loose constraints, as
  `PrimaryButton` already was, and takes `expand` to fill. A `SecondaryButton`
  placed where it used to stretch to the full loose width (a plain `Column`
  with start or centre alignment, a `Wrap`, an `Align`) is now narrower; pass
  `expand: true` or use a stretching parent to keep the old width.
- `showConfirm` and `ConfirmBox` take `sideBySide`: cancel and confirm share a
  row when the box is wide enough for both, and stack otherwise.
- `PlainField` takes an optional `leading` icon, for a search field.
- `Ico` gains `scanLine`, `scanEye`, `scan`, `camera`, `power`, `split`,
  `crosshair`, `minimize2`, `wifiOff`, `unplug`, `tv`, `clipboardPaste`,
  `ban`, `penTool`, `hexagon`, `focus`, `pin` and `pinOff` (Lucide glyphs from
  the bundled font). Code that switches over `Ico` exhaustively needs the new
  cases.
