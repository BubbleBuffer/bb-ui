---
menu: Layout
---
# Layout: every window at every size

One set of rules for a phone, a web page and a desktop window that is dragged
to any size. The kit's frames keep to them, and
[`expectSurvivesResize`](testing.md#resizing) checks them for any page.

1. **A part reacts to the room it gets**, not to the window or the platform.
   Touch or mouse decides the size of the controls (`Density`); width decides
   the arrangement (`SizeClass`). A desktop window 400 px wide gets the phone's
   arrangement with mouse-size controls.
2. **Resizing never loses anything**: typed text, the focus, a selection, the
   scroll position, an open panel, a running animation. A part that moves, such
   as a side column that becomes a sheet, keeps its state.
3. **Side columns give way before the main content,** and never cover it by
   themselves. The least important one goes first, then the next: in
   `AgentWorkbench` the session rail, then the workspace; the chat stays. When
   the window grows again, what the user had open comes back; what the user
   closed stays closed.
   - A part with the focus in it stays in front when the room runs out: the user
     is working there.
   - Without room for it, a part opens over the page by hand. That counts until
     there is room for both again: it does not cover the page a second time.
4. **Short windows count too.** At 480 px high the main action and the composer
   are still in reach.
5. **No jitter at a threshold.** Dragging the edge slowly past one switches the
   arrangement once in each direction.
6. **No smallest window size as an excuse.** A page is usable from 360x480 up.

## How to build it

| For | Use |
| --- | --- |
| An app's main places | `AppFrame`: a bar below, a rail beside |
| A list of sessions beside or over a page | `RailLayout` with a `RailController` |
| Panes beside a chat | `AgentWorkspace`, or the whole `AgentWorkbench` |
| A form or a few settings over a page | `showPanel` |
| A dialog with steps, a state or its own actions | `DialogFrame` in `showModalPanel`: the title and the buttons stay, the body scrolls |
| The buttons of a dialog, panel or sheet | `DialogButtons` as its `footer`: a row, stacked when the labels do not fit |
| Your own arrangement | `AdaptiveLayout`, which measures its own width |
| A label with a control | `SettingsRow`, `LabelledRow`, `InlineOrStacked` |

**Say each thing once in a dialog.** The title has the subject and its name. A
description is only for what the title doesn't say and the person needs;
otherwise there is none. A button is the verb alone: one word, or two when one
is unclear, and no name, object or consequence. What a screen reader says stays
full: give the button a `semanticLabel` when the verb needs its object there.

| | Title | Description | Button |
| --- | --- | --- | --- |
| Good | Delete Harbour? | Its 12 notes go too. | Delete |
| Bad | Delete project? | This deletes the project Harbour. | Delete Harbour and its notes |

`SizeClass` is compact below 600 px, medium below 1000 and expanded from there.

**Keep the state of what moves.** Flutter makes a widget anew when it gets
another parent. A part that is in a `Row` when wide and in a `Stack` when
narrow needs a `GlobalKey` in both places:

```dart
final _list = GlobalKey();

AdaptiveLayout(
  builder: (context, size) {
    final list = KeyedSubtree(key: _list, child: const ProjectList());
    return size.isCompact
        ? Stack(children: [page, if (open) list])
        : Row(children: [SizedBox(width: 240, child: list), Expanded(child: page)]);
  },
);
```

**Keep what is closed for lack of room.** Put it in an `Offstage` with an
`ExcludeFocus`, instead of leaving it out, or its state is gone when it comes
back. `RailLayout` and `AgentWorkspace` do this.

**Give the main content the room that is left** (`Expanded`) and the side
columns a fixed or limited width. Choose the threshold so that the main content
is still usable beside the columns that stay.

`RailLayout` takes that as `childMinWidth`: where the page would get less beside
the rail, the rail gives way. The width may depend on what is open in the page:

```dart
RailLayout(
  controller: rail,
  rail: const ProjectList(),
  childMinWidth: previewOpen ? 600 : 0,
  child: page,
);
```

**Decide from the width you are given** and from what is open, never from what the choice itself
changes. A column that shows by the width of the page beside it takes that width
away and closes again.
