# bb_app

What an app needs besides its UI, so apps stop keeping their own copies. No
widgets, no plugins and no `dart:io`: the app brings the sensor, the home folder
and the storage. It does not import `bb_ui`, and `bb_ui` does not import it.

```yaml
dependencies:
  bb_app:
    git:
      url: https://github.com/BubbleBuffer/bb-ui
      ref: <the tag bb_ui is pinned to>
      path: packages/bb_app
```

| Library | Holds |
| --- | --- |
| `package:bb_app/bb_app.dart` | Redaction, `LogBuffer`, `ShakeDetector`. Pure Dart. |
| `package:bb_app/error_hooks.dart` | `installErrorHooks`. Needs Flutter. |

```dart
final log = LogBuffer(home: homeFolder, sink: (line) => print(line.text));

void main() {
  installErrorHooks(log.addError);
  log.addSecret(token); // hidden in every line from now on
  log.add('opened $url');
  runApp(const App());
}
```

## Redaction

`redactText` cleans free text and `redactField` a named value, with nested maps
and lists. `LogBuffer` runs them on the way in. They replace, with `[redacted]`:

- registered literal secrets of 4 or more characters. Shorter ones are ignored,
  since hiding every `a` would ruin the text; debug builds assert;
- user name and password in a URL, and sensitive URL parameters;
- the rest of an `Authorization` line, whatever the scheme; Bearer values
  elsewhere; pairing keys;
- `name=value`, `name: value`, `--name value` and JSON pairs whose name is
  sensitive (`isSensitiveName`): password, token, secret, key, code, cookie and
  the like, however it is spelled (`passWord`, `to_ken`, `SSHKey`, `key2`);
- hex runs of 64 or more characters.

What stays although its name looks sensitive:

- a number of up to three digits under a `code` (`exit code: 3`,
  `status_code=404`), since pairing codes are longer. Not under a `keycode`;
- `keyboard` and `keyframe`, written as one word and not in a URL. There every
  parameter with `key` in its name is hidden.

Other opaque runs of 40 or more characters become `[redacted-blob]`. That takes
long paths and full Git hashes too. `keepPaths: true`, for stack traces and file
lists, keeps the paths; `LogBuffer` takes it too. The home folder shows as `~`.

It would rather take too much, and is a net, not a reason to log a secret.

## Shake

`ShakeDetector.add` takes accelerometer samples in m/s², gravity included, and
returns true on a shake: three jolts of 2.7 g within a second, then two seconds
of rest. `thresholdG` changes the force. Sample every 20 ms or so. Call `reset`
while a shake should not count.
