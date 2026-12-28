# SurfaceView: pages from JSON

`SurfaceView` draws a page from a plain JSON description using existing kit
components. Every user action comes back as one `SurfaceIntent`. It is its own
library: `import 'package:bb_ui/surface.dart';`. The model alone, without
Flutter, is `package:bb_ui/surface_model.dart`.

## Rules

- The description holds finished values: no expressions, conditions, bindings
  or templates. The owner computes and sends a new description when something
  changes.
- The description says what is shown, never colour values, sizes or positions.
- Compose existing kit widgets only. Draw no new control, and use tokens only,
  with no loose numbers.
- Nothing in a description can crash the app. A wrong or unknown node becomes
  an `UnknownNode` and draws a short muted line: its `fallback`, or "This part
  needs a newer version of the app."
- A missing required field or a wrong type makes that node an `UnknownNode`.
  An optional field of a wrong type is ignored. An unknown styling word
  (`tone`, `style`, `align`, `kind`) falls back to the plain look, and a number
  where a cell, fact or field wants text is read as text.
- Depth over 8 gives an `UnknownNode`; after 2000 nodes and items (of lists,
  facts, checklists and choices) in total the rest is dropped.
- A bad or repeated list item is left out; the rest of the list stays. Two
  fields with one `id` draw the first and an `UnknownNode`. Other controls may
  share an `id`, such as one "delete" button per row told apart by `value`.
- A button whose `confirm` is incomplete is an `UnknownNode`: it never runs
  without asking.
- `v: 1` is written by `toJson`; a higher `v` still parses.
- Icons are `Ico` value names; an unknown name draws no icon.

## Format

A surface is `{"v": 1, "title": "Settings", "children": [...]}`. Optional
fields are omitted from `toJson` when null or default. `type` is the name of
the node below.

| type | class | fields | drawn with |
|---|---|---|---|
| `section` | `SectionNode` | `title`, `action?` (button), `children` | `SettingsHeading(top: Space.xl unless first child of the surface)` then children |
| `row` | `RowNode` | `label`, `description?`, `stacked=false`, `trailing?` (node) | `SettingsRow` |
| `card` | `CardNode` | `title?`, `detail?`, `children`, `tone=neutral`, `wide=false` | bordered box: `c.border`, radius `context.shape.field`, children separated by `HLine`, each padded `Space.md` |
| `grid` | `GridNode` | `children` | rows as in `CardRows`, `stat`s closer; see Using the room |
| `split` | `SplitNode` | `main` (nodes), `side` (nodes) | two columns where both fit, `main` first and wider; else `main` above `side` |
| `stat` | `StatNode` | `label`, `value` (text or number), `detail?`, `status?` (`StatusNode`), `tone=neutral` | same bordered box; the value large, in the display face |
| `tile` | `TileNode` | `id`, `title`, `detail?`, `icon?`, `status?` (`StatusNode`), `tappable=false`, `selected=false`, `tone=neutral`, `wide=false` | same bordered box, or a raised `Pressable` when `tappable` |
| `list` | `ListNode` | `items: [ListItem]`, `empty?` (`EmptyNode`) | same bordered box; one row per item; the empty node when items is empty |
| `facts` | `FactsNode` | `items: [{label, value, copy=false}]` | `KeyValueRow` (`CopyableText` inline when `copy`) |
| `table` | `TableNode` | `columns: [TableColumn]` (1 to 8), `rows: [[text]]` (at most 200, each as long as `columns`) | same bordered box as `list`; `Table` with header, dividers and cells of at most two lines |
| `checklist` | `ChecklistNode` | `items: [ChecklistItem]` | same bordered box; one `Pressable` row per item with `StacksCheckbox`, label and detail |
| `text` | `TextNode` | `text`, `tone=normal` (`normal`, `muted`, `danger`), `mono=false` | `Text`; `danger` is a `Semantics` live region |
| `notice` | `NoticeNode` | `tone` (`info`, `warning`, `danger`), `title`, `message?`, `action?` | `NoticeBanner` |
| `empty` | `EmptyNode` | `title`, `message?`, `icon?`, `action?` | `EmptyState` |
| `progress` | `ProgressNode` | `value?` (0..1, null = busy), `label?` | `ProgressBar` with the label above |
| `chart` | `ChartNode` | `values: [number]` (required, at most 500; keeps the last 500), `label?`, `value?`, `style=line` (`line`, `bars`) | label row like `progress` with `value` in mono at the end, then `Sparkline` |
| `actions` | `ActionsNode` | `children: [ButtonNode]` | `Wrap`, gaps `Space.sm` |
| `toggle` | `ToggleNode` | `id`, `value`, `label?`, `name?`, `enabled=true`, `pending=false` | `Toggle` |
| `choice` | `ChoiceNode` | `id`, `value?`, `options: [{value, label}]`, `style=segmented` (`segmented`, `menu`), `enabled=true` | `Segmented` or `SelectButton` |
| `field` | `FieldNode` | `id`, `value`, `label?`, `placeholder?`, `mono=false`, `error?`, `required?`, `save="Save"`, `enabled=true` | `Field`; see Field behaviour |
| `button` | `ButtonNode` | `id`, `label`, `kind=secondary` (`primary`, `secondary`, `quiet`, `danger`), `icon?`, `value?`, `enabled=true`, `busy=false`, `confirm? {title, message, confirmLabel, danger}` | `Button` presets |
| `status` | `StatusNode` | `text`, `tone` (`neutral`, `good`, `warning`, `danger`) | `StatusPill` |
| anything else | `UnknownNode` | `fallback?` | muted text: `fallback`, or "This part needs a newer version of the app." |

`ListItem` has `id`, `title`, `detail?`, `meta?`, `icon?`, `status?`
(`StatusNode`), `actions=[]` (of `ButtonNode`), `selected=false`, `tappable=false`.
List rows lay out the icon, a title of one or two lines with `meta` and
`detail` in muted `uiSmall`, the status, then actions as quiet buttons. The
row uses `InlineOrStacked` so actions move below on a narrow width; a
tappable row reuses `Pressable`.

`TableColumn` has `label`, `align=start` (`start`, `end`), `mono=false`.
`start` columns share the width; `end` columns fit their content. A chart
whose values include a non-number or a non-finite number is an
`UnknownNode`; an empty list draws only the label row. `Sparkline` bars grow
from the bottom with a 2 px gap and at least 1 px of height. A table with no
columns, more than 8 columns, more than 200 rows, a row of the wrong length or
a cell that is neither text nor a number is an `UnknownNode`. `right` is read
as `end`.

`ChecklistItem` has `id`, `label`, `detail?`, `checked=false`,
`enabled=true`. A checked label is muted. A bad or repeated item is left
out; the rest of the checklist stays.

`NoticeNode` tones map to `NoticeBanner` kinds: `info` → `info`, `warning` →
`attention`, `danger` → `danger`. `StatusNode` tones map to `StatusPill`:
`neutral` → `neutral`, `good` → `positive`, `warning` → `attention`, `danger` →
`danger`.

`tone` on a `card`, `stat` or `tile` is the name of one of the kit's tones:
`neutral`, `apricot`, `sun`, `moss`, `sky`, `lilac` or `paw`. It tells parts
apart and is decoration: it never carries a meaning alone, so a state also has a
word, such as a `status`.

## Using the room

A description names what belongs together, never columns, widths or breakpoints.
The view looks at its own width, so one description fits a chat column, a phone,
a web page and a window that is being resized.

- `grid` puts its children in rows of two, and of three where they fit, or below
  each other where two don't fit. Every row is filled and the order stays. A
  `card` or `tile` with `wide: true` has a row to itself; any other node counts
  as not wide, and `wide` outside a grid does nothing. Neighbouring `stat`s with
  no other narrow part beside them stand closer: up to four in a row, two on a
  phone, the rows as even as possible.
- `split` is for two groups of which one goes with the other: a form and its
  summary, a list and the details. When each is one part with a frame (`card`,
  `stat`, `tile`, `list`, `table`, `checklist`), both end at the same height.
- `stat` is made for a grid: one number or short value with its label.
- `tile` is a card that stands for one thing. It has no picture: a description
  cannot carry one yet.

They can stand in each other, with the room they have there. A field keeps its
draft and the focus while the width changes. Depth and the number of parts count
as for every other node.

An app from before these parts draws an `UnknownNode` for them, without their
children. Give a node a `fallback` for it:

```json
{
  "type": "grid",
  "fallback": "48 builds today, 45 passed.",
  "children": [
    {"type": "stat", "label": "Builds today", "value": 48},
    {
      "type": "stat",
      "label": "Passed",
      "value": "94 %",
      "status": {"type": "status", "text": "Good", "tone": "good"},
      "tone": "moss"
    },
    {
      "type": "card",
      "title": "Build time",
      "wide": true,
      "children": [{"type": "chart", "values": [231, 219, 204, 192]}]
    },
    {"type": "tile", "id": "tests", "title": "Slow tests", "tappable": true},
    {"type": "tile", "id": "machines", "title": "Machines", "tappable": true}
  ]
}
```

`packages/bb_ui/test/surface_examples/` has panels to test a sender against: in
`valid/` each is read whole and written back as it was, and in `wrong/` every
node of `children` becomes an `UnknownNode` with its `fallback`.

## Inputs and keys

`SurfaceView` is a `Column` (`crossAxisAlignment.stretch`,
`mainAxisSize.min`), does not scroll and does not draw `title`; the page
around it does that. Rows and sections bring their own space; every other node
gets a `Space.md` gap above it unless it comes first. A control's `id` is the key tests and agents address:

- `ValueKey('<id>')` on a toggle, menu choice, button, field input
  (`fieldKey`), list item, checklist item and tile.
- Segmented options: `ValueKey('<id>-<value>')`.
- Field: `ValueKey('<id>-save')`, `ValueKey('<id>-cancel')` and
  `ValueKey('<id>-error')`.

## Events

`SurfaceIntent(id, value)` extends `ValueIntent`. The app answers with one
`IntentAction<SurfaceIntent>` above the view. Without one, controls are
disabled, as everywhere in the kit. A node with `enabled: false` draws the
kit's normal disabled look by placing an `Actions` with a disabled
`SurfaceIntent` action directly around that control.

- Toggle: `SurfaceIntent(id, newBool)`
- Checklist item: `SurfaceIntent(id, newChecked)`, the same intent a toggle
  with that id sends; a disabled item sends nothing
- Choice (segmented or menu): `SurfaceIntent(id, optionValue)`
- Field save: `SurfaceIntent(id, trimmedText)`
- Button: `SurfaceIntent(id, value)`
- List item or tile tap: `SurfaceIntent(id, null)`

A button with `confirm` calls `showConfirm` first and sends the intent only
when confirmed.

## Field behaviour

The view holds the draft; the description holds the stored value. While
`draft.trim()` differs from the stored value, the view shows a
`Button.primary` (`save`) and a `Button.secondary` ("Cancel") below the field,
with `Space.lg` above and `Space.sm` between. Enter
saves too. With `SurfaceView(buttonsSaveFields: true)`, which panels in a chat
use, a button first saves every unsaved draft and then sends its own intent.
If `required` is set and the trimmed text is empty, saving shows
that message and sends nothing. Cancel restores the stored value and hides
the error until the text is edited or a different `error` arrives. When a new
description changes the stored value and the draft is not dirty, the text
follows; a dirty draft is kept. State survives a new description with the
same `id`. Error text is `ts(context.type.ui, dangerInk)` in a live region
with a `Space.sm` gap.

## Full example

```json
{
  "v": 1,
  "title": "Notes",
  "children": [
    {
      "type": "section",
      "title": "General",
      "action": {
        "type": "button",
        "id": "add-note",
        "label": "Add",
        "kind": "secondary",
        "icon": "plus",
        "value": "add"
      },
      "children": [
        {
          "type": "row",
          "label": "Sync",
          "description": "Keep notes the same on every device.",
          "trailing": {
            "type": "toggle",
            "id": "sync",
            "value": true,
            "name": "Sync"
          }
        },
        {
          "type": "row",
          "label": "Theme",
          "trailing": {
            "type": "choice",
            "id": "theme",
            "value": "light",
            "style": "segmented",
            "options": [
              {"value": "light", "label": "Light"},
              {"value": "dark", "label": "Dark"}
            ]
          }
        },
        {
          "type": "field",
          "id": "display-name",
          "value": "Notes",
          "placeholder": "Display name",
          "required": "Enter a display name.",
          "save": "Save"
        },
        {
          "type": "actions",
          "children": [
            {
              "type": "button",
              "id": "save-settings",
              "label": "Save changes",
              "kind": "primary",
              "icon": "check",
              "value": "save"
            },
            {
              "type": "button",
              "id": "delete-settings",
              "label": "Delete",
              "kind": "danger",
              "value": "delete",
              "confirm": {
                "title": "Delete these settings?",
                "message": "This cannot be undone.",
                "confirmLabel": "Delete",
                "danger": true
              }
            }
          ]
        }
      ]
    },
    {
      "type": "card",
      "title": "Workspace",
      "detail": "Facts about this note",
      "children": [
        {
          "type": "facts",
          "items": [
            {"label": "Workspace", "value": "Notes"},
            {"label": "Device", "value": "acme-01", "copy": true}
          ]
        },
        {
          "type": "progress",
          "value": 0.6,
          "label": "Syncing 3 of 5 notes"
        },
        {
          "type": "chart",
          "values": [4, 6, 5, 8, 7, 9, 6, 10],
          "label": "Recent syncs",
          "value": "10 s",
          "style": "bars"
        }
      ]
    },
    {
      "type": "list",
      "items": [
        {
          "id": "note-review",
          "title": "Weekly review",
          "detail": "Last edited today",
          "meta": "2 pages",
          "icon": "page",
          "status": {"type": "status", "text": "Ready", "tone": "good"},
          "actions": [
            {
              "type": "button",
              "id": "open-review",
              "label": "Open",
              "kind": "quiet",
              "value": "open-review"
            }
          ],
          "tappable": true
        }
      ],
      "empty": {
        "type": "empty",
        "title": "No notes yet",
        "message": "Create a note to see it here.",
        "icon": "inbox",
        "action": {
          "type": "button",
          "id": "new-note",
          "label": "New note",
          "kind": "primary",
          "value": "new"
        }
      }
    },
    {
      "type": "table",
      "columns": [
        {"label": "Run"},
        {"label": "Duration", "align": "end", "mono": true}
      ],
      "rows": [
        ["build-14", "1m 12s"],
        ["test-91", "48s"]
      ]
    },
    {
      "type": "checklist",
      "items": [
        {"id": "lint", "label": "Lint", "checked": true},
        {"id": "docs", "label": "Update docs", "detail": "Two pages"}
      ]
    },
    {
      "type": "notice",
      "tone": "info",
      "title": "Tip",
      "message": "Changes sync when you are online."
    },
    {
      "type": "text",
      "text": "Finished values only.",
      "tone": "muted"
    }
  ]
}
```
