# bb_files

One way to pick and save files on Windows, Linux, Android and in a browser. The
contents cross the boundary, not paths: a browser has none.

The app's start file hands the system's dialogs in, and the rest of the app
takes a `Files`:

```dart
import 'package:bb_files/system.dart';

void main() => runApp(MyApp(files: systemFiles));
```

```dart
import 'package:bb_files/bb_files.dart';

const notes = FileKind('Notes', ['md', 'markdown']);

final file = await files.pick(kinds: [notes], confirm: 'Import');
if (file != null) import(file.name, await file.readAll());

final saved = await files.save('plan.md', bytes, kind: notes);
if (saved != null) show('Saved ${saved.path ?? 'plan.md'}');
```

- **Cancelled** is null, or an empty list from `pickMany`.
- **Failed** is a `FilesException`, from the dialog, a read or a write. Its
  `message` is for the person, its `cause` for the log. `toString()` has both.
- **A picked file** has `name`, `size` when known, `readAll()`, `openRead()` for
  big files, and a `path` where there is one, so a native library can read a
  huge file itself. On Android that is a copy in the app's cache.
- **A failed save** leaves nothing behind, and a file that was there keeps its
  contents. `SavedFile.path` is null on Android and in a browser.
- **`pickFolder` is null** on Android and in a browser. Leave the control out.

| | Windows, Linux | Android | Browser |
|---|---|---|---|
| Pick, save | yes | yes | yes; save downloads |
| Path of a picked file | yes | a copy in the cache | no |
| Path of a saved file | yes | no | no |
| Folder | yes | no | no |
| `confirm` label | yes | no | no |

## Tests

`FakeFiles` from `package:bb_files/testing.dart` answers with what the test sets
(`picked`, `folder`, `saveAs`, `error`) and keeps what was saved in `saved`.

## Plugins

`file_selector_windows`, `file_selector_linux` and `android_file_picker`: each
builds for its own system only, so a desktop build carries no phone code. An app
needs no plugin of its own for this and should drop `file_selector` and
`file_picker`. The browser half uses `package:web` alone, without a plugin or
Flutter's web engine.
