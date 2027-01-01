---
menu: Testing
---
# Widget coverage, control inventory, resizing and test journeys

Add `bb_ui_testing` to a Flutter app with a Git dev dependency. Pin it to a
release tag (the same `v<version>` as `bb_ui`) or to a reviewed commit that
contains the package. It uses the Flutter SDK and
`flutter_test`, requires Dart 3.13.4 or another compatible 3.x release, and
can run with your app's existing `bb_ui` pin.

```yaml
dev_dependencies:
  flutter_test:
    sdk: flutter
  bb_ui_testing:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: v0.52.1 # or a reviewed commit
      path: packages/bb_ui_testing
```

Run `flutter pub get` in the app before using either tool.

## Widget coverage

```sh
flutter test --coverage
dart run bb_ui_testing:coverage \
  --lcov coverage/lcov.info --allow coverage-allowlist.txt \
  --json build/widget-coverage.json --md build/widget-coverage.md
```

The tool lists classes declared in Dart files under `lib/` that extend
`StatelessWidget`, `StatefulWidget`, or another widget class discovered in the
same scan. Use `--lib` to scan another source directory and `--private` to include
classes whose names start with `_`.

With `--lcov`, the tool counts a widget as covered when the current test run
hit an executable line in its `build` body. For a stateful widget, it looks
for a class extending `State<WidgetName>` and checks that class's `build`. If
the scan finds the state class but cannot find its `build` body, any executed
line in that state class body counts. The scan matches declared builds by source
line, so use a report generated from the same source revision. The per-widget
`hit` field records whether the scan found a positive line hit. LCOV mode uses
executed lines alone, so tests can find widgets by key, text, or other
properties.

### Source references

Omit `--lcov` to scan `test/` for references, or set another path with `--test`.
A widget is covered when its exact class name appears in a UTF-8 text file under
`test/`, including within a test description. To count golden files, pass
`--goldens FILE` with a JSON object that maps widget class names to PNG
basenames. You can give one basename or a list. A listed PNG found anywhere
under `test/` covers its widget.

```json
{
  "SearchPanel": "search_panel.png",
  "DeviceRow": ["device_row_light.png", "device_row_dark.png"]
}
```

### Reports and allowlists

The command prints a table and writes reports at the supplied `--json` and
`--md` paths. With no arguments it scans `lib/` and `test/` and uses
`coverage-allowlist.txt` if present. Use one widget name per line in the allowlist.
Blank lines and comments starting with `#` are ignored. If the default
`test/` directory is absent, the tool treats it as empty.

Exit code 1 means an uncovered widget needs a test or the allowlist has a stale
entry. Delete an entry when its widget gains coverage or leaves the scan. The
bb-ui test job collects LCOV for `packages/bb_ui`, checks its allowlist, and
publishes the LCOV file and both reports with the CI run.

## Control inventory

A view that shows one action on several controls, or look-alike controls for
different actions, is hard to read. `takeControlInventory` lists the
interactive bb_ui controls on stage in a pumped view, and
`expectDistinctControls` fails the test when they break one of four rules:

| Rule | Finding |
| --- | --- |
| `duplicate-action` | The same action is on two or more primary controls. |
| `look-alike` | Controls with different actions share a label, a tooltip or an icon. |
| `toggle-shadow` | A value control and a command control send the same Intent type (a toggle and a button for one state). |
| `identity-intent` | Two or more primary controls send unequal Intents of one type that hash by identity (no `==`), so the rules above cannot tell whether they are the same action. |

```dart
testWidgets('the settings view has no redundant controls', (tester) async {
  await tester.pumpWidget(const App());
  expectDistinctControls(
    takeControlInventory(tester, view: 'settings'),
    allowlist: 'test/control-allowlist.txt',
  );
});
```

Each bb_ui control that takes an `intent` reports it through a `ControlMark`
around what it builds, so the inventory needs no table of widgets. The
inventory records, per control, the action, whether it is a value control,
widget type, label, tooltip, icon, key, enabled state and region. The region
is the nearest tool rail, edge strip, sheet, menu, modal or command palette
above the control, and `body` otherwise. The command palette and menus
(context menus included) are secondary: they may repeat a primary control
without a finding. A control with no `intent`, or one hidden offstage, is not
listed.

Two Intents are the same action when they have the same runtime type and are
`==`. A payload Intent should have value equality, so that `OpenIntent(1)` on
two controls counts as one action and `OpenIntent(2)` as another. Extend
`ValueIntent` from `bb_ui` and list the fields in `props`; it supplies `==`
and `hashCode`:

```dart
class OpenIntent extends ValueIntent {
  const OpenIntent(this.id);
  final int id;
  @override
  List<Object?> get props => [id];
}
```

Without `==`, only the same const instance matches, so two controls that send
the same payload look like two actions and the duplicate goes unseen. The
`identity-intent` rule reports that: controls whose Intents are of one type,
unequal, and both use the identity `hashCode`. It reports an Intent type with
two different payloads too (a row per item), which is the sign the type needs
`ValueIntent`; allowlist it (`identity-intent OpenIntent`) only for an Intent
you cannot give equality. A `Run` is the same action when its `id` is, or
without an id when its function is; its type says nothing, so `toggle-shadow`
compares `Run`s by action. The report names a type's actions `Type` when all
its Intents are equal, otherwise `Type[n]`, or `Type(props: [...])` for a
`ValueIntent`.

`allowlist` names a text file with one `<rule> <action key or label>` entry per
line. Blank lines and comments (a `#` that starts a line or follows a space, and is
followed by a space) are ignored, so a label such as `#DE945F` still works. An
entry covers a finding of that rule that involves the action key, an Intent
type name (all actions of that type), or for `look-alike` the shared text or
icon name. Prefix an entry with `[view]` when one file serves several views:
it then applies to that view only. An entry that matches no finding is stale
and fails the test; delete it when the finding goes away.

The helper writes `<view>.json` and `<view>.md` to `build/control-inventory`
(set `reportDirectory`, or pass null to skip the files) before it fails.

## Resizing

`expectSurvivesResize` takes the page that is mounted and resizes it the way a
window edge is dragged: from 1600 px wide down to 320 and back in steps of 20,
and then through low windows (640 and 480 px high) at four widths. It is never
mounted again, so what the page loses on the way stays lost. The rules it stands
for are in [Layout](layout.md).

```dart
testWidgets('the main window survives a resize', (tester) async {
  await tester.pumpWidget(const App());
  final note = find.byType(EditableText);
  await tester.enterText(note, 'draft');
  await expectSurvivesResize(
    tester,
    keeps: {
      'the draft': () => tester.widget<EditableText>(note).controller.text,
    },
    returns: {'the open list': () => find.text('Projects').evaluate().length},
    reachable: {'Send': find.byKey(const ValueKey('send'))},
    arrangement: () => find.byKey(const ValueKey('rail')).evaluate().isNotEmpty,
  );
});
```

It fails on:

| What | When |
| --- | --- |
| An overflow or another exception | At any size, also during an animation. |
| `keeps` | A value differs from the one at the start, at any size. A reader that throws counts as lost. |
| `returns` | A value differs once the page has its first size again. For what may close while the window is narrow. |
| `reachable` | A control cannot be hit without scrolling, in a window of `usableFrom` (360x480) or larger. |
| The focus | It leaves the control that had it at the start. Turn it off with `keepsFocus: false` when that control may close. |
| `arrangement` | A value comes back while the window goes on in one direction: the layout jitters. |

The failure lists every distinct problem with the first size it was seen at and,
for an error, the widget and the line that made it. `findResizeProblems` returns
the same list instead of failing. Flutter reports an overflow once per widget,
so fix one and run again to see what else it hid.

Set the page up as a user leaves it: a field with text and the focus, a list
that is scrolled, the panes open. A page that is only shown can lose nothing.
Readers look for widgets with `skipOffstage: false` where a part may be closed.
Text that is cut off with an ellipsis is not a problem to this check, and it
does not change `Density`: run it once for each the app supports.

## Operating a running app

`bb_agent` lets an agent read, screenshot and operate a running debug or
profile build of an app, through the semantics tree. It is separate from the
tests above; use it to look at the real app.

Enable: call `await BbAgent.start()` first in `main()`, then run the app with
`BB_AGENT=<info file path>` in the environment or as a dart-define. Without
that the call does nothing, and it never runs in release mode. Then drive it
with the CLI, `dart packages/bb_agent/bin/bb.dart --info <file> <command>`:
`tree`, `tree --changed`, `find`, `tap`, `drag`, `scroll`, `type`, `key`,
`act`, `intent`, `back`, `submit`, `shot <file> [--node T]`, `wait`, `errors`,
`stats`, and `journey <file>` (below).
`key enter` is a raw key event; `submit` runs the focused field's text input
action, as Enter does with an IME. The package README has the full list and the
security model.

Editing the app's Dart code while it runs (debug builds): `bb attach --detach`
once, then loop edit, `bb reload` (ok + ms, or the compile errors), `bb tree
--changed` or `bb shot`; `bb restart` when state must reset. See the package
README, "Hot reload".

Ids. The stable id of a control is its Semantics `identifier`. Every bb_ui
control that takes an `intent` sets it: the control's `ValueKey<String>` when
it has one, else the Intent's type name. `tap`, `find`, `wait --id` and
`shot --node` take `#identifier`, a node id, or label text; the label is only
a fallback, and a label that matches several nodes is refused with the
candidates listed.

Custom-painted widgets. A canvas that paints and hit-tests its own content
is invisible to the tree. Wrap it in `BbParts(parts: [BbPart(identifier:,
label:, rect:, value:)], child: ...)` to publish named parts in the widget's
own coordinates. This is optional; a canvas without it stays operable by
screenshot and coordinates.

## Test journeys

Put a journey under your app's `test/` directory. Give it a `goal` and a list of
`steps`, each with one action.

```yaml
goal: Save a note
steps:
  - tap:
      key: new-note
  - type:
      find:
        key: note-editor
      text: "Pick up the keys"
  - tap:
      tooltip: Save
  - expect:
      find:
        text: Note saved
```

Use `loadJourneyFile` with a YAML or JSON file, or pass the equivalent Dart map
directly to `runJourney`. JSON uses the same keys and values. YAML supports
space-indented maps and lists, comments, plain and single-quoted strings,
JSON-style double-quoted strings, booleans, nulls, numbers, and inline JSON
objects and arrays. Indent nested lists under their keys. Use JSON for more
complex string escaping or structure.

Pump your app as in any widget test, then run the journey.

```dart
import 'package:bb_ui_testing/bb_ui_testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_app/app.dart';

void main() {
  testWidgets('save a note', (tester) async {
    await tester.pumpWidget(const App());
    final report = JourneyReport(
      path: 'build/journeys/report.json',
      screenshotDirectory: 'build/journeys/screenshots',
    );
    await runJourney(
      tester,
      loadJourneyFile('test/journeys/save_note.yaml'),
      report: report,
    );
    checkBudgets(report, 'test/journeys/budgets.json');
  });
}
```

Run it with `flutter test test/journeys_test.dart`. Reuse a report within a test
to collect multiple goals. Omit `screenshotDirectory` to skip PNGs and `path` to
keep the records in memory. Give test files that run in parallel distinct
output paths.

### Step reference

A finder is a map with exactly one string field. Use `key` for a
`ValueKey<String>`, `text` for exact widget text, `tooltip` for a tooltip
message, or `semanticsLabel` for an exact semantics label.

| Step | Value |
| --- | --- |
| `tap` | A finder for the target. |
| `longPress` | A finder for the target. |
| `type` | `find` for the editable target and `text` for the replacement string. |
| `scroll` | `find` for the target and `in` for the drag surface. Optional `dx` and `dy` are drag offsets in logical pixels, defaulting to `0` and `-200`. Optional `maxScrolls` defaults to `50`. Drags stop when the target is hit-testable. |
| `key` | A Flutter logical key name such as `Enter`, `Escape`, or `Arrow Down`. Case and spaces are ignored. |
| `back` | `null`. Dispatches the platform back request through the test binding. |
| `expect` | `find` for the target. Checks for at least one match. Set `present: false` to check for zero matches. |
| `wait` | A nonnegative integer in milliseconds. Advances the widget test clock. |

### Counts and reports

- `taps` counts taps and long presses.
- `textEntries` counts text entry steps.
- `scrolls` counts individual drag gestures, including those in an unsuccessful
  search. A target already within reach costs zero gestures.
- `keys` counts logical key presses and platform back requests.
- `menus` counts taps that leave a new onstage `OverlayEntry` after the widget
  tree settles. The driver compares entry identities from Flutter's debug
  `OverlayState` diagnostics before and after the tap. It considers mounted
  entries from the front of each onstage overlay through its first opaque
  entry. Standard route pushes insert entries too. One tap can add at most one
  menu, even if several entries appear. Long presses, changes within an
  existing entry such as inline menus and `OverlayPortal` content, and entries
  that disappear before settling are outside this count.

`expect` and `wait` add no actions. The total is the sum of `taps`,
`textEntries`, `scrolls`, and `keys`. Menu openings already contribute through
`taps`.

The JSON report has a `goals` array with a record for each run. Each record
contains `goal`, `counts`, `total`, `stepCount` (completed steps), and
`failedStep` (a one-based step number or `null`). The driver saves the record
when a step fails and propagates the failure. With screenshots enabled, it
captures a PNG after each attempted step.

### Budgets

Commit a JSON file with a `goals` map. Each goal can cap the total and
individual counts.

```json
{
  "goals": {
    "Save a note": {
      "total": 3,
      "taps": 2,
      "textEntries": 1,
      "scrolls": 0,
      "keys": 0,
      "menus": 1
    }
  }
}
```

`checkBudgets` fails if a goal has no budget or exceeds any of its limits. Each
overrun includes the goal, count, actual value, limit, and difference. To update
the budgets for the goals in the current report, run the test with
`BB_UI_UPDATE_BUDGETS=1` or pass `update: true` to `checkBudgets` in the test.
Run updates with `--concurrency=1` if multiple test files share the budget file.
Review the budget diff before committing it.

## Journeys against a running app

The journey files above also run against the real app, through `bb_agent`. Use
this for what a widget test cannot show: the real window, real plugins, real
timing.

```bash
dart run bb_agent:bb --info <info file> journey journeys/save_note.yaml \
  --report build/journeys/report.json --screenshots build/journeys/screenshots \
  --budgets journeys/budgets.json
```

The app must be a debug or profile build started with `BB_AGENT` set (see
"Operating a running app"). The command takes one or more files (it stops at the
first failure), reads them with the same `loadJourneyFile` parser, and runs each
step against the bridge. Exit code `0` means every journey passed, `1` a step
or a budget failed (the message names the goal, the step number and the step as
written), `2` a usage problem, an unreadable journey or a lost connection.
`--expect-timeout MS` (default 3000) is how long `expect` keeps looking.

The runner is pure Dart and lives in `bb_agent` (`journey_run.dart`); the parser,
the report records and the budget check it shares with `runJourney` are in
`package:bb_ui_testing/journey_core.dart`, a second library of `bb_ui_testing`
that imports no Flutter, so the command-line tool can load it on the plain Dart
VM. `bb_ui_testing.dart` exports what it did before.

### How steps map

Each step reads the semantics tree (`tree --json`) before it acts, finds its
node and uses the node's id. Matching is exact and case-sensitive.

| Finder | Matches the node whose |
| --- | --- |
| `key` | Semantics `identifier` equals the key. A bb_ui control sets it from its `ValueKey<String>`, else from its Intent type name; a plain widget needs `Semantics(identifier:)`. |
| `text` | label, one line of a multi-line label, or value equals the text (a merged button label, a text field's content). |
| `semanticsLabel` | label equals the text. |
| `tooltip` | semantics tooltip equals the text (`Semantics(tooltip:)`, Flutter's `Tooltip`). A bb_ui `AppTooltip` draws its text outside the semantics tree; the button's label is usually the same text, so use `semanticsLabel` or `key`. |

A finder that matches nothing fails the step. With several matches a step first
prefers nodes that can be tapped (or text fields, for `type`); if more than one
remains it fails and lists them. Two nodes with one rect, label and identifier
count as one. Nothing is guessed.

| Step | Against the app |
| --- | --- |
| `tap`, `longPress` | `tap <id>` / `tap <id> --long`. |
| `type` | `tap <id>` to focus the field (not counted), then `type --replace`. |
| `scroll` | A mouse wheel by `(-dx, -dy)` at the `in` node (desktop scrollables ignore a mouse drag), repeated until a `find` node's centre lies inside the `in` node's rect or `maxScrolls` is spent. Each wheel step counts as a scroll. |
| `key` | `key <chord>`: Flutter key names as in the test driver (`Enter`, `Escape`, `Arrow Down` or `ArrowDown`), also chords such as `ctrl+s`. |
| `back` | `back`: the navigator pops. On the root route the platform back asks the app to exit. |
| `expect` | Reads the tree until the condition holds or the timeout passes. |
| `wait` | Waits that many milliseconds. |

Counts follow the test driver: taps, text entries, scrolls and keys, with
`back` as a key and `expect` and `wait` free. `menus` is an approximation: a
tap counts as a menu when a new route scope (`scopesRoute`) is in the tree
afterwards, which covers pushed routes, dialogs and Flutter's popup menus; an
overlay that publishes no route scope is not counted.

The report is the `JourneyReport` JSON (`goals` with `goal`, `counts`, `total`,
`stepCount`, `failedStep`), saved after each journey and on a failure.
`--screenshots` writes a PNG with `shot` after every attempted step, named like
the test driver's (`<run>-<goal>-step-<n>.png`). `--budgets` runs the budget
check of "Budgets" against the same report; `--update-budgets` stores the counts
instead (as `BB_UI_UPDATE_BUDGETS` does).

### Running it in CI on Windows

A GitHub-hosted `windows-latest` runner has a desktop session, so the app runs
there like on a PC. The `journeys-windows` job of this repo's `ci.yml` does it
for `packages/bb_agent/example`:

1. `flutter pub get`, then `flutter build windows --debug` in the app directory.
   On a clean build directory the install step can fail on a missing
   `build\native_assets\windows`; create the folder and build again.
2. `tool/launch_windows.ps1 -Exe <app.exe> -Info <info file>` starts the app
   minimized and not activated, and prints its PID. Wait for the info file.
3. `dart run bb_agent:bb --info <info file> journey ...` from the app directory.
   The job fails when a journey or a budget fails.
4. Upload the report and screenshots with `actions/upload-artifact` (also on
   failure), and stop the app by its PID with `Stop-Process -Id <pid>`.

On a failure the job prints `tree` and `errors` first, which show what the app
looked like.
