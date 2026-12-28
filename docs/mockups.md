# Mockups: a board of screens from JSON

`apps/mockups` draws the screens of an app from a few lines of JSON with the
kit's real parts, so what is agreed on is what gets built. Versions stand beside
each other, a tap opens one, its controls work, and a person can leave comments
on the parts.

## Start

```sh
cd apps/mockups
flutter build web --release --no-web-resources-cdn
node serve.mjs sample            # http://127.0.0.1:8890/
```

`serve.mjs` takes the board's folder, `--port`, and `--app <folder>` for a build
that is somewhere else, such as the `mockups-web` artifact of a CI run. It
needs Node 22 and no packages.

A board is a folder with `board.json`, kept beside the app it is for and not in
this repository. The open page follows the file: save it and the page shows the
change, with what is open and set still in place. Comments go to
`comments.json` in the same folder. The server writes no other file, serves no
others but the pictures in the folder, listens on 127.0.0.1 only, and refuses a request with a foreign `Host` or `Origin`.

## Format

```json
{
  "v": 1,
  "title": "Notes app",
  "screens": [{"id": "notes", "title": "All notes"}, {"id": "note", "title": "One note"}],
  "versions": [
    {
      "id": "list",
      "name": "A · Plain list",
      "screens": {
        "notes": {
          "shell": {"type": "plain", "title": "All notes"},
          "children": [
            {"type": "list", "items": [{"id": "open-trip", "title": "Trip", "tappable": true}]},
            {"type": "box", "label": "Calendar", "height": 180}
          ],
          "go": {"open-trip": "note"}
        }
      }
    }
  ]
}
```

- **`children`** are the nodes of [SurfaceView](surface.md), unchanged.
- **`box`** stands for something the kit has no part for: a dashed area with a
  `label` and an optional `height`. It goes among a screen's `children`, a
  section's or a card's, not in a row or a list. The board lists every box under
  "Not in the kit yet".
  - `picture` shows what it will look like: a PNG, JPEG or WebP file in the
    board's folder or a folder in it, as in `"faces/happy.png"`. All of it shows
    and nothing is stretched. No SVG, and no link that leads out of the folder.
  - `shape` is `plain` (the default) or `round`, which cuts the middle of the
    picture to a circle.
  - The box stays on the list. A picture that is not there is a mistake on the
    board, and the dashed area stays.
- `SurfaceView`'s `grid` and `split` work here too, without a box or a
  `part` in them.
- **`part`** is a widget of the app the board is for, in a build that knows it:
  `{"type": "part", "name": "map", "data": {…}, "height": 300}`. `data` goes to
  the widget. A part that is alone on its screen and has no `height` gets the
  whole content area; elsewhere it stands where a box can. See "Parts of an
  app".
- **`columns`** puts two or three groups side by side in a wide window and below
  each other on a phone. It is a part of the board, not of SurfaceView, and goes
  among a screen's or a section's `children`:
  `{"type": "columns", "children": [{"children": […]}, {"children": […]}]}`.
- **`go`** leads from the `id` of a control or an item to a screen. A button that
  asks first (`confirm`) goes once it is confirmed.
- **`shell`** is what stands around the content:

| field | for | what it is |
|---|---|---|
| `type` | all | `plain` (the default), `sidebar` or `tabs` |
| `title` | all | the screen's title, above the content |
| `back` | all | `true` draws a back button. It has the id `back` in `go`; without that it returns to the screen before |
| `actions` | all | buttons at the end of the title bar, as `button` nodes |
| `items` | `sidebar`, `tabs` | `{"id", "label", "icon"?, "count"?}` |
| `selected` | `sidebar`, `tabs` | the `id` of the open item |
| `name` | `sidebar` | the app's name above the items |

On a phone the sidebar's items open as a sheet from a button in the title bar.

A mistake never blanks the page. The board says what is wrong and where, as in
`versions/list/notes/children/2: This toggle needs "value".`, and draws the
rest.

## Parts of an app

An app that wants to try a widget of its own on the board, or show the screens
in its own colours, builds the board itself. A small Flutter web app depends on
`bb_mockups` by path and has a `main` of its own:

```dart
void main() => runApp(
  MockupsApp(
    BoardController(BrowserSource())..load(),
    parts: {'map': (context, data) => MapMockup(data)},
    profile: appTheme,
  ),
);
```

It brings the kit's fonts in its own pubspec, as every app does. `node
serve.mjs <board folder> --app <its build/web>` serves it. A part a build does
not know is a dashed area with its name.

## Comments

With **Comment** on, a tap on a part writes a comment, on the board and in an
open version. A comment stores `number`, `version`, `screen`, `part`, `text`,
`time` and `resolved`. `part` is the id of the control or item, or a place in
the screen: `/children/2`, `/shell` for what is around the
content, or `/` for the screen itself. A comment
whose part is gone stands in the frame's corner. `comments.json` can be edited by
hand too; a file that cannot be read is reported and never written over.

## Pictures

```sh
node serve.mjs <board folder> --shot <folder> [--size phone] [--theme dark]
```

It writes the board and every single screen as PNGs, in both sizes and both
themes unless one is named, through an installed Chrome or Edge without a
window (`--browser <file>` names another).
