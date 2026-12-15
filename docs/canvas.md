# Canvas: viewport and pointer routing

A canvas is a surface that pans and zooms its content and turns mouse, touch,
pen and trackpad input into viewport moves, or hands it to the active tool.
bb_ui has two layers, usable separately:

| Layer | Library | What it is |
| --- | --- | --- |
| `BbViewport` | `package:bb_ui/viewport.dart` | A model without widgets: zoom, offset, limits, bounds, fit, reveal and the mapping between screen and content. |
| `BbCanvas` | `package:bb_ui/canvas.dart` | A widget on top of it: reads input, moves the viewport or calls the tool, publishes parts. |

Both come with `package:bb_ui/bb_ui.dart`. The kit ships no drawing, selection,
snapping or document model: those are the app's tools.

## Viewport

`screen = content * zoom + offset`. `offset` is where the content's origin is
on screen. The viewport knows the view's size (`resize`; a `BbCanvas` sets it)
and optionally the extent of the content (`contentBounds`).

```dart
final viewport = BbViewport(
  minZoom: 0.25, maxZoom: 8,
  bounds: BbViewportBounds.reachable,
  contentBounds: const Rect.fromLTWH(0, 0, 1200, 800),
);
```

| Need | API |
| --- | --- |
| Map points and rects | `toContent`, `toScreen`, `rectToContent`, `rectToScreen`, `lengthToContent`, `visibleContent`, `matrix` |
| Zoom | `zoomAt(focal, zoom)`, `zoomBy(focal, factor)`, `zoomAtCenter(zoom)`; the content under `focal` stays under it |
| Pan | `panBy(screenDelta)`, `jumpTo(zoom:, offset:)` |
| Fit and reset | `fit(rect:, padding:, maxZoom:)` (the content bounds by default), `fitZoom`, `reset()` (`resetZoom`, content's top-left at the view's top-left) |
| Camera | `centerOn(content, zoom:)`, `reveal(rect, margin:)`, `revealPoint` |
| Limits in force | `lowestZoom`, `highestZoom` (they differ from `minZoom` and `maxZoom` under `cover`) |

Bounds policies, which need `contentBounds` and a view size:

- `free`: no limit on the offset.
- `cover`: the content always covers the view. The zoom cannot drop below the
  one at which it fills the view, and its edges cannot come inside. A picture
  that zooms inside a window.
- `reachable`: any content point may reach the centre of the view and none can
  go further. A drawing that can be panned past its edges.

`BbViewport` is a `ChangeNotifier`; it notifies only when zoom or offset
changed. Use it alone to zoom a picture:

```dart
BbViewportTransform(viewport: viewport, child: RemotePicture())
```

`BbViewportTransform` lays its child out in content units and draws it through
the viewport.

## Canvas

```dart
BbCanvas(
  viewport: viewport,
  tool: activeTool,                 // null: a drag pans
  parts: [BbPart(identifier: 'node-1', label: 'Node 1', rect: node.bounds)],
  builder: (context, viewport) => CustomPaint(painter: Scene(viewport)),
  overlay: ZoomControl(...),        // on top, outside input handling
)
```

`builder` draws in the canvas's own pixels and runs again when the viewport
changes. Controls go in `overlay`: a press inside `builder` is a press on the
canvas. `parts` are in content coordinates; they are published through
[`BbParts`](../packages/bb_ui/README.md) at their place on screen, so
`bb_agent` can address them.

### Gestures

| Input | Result |
| --- | --- |
| Wheel | Zoom about the pointer (`BbCanvasInput.wheel`) |
| Ctrl or Cmd with the wheel | Zoom (`ctrlWheel`) |
| Shift with the wheel | Pan sideways (`shiftWheel`) |
| Trackpad pan and pinch | Pan and zoom about the pointer |
| Trackpad scroll event | Pan; with Ctrl, zoom |
| Two touches | Pan and zoom; the second touch cancels a tool's drag |
| A finger left after two | Pans on; it does not start a tool |
| Middle button drag | Pan |
| Space (or `panKeys`) and a primary drag | Pan |
| Drag a tool declines | Pans, for the device kinds in `unclaimedDragPans` |
| Escape | Cancels the tool's drag or the pan |
| Cancelled pointer; a mouse that hovers mid-drag | Cancels the gesture |

A pointer keeps its gesture when it leaves the canvas. The wheel zooms by
`exp(-delta * wheelZoomPerPixel)`; the default rate gives about 1.4 for one
notch. `BbWheelAction.none` leaves the wheel to what is under the canvas.

### Tools

A tool extends `BbCanvasTool` and receives `BbCanvasPointer`s: `position`
(content), `screenPosition`, `delta`, `kind`, `buttons`, `pressure` (0 to 1),
modifier keys and `contentPerPixel` for slop that must stay the same size on
screen.

```dart
class RectTool extends BbCanvasTool {
  @override bool down(BbCanvasPointer p) { start = p.position; return true; }
  @override void move(BbCanvasPointer p) => draft = Rect.fromPoints(start, p.position);
  @override void up(BbCanvasPointer p) => commit(draft);
  @override void cancel() => draft = null;      // Escape, second finger, ...
}
```

For one gesture the calls are `down`, any number of `move`, then `up` or
`cancel`; `hover` and `cursor` come between gestures. `down` returns false to
leave the gesture to the canvas. Double taps, long presses and marquees are the
tool's: it sees every event and its time stamp.

### Zoom Intents and `ZoomControl`

`BbViewportActions(viewport:, child:)` answers `ZoomInIntent`, `ZoomOutIntent`,
`ZoomResetIntent` and `ZoomFitIntent` for the viewport, so a `ZoomControl` and
key bindings work with no further code. Steps zoom about the centre of the
view; zoom in and out are disabled at the limits in force.
`ZoomControl` takes `fitIcon`, the names of its buttons, a shortcut hint for
each tooltip, `readoutButton: false` for a plain percentage, and derives a key
for each part from its own `ValueKey<String>` (`zoom` gives `zoom-in`,
`zoom-out`, `zoom-fit`).

## Limits

Touch, pen and trackpad handling follows Flutter's pointer events; it is
tested with synthetic events, not on each platform's hardware. The canvas has
no inertia or animated zoom: the viewport moves as the input does.
