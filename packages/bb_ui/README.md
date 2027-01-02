# bb_ui

Flutter primitives without Material, using `bb_tokens`, plus the agent kit's
chat model and widgets. It builds every
primitive from token scales only, adapts by density and by its own
width, and grows with the system text size. Moving from 0.7 is in the
[0.8 migration guide](../../docs/migration-0.8.md); moving to the intents of
0.12 is in the [0.12 guide](../../docs/migration-0.12.md), and the 0.13 and
0.14 changes are in the [0.13](../../docs/migration-0.13.md) and
[0.14](../../docs/migration-0.14.md) guides.

Import `package:bb_ui/bb_ui.dart` for the primitives and re-exported tokens.
`package:bb_ui/tokens.dart` remains a compatibility entry point. A host provides
an `AppTheme` under its `WidgetsApp` with a `Density` (how the user points),
and optionally a `SizeClassScope` (how much room there is; without one the
window width decides):

```dart
LayoutBuilder(
  builder: (context, constraints) => SizeClassScope(
    sizeClass: SizeClass.forWidth(constraints.maxWidth),
    child: AppTheme(
      colors: AppColors.light,
      density: Density.forPlatform(defaultTargetPlatform),
      child: Button.primary(label: 'Save', intent: const SaveIntent()),
    ),
  ),
)
```

The host registers the fonts named by the tokens. The
[gallery pubspec](../../apps/gallery/pubspec.yaml) shows the bundled font setup
and includes the corresponding licences. Use `AppColors.darkTheme` for dark
presentation. Context accessors are `context.colors`, `context.type`,
`context.metrics` (sizes that follow density), `context.density`,
`context.touch`, `context.sizeClass` and `context.adaptive(compact: ...,
medium: ..., expanded: ...)`.

## Layout

`lib/` has one folder per component group (`buttons/`, `choices/`, `canvas/`,
`code/`, `devices/`, `dialogs/`, `editor/`, `fields/`, `foundation/`, `graph/`,
`icons/`, `layout/`, `lists/`, `menus/`, `motion/`, `navigation/`, `panels/`,
`search/` and `status/`). `foundation/` holds the shared base every group builds on:
`Hover`, `Pressable`, `TouchArea`, `selection` and the local intents.

The files at the root of `lib/` are the public libraries: `bb_ui.dart`,
`tokens.dart`, `chat.dart`, `chat_model.dart`, `chat_fake.dart`,
`chat_testing.dart`, `search.dart`, `palette.dart`,
`code.dart`, `code_editor.dart`, `code_languages.dart`,
`surface.dart`, `surface_model.dart`, `actions.dart`, `canvas.dart`,
`viewport.dart`, `devices.dart`, `pairing.dart`, `session.dart`, `motion.dart`,
`feedback_sheet.dart` and `graph.dart`. Apps import only those public libraries, never a file inside a
group folder; files inside `lib/<group>/` may move between releases.

## Shape and press

Every surface is a block: `BlockDecoration` takes the arguments of a
`BoxDecoration` and cuts the corners its radius describes, each with one
straight cut. The four corners of a box differ: take `context.shape.panel`,
`.field` or `.ctl`, or `Radii.uneven(size)` for another size.
`depth` shows the block's side below its face, and `BlockCard` is the outlined
card menus, dialogs and sheets are made of; `ears` marks one that waits for an
answer.

`Pressable` and `Hover` take the same `depth`. The face then sinks while it is
pressed and springs back, for a pointer and for a key; `held` keeps it down
while the control is busy or disabled. The sizes and springs are in `Blocks`.

## Colour

`Tone` is a colour option: `neutral`, the kit as it is, and six pastels in light
and dark. `BlockCard`, `TitledCard`, `Tile`, `PartTile`, `StatusPill` and a
`Destination` take a `tone`; a neutral `Button` takes a `fillTone`.

```dart
TitledCard(title: 'Movement', tone: Tone.sky, children: rows)
```

Text on a tone is at least 4.5:1, also hovered and pressed. A card hands its
colours down, so quiet text and hairlines on it fit; `ToneScope` does the same
for a surface of your own, with `context.colors.tone(tone)` for the fill. A menu
or dialog opened from a toned card is neutral again. A tone tells things apart
and says nothing by itself: a state also has a word, a mark or a pressed-in
block, and the status colours are not tones.

## The frame of an app

- `AppFrame` shows the main places of an app from one list of `Destination`s: a
  bar below the page while the frame is compact, a rail beside it when it is
  wider. The page keeps its state when that changes. The places are one tab stop
  and the arrow keys open them. `leading` and `trailing` stand in the rail.
- `TileGrid` puts as many columns as fit, and two on a phone. The child at
  `wide` takes two; where that would leave a hole, the next tile moves up. Its
  tiles are all of one height.
- `CardRows` is for cards as high as what is in them: rows of one, two or three
  by its own width, with a row to itself for each card in `wide`. The order never
  changes, and a card keeps what is typed in it when the width does.
- `PackedColumns` is for cards as high as what is in them, packed into two
  columns by weight where two fit, and one otherwise. The shorter column's last
  card stretches to end level, and a card keeps what is typed in it when the
  width does.
- `Tile` has a picture, a title, a status and a `menu` (the button in its corner,
  a long press and a right click). `PartTile` is the small one, and `AddTile` the
  dashed place for a new one.
- `TitledCard` holds rows with a line between them, `SliderRow` is a slider with
  its label and value.
- `showPanel` shows a form or a few settings: a sheet on a phone, and at the
  `PanelPlace` in a wider window. It moves when the window is resized and keeps
  what is typed. `askName` asks for a name in one, and completes with it.

## Notes

`package:bb_ui/notes.dart` shows a note to be read. `Note.fromJson` reads the
note as plain data and leaves out what is wrong in it. `NoteBlocks` draws its
blocks and `NotePage` the note as a page: a sheet on the desk that fills a
narrow window.

```dart
NotePage(Note.fromJson(json), from: const NoteFrom('Acme Notes'))
```

Links go to `onLinkTap`, or are sent as `OpenLinkIntent`; on a web page they are
links. Images are read from their address, or from `imageOf`. Toggles start
closed and check boxes only show.

## Code

`package:bb_ui/code.dart` colours and shows code. The languages are apart from
it, in `package:bb_ui/code_languages.dart`: an app names the ones it wants and
carries only those. [All about it](../../docs/code.md).

```dart
import 'package:bb_ui/code.dart';
import 'package:bb_ui/code_languages.dart';

CodeLanguages(
  languages: [Languages.dart, Languages.json],
  child: CodeView(source, title: 'lib/main.dart'),
)
```

`package:bb_ui/code_editor.dart` has `CodeEditor`, the same to write in. It is a
library of its own, so an app that only shows code does not carry it.

## Moving artwork

`package:bb_ui/motion.dart` plays an artwork made of parts that move, read from
a JSON file. `bb_ui.dart` does not export it, so only an app that imports it
carries it.

```dart
import 'package:bb_ui/motion.dart';

final lantern = MotionArt.fromJson(jsonDecode(text) as Map<String, Object?>);
final controller = MotionArtController();

MotionArtView(
  art: lantern, // read once and kept
  state: isOn ? 'lit' : 'off', // moves there when it changes
  loop: 'sway', // repeats on top of the state
  controller: controller,
  height: 120,
  semanticLabel: 'A lantern',
)

controller.play('flare'); // once, on top of both
```

Parts that hang, such as a ribbon, can be on a chain of springs. A loop swings
it, and so does a poke:

```dart
MotionArtView(
  art: lantern,
  controller: controller,
  onTouch: (touch) {
    final MotionArtTouch(:chain, :position) = touch;
    if (chain != null) controller.poke(chain, position.dx, position.dy);
  },
)
```

`onTouch` names the topmost part under the pointer, its chain and the place in
view box units. It takes no part in gestures, so a tap still reaches a button
around the view. A chain that has rung out asks for no more frames.

`controller.shift(['eye-left', 'eye-right'], 2, 0)` moves parts by view box
units on top of everything else, softly and until the next shift: eyes that
follow a pointer, for one. `controller.passing` says whether the artwork still
passes other states on its way, `controller.playing` whether an action plays or
waits.

A part is drawn in `ink`, in `accent` or in a colour of its own, and may have a
line and a fill. Left out, `ink` is the text colour and `accent` the apricot of
the icons' details. The size follows the view box when only `width` or `height`
is given.

A file may draw parts from outlines instead of fixed paths. A state then gives
an outline another shape, paints its parts in another order or colour, and moves
them behind an edge such as the top of a panel. A transition can pass other
states on the way and let parts wait or take a way round. All of that is in the
file: the app only names the state. An action the file makes wait plays when the
artwork has arrived, and is dropped when another state is asked for first.
Outlines that clip a part together should run the same way round, or they leave
a hole where they overlap.

States move on springs and can be turned around at any moment. One loop fades
into the next, and into none, in a quarter of a second. A loop rests while it
is scrolled away or its page is covered, and goes on by itself. When the system
asks for less motion, states switch at once and nothing else plays. A wrong name throws in debug builds and is ignored in release. A faulty file
throws a `FormatException` that starts with the field:
`parts[2].strokeWidth: must be above 0`.

The kit's icons move with the same player. The format's fields are described by
the types in `packages/bb_web/src/motion/motion-art.ts`; the web kit plays the
same files with `createMotionArt`. The `sizes` of a file, its outlines for small
drawings, are left out here.

## Graph editor

`package:bb_ui/graph.dart` edits boxes with arrows between them: states and
what leads from one to the next. `bb_ui.dart` does not export it.

```dart
import 'package:bb_ui/graph.dart';

final controller = GraphController(
  Graph(
    start: 'off',
    nodes: [GraphNode(id: 'off', name: 'Off'), GraphNode(id: 'on', name: 'On')],
    links: [GraphLink(id: 'up', from: 'off', to: 'on', data: 'Tap')],
  ),
);

GraphEditor(
  controller: controller,
  look: GraphLook(linkLabel: (graph, link) => '${link.data}'),
  rules: LampRules(), // optional: with it there is "Try"
);
```

What a box or an arrow means stays the app's. Everything else, the keys and the
way it works by touch: [docs/graph.md](../../docs/graph.md).

## Feedback

`package:bb_ui/feedback_sheet.dart` is the sheet a person writes feedback in: a
bottom sheet on a phone, a dialog elsewhere. `bb_ui.dart` does not export it.

```dart
import 'package:bb_ui/feedback_sheet.dart';

final sent = await showFeedbackSheet(
  context,
  screenshot: png, // taken before the sheet covers the page
  details: redactText(diagnostics), // from bb_app
  mark: redactionMark,
  onSend: (message) => report(
    text: redactText(message.text),
    screenshot: message.screenshot,
    details: message.details,
  ),
);
```

The sheet shows `details` as it is and hands the same text to `onSend`, so
filter it first. `message.text` is what the person typed, unfiltered. When
`onSend` throws, the sheet stays open with everything in it and shows
`failure`; log the reason yourself. `kinds` adds a choice such as Bug or Idea,
and `attachment` a box to tick for more text. Collecting the details, sending
and the message after it are the app's.

## Chat

The agent kit lives in the same package:

- An app needs no protocol to show a chat: a `LocalChat` takes plain calls
  (`appendText`, `startTool`, `spawn`, `requestApproval`, `finishRun`) and a
  handler for each thing the person may do, and
  `AgentChatPane(backend: chat, chatId: chat.id)` draws it.
- `package:bb_ui/chat_model.dart` (pure Dart): chat view models, the
  `AgentBackend` port, the event reducer (`reduce`) and `ChatFeed`. Nothing in
  `lib/chat_model/` imports Flutter.
- `package:bb_ui/chat.dart`: the Flutter chat widgets and compositions
  (`AgentWorkbench`, `AgentChatPane`, composer, transcript, chrome, context,
  history, outline, workspace, status and `BbTheme`), and it exports
  `chat_model.dart`. `package:bb_ui/bb_ui.dart` does not, and an app that
  never imports it ships none of it.

`package:bb_ui/chat_fake.dart` is the scripted fake backend for galleries and
tests, and `package:bb_ui/chat_testing.dart` loads the bundled fonts for
golden tests.

## Intents and built-in behaviours

The short way is a function:

```dart
Button.primary(label: 'Save', intent: Run(save))
Toggle(value: on, intent: (value) => Run(() => setOn(value)))
```

A button, row, toggle, checkbox, select or segmented control shows busy and
ignores taps while the future of its `Run` is at work, and
`Run(null)` is disabled. When the future fails, the control says so for a
moment. Where a control shows another item after a rebuild, or
two controls do one thing, name the action: `Run(() => download(file), id:
file.path)`.

A control that opens a panel, a dialog or a menu uses `Run.open`, since the
future of a dialog is done only when it closes:

```dart
Button.secondary(label: 'Rename', intent: Run.open(() => showRename(context)))
```

It never shows busy. When opening fails, the control says so and the app gets the
error, as with `Run`. Work that has to be done before the panel can open, such as
loading what it shows, belongs in the panel.

A `Run` has no type of its own tools can use, so give a control you want to test or address a
`ValueKey<String>`. Name the action with an Intent of your own when a
shortcut or the command palette runs it too, or when something above the
control decides whether it can run.

A command control (`Button`,
`MenuItem`, `ToolButton`, rows, chips) takes an `intent`; a
value control (`Toggle`, `Segmented`, `SelectButton`, `SwatchGrid`,
`DisplayPicker`, `BbSlider`, `StacksCheckbox`) takes `intent: (value) =>
Intent`. The control looks the Intent up through `Actions`: with an enabled
Action it runs it on a tap, and with none it draws itself disabled. Text
inputs, `ColorPickerPanel` and view-state callbacks (`onExpandedChanged`,
`onToggleExpanded`) keep their callbacks.

```dart
class SaveIntent extends Intent { const SaveIntent(); }

Actions(
  actions: {SaveIntent: CallbackAction<SaveIntent>(onInvoke: (_) => save())},
  child: Button.primary(label: 'Save', intent: const SaveIntent()),
)
```

`intentHandler` and `valueHandler` (in `actions.dart`) are the lookup the
controls use, for an app's own controls. Inside a popover, modal panel or sheet
they also find the Actions visible at the context that opened the route.

- `IntentAction<T>((intent, context) => ..., enabled: (intent) => ...)` is an
  Action made from a closure, for a local command; the controls below draw
  disabled while `enabled` is false.
- `ValueIntent` is a base class for Intents with value equality: list the
  fields in `props`.
- `PickIntent<T>(value)` in a `MenuItem` inside `showPopover` closes the
  popover with `value`; no Action is needed.
- Menu rows: `MenuItem(label: l, intent: PickIntent(x), enabled: valid)` is a
  pick row that is disabled while `valid` is false. A command menu closes
  itself before the command runs, with the Action only where the menu was
  opened: `MenuItem(label: 'Change folder…', intent: const ChooseFolderIntent(),
  closesMenu: true)`. An Action placed inside the route for an Intent is the
  answer, enabled or not.
- `RouteOpener(opener: context, child: ...)` is what bb_ui's routes place; put
  it in a route of your own for the same lookup.
 A `PaletteCommand` carries an
`intent`, and `command.invoke(context)` runs it.

Each control that takes an `intent` also places a `ControlMark` (in `actions.dart`)
around what it builds, a pass-through widget that adds nothing to layout,
painting or semantics. `bb_ui_testing` reads it to list a view's controls and
check them for repeated actions. `DisplayPicker` is the exception: its map and
list show one choice twice, so it places none.

Behaviour a component can carry itself is on once the app places one wrapper:

- `ZoomActions(zoom: notifier, fit: ...)` answers `ZoomInIntent`,
  `ZoomOutIntent`, `ZoomResetIntent` and `ZoomFitIntent` against a
  `ValueNotifier<double>`; `ZoomControl` uses them by default.
- `CommandPaletteActions(commands: ...)` answers `OpenCommandPaletteIntent`:
  it shows the palette and invokes the picked command's intent where the
  open was asked for. Bind a key with `Shortcuts`.
- `DismissScope` hides its child on Flutter's `DismissIntent`, for a
  `NoticeBanner(intent: const DismissIntent())`. bb_ui's modal, sheet,
  popover and palette routes and `ScreenScaffold`'s back button answer
  `DismissIntent` by closing the route.

## Pressable

`Pressable` is the base for controls the person taps or presses. It resolves
its `intent` through `Actions`, owns disabled and busy state, the `Hover`
surface (hover, press, focus and selected fill), the `ControlMark` tools read,
the optional `AppTooltip`, one button `Semantics` node and, on touch, a
`TouchArea` at the theme's target size (`reachTarget` lets that area lie over
what is around the control instead of taking room). Its `builder` receives a
`PressableState` and only decides the look.

```dart
Pressable(
  intent: const SaveIntent(),
  control: SaveButton,
  label: 'Save',
  tooltip: 'Save',
  builder: (context, state) => DecoratedBox(
    decoration: BoxDecoration(color: state.enabled ? context.colors.accent : context.colors.bgTertiary),
    child: Padding(padding: const EdgeInsets.all(Space.sm), child: Text('Save')),
  ),
)
```

## Button

`Button` is the one button widget, built on `Pressable`. Three properties
describe its look: `tone` (`ButtonTone.neutral`, `accent` or `danger`) picks
the ink, border and fill colour; `fill` turns the filled surface on; and
`outline` turns the border on. Leave `size` out: a filled or outlined button is
then `ControlSize.lg` (36), and `xxl` (48) on a touch device. A quiet or
icon-only one is `sm` (28). By touch it takes presses in an area of 44 around
that, which takes no room in the layout: it lies over what is beside the button,
and another control there keeps its own box. `Button.icon` is the icon-only form (glyph
`IconSize.lg`). `busy`
shows a `Spinner` in the leading slot (or in place of the glyph) and disables
the control while keeping its enabled colours.

| Preset | `tone` | `fill` | `outline` |
| --- | --- | --- | --- |
| `Button.primary` | `accent` | true | false |
| `Button.secondary` | `neutral` | false | true |
| `Button.quiet` | `neutral` | false | false |
| `Button.danger` | `danger` | false | true |
| `Button.destructive` | `danger` | true | false |

```dart
Button.primary(
  label: 'Save',
  intent: const SaveIntent(),
  keyHint: 'Ctrl+S',
  busy: saving,
)
```

A direct `Button` takes the same three properties. `color` overrides the ink
on quiet and icon-only buttons only.

`open` adds a chevron, for a button that opens a menu of the app's own or folds
something. It works on every preset: false points down, true turns it up, and a
screen reader hears which one it is. `Button.icon` takes `tone`, `fill` and
`outline` too, and is then as tall as a `Field` beside it:

```dart
Button.quiet(label: 'Sort', size: ControlSize.xs, open: sorting, intent: Run.open(pickSort))
Button.icon(Ico.slidersHorizontal, outline: true, open: shown, semanticLabel: 'Filters', intent: Run(toggle))
```

`context.blockSize` is the height a filled button and a `Field` take by default.
Give it to a `SelectButton` that stands beside one.

## Field

`Field` is the framed text field, as tall as a filled `Button`. It keeps its own
text and focus unless given a `controller` or a `focusNode`.

```dart
Field(label: 'Name', initialValue: name, onBlur: rename)
Field(label: 'Password', controller: password, obscured: true)
Field(placeholder: 'Host', leading: Ico.link, error: hostError)
```

The `label` stands above it and the `hint` below; an `error` takes the hint's
place, turns the frame red and is announced. `obscured` hides the text and adds
a button that shows it. `busy` shows a spinner and keeps the focus. With
`maxLines` it grows with its text. `PlainField` is the bare input.

- `keepHint` leaves the hint in place and puts the error below it, for a hint the
  person needs to correct the text. `invalid` turns the frame red without a text.
- `clearOnEscape` empties the field on Esc; in an empty field the key goes on, so
  a second Esc closes the panel around it. `SearchField` does this by default.
- `Labelled` puts the same label, hint and error around a control that is not a
  field:

```dart
Labelled(label: 'Theme', hint: 'Follows the system until you pick one', child: themePicker)
```

## Height by touch

On a touch device `StacksCheckbox`, `SelectButton`, `Toggle` and a filled or
outlined `Button` take up the theme's target height in the layout (44 px, or
their own when they are taller), while they draw at their own size. A row around
them needs no padding for that: remove what an app added, or the row gets too
tall.

## ListRow

`ListRow` is one list or menu row, built on `Pressable`. A normal row is the
menu look; `tall: true` is the 48 px sheet look with gutter padding and a check
mark when `selected`. `label` and `intent` are required; the slots are `icon`
(an `Ico`) or `leading` (any widget), a `detail` second line, `trailing` and
`shortcut` (a trailing `Keycap`, before `trailing`). `danger` colours it for a
destructive step; `quiet` draws the label and icon in the quiet text colour;
`semanticLabel` is read instead of the label and trailing content; `busy` shows
a `Spinner` in the leading slot, disables the row and keeps the enabled
colours. `MenuItem` and `SheetItem` forward to `ListRow`; kept until apps have
moved.

```dart
ListRow(
  label: 'Rename',
  intent: const RenameIntent(),
  icon: Ico.pencil,
  detail: 'Edits the title and the notes',
  shortcut: 'Ctrl+C',
  selected: true,
)
```

## File browser

`package:bb_ui/files.dart` browses a folder the app supplies: `FileBrowser`
takes `crumbs` (`Crumb(label:, intent:)`), `items` (`FileItem(name:, folder:,
size:, hidden:)`), `open` (an `Intent Function(FileItem)`) and optionally `up`,
`selected` (a name), `loading`, `message`, `partial` and `autofocus`. Nothing
reads a disk or speaks to a server.

`CrumbBar` is one row: the last crumb is the current place as plain text and
ellipsises; the earlier ones are quiet buttons with chevrons, and when they do
not fit the first ones fold into a `…` button that opens a menu of them.
`FileBrowser` puts it above one filter field that narrows the rows by name,
ignoring case, and clears when the folder changes. Folders show a folder icon
without a size; files show one and their size as `812 B`, `4.2 KB` or `1.3 MB`.
A hidden item uses the quiet text colour. Up and Down move the active row,
Enter opens it with `open`, Backspace in an empty filter and Alt+Up run `up`.
Only one row is marked: `selected` while the focused filter has not been typed
in or moved with the keys since the folder opened, and the active row after
that while the field has the focus. The first Up or Down starts from
`selected` when there is one, and Enter without typing or moving opens
`selected`, or the first row when nothing is selected. Changing folders clears
the filter, returns the active row and scrolls to the top; refreshing only the
items keeps all three. `loading` keeps the old rows and shows a spinner in the
field, or in the middle before any rows exist; `message` takes the list's
place; `partial` adds a quiet line at the end. Rows take the touch height from
`ListRow`. A row tells a screen reader its name and `folder` or size, and the
crumbs are a `Breadcrumbs` group.

```dart
FileBrowser(
  crumbs: const [
    Crumb(label: 'Home', intent: OpenHome()),
    Crumb(label: 'Drafts', intent: OpenDrafts()),
  ],
  items: items,
  open: (item) => OpenItem(item.name),
  up: const GoUp(),
  selected: item?.name,
)
```

## Layout and adapting

- `Gap(Space.sm)` is space along its parent's axis; for equal gaps prefer a
  `Row`/`Column`'s `spacing:`.
- `AdaptiveLayout(builder: (context, sizeClass) => ...)` builds by its own
  width and sets that size class for everything below it.
- `InlineOrStacked(main: text, trailing: action)` puts the action beside the
  text while the text still fits at the current width and text size, and
  under it otherwise (a `DeviceRow` uses it).
- Components take sizes as steps: `Button.icon(size: ControlSize.sm, glyph:
  IconSize.lg)`, `Icon20(size: IconSize.md)`, `Button.primary(size:
  ControlSize.xl)`. Text-bearing controls have a minimum height, not a fixed
  one, so large text grows them instead of clipping.
- Presentation follows the size class: a compact screen gets sheets instead
  of popovers, a full-screen command palette and full-width rows.
  `showPickerSheet(title:)` is a sheet with that title and a close button there,
  and a `DialogFrame` on a wider window (`SheetSurface.title`).

The public library exports buttons, fields, hover/focus surfaces, icons, ruled
lines, marked lists, menus, modals, pickers, reference chips, routing, search,
selection, settings controls, the command palette, sheets, foldable
stacks, tooltips, device lists, pairing and code entry, notices and toasts,
session chrome, and editor controls. See the
[gallery](../../apps/gallery/README.md) for a small executable specimen set;
it is not a complete state or accessibility audit of every export.

Widgets read theme roles and token scales; raw values belong only in the
token source, which the [bb_lints](../bb_lints/README.md) rules enforce.
Run `flutter test` in this package for the inherited tooltip interaction tests.
AGPL-3.0-or-later; see the repository [LICENSE](../../LICENSE).

## Search

`package:bb_ui/search.dart` (also exported by `bb_ui.dart`) draws search results
over neutral view models; the host maps its own hits onto them and keeps its
data, ranking and navigation.

- `SearchResult` is one row: `id`, a title with highlight ranges and a tone
  (normal, muted, or a stand-in in tertiary italics), an optional secondary
  line and snippet (also with ranges), an icon or a `leading` widget, and a
  `typeLabel`. `termHighlights(text, terms)` finds the ranges of literal terms,
  ignoring case. Optional keys (`rowKey`, `secondaryKey`, `snippetKey`) let a
  host find its rows.
- `SearchResultRow`, `HighlightedText`, `SearchGroupHeader` and
  `SearchResultsList` draw rows, marked text, group headers and the grouped
  list over `SearchResultSection`s. They report a tap with the `SearchResult`.
- `ListSearch` searches any list, menu or picker of an app's own: the query, the
  rows (`find` answers at once or with a future) and the active one. Give its
  `onKey` the keys of the field, draw the row at `active`, and scroll with a
  `ListReveal`. `ListCursor` is the same without a query.
- `SearchTypeChips` draws `SearchTypeChip`s; what a chip means is the host's.
- `SearchPanel` holds the field, a `filters` slot, the grouped results and the
  explanation lines. Up and Down move the selection through the flattened
  results (wrapping), Enter picks it, and the field takes focus on open.
  `selectionResetKey` returns the selection to the first row when it changes.

Nothing here is specific to one product: group labels, notes and chip meanings
are strings and callbacks the host passes in.

## Command palette

`package:bb_ui/palette.dart` (also exported by `bb_ui.dart`) draws a command
palette over a host-supplied list. The host keeps what a command does, its
`BuildContext`, its shortcut bindings and its enabled checks; it maps each
command onto a neutral model and runs the one the user picks.

- `PaletteCommand` is one row: `id`, `title`, an optional `subtitle` (muted,
  also searched), an optional `group` (the label above its run of rows;
  ungrouped commands come first), a `shortcutLabel` (the host's own text for
  its keys), `enabled` with a `disabledReason`, an `icon` from `Ico`, and a
  `rowKey`.
- `showCommandPalette(context, commands: ...)` opens the palette on the
  navigator: a `Widths.palette` panel `Layout.paletteTop` from the top, or the
  full screen with a Cancel button on a compact screen. The future completes with the command
  the user ran, or null when they closed it, once the palette is gone and
  focus is back on what had it before. The host then runs the command, so a
  command that opens something or moves focus is not overtaken by the restore.
  The host binds its own open shortcut.
- `CommandPalette` is the panel itself, for hosts that place it. Typing
  filters; Up and Down move the selection and stop at the ends; Enter runs it;
  Escape closes (`onClose`); Tab stays in the field. A disabled command is
  listed with its reason and can be selected, but Enter and a tap do not run it.
- `fuzzyMatch(query, text)` is the matching: case-insensitive, spaces in the
  query ignored, the characters in order. A contiguous match beats a spread-out
  one, a word start beats mid-word and an earlier match beats a later one.
  Matches are marked in the title; a subtitle-only match ranks below any title
  match. Within a group the better match comes first; equal matches keep the
  host's order.
- `Keycap` draws a shortcut label or key name in a small box.

The look follows the workbench design mock (SPEC 7.13), in the BubbleBuffer
skin: group labels are the mono uppercase labels search uses rather than the
mock's sentence-case ones, the panel is `bgElevated` with a `borderStrong`
edge, and the selected row has the `bgHover` fill with a 2px `threadStrong` bar.

## Devices, pairing and session chrome

Neutral components for an app that lists devices, pairs them with a code and
shows a full-screen session. They take plain strings, icons and callbacks; the
host keeps its data and behaviour. They read the same light and dark theme as
everything else, so the dark theme is the whole of a dark-first product.

- `StatusPill` (`StatusKind`: online, offline, active, attention, danger,
  neutral). The word always says the status; the dot or ring only repeats it.
  `icon:` leads with a glyph instead of the dot, and the quiet kinds keep a
  visible fill on dark bars.
- `DeviceRow`: an icon tile, a name with a status, a monospace identifier, meta
  facts and a trailing action. A `selected` row has the accent seam. A `framed`
  row is a bordered block, `accent` marks its tile and border, and
  `semanticLabel` is read instead of the title.
  `DetailPanel` and `KeyValueRow` describe the selected item.
  `SectionHeader` and `SectionLabel` head a section.
- Buttons: `Button` takes an `icon` from `Ico` and is drawn disabled while no
  enabled Action answers its `intent`. `expand: true` fills the width; it is as
  wide as its label otherwise. `CopyableText(inline: true)` and `CopyButton` copy
  an identifier. `Keycap` and `KeyChord` draw shortcuts.
- Code entry: `CodeField` takes upper-case letters and digits in `groups`
  (`[4, 4, 4, 4]`) and inserts the separators as the person types or pastes.
  `CodeFormatter`, `formatCode` and `codeCharacters` are the same rules without
  the widget. `OneTimeCode` shows a code with copy, `ComparisonNumber` the
  number two people compare, and `QrFrame` the light square a QR code needs
  (the host draws the code in `QrFrame.ink`).
- Messages: `NoticeBanner` (`NoticeKind`: info, success, attention, danger,
  with a title, actions and dismiss), `EmptyState`, `ConfirmBox` and
  `showConfirm` (now with `cancelLabel`, `danger`, a `body` above the
  buttons, and `sideBySide`, which puts them in one row when the dialog is wide
  enough) and `ToastCard` with `showToast`,
  which places a card on the root overlay, counts down with a line along its
  edge (none with reduced motion) and removes itself. `showActionToast` is one
  with a button, such as Undo: it stays while it is in use, F6 puts the focus on
  the button and Escape gives it back.
- Canvas: `BbViewport` (zoom, offset, limits, bounds, fit, reveal and the
  screen/content mapping, no widgets) and `BbCanvas` (wheel, trackpad, touch,
  middle-button and Space panning, pointer routing to an app-side
  `BbCanvasTool`, parts in content coordinates), with `BbViewportActions` for
  the zoom Intents. See [docs/canvas.md](../../docs/canvas.md).
- Progress: `ProgressBar` is a thin bar for work with a known (`value`, 0 to
  1) or unknown (`null`, a sliding segment) amount left, such as a transfer; it
  reports its percentage through semantics.
- Session chrome: `EdgeTab` (the resting tab) and `EdgeStrip` with
  `EdgeStripButton`s hang from the top edge (a strip wider than its space
  scrolls sideways, with arrows at both ends; `pinLast` keeps the last group in view);
  `EdgeStrip.docked` is the bar along the bottom edge of a phone, with room
  `above` or `below` for a row of keys, and with `labelled` each button's name
  under its icon; `MetricsPanel` with `Sparkline`
  shows live numbers (`intent` gives it a close button); `DisplayPicker` draws the screens of a machine to scale
  as a map and a list, and the number keys 1 to 9 pick one.

- On-screen keys: `KeyButton` runs its `intent` on a tap. With `repeats` it runs
  it when the finger comes down and again while it is held, and `release` runs
  once at the end. `LatchKey` is a modifier with three states (`KeyLatch.off`,
  `once` for the next key, `locked`): a tap goes to the next one, a long press
  locks. `KeyPad` puts keys in rows, `ArrowPad` four arrows in a cross.
- Beside a text field on a phone: `showPopover(..., above: true, keepFocus:
  true)` opens above its anchor and leaves the focus in the field, so the
  on-screen keyboard stays open. The docked strip and the keys leave it alone
  too.

### Icons

Icons come from `Ico` alone: BubbleBuffer's own set, finely faceted outlines with toe
beans and a cat where the shape allows one. `Icon20(Ico.home, color: ...)`
draws one; most controls take an `Ico` themselves.

- An icon in plain ink (`textPrimary`, `textSecondary`, `iconPrimary`,
  `iconSecondary`) has apricot details. In any other colour it is drawn in one
  colour.
- Below 24 px every icon has a drawing of its own, with thicker lines and fewer
  corners, so it stays clear at 16 px.
- `filled` fills the outline (a filled star). `mono` keeps one colour, for an
  icon on an accent fill, whose ink can be the text colour.
- An `Icon20` whose icon changes from `Ico.copy` to `Ico.check`, or back, moves
  there by itself, also when it is turned around halfway. With reduced motion
  it switches at once.
- Most icons play a short motion when the control around them is pressed, and
  when `playOn` changes (`Icon20(Ico.bell, playOn: unread, color: ...)`): the
  bell rings, the lock snaps shut. Those are the ones with an
  `Ico.action`. With reduced motion they stay still.
- An app's build carries only the icons it names. `Ico.values` in an app brings
  all of them, and so does a surface, whose description can name any icon.
- A painter uses `paintIco`, with `bean: beanColor(context.colors, color)`.
- The drawings and their motion come from the design repository as data
  ([`parity/icons`](../../parity/icons/README.md)); never edit
  `bubble_paths.g.dart` or `motions.g.dart`. An app that needs an icon the set
  lacks asks for a drawing there.

## Editor controls (0.10.0)

Neutral editor chrome primitives built from `bb_tokens` with full semantics,
keyboard navigation, and two-phase continuous gestures (the `intent` during a
gesture, `onChangeEnd` on commit, `onChangeCancel` on Escape):

- `ToolRail`, `ToolButton`, `ToolRailSeparator`: vertical or horizontal tool
  strips with active state, tooltips and optional shortcut hints.
- `NumberField` (`parseNumberInput`, `formatNumberValue`): compact numeric field
  with horizontal label scrubbing (Shift x10, Alt x0.1), arrow stepping,
  `.`/`,` decimal parsing, min/max clamping, and Escape cancel.
- `BbSlider`: horizontal continuous or discrete slider with keyboard stepping,
  slider semantics, an `intent` per value and `onChangeEnd`/`onChangeCancel`.
- `Segmented` and `SegmentOption`: mutually exclusive segment strip with
  text and/or icon options. The segment being applied shows a spinner.
- `SwatchButton`, `SwatchGrid`, `ColorPickerPanel`, `showColorPicker`
  (`parseHexColor`, `formatHexColor`): HSVA + hex colour picker with
  checkerboard alpha, "none" state, and popover helper.
- `TreeRow`, `TreeRowPress`, `TreeRowState`: indented tree item with
  expand/collapse chevron, selection seam, hover-revealed trailing actions,
  Shift/Ctrl-aware `intent(TreeRowPress)`, `onSecondaryTap(Offset)` for context menus
  and inline rename (`onRename`; double-click, F2 or `startRename()`).
- `ZoomControl`: zoom-out, percentage label button, zoom-in, and optional fit
  button with limit disabling.
- `PropertyRow` and `PropertySection`: compact fixed-label inspector rows and
  collapsible sections.
- Additional `Ico` glyphs: `minus`, `maximize`, `eye`, `eyeOff`, `square`,
  `circle`, and `hand`; 0.10.1 adds `slash` (a line tool) and `pentagon`
  (a polygon tool); 0.11.0 adds the editor chrome set: `redo`, `folderOpen`,
  `save`, `filePlus`, `sun`, `moon`, `upload`, `download`, `fileCode`, `rotateCw`,
  `rotateCcw`, `flipHorizontal`, `flipVertical`, `grid`, `group`, `ungroup`,
  `magnet`, `crop`, `zoomIn`, `zoomOut`, `layers`, `panelRight`, `spline`,
  `shapes`, `library`, `smartphone`, `timerReset`, `rectangleHorizontal` and
  `gitCommit`; 0.11.2 adds `link2`, `unlink2`, `scissors` and `squareDashed`;
  0.11.3 adds `play` and `pause`; 0.11.4 adds `arrowLeftRight`, `pipette`, `slidersHorizontal`, `palette`,
  `folderPlus` and `sparkles`.

## Product profiles

`AppTheme.profile(profile:, dark:, density:, child:)` builds a theme from a
`ThemeProfile`: its palette, its corner shapes, its type scale and, for dense
tools, its control sizes (`Metrics.dense`, 28px fields and controls, pawth only).
`ThemeProfile.standard` is the default look. `ThemeProfile.pawth` is the
flat editor look: warm milk chrome, a darker `stage` colour behind artwork,
tight 4px corners and a 13px interface size. Widgets read corners through
`context.shape.ctl`, `context.shape.field` and `context.shape.panel`, so the
same widget follows the profile; `Radii.ctl`, `Radii.field` and `Radii.panel`
remain the standard values. `AppColors.stage` is the area behind a drawing
(profiles without one use `desk`). Run the gallery with
`--dart-define=PROFILE=pawth` to see every specimen in the `pawth` profile.

## D-pad focus

For apps driven by a TV remote. Wrap a screen in `DpadScope` and each control
in `DpadFocus`: arrow keys move focus directionally, Enter, numpad Enter and
Select activate, and Escape or Back sends a `DismissIntent`. With `onBack` the
scope answers that intent; without it the intent goes to the nearest enclosing
`Actions` (a bb_ui route, or your own `RouteDismissActions`, closes the route).
A `DpadFocus` with primary focus from keyboard or D-pad traversal draws a thick
ink ring (over a focus-coloured halo) with a gap, in the theme's control
corners; pointer focus draws nothing. `autofocus` picks the start.

```dart
DpadScope(
  onBack: close,
  child: Row(children: [
    DpadFocus(autofocus: true, onActivate: play, child: PlayButton()),
    DpadFocus(onActivate: more, child: MoreButton()),
  ]),
)
```
