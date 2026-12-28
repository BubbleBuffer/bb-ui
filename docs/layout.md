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
3. **Side columns give way before the main content.** The least important one
   closes or becomes a sheet first, then the next. When the window grows again,
   what the user had open comes back; what the user closed stays closed.
4. **Short windows count too.** At 480 px high the main action and the composer
   are still in reach.
5. **No jitter at a threshold.** Dragging the edge slowly past one switches the
   arrangement once in each direction.
6. **No smallest window size as an excuse.** A page is usable from 360x480 up.

One exception to 3 and 4: an open workspace in `AgentWorkbench` covers the chat
when the two have less than 600 px together. The composer is in reach again when
the workspace is closed.

## How to build it

| For | Use |
| --- | --- |
| An app's main places | `AppFrame`: a bar below, a rail beside |
| A list of sessions beside or over a page | `RailLayout` with a `RailController` |
| Panes beside a chat | `AgentWorkspace`, or the whole `AgentWorkbench` |
| A form or a few settings over a page | `showPanel` |
| Your own arrangement | `AdaptiveLayout`, which measures its own width |
| A label with a control | `SettingsRow`, `InlineOrStacked` |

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

**Decide from the width you are given,** never from what the choice itself
changes. A column that shows by the width of the page beside it takes that width
away and closes again.
