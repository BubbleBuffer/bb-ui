# bb_agent

A debug bridge that lets an AI agent see and operate a running Flutter app (a
"DOM" for Flutter), plus a command-line client. Released with bb_ui 0.16.0; hot reload since 0.2.0 (bb_ui 0.15.1); journeys since 0.3.0.

## Enable

```dart
Future<void> main() async {
  await BbAgent.start(); // no-op unless enabled
  runApp(const MyApp());
}
```

Enabled only when the `BB_AGENT` dart-define or environment variable is set;
its value is the path of a JSON info file the bridge writes (`port`, `token`,
`pid`, `url`). `1` picks a file in the temp directory. Never active in release
mode unless `start(allowRelease: true)`. Wrap `main`'s body in `BbAgent.run(...)`
to capture `print` output as well as framework errors.

Semantics are forced on while the bridge runs (`BB_AGENT_SEMANTICS=0` turns
that off). While the bridge is enabled, `keepAlive` (default) declares the app
resumed again whenever the window is minimized or hidden, so frames keep flowing.

## Commands

`dart bin/bb.dart --info <file> <command>` (pure Dart, or
`dart run bb_agent:bb`; run `pub get` first; `BB_AGENT_INFO` can replace
`--info`):

```
tree [--json] [--full] [--changed]  [id] role "label" @x,y WxH flags intent=Name {actions}
find <text|#identifier>     match identifier / label / value / hint / tooltip / intent
tap <id|#identifier|label|x,y> [--double|--long|--secondary] [--index N]
drag <p> <p> ... [--ms N]   p = node id or x,y; real pointer events
scroll <p> <dx> <dy>        type <text> [--replace]      key ctrl+shift+s
act <id> <semantics-action> intent <IntentTypeName>
shot <file.png> [--node T] PNG from the layer tree, whole view or one node
wait [--idle] [--label T] [--id IDENT] [--role R] [--gone] [--timeout MS]
errors   stats              framework errors/prints, frame timings since last call
submit                      the focused field's text input action (done/go/search/
                            newline), as Enter does with an IME; `key enter` is raw
back                        the platform back: the navigator pops (on the root route
                            the app is asked to exit)
journey <file>... [--report F] [--screenshots D] [--budgets F]
                            run journey files against the app (below)
attach [--detach] [--app-dir D] [--target F]   hot reload daemon (below)
reload   restart   detach   hot reload / hot restart / stop the daemon
```

A tap hovers first and lets one frame pass before the pointer goes down, so rows
that rebuild on hover still receive it. A `BbPart` may give a `tapPoint` for
concave shapes; `tap #id` presses there instead of the centre.

## Hot reload

Debug builds only (release has no VM service; the commands say so). In debug the
bridge writes the Dart VM service URI into the info file (`vmService`). `bb attach`
runs `flutter attach -d windows --debug-url <uri> --machine` as a child (the flutter
tool owns the incremental compile) and serves `reload`/`restart` over loopback
with its own token, in a file `<info>.attach.json`. Run it from the app directory
(or `--app-dir`); the flutter tool must be on PATH or named by `--flutter` /
`BB_FLUTTER`. Keep it running as a background task, or use `--detach`.

```
bb attach --detach          # once
# edit Dart source
bb reload                   # reload ok 230 ms   (or the compile errors, exit 1)
bb tree --changed           # what the edit changed
bb restart                  # full restart when state must reset
bb detach
```

Neither command takes focus or opens a window: the attach daemon and the flutter
tool run without one, and the app stays minimized as the launcher started it.

Coordinates are logical pixels. A control with a bb_ui `ControlMark` shows its
Intent type and whether it is enabled; `intent` runs that Intent through
`Actions` from the control's own context.

## Journeys

`bb journey <file>...` runs the journey files of `bb_ui_testing` (`goal` and
`steps` of `tap`, `longPress`, `type`, `scroll`, `key`, `back`, `expect`,
`wait`) against the running app, with the same counts, JSON report and
screenshots, and the same budgets file. Exit code 0 passed, 1 a step or budget
failed (the message names the step), 2 usage or connection error. The step
mapping, the counts and the limits are in `docs/testing.md`, "Journeys against a
running app". The runner needs the package config (`dart run bb_agent:bb`, or
run `pub get` first). It reads journey files with a generated copy of
`bb_ui_testing`'s Flutter-free parser (`scripts/sync-shared-sources.sh`), so
`bb_agent` and `bb_ui_testing` can both be pinned by the same tag.

```bash
dart run bb_agent:bb --info "$INFO" journey journeys/smoke.yaml \
  --report build/journeys/report.json --screenshots build/journeys/screenshots
```

GitHub Actions on `windows-latest` (the repo's `journeys-windows` job runs
`example/journeys/smoke.yaml` this way):

```yaml
- run: flutter pub get
- working-directory: app
  shell: pwsh
  run: flutter build windows --debug   # if install fails on build\native_assets\windows, create it and rebuild
- shell: pwsh
  run: |
    $info = Join-Path $env:RUNNER_TEMP 'bb_agent.json'
    $procId = & path\to\bb_agent\tool\launch_windows.ps1 -Exe app\build\windows\x64\runner\Debug\app.exe -Info $info
    "BB_APP_PID=$procId" >> $env:GITHUB_ENV
    "BB_INFO=$info" >> $env:GITHUB_ENV
    while (-not (Test-Path $info)) { Start-Sleep -Milliseconds 500 }
- working-directory: app
  shell: pwsh
  run: dart run bb_agent:bb --info $env:BB_INFO journey journeys/smoke.yaml --report build/journeys/report.json --screenshots build/journeys/screenshots
- if: always()
  shell: pwsh
  run: Stop-Process -Id $env:BB_APP_PID -ErrorAction SilentlyContinue
- if: ${{ !cancelled() }}
  uses: actions/upload-artifact@v4   # pin by SHA
  with: { name: journeys, path: app/build/journeys }
```

## Security model

Binds 127.0.0.1 on a random port. Every request needs the random 192-bit token
(`x-bb-token`); requests with an `Origin` header or a non-loopback `Host` are
refused (browser and DNS-rebinding). The info file holds the token, so it is as
private as its directory. It can synthesize any input in the app: use it in
debug and profile builds only.

## Limits

Only what the semantics tree exposes is visible by id; a custom-painted canvas
can publish its parts with bb_ui's optional `BbParts`; without it a canvas is
operable by screenshot plus coordinates only. Node ids are stable while a node
lives and change when it is rebuilt: look up by label when in doubt. A drag
loses the touch slop at its start, as a real one does. Not for web.

## Windows without taking focus

`tool/launch_windows.ps1` starts the app with `SW_SHOWMINNOACTIVE`: the
Flutter runner's first `ShowWindow` then uses that, so the window is minimized
and never activated.

Build with `flutter build windows --debug`. On a clean build directory its
install step can fail on a missing `build\native_assets\windows`; create that
folder and build again. The example's `windows/CMakeLists.txt` honours
`BB_WIN_SDK`; only as a fallback, on a machine whose newest Windows SDK is
incomplete (MSB8037) and `flutter build windows` fails, configure by hand with `cmake -S windows -B build/windows/x64 -G
"Visual Studio 17 2022" -A "x64,version=10.0.22621.0"`, then `cmake --build
build/windows/x64 --config Debug --target INSTALL`.

Stable ids: a bb_ui control's Semantics `identifier` is its `ValueKey<String>`
or else its Intent type name; use `#identifier` over labels.
