# Package layout and pinning

The agent kit lives in the bb-ui repository, in the same pub workspace as the
bb-ui packages, and ships with them under one version.

## Workspace

The root `pubspec.yaml` lists every package and app as a pub workspace member
with `resolution: workspace`. The agent kit lives inside `packages/bb_ui`:

```
packages/
  bb_ui/
    lib/chat_model/    pure Dart models, ChatReader and AgentBackend ports, capabilities, reducer, fake backend
    lib/chat/          Flutter agent widgets and compositions
  bb_app/              app parts without a UI: redaction, log buffer, error hooks, shake rule
  bb_files/            picking and saving files, per system
  bb_mascots/          the house cats, built on bb_ui
apps/
  agent_gallery/       agent scenes on the scripted backend
```

`bb_ui`, `bb_app` and `bb_files` never import each other; tests in the last two
guard it. `bb_mascots` imports `bb_ui`, and nothing imports `bb_mascots`. An app
takes what it needs.

The chat library has one folder per widget group under `packages/bb_ui/lib/chat/` (see
[chat and the gallery](agent-kit.md#package-structure)). `outline/` holds the
chapter presentation of a long chat: chapter cards, headings and section
dividers, the where-am-I strip, the contents and menus, and the
`OutlineController` a host owns for fold state and jumps. It works over plain
view models (`Outline`, `OutlineChapter`, `OutlineSection`) and host-supplied
`OutlineAction`s, needs nothing in `chat_model`, and is exported through
`lib/chat.dart` (README: `packages/bb_ui/lib/chat/outline/README.md`).

Every package has the same version, `0.46.0`. Members depend on each other
by relative `path:`. The pure Dart chat code (`lib/chat_model`
and its tests) keeps its strict analysis options in scoped
`analysis_options.yaml` files; the root Flutter lint rules, with the `bb_lints`
plugin from `packages/bb_lints`, cover the widget library and the gallery. See
[chat_model](agent-kit-core.md) and [chat and gallery](agent-kit.md).

## Shared UI dependency

The agent gallery depends on `bb_ui` by path, in the same workspace, and the
chat libraries are part of `bb_ui` itself (whose tests use `bb_ui_testing` and
`test` as dev dependencies). `bb_tokens` comes through `bb_ui`. Reach tokens
through `package:bb_ui/tokens.dart` or its main barrel. A change in bb-ui and
the agent widgets that use it lands in one pull request, and the agent goldens
compare against the updated palette in the same CI run. Colour generation and
its workflow are in the [bb_tokens README](../../packages/bb_tokens/README.md).

## Consuming the kit

A host depends on `bb_ui` and pins one ref (a release tag or commit SHA):

```yaml
dependencies:
  bb_ui:
    git:
      url: https://github.com/BubbleBuffer/bb-ui.git
      ref: <tag or commit SHA>
      path: packages/bb_ui
```

The chat widgets (`package:bb_ui/chat.dart`) and the chat model
(`package:bb_ui/chat_model.dart`) come from that one package. A host that needs `bb_ui_testing` or `bb_lints` adds them as dev
dependencies by the same ref. Do not copy `bb_ui` sources into an application.

CI's `git dependency resolves` job resolves `bb_ui`, `bb_app`, `bb_files`,
`bb_mascots` and `bb_ui_testing` at the pushed commit and analyzes imports of the chat widgets,
the primitives, the tokens and the other packages. The pins job checks a
consumer naming all of these and `bb_lints` by one named ref, with `bb_ui`
overridden for `bb_mascots` ([why](../../packages/bb_mascots/README.md#pinning)).

## Fonts and goldens

Hosts bundle Atkinson Hyperlegible Next, Fragment Mono and Bricolage Grotesque.
The agent gallery keeps its own files and OFL licences in
`apps/agent_gallery/assets/fonts`. `bb_ui/chat_testing.dart` loads those files for the
agent tests. The agent goldens are under
`packages/bb_ui/test/chat/goldens` and `apps/agent_gallery/test/goldens`; the
neutral gallery's goldens are under `apps/gallery/test/goldens`.

## Releasing

The repository has one version, set in every package's `pubspec.yaml` (the
current value is `0.46.0`). A release bumps all of them together and tags
the green commit on `main`. [Release history, notes and
consumers](../release.md) describes the tooling.

### 0.25.1: hosts can turn the approve note off

- `AgentWorkbench.showApprovalNote`, `AgentChatPane.showApprovalNote` and
  `ApprovalBar.allowNote`, default on.
  A host whose backend does not carry a note on approve sets it to false, and
  the card no longer offers "Add note".

### 0.25.0: new chat look

- A live strip above the composer says what the agent does now (step, time,
  tokens, plan); Stop moves into it and the running composer is one row.
- An end-of-turn line (time worked, files changed, Review changes), thinking
  as its own collapsed line, command output as its last lines under the
  command, and consecutive edits as one card with the newest diff open.
- Long prompts fold at 8 lines, a sticky prompt shows when it scrolls off, and
  Jump to latest counts new items.
- Approvals show "1 of N" and take a note; a retry wait counts down.
- New optional host inputs: `RunWaiting.attempt`, `ApprovalDecision.reason`
  as an approval note, `TranscriptActions.onReviewChanges`,
  `TranscriptList.running`.
- At touch density the transcript's text actions and row headers take taps in
  a 44 dp area.

### 0.24.1: chat opens at its end, short screens, tap areas

- A chat opens on its last row. Before, the list could jump past its end and
  show an empty view for about half a second.
- On a short pane (a phone with the keyboard open) the composer keeps its whole
  button row, and the approval and question cards scroll as one.
- At touch density "Rewind from here", the x on a composer attachment and the
  context chips in a message take taps on at least 44 dp, and the crew chips
  over the whole height of their strip.

### 0.24.0: bb-ui 0.19.1, phone layout, context bars fixed

Phone layout (PR #81): the narrow chat header shows the title and the whole
status when they fit, else the context bar goes first, then the title is cut and
only "Waiting for you" and "Failed" keep their label (the other states shrink to
their mark); the composer's Steer/Queue is bb-ui's `Segmented` on touch and
Stop and Send sit on one row (wrapping when they do not fit), each in a 48 dp
touch area; the approval buttons keep their whole labels at 48 px (equal thirds
when they fit); a tool's own name is shown whole.

The kit moves to bb-ui `v0.18.0` (pinned by tag) and uses its widgets where
it had built the same thing by hand. Removed, with what to use instead:

| Removed | Use |
|---|---|
| `BbTheme.radii`, `BbRadii` | bb-ui's `Radii` (`Radii.md`, `Radii.ctl`, ...) |
| `BbTheme.motion`, `BbMotion` | bb-ui's `Motion` (`Motion.fast`, `Motion.ease`, ...); `KitMotion.standard.breathe` for the breathe loop |
| `SizeClassBuilder` | bb-ui's `AdaptiveLayout` (same `builder`; `sizeClassOf` stays) |

The workspace + menu is a bb-ui popover now: `AgentWorkspace` needs a
`Navigator` above it (as the composer's pick menus and the chat header
already do), the menu opens left-aligned under its + button, and Escape and a
tap outside close it as for any bb-ui popover. `ComposerGlyphs`' members are
`static final` (taken from bb-ui's `Ico`), so they are not const.

### bb-ui 0.19.1

The kit moves to bb-ui `v0.19.1` (pinned by tag, with the 0.18.0 changes
above in the same release) and uses its new controls where it had built the
same by hand. Removed, with what to use instead:

| Removed | Use |
|---|---|
| `ComposerPick` (`composer_pick.dart`) | bb-ui's `SelectButton` (`placeholder`, `menuHeader`, `detailOf`). The composer's model and workspace picks are `SelectButton`s whether or not a choice is selected; the title is the menu header and a choice's `detail` is the second line of its option (it was trailing text). |

Also changed, without public API changes: the Context pane's tabs are bb-ui's
`TabStrip` (underline tabs, one tab stop), the workspace dividers are
`ResizeHandle`s (they show a focus ring), the text answers of a question and of a
child question are `PlainField`s of two to eight (six) lines, the context meters
and the header's context bar are `ProgressBar`s, the chat's error line is a
compact `NoticeBanner`, and the chat's load failure, the workbench's empty list and the
context pane's empty state are `EmptyState`s. Text buttons in the context,
history and transcript widgets (Open, Undo, Review diff, Summary, Resume, Show messages) are `Button.quiet`s at `ControlSize.xs`, the compact form with the same small text as the rows beside them; by touch they keep a tap area 32 px tall. `KitTextButton` was internal (not exported) and is gone. Glyphs bb-ui now has
(panel-left, git-branch, bot, history, reply, ...) are taken from `Ico`.

Fixed: the context meter (Now tab, header) and the compaction timeline's bars
drew no fill, since the hand-built bar sized its fill with a widget that
collapsed. They are `ProgressBar`s now and show the fill; the changed goldens
(`context_meter_states`, `context_pane_*`) are the guard.

### 0.23.1: chat fixes

- The BubblePaw adapter reads message and tool-result content that is a list of
  blocks (host protocol 5 and later). Before, such a message ended the event
  stream with an error, so the chat showed "Something went wrong." and could
  miss live updates.
- `AgentChatPane` scrolls the approval and question cards when the pane is
  short, for example with a phone's keyboard open, and the composer keeps its
  focus when the height changes.

### 0.23.0: bb-ui 0.15.2

The kit moves to bb-ui `v0.15.2` (pinned by tag). The upgrade is additive:
bb-ui 0.15 attaches semantics identifiers to controls for `bb_agent`, adds
`BbParts`/`BbPart.tapPoint`, and adds interactive mobile swipe-back
(`MobileNavigationGesture`, `pageRoute`, `pushScreen`), with no breaking API or
golden changes. Also includes PR #75, which hides host-generated user messages
(`origin: generated`) from the BubblePaw transcript.

### 0.22.0: bb-ui 0.14

The kit moves to bb-ui `v0.14.0` (pinned by tag). bb-ui 0.12 controls take an
`Intent` instead of a callback; the kit's public API and callbacks are
unchanged, and each widget answers its own intents internally (see "Intents
inside the widgets" in [agent-kit.md](agent-kit.md)). The goldens are
unchanged. `bb_ui_testing` is a dev dependency of the chat widget tests, with a
control-inventory test.

### 0.21.1

The context meter's legend labels wrap within their run instead of
overflowing a narrow meter at large text sizes (found by BubblePaw-Desktop's
adaptive matrix at 480 px with 2x text). No API change.

### 0.21.0: bb-ui 0.9

bb-ui 0.9 builds its tokens from the unified BubbleBuffer language:

- Weights are `Weight.regular`, `strong`, `display` and `displayStrong`;
  0.8's `medium`, `semibold` and `bold` became `strong` (`displayStrong` for
  bold in the display face).
- `AppColors.onAccent` is `accentInk`; the palette's old `accentInk` (accent
  text) is `accentText`. `dart run bb_lints:migrate` makes both renames by
  type, so the two colours cannot swap.
- Token values follow the design repository, so text is heavier and spacing
  and control heights move slightly; the goldens are re-rendered. The wide
  crew scene is 20 px taller to fit.

Hosts move from 0.20 by running the migrate tool while still on 0.20 (bb-ui
0.8), then bumping both pins.

### 0.20.0: bb-ui 0.8

A breaking release for hosts:

- `BbTheme` and `BbThemeScope` take `density:` (bb-ui's `Density`, default
  pointer) instead of `formFactor:`; `BbTheme.spacing`, `sizeMedium` and
  `sizeExpanded` are gone (use `Space`, `SizeClass.mediumWidth` and
  `SizeClass.expandedWidth`). New getters: `metrics` and `touch`.
- `SizeClass` and `SizeClassScope` are bb-ui's, re-exported by `chat.dart`.
  `SizeClass.of`/`maybeOf` became `sizeClassOf(context)` (expanded without a
  builder); `isMedium` and `isExpanded` come from the `KitSizeClass` extension.
- `KitIcon.size` is an `IconSize`; `RailShowButton.size` is a `ControlSize`.
- Sizes follow the density (touch controls are 44 px) and spacing snaps to
  bb-ui's scale, so screens move by a few pixels.
- Hosts that set `formFactor: FormFactor.forWidth(w)` now set
  `density: Density.forPlatform(defaultTargetPlatform)` (or touch for a
  phone-sized test window) and keep layout decisions on `SizeClass`.

Applications update their pins and lockfiles when adopting a release. This
workspace ignores its generated `pubspec.lock`.

## CI

The workflows are the bb-ui repository's, in `.github/workflows`. `ci.yml` runs
formatting (with a patch artifact on failure), `dart analyze --fatal-infos` at
the workspace root (which also runs the `bb_lints` plugin; `flutter analyze` and
`dart analyze` with sub-directory arguments skip it), the package and gallery
tests (the `bb_ui` job includes `test/chat` and `test/chat_model`), the agent goldens (`agent kit goldens`), the raw-colour
check (`agent kit no raw colours`) and the pins job. `private-strings.yml` checks tracked files.
All jobs run on GitHub-hosted runners.
