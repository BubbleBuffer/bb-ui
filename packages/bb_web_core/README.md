# bb_web_core

A DOM-only stand-in for Flutter: widgets become HTML and CSS, in the Dart VM
(written pages) and in the browser. A kit widget that needs another structure in
a browser has a `.web.dart` part beside it; `../bb_web_trial` builds pages and
holds the checks.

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
