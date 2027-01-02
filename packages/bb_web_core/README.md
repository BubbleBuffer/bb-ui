# bb_web_core

A DOM-only stand-in for Flutter: widgets become HTML and CSS, in the Dart VM
(written pages) and in the browser. A kit widget that needs another structure in
a browser has a `.web.dart` part beside it; `../bb_web_trial` builds pages and
holds the checks.

## Long lists

Only the rows near the view are mounted, about a view's height above and below
it. The browser scrolls; empty boxes stand in for the other rows, as high as
measured, or estimated for rows never seen, so the scrollbar settles as it is
used. `../bb_web_trial/lib/app/lists.dart` is a sample with 5000 rows,
`follow.dart` beside it one that follows a growing answer, and
`../bb_web_trial/check-lists.mjs` drives both in Chrome.

- **AnchoredList** does all its Flutter version does. The top row keeps its
  place as rows above are added or change height; with `following`, the end.
- **ListView**, `.builder` and `.separated` use the same windowing, with
  `itemExtent`. Rows above that change height do not move the view; after rows
  are added or removed a row is its index, as in Flutter.
- **ScrollController**: `offset`, `position` and its extents, `jumpTo`,
  `animateTo` (the browser's own smooth scroll: `curve` is not used),
  listeners; a ListView opens at `initialScrollOffset`.
  **Scrollable.ensureVisible** takes the start, middle or end for `alignment`.
  `Scrollable.maybeOf` gives the scroll view around a context, null in the
  page itself.
- **NotificationListener** hears `ScrollStartNotification`,
  `ScrollUpdateNotification`, `ScrollEndNotification`,
  `UserScrollNotification` and `ScrollMetricsNotification`, with metrics and
  `depth`. A scroll by the code is told as in Flutter, and never as a
  `UserScrollNotification`; any other is the person's, arrow keys included,
  which Flutter tells without one. A person's scroll ends when nothing has
  moved for 150 ms.
- **TranscriptList** does not build for the web yet: its items need what the
  stand-in does not have.
- **SingleChildScrollView** goes both ways. Sideways it has no bar, and a
  mouse drags it where `ScrollConfiguration` says a mouse drags.
- A row that holds the focus or a text selection stays mounted.
- A written page has the first rows of a list in its HTML.
- **Find in page** sees only the mounted rows.

## Screens, dialogs and menus

Flutter code that opens a screen, a dialog, a panel, a sheet or a menu runs
unchanged. `../bb_web_trial/lib/app/screens.dart` is a small app with all of
them, and `../bb_web_trial/check-screens.mjs` drives it in Chrome.

- **Navigator**: `push`, `pop` with a result, `maybePop`, `canPop`, `popUntil`,
  `Navigator.of(rootNavigator:)`, `PopScope`, `PageRouteBuilder` and the route
  classes (`ModalRoute`, `PageRoute`, `PopupRoute`). `pushNamed`,
  `pushReplacement`, `pushAndRemoveUntil` and `removeRoute` throw
  `UnsupportedError`.
- **Modal routes** are `<dialog>`s opened with `showModal()`: focus stays in
  them, Escape and a press beside them close them when the route allows it, and
  focus returns to what opened them. A route that only floats (not opaque, no
  barrier colour, dismissible) is a popover, as a menu is.
- **Back**: every route above the first has an entry in the browser's history,
  so Back closes the top one. On the first screen, Back leaves the page.
- **Overlay**: `OverlayEntry` and `OverlayPortal` work below a `Navigator`.
- **Motion**: routes run their own transitions. With reduced motion nothing
  moves.
- **Scroll views** that have nothing to scroll reach 4 px past their room, so
  that a focus ring at their edge is whole and is not something to scroll to.
  Once they scroll, they are their room and cut there, as in Flutter. A browser
  without scroll-driven animations keeps the 4 px also then.

## When it draws

As in Flutter, a change that comes by itself, such as a piece of a streaming answer from a timer or a socket, is drawn with the next frame, so all that came by then is one draw. What a press or a key, an animation's tick or a watched size changed is drawn before the frame under way, and so is a hidden page, which has no frames.

A web part asks for CSS rules of its own with `PageRules`, which the page holds once. It writes no `style` element per use: with many, every rule added to the page styles it all again and loads its fonts anew.

## Fields

**EditableText** is a real `<textarea>` or `<input>`, so the caret, selection,
undo and composed input are the browser's. Only what the code changed is written
into it, and input formatters wait for a composition to end. The chat's
composer is built on it; `../bb_web_trial/check-agent-chat-typing.mjs` drives
it in Chrome, `test/editable_test.dart` holds the rest.
`enableInteractiveSelection: false` (other than with `obscureText`) and an
obscured field of several lines throw.
## Fingers and the device

- **GestureDetector** long press and secondary tap, and
  **RawGestureDetector** with `LongPressGestureRecognizer` only; any other
  recognizer throws `UnsupportedError`.
- **Clipboard** reads and writes where the browser lets the page (HTTPS).
  **HapticFeedback** vibrates a phone that can; iPhones cannot.
- **FittedBox** with `scaleDown` measures its child once it is drawn; else only
  `contain` around a `CustomPaint`.

## Tables, movement and errors

- **Table** is a CSS grid with the roles of a table, with intrinsic, flex, fixed
  and fraction columns. **ShaderMask** is a CSS mask: a linear gradient with
  `BlendMode.dstIn`; anything else throws `UnsupportedError`.
- A widget with a **GlobalKey** that gets another parent keeps its state, its
  node, how far it was scrolled and the focus.
- `AnimationController.repeat` with an `AnimatedBuilder` is built again in
  script each frame. The kit's pulsing dot, its busy bar and its sliding mark
  are CSS: nothing runs on the main thread, and the dot and bar rest under
  reduced motion.
- A **build that throws** leaves a grey box in the widget's place, is printed
  once, and is tried again when the widget builds again. Unlike Flutter's
  release box it takes the width and at least 24 px, not all the room, and an
  error while a written page is first taken over is not caught.

## Selection and keyboard shortcuts

`../bb_web_trial/lib/app/keys.dart` runs both here and in Flutter.
`../bb_web_trial/check-keys.mjs` drives it in Chrome, and
`../bb_ui/test/web_keys_test.dart` holds Flutter to the same list of keys
(`../bb_web_trial/keys.json`).

- **Selection** is the browser's own, with its copy, menu and phone handles. In
  an app (`WidgetsApp` and what builds on it) text is selected only inside a
  `SelectionArea`, a `SelectableRegion` or a `SelectableText`; on a page
  without an app all text is, as before. Controls inside a selection area and
  `SelectionContainer.disabled` are left out, as is text only read aloud. A
  drag that selects presses nothing.
- **Shortcuts**: `Shortcuts` with `Actions`, `CallbackShortcuts`,
  `SingleActivator`, `CharacterActivator`, `LogicalKeySet`,
  `FocusableActionDetector` and `HardwareKeyboard`. A key that no enabled
  action handles is left to the browser. While nothing has the focus, keys go
  to the scope of the route on top, as in Flutter: to what had the focus there
  last, or to the scope itself. A dialog's scope comes before the page's.
- **Fields** keep their editing keys: a shortcut on one of them is not heard
  while typing. This differs from Flutter, where a shortcut on a bare letter
  also fires while a field has the focus.

## Pages written by a program

`pageHtml` (`lib/server.dart`) gives the HTML document of a widget;
`writePage` writes it to a file. It takes the page's `meta` tags, icon, language
and font addresses as data, and `previewTags` gives the tags chat apps build a
link's preview from. An `href`, `src` or `srcset` is written only for `http`,
`https`, `mailto`, a path from one `/` or a relative address.

An app compiles a Dart file with a `main` into such a program with the kit's
checkout:

```sh
cd <kit>/packages/bb_web_trial && dart pub get
dart run tool/program.dart --entry <file.dart> --out <folder> [--source name=path ...]
```

`<folder>` gets the program, named as the file, and `fonts/` with the kit's
fonts and licences. The web parts are registered before `main` runs.
`../bb_web_trial/program/note_page.dart` is one: a note as JSON on stdin, the
page on stdout, a process for each page.
