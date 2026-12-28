# bb-ui

Shared BubbleBuffer Flutter primitives, design tokens and the agent kit's chat
model and widgets. Every package in the repository has one version,
**0.51.0**; moving from 0.7 is in
the [0.8 migration guide](docs/migration-0.8.md), and moving to the intents of
0.12 in the [0.12 migration guide](docs/migration-0.12.md). The 0.13 and 0.14
guides cover the button width change and the new command and menu APIs
([0.13](docs/migration-0.13.md), [0.14](docs/migration-0.14.md)). Moving from
the separate agent kit packages is in the
[0.26 migration guide](docs/migration-0.26.md), the kit's own icons are in
the [0.28 migration guide](docs/migration-0.28.md), and the long lists and the
chat without a protocol in the [0.36 migration guide](docs/migration-0.36.md).

| Package | Purpose |
| --- | --- |
| `packages/bb_tokens` | Colours, typography, spacing, radii, motion and themes |
| `packages/bb_ui` | Buttons, fields, menus, sheets, tooltips, selection, stacks, device lists, pairing, session chrome, editor controls, and the agent kit's chat model and widgets |
| `packages/bb_web` | The web twin of `bb_ui` in SolidJS ([readme](packages/bb_web/README.md)); its [parity checks](parity/README.md) are switched off for now |
| `packages/bb_pages` | Finished static pages (home, projects, blog, wiki) from a folder of Markdown ([readme](packages/bb_pages/README.md)) |
| `packages/bb_app` | What an app needs besides its UI: redaction, a log buffer, error hooks and the shake rule ([readme](packages/bb_app/README.md)) |
| `packages/bb_files` | Picking and saving files on Windows, Linux, Android and in a browser ([readme](packages/bb_files/README.md)) |
| `packages/bb_mascots` | Bubbles, Baron and LilBub, the house cats, with poses, petting and a trick ([readme](packages/bb_mascots/README.md)) |
| `packages/bb_lints` | Analyzer plugin that keeps UI code on the tokens, the 0.8 migrate tool, and a check that keeps system calls in one folder |
| `packages/bb_ui_testing` | Widget coverage checks, a control inventory and step-driven Flutter test journeys |
| `packages/bb_release` | Per-version history, consumer pin checks and agent-drafted release notes ([docs](docs/release.md)) |
| `apps/agent_gallery` | The agent kit's gallery on the scripted fake backend |
| `apps/mockups` | A board of app screens drawn from JSON, to compare and comment on ([docs](docs/mockups.md)) |
| `apps/gallery` | The component catalog (every widget, live) and Linux golden tests |

The agent kit (pure Dart chat model and Flutter chat widgets) lives inside `packages/bb_ui`; see [the agent-kit docs](docs/agent-kit/README.md)
and the [0.26 migration guide](docs/migration-0.26.md). The agent-specific
gallery is `apps/agent_gallery`. The palette still records its original
`agent-kit` design profile; the move does not silently change that profile or
its generated values.

## Consume

Pin a reviewed commit or release tag. `bb_ui` resolves its sibling `bb_tokens`
through its relative package dependency; consumers do not need a local design
repository. The chat libraries are inside the same `bb_ui` dependency; a
consumer that uses them names only `bb_ui`.

```yaml
dependencies:
  bb_ui:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: v0.51.0
      path: packages/bb_ui
```

For a tokens-only consumer use the same Git dependency with
`path: packages/bb_tokens`. See [bb_ui](packages/bb_ui/README.md) for theme setup
and [bb_tokens](packages/bb_tokens/README.md) for the scales and colour
generation.

Add [bb_ui_testing](docs/testing.md) as a dev dependency to check widget
coverage, find repeated or look-alike controls and track the actions users take
to complete a journey.

### Style rules

No widget writes a number for spacing, size, type, stroke, opacity, colour or
timing; it picks a token. Enable [bb_lints](packages/bb_lints/README.md) in
your `analysis_options.yaml` so the analyzer (IDE and CI) enforces the same
rules bb-ui follows:

```yaml
plugins:
  bb_lints:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: v0.51.0
      path: packages/bb_lints
```

## Develop

Use Flutter 3.47.5 with Dart 3.13.4, matching CI. From the repository root:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos   # with the bb_lints rules; flutter analyze skips plugins
(cd packages/bb_lints && dart pub get && dart analyze && dart test)
(cd packages/bb_tokens && flutter test)
(cd packages/bb_ui && flutter test)
(cd packages/bb_ui_testing && flutter test)
(cd packages/bb_app && flutter test)
(cd packages/bb_files && flutter test && dart test -p chrome test/browser_files_test.dart)
(cd packages/bb_mascots && flutter test)
(cd packages/bb_release && dart pub get && dart analyze && dart test)
(cd apps/gallery && flutter test --exclude-tags golden)
(cd apps/gallery && flutter test --tags golden)
bash scripts/check-private-strings.sh --patterns /path/to/private-rules
```

Run the [catalog](apps/gallery/README.md) with `flutter run -d chrome` from
`apps/gallery`, or open the CI build with `node scripts/gallery.mjs`. See the [docs index](docs/README.md) for testing, CI,
golden baselines and migration.

## Licence

AGPL-3.0-or-later, as inherited from agent-kit; see [LICENSE](LICENSE). Bundled fonts
retain their SIL Open Font License notices in
[`apps/gallery/assets/fonts/licenses`](apps/gallery/assets/fonts/licenses).
