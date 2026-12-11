# Widget coverage, control inventory and test journeys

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
      ref: v0.15.0 # or a reviewed commit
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
you cannot give equality. The Intents bb_ui's own widgets send to themselves
(`LocalIntent`) are left out of this rule. The report names a type's actions `Type` when all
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

## Operating a running app

`bb_agent` lets an agent read, screenshot and operate a running debug or
profile build of an app, through the semantics tree. It is separate from the
tests above; use it to look at the real app.

Enable: call `await BbAgent.start()` first in `main()`, then run the app with
`BB_AGENT=<info file path>` in the environment or as a dart-define. Without
that the call does nothing, and it never runs in release mode. Then drive it
with the CLI, `dart packages/bb_agent/bin/bb.dart --info <file> <command>`:
`tree`, `tree --changed`, `find`, `tap`, `drag`, `scroll`, `type`, `key`,
`act`, `intent`, `submit`, `shot <file> [--node T]`, `wait`, `errors`, `stats`.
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
