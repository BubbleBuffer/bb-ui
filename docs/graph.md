# Graph editor

`GraphEditor` edits boxes with arrows between them: the states of a state
machine, and what leads from one to the next. It is in
`package:bb_ui/graph.dart`, which `bb_ui.dart` does not export, so only an app
that imports it carries it.

```dart
import 'package:bb_ui/graph.dart';

final controller = GraphController(
  const Graph(
    start: 'off',
    nodes: [GraphNode(id: 'off', name: 'Off'), GraphNode(id: 'on', name: 'On')],
    links: [GraphLink(id: 'up', from: 'off', to: 'on', data: 'Tap')],
  ),
)..addListener(save);

GraphEditor(
  controller: controller,
  look: GraphLook(linkLabel: (graph, link) => '${link.data}'),
  rules: LampRules(), // optional: with it there is "Try"
)
```

It fills the space it is given. The panel stands beside the map from 680 px,
and below it in anything narrower.

## Data

| Class | Holds |
| --- | --- |
| `Graph` | `nodes`, `links`, the `start` and the app's `data` |
| `GraphNode` | `id`, `name`, `position` (the middle of the box) and `data` |
| `GraphLink` | `id`, `from`, `to` and `data` |

The editor never looks into `data` and hands it back untouched, also through
undo. Keep the original record there, with fields the app does not know, and
nothing is lost when it is saved.

The order of `links` counts: of the arrows that leave one box, the first that
fits is taken. The panel changes that order.

Boxes without a `position` are laid out in steps from the start. That is not a
step to undo, and `controller.graph` then has the places. `arrangeGraph` does
the same without the editor.

## GraphController

It holds the graph, the selection and the steps to undo. `edit` replaces the
graph as one step; `addNode`, `updateNode`, `removeNode`, `setStart`,
`addLink`, `updateLink`, `moveLink` and `removeLink` are the usual changes.
Changes in a row with the same `gesture` are one step, such as typing in a
field. Removing a box removes the arrows at it, in the same step.

## GraphLook

What the app says about its graph. Only `linkLabel` is needed.

| Field | Use |
| --- | --- |
| `linkLabel`, `linkIcon`, `linkMarks` | The event of an arrow, and small facts such as a condition; a narrow view shows the icons of the facts, and an arrow whose words fit nowhere shows only its icon |
| `nodePicture`, `nodeDetail` | A picture and a second line in a box |
| `nodeSettings`, `linkSettings`, `graphSettings` | The app's own settings in the panel; they write through the controller |
| `nameProblem`, `linkProblem` | What is wrong with a name or missing on an arrow |
| `newName`, `newNode`, `newLink` | What a new box or arrow starts with |
| `words` | "State" in place of "Box", and so on |
| `mostNodes`, `mostLinks` | Limits; adding stops there |

## GraphRules

With `rules` there is "Try". The app lists what can happen (`events`), says
which arrow an event takes (`happen`) and which one is taken by itself after a
while (`timer`). The editor keeps where it is, lights up the way and offers to
skip a wait. An event that takes no arrow names those whose condition was not
met (`GraphStep.none(held: ...)`).

## Mouse, touch and keyboard

| | Mouse | Touch |
| --- | --- | --- |
| Select | Click | Tap |
| Move a box | Drag it | Tap it, then drag it |
| Connect | Pull the knob on a box to another box, or to an empty place for a new one | Tap the box, tap its knob or "Add arrow", tap the other box on the map or in the list |
| Rename | Double click | Double tap, or the name in the panel |
| Add a box | Double click on an empty place, or the toolbar | The same |

| Key on the map | |
| --- | --- |
| Arrows | To the next box that way |
| Ctrl + arrows | Move the box; with Shift further |
| Enter | Name it |
| C | Connect it: arrows choose the other box, Enter connects, Escape stops |
| N | New box |
| Delete | Remove |
| Ctrl + Z, Ctrl + Shift + Z, Ctrl + Y | Undo, redo |

Boxes and arrows are published to screen readers with their names, what they
hold and the identifiers `graph-node-<id>` and `graph-link-<id>`.
