# AssistantProse

The assistant's message text, drawn by a `MarkdownRenderer`. The default renderer is `LeanMarkdownRenderer` (in `markdown.dart`); its inline text is drawn by `MarkdownText`. This sheet covers `AssistantProse`, `MarkdownText`, `MarkdownRenderer` and `LeanMarkdownRenderer`.

```dart
import 'package:bb_ui/chat.dart';
```

## Demo

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="shots/assistant_prose-dark.png">
  <img alt="Two short paragraphs, a bullet list with inline code and bold text, and a rust code block" src="shots/assistant_prose-light.png">
</picture>

*Default renderer: a prose message with paragraphs, a bullet list, inline code, bold text and a fenced block. The gallery takes this as the second `AssistantProse` in the Components scene; the first is the copy inside the transcript list.*

## Parameters

**AssistantProse**

| Parameter | Type | Notes |
|---|---|---|
| `message` | `AssistantMessage` | Required, positional. Its `markdown` is rendered; its `streaming` flag is passed to the renderer. |
| `renderer` | `MarkdownRenderer` | Default `LeanMarkdownRenderer()`. A host can pass its own renderer for tables or images. |
| `onLinkTap` | `ValueChanged<String>?` | Called with the target of a tapped `[label](target)` link. Without it, links are drawn but do not respond to taps. |
| `onPathTap` | `void Function(String path, int? line)?` | Called when inline code that is a file path is pressed. Set on `TranscriptActions` in a transcript. Without it inline code looks and acts as before. |

**MarkdownText** (inline runs of one block)

| Parameter | Type | Notes |
|---|---|---|
| `text` | `String` | Required, positional. Inline markdown: `code`, `**bold**`, `*italic*`, `[link](target)`, and backslash escapes. |
| `style` | `TextStyle` | Required. The base style of the paragraph. |
| `onLinkTap` | `ValueChanged<String>?` | As above. |
| `onPathTap` | `void Function(String path, int? line)?` | As above; defaults to the enclosing `PathTapScope`, which `AssistantProse` adds. |

**LeanMarkdownRenderer**: supports paragraphs, headings, bullet and numbered lists (nested by two-space indent, levels 0 to 3), block quotes, fenced code, horizontal rules, and the inline forms above. Headings of level 1 and 2 use `typeScale.h3`; deeper headings use bold body text. The `streaming` argument is accepted but not used; an unclosed fence runs to the end of the text (`parseMarkdownBlocks`).

**File paths in inline code**: `parseFilePath` reads an inline code span as `(path, line)` or null. A path has no spaces unless it starts with a drive (`C:\`) or `/`; it contains `/` or `\`, or is a bare name with a known code or text extension (`main.dart`, `README.md`). `:12` or `:12:5` at the end gives the line. URL schemes are rejected; a relative path with a separator needs an extension in its last part, a trailing separator, or a `./`, `../` or `~/` start; `/api/users` counts only with an extension or a trailing separator. When `onPathTap` is set, a path becomes a link (`Pressable` with hand cursor, link semantics, keyboard Enter) with an underline on hover and focus; its look otherwise stays, and fenced code blocks are unchanged.

## Theme roles

- `MarkdownText`: `accentInk` (link text and underline), `codeBackground` and `codeInk` (inline code), `radii.sm` (inline code corners).
- Blocks in `LeanMarkdownRenderer`: `typeScale.body` and `ink` (paragraphs), `typeScale.h3` (headings 1 and 2), `thread` (quote rule), `muted` (quote text), `faint` (list markers), `seam` (horizontal rule). Code blocks use `CodeBlock`.

## Size classes

Does not read the size class. Text wraps to the width the transcript list gives it. Lists are indented by `6 + level × 18` px.

## Accessibility

Links are tappable text spans (`TapGestureRecognizer`) with no Semantics label and no keyboard handling. A path with `onPathTap` is a focusable `Pressable` link: its semantics label is its code text, it is reachable with Tab and activated with Enter, and screen readers hear it as a link.

## Gallery and tests

- Gallery scene: Components. Specimen "Assistant prose (default markdown renderer)" in `TranscriptSpecimens` (`apps/agent_gallery/lib/components/transcript.dart`).
- Golden: `apps/agent_gallery/test/component_shots_test.dart` writes `assistant_prose`, which takes the second `AssistantProse` in the scene (light and dark).
- Other tests, in `packages/bb_ui/test/chat/transcript/transcript_test.dart`:
  - "splits blocks" (line 25), "an open fence runs to the end" (37), "numbered lists, headings and quotes" (42), and "inline runs" (49), which test the parser;
  - "the default renderer draws prose and a code block" (58);
  - "a link calls back" (73).
- Transcript goldens in `packages/bb_ui/test/chat/goldens/transcript_turn_*.png` and `transcript_states_*.png`.
