# Code

`package:bb_ui/code.dart` colours and shows code. `bb_ui.dart` does not export
it, and it does not hold the languages: those are in
`package:bb_ui/code_languages.dart`. An app carries only the ones it names.

```dart
import 'package:bb_ui/code.dart';
import 'package:bb_ui/code_languages.dart';

CodeLanguages(
  languages: [Languages.dart, Languages.rust, Languages.json],
  child: app,
)
```

Below a `CodeLanguages`, `CodeBlock`, `DiffView` and `CodeView` are coloured. A
`CodeBlock` goes by the word after its fence, the other two by the file's ending.
A language that is not there, or a name nobody knows, gives plain code. Without a
`CodeLanguages` all three are plain.

## CodeView

```dart
CodeView(
  source,
  title: 'lib/main.dart',
  marks: const [
    CodeMark.error(12, "Expected to find ';'."),
    CodeMark.changed(14),
  ],
)
```

It fills the height it gets.

| Parameter | What it does |
|---|---|
| `title` | The file's name, above the code. Its ending picks the language. |
| `language` | The language, when the title does not tell. |
| `marks` | Errors, warnings and changed lines. A message stands below its line. |
| `wrap` | Whether long lines start out wrapped. The person can switch it. |
| `toolbar` | `false` leaves the bar out, for an app with buttons of its own. |
| `controller` | A `CodeViewController`: the selection, `copy`, `find`, `findNext`, `goToLine`, `openFind`, `openGoToLine`. |

Marks count lines from 1, as people do. `CodePosition` counts from 0.

| Key | What it does |
|---|---|
| Ctrl+F, Cmd+F | Search. Enter and Shift+Enter, or F3 and Shift+F3, go on and back. |
| Ctrl+G | Go to a line. Cmd+G is the next place found. |
| F8, Shift+F8 | The next and the previous error or warning; changes when there are none. |
| Arrows, Page Up and Down, Home, End | Move the code. With Shift they select. |
| Ctrl+A, Ctrl+C | Select all, copy. |
| Tab | On to the next control. |

By touch a long press selects a word, with handles to pull. Copied code never has
line numbers.

### Long files

Only the rows on screen exist, and only their lines are coloured. After a jump
far down, the colours come from the lines just above until the rest is read, a
few milliseconds at a time. A line of more than 2,000 characters goes on in
further rows, and one of more than 10,000 is plain.

Characters that draw nothing or turn the reading direction are shown as `�`, so
that no code can look like other code. They are copied as they are.

## CodeText

One coloured text without line numbers, for a place of your own. While the text
grows, only the lines that changed are coloured again.

## Colours

A language gives each piece of the text a `CodeToken`: `keyword`, `string`,
`comment` and so on. `CodeColors.of(colors, background: ...)` gives each token its
colour from the theme's palette, moved towards the text's ink where the contrast
with the background would be less than 4.5 to 1. So a tinted line has colours of
its own.

## A language of your own

`CodeLanguage` has a name, further names, and `color()`, which gives a
`CodeColoring`: it takes lines and returns their runs. The runs of a line cover
all of it, in order; it must not throw, whatever the text is.

The kit's own languages are tables of rules on one engine in `lib/code/languages/`.
A new one there is a table too: rules in the order they are tried, and modes for
what goes over several lines, such as comments and texts.
`test/code/code_language_test.dart` checks each language with whole and with broken
code, so it needs a sample in `test/code/samples.dart`.
