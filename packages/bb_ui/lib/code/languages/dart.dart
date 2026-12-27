import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _inserted = [
  escape,
  Rule(r'\$\{', CodeToken.keyword, to: 'inserted'),
  Rule(r'\$[A-Za-z_]\w*', CodeToken.property),
];

final List<Rule> _code = [
  lineComment,
  blockComment,
  Rule(
    "r('''|\"\"\")",
    CodeToken.string,
    to: 'raw',
    until: (_, quote) => quote,
  ),
  const Rule("r'[^']*'?|r\"[^\"]*\"?", CodeToken.string),
  const Rule("'''", CodeToken.string, to: 'long'),
  const Rule('"""', CodeToken.string, to: 'longDouble'),
  const Rule("'", CodeToken.string, to: 'short'),
  const Rule('"', CodeToken.string, to: 'shortDouble'),
  const Rule(r'@[A-Za-z_][\w.]*', CodeToken.meta),
  number,
  words(
    keywords:
        'abstract as assert async await base break case catch class const '
        'continue covariant default deferred do dynamic else enum export '
        'extends extension external factory final finally for get hide if '
        'implements import in interface is late library mixin new on operator '
        'part required rethrow return sealed set show static super switch sync '
        'this throw try typedef var void when while with yield',
    types: 'int double num bool',
    constants: 'true false null',
  ),
];

final CodeLanguage dart = Grammar(
  'Dart',
  aliases: const ['dart'],
  typing: const CodeTyping(comment: '//'),
  {
    'root': Mode(_code),
    'comment': comment(nested: true),
    'raw': Mode(const [], token: CodeToken.string, end: End.text),
    'long': text("'''", inside: _inserted),
    'longDouble': text('"""', inside: _inserted),
    'short': text("'", line: true, inside: _inserted),
    'shortDouble': text('"', line: true, inside: _inserted),
    'inserted': inserted(_code),
  },
);
