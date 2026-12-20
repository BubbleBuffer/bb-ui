# Component catalog

A standalone Flutter app for `bb_ui`: one page with every public component,
live. The sidebar lists the sections (buttons, fields, menus, dialogs,
search, session, editor, canvas, icons, colours, type and more); picking one
scrolls to it, and the search field filters components and icons by name. Each
entry shows its variants and states, and the examples work: menus, dialogs,
sheets, toasts and the command palette open, and values change.

The top bar switches light and dark, the theme profile (standard or pawth),
pointer or touch density and full or phone width, for everything at once.
The address keeps the place: `#/buttons` opens a section, `#/MenuItem` a
component, `#/scene/search` a full-page scene. The catalog needs no agent,
host process or network.

Each widget in `bb_ui` and `bb_tokens` has an entry under
[`lib/catalog/sections`](lib/catalog/sections), or a line with a reason in the
allowlist of [`test/catalog_test.dart`](test/catalog_test.dart), which fails
when a new widget has neither. Icons, colours, type styles, spacing and radii
are read from the token classes, so they cannot go stale.

A component record is a catalog entry with a `summary` (one sentence saying
what the component is for) and, when its examples cannot be pictured, a
`noPicture` reason. Every catalog entry is a component record, and
[`test/catalog_test.dart`](test/catalog_test.dart) enforces that each one has a
summary. [`test/component_records_test.dart`](test/component_records_test.dart)
renders the labelled `Example`s of every record in light and dark into
[`test/goldens/components/`](test/goldens/components) and generates
[`docs/components.md`](../../docs/components.md) and
[`docs/components.json`](../../docs/components.json) from the records in
registry order. Refresh them by running the `render golden candidates`
workflow, then copy the new pictures and generated docs from the
`primitive-golden-candidates` artifact and commit them; normal golden CI fails
when a picture or a generated file is stale.

Examples made with the `opener` helper are pictured in their opened state:
the test taps the opener, waits for the route to settle and captures the whole
800x600 test surface, then starts a fresh surface before the next example.
Other examples keep their per-example crop.

Without Flutter, `node scripts/gallery.mjs` at the repository root downloads the
web build of the newest `ci` run on `main` (or `--run <id>`) and serves it on
`http://127.0.0.1:8765/`. It needs Node 18 and a logged-in `gh`.

```sh
# From the repository root:
flutter pub get
cd apps/gallery
flutter run -d chrome
flutter test --exclude-tags golden
```

The checked-in web runner is ready for `flutter build web`. To add a local
desktop runner, run `flutter create --platforms=linux --project-name bb_ui_gallery .`
here (or choose the target OS), then `flutter run -d linux`.

The earlier pages stay as scenes, in the sidebar's "Scenes" group, and open
full-page with `--dart-define=SCENE=<name>` for tests, journeys and goldens.
A second page shows the search widgets over sample results: a panel with filters
and keyboard selection, a phone list and a flat list with type labels. Run it
with `flutter run -d chrome --dart-define=SCENE=search`. A third page shows the
command palette over sample commands (grouped, filtered with matches marked, a
disabled command, no match, and a button that opens it over the page): use
`--dart-define=SCENE=palette`. A fourth page (`SCENE=devices`) shows device rows,
the detail panel, code entry and display, notices, the empty state and the
confirm dialog; a fifth (`SCENE=session`) shows the session edge tab and strip,
the display picker, the metrics panel and toasts; and a sixth (`SCENE=editor`)
shows the editor controls (tool rail, number fields, slider, segmented control,
colour swatches and picker, tree rows, zoom control and property sections).

Golden tests render four new `primitives_*.png` specimens at 1000 and 390 logical
pixels, four `search_*.png` specimens of the search page and four `palette_*.png`
specimens of the palette page at 1600 and 390, four `devices_*.png` and four
`session_*.png` specimens at 1000 and 390, light and dark, with bundled fonts and device pixel ratio 1. The tall
test windows capture the complete specimen sheet. These are new baselines;
the old agent-scene references belong to the agent kit's gallery. Missing baselines fail the
normal comparison job. Generate candidates on GitHub's pinned Linux runner
and review them using [the verification guide](../../docs/verification.md).
