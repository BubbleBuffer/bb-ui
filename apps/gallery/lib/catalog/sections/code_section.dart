import 'package:bb_ui/bb_ui.dart';
import 'package:bb_ui/code_editor.dart';
import 'package:bb_ui/code_languages.dart';
import 'package:flutter/widgets.dart';

import '../catalog_model.dart';
import '../catalog_tokens.dart';

const _source = r'''
/// The pages of a notebook, read once and kept.
class Notebook<T extends Page> with Logs {
  Notebook(this.path, {this.limit = 0x40});

  final String path;
  final int limit;
  final List<T> _pages = [];

  Future<List<T>> read() async {
    final lines = await File('$path/pages.txt').readAsLines();
    for (final line in lines.take(limit)) {
      if (line.isEmpty) continue; // nothing written
      _pages.add(parse(line) ?? (throw FormatException("No: $line")));
    }
    return _pages;
  }
}
''';

const _marks = [
  CodeMark.changed(6),
  CodeMark.error(10, "'File' isn't defined."),
  CodeMark.warning(13, 'This can be a loop of its own.'),
];

Widget _view({List<CodeMark> marks = const [], bool wrap = false}) => Stage(
  width: wrap ? Sample.wideFrame : Widths.palette,
  height: Sample.wideFrame,
  child: CodeLanguages(
    languages: [Languages.dart],
    child: CodeView(
      _source,
      title: 'lib/notebook.dart',
      marks: marks,
      wrap: wrap,
    ),
  ),
);

class _Editor extends StatefulWidget {
  const _Editor();

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _code = CodeEditorController(text: _source);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stage(
    width: Widths.palette,
    height: Sample.wideFrame,
    child: CodeLanguages(
      languages: [Languages.dart],
      child: CodeEditor(
        controller: _code,
        title: 'lib/notebook.dart',
        marks: _marks,
        suggest: (query) => [
          for (final name in const ['limit', 'line', 'lines', 'path', 'parse'])
            if (query.word.isNotEmpty && name.startsWith(query.word))
              CodeSuggestion(name),
        ],
      ),
    ),
  );
}

Example _text(CodeLanguage language, String code) => Example(
  language.name,
  Builder(
    builder: (context) => DecoratedBox(
      decoration: BlockDecoration(
        color: context.colors.bgSecondary,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        child: CodeText(code, language: language),
      ),
    ),
  ),
);

final codeSection = CatalogSection('code', 'Code', [
  CatalogEntry(
    'CodeView',
    (context, _) => Examples([
      Example('Marked lines', _view(marks: _marks)),
      Example('Wrapped', _view(wrap: true)),
    ]),
    also: const ['CodeLanguages'],
    summary:
        'A file with line numbers and colours to read, search and copy from, '
        'with errors, warnings and changes at their lines.',
  ),
  CatalogEntry(
    'CodeEditor',
    (context, _) => const Examples([Example('Marked lines', _Editor())]),
    summary:
        'A file to write in: colours, undo, indents, brackets, comments, '
        'replacing, errors at their lines and suggestions from the app.',
  ),
  CatalogEntry(
    'CodeText',
    (context, _) => Examples([
      _text(
        Languages.rust,
        "/// Opens the page.\npub fn open<'a>(at: &'a str) -> Option<u8> {\n"
        '    let n = at.len() as u8; // short\n    Some(n + 0x1f)\n}',
      ),
      _text(
        Languages.python,
        '@cached\ndef total(rows: list) -> int:\n    """All of them."""\n'
        '    return sum(r.count for r in rows if r)',
      ),
      _text(
        Languages.json,
        '{\n  "name": "notebook",\n  "pages": 42,\n  "open": true\n}',
      ),
      _text(
        Languages.shell,
        '# Every page\nfor page in "\$HOME"/pages/*.txt; do\n'
        '  wc -l "\$page" | sort\ndone',
      ),
      _text(
        Languages.html,
        '<!-- The cover -->\n<a href="#one" class="cover">\n  Page &amp; ink\n'
        '</a>',
      ),
    ]),
    summary:
        'A piece of code in the colours of its language. Text that grows is '
        'coloured again only where it changed.',
  ),
]);
