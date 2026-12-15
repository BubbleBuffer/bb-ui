# Migrating to bb_ui 0.12

0.12 changes how a control says what it does. A control no longer takes a
callback (`onTap`, `onChanged`); it takes an `Intent`, and the app answers it
with an `Action`. The command a button runs, the shortcut that triggers it, the
palette row that lists it and the menu item that shows it are then one thing,
and a control whose Intent has no enabled Action draws itself disabled instead
of silently doing nothing. It breaks the API on purpose.

Turning a callback into an Intent and an Action is a design decision, so the
migrate step changes no code. It marks every call that still passes a removed
callback with a `// TODO(bb_ui 0.12)` comment and leaves the rest to you.

## Order

1. Bump `bb_ui` to the 0.12 tag.
2. Run the migrate step on the package and its tests (below).
3. Work through the TODOs. Define an Intent per command, place `Actions` where
   the command is available, and switch the call to `intent:`.
4. Turn on the built-in behaviours you want (zoom, dismiss, command palette).
5. Run `dart analyze` and your widget tests; remove the TODOs as you go.

## What changed

Command controls take `intent: Intent`. Value controls take
`intent: Intent Function(T value)`, which builds the Intent for the new value.
A nullable `intent` means the control is optional (no close button, no tap).

| Widget | 0.11 | 0.12 |
| --- | --- | --- |
| `IconBtn`, `PrimaryButton`, `SecondaryButton`, `TextBtn`, `OutlineButton`, `ToolButton`, `MenuItem`, `SheetItem`, `DialogButton`, `PanelRow`, `FooterAction`, `EdgeTab`, `EdgeStripButton`, `SearchResultRow`, `SearchTypeChip` | `onTap` / `onPressed` | `intent: Intent` (required) |
| `DeviceRow`, `MarkedRow`, `ReferenceChip`, `SwatchButton` | `onTap` / `onPressed` | `intent: Intent?` |
| `NoticeBanner` | `onDismiss` | `intent: Intent?` (null draws no close button) |
| `Toggle`, `SelectButton<T>`, `Segmented<T>` | `onChanged` | `intent: Intent Function(T value)` (required) |
| `StacksCheckbox`, `BbSlider` | `onChanged` | `intent: Intent Function(bool / double)?` |
| `SwatchGrid` | `onSelected` | `intent: Intent Function(Color?)?` |
| `DisplayPicker` | `onSelect` | `intent: Intent Function(DisplayInfo)` (required) |
| `TreeRow` | `onPressed` | `intent: Intent Function(TreeRowPress)?` |
| `ZoomControl` | `onZoomOut`, `onZoomIn`, `onLabelPressed`, `onFit` | `zoomOut`, `zoomIn`, `label` (Intents, defaulting to `ZoomOutIntent`, `ZoomInIntent`, `ZoomResetIntent`), `fit` (`Intent?`) |
| `PaletteCommand` | no `intent` | `intent: Intent` (required) |

Text fields (`PlainField`, `SearchField`, `ObscuredField`, `SettingsField`)
keep `onChanged`, and `BbSlider` keeps `onChangeEnd` and `onChangeCancel`.

## Define an Intent and place its Action

```dart
class SaveIntent extends Intent {
  const SaveIntent();
}

// 0.11
PrimaryButton(label: 'Save', onTap: save)

// 0.12
Actions(
  actions: {SaveIntent: CallbackAction<SaveIntent>(onInvoke: (_) => save())},
  child: PrimaryButton(label: 'Save', intent: const SaveIntent()),
)
```

Place `Actions` above every control that sends the Intent, usually once near
the screen or app root. A `Shortcuts` entry for the same Intent gives the
command a key. Intents that carry data (`OpenFileIntent(path)`) work the same
way.

## Value controls

The function receives the value the control wants to set:

```dart
class SetThemeIntent extends Intent {
  const SetThemeIntent(this.mode);
  final ThemeMode mode;
}

// 0.11
Segmented<ThemeMode>(value: mode, options: modes, onChanged: setMode)

// 0.12
Actions(
  actions: {
    SetThemeIntent: CallbackAction<SetThemeIntent>(
      onInvoke: (i) => setMode(i.mode),
    ),
  },
  child: Segmented<ThemeMode>(
    value: mode,
    options: modes,
    intent: SetThemeIntent.new,
  ),
)
```

## A local command

A command that only runs code next to its owner needs no Action class. Name
the Intent, place an `IntentAction` (0.14) in an `Actions` beside the code that
owns the state, and give it an `enabled` guard when the command is sometimes
unavailable:

```dart
class RenameIntent extends ValueIntent {
  const RenameIntent(this.id);
  final String id;
  @override
  List<Object?> get props => [id];
}

class _NoteViewState extends State<NoteView> {
  bool _locked = false;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {
      RenameIntent: IntentAction<RenameIntent>(
        (intent, context) => _startRename(intent.id),
        enabled: (intent) => !_locked,
      ),
    },
    child: TextBtn('Rename', intent: RenameIntent(widget.id)),
  );
}
```

The closure gets the Intent and the context it was invoked from. The control
below draws disabled while the guard is false, and does not run the closure.
The Actions map is made in `build`, so every rebuild gives the controls a new
Action and the guard is asked again; keep it there when the guard reads state.
`ValueIntent` gives an Intent with fields the `==` and `hashCode` it needs
([0.14 guide](migration-0.14.md)).

## A control without an enabled Action is disabled

A control looks its Intent up through `Actions` when it builds. With no Action
for the Intent, or an Action whose `isEnabled` returns false, it draws its
disabled state and ignores taps. That replaces passing `onTap: null`: to
disable a command, make its Action disabled (`Action.isEnabled`) rather than
removing the argument. A value control checks the Intent built from its current
value.

Flutter's lookup stops at the nearest `Actions` that maps the Intent's type. If
that Action is disabled, the control is disabled, even when an enabled Action
for the same Intent type sits further up: a disabled inner Action shadows an
enabled outer one. Do not map an Intent in an inner `Actions` just to disable it
unless that is what you want; leave the type out of the inner map instead.

The one rule, since 0.17 also in a route opened from bb_ui's `showPopover`,
`showModalPanel` or `showSheet`: an Action placed inside the route for the
Intent is the answer, enabled or not. A disabled one disables the control, and
neither the `PickIntent` fallback nor the opener's Actions apply. Only an Intent
that nothing inside the route maps is looked up again at the context that
opened the route (see the [0.14 guide](migration-0.14.md)); Actions above the
navigator are not inside the route.

In tests, wrap the control in the `Actions` it needs, or it stays disabled.

## Built-in behaviours

`package:bb_ui/actions.dart` (exported by `bb_ui.dart`) ships Actions for
behaviours that every app wants. Turn one on by placing its wrapper; no Action
of your own is needed.

| Behaviour | Place | Then |
| --- | --- | --- |
| Zoom | `ZoomActions(zoom: notifier, fit: ...)` above the `ZoomControl` | The default `ZoomControl` works. `ZoomActions` answers `ZoomInIntent`, `ZoomOutIntent`, `ZoomResetIntent` and, with `fit`, `ZoomFitIntent`, and disables zoom in and out at its `min` and `max`. Pass `fit: const ZoomFitIntent()` to the control to draw the fit button. |
| Close a route | Nothing for bb_ui's modal, sheet, popover and palette routes: they place `RouteDismissActions` | `IconBtn(intent: const DismissIntent())` inside them pops the route. Wrap your own routes in `RouteDismissActions` for the same. |
| Hide a message | `DismissScope(onDismissed: ...)` around a `NoticeBanner` | `NoticeBanner(intent: const DismissIntent())` hides it. |
| Back on a TV remote | `DpadScope(onBack: ...)` (new in 0.12.1) | Escape and Back send `DismissIntent`; with `onBack` the scope answers it, without it the enclosing route's `RouteDismissActions` does. |
| Command palette | `CommandPaletteActions(commands: ...)` | `OpenCommandPaletteIntent` shows the palette and runs the picked command's Intent. Bind a key to it with `Shortcuts`. |

## PaletteCommand

A `PaletteCommand` now carries the Intent it runs, and `command.invoke(context)`
sends it through `Actions` from the context of the screen that asked for the
palette.

```dart
PaletteCommand(id: 'save', title: 'Save', intent: const SaveIntent())
```

A command whose Intent has no enabled Action is listed but does not run; set
`enabled: false` and a `disabledReason` to say why.

## Run the migrate step

From `packages/bb_lints` in a checkout of bb-ui. `dart run` fetches the
package's dependencies itself, so no `dart pub get` comes first (run from the
checkout's root it fails: that is a Flutter workspace). The app's own
dependencies should be fetched, so that its types resolve. An app that lists
`bb_lints` as a dev dependency can run the same commands from its own
directory instead, with `.` for the path:

```sh
dart run bb_lints:migrate /path/to/app --only intents --dry-run   # list files it would change
dart run bb_lints:migrate /path/to/app --only intents
```

It reads every library under `lib/` and `test/` and puts one TODO comment above
each line that still passes a removed callback to one of the widgets above, or
that builds a `PaletteCommand` without `intent`. A second run adds nothing.
Nothing is rewritten, because a callback cannot become an Intent without an
Action. Without `--only`, the step runs together with the 0.8 token rewrites;
`--only tokens` runs only those.
