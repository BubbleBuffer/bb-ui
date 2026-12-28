import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _values = [
  Rule(r'\$\(\(?', CodeToken.keyword, to: 'command'),
  Rule(r'\$\{[^}]*\}?|\$[A-Za-z_]\w*|\$[@#?$!*\d-]', CodeToken.property),
];

final List<Rule> _code = [
  const Rule(r'^#.*|\s#.*', CodeToken.comment),
  // No heredocs: a text for the input, and a shift in arithmetic.
  const Rule(r'<<<|\d\s*<<', CodeToken.plain),
  Rule(
    r'''<<-?\s*["'\\]?([A-Za-z_]\w*)["']?''',
    CodeToken.string,
    to: 'here',
    until: (_, word) => word,
    nextLine: true,
  ),
  const Rule(r'\\.', CodeToken.number),
  ..._values,
  const Rule("'", CodeToken.string, to: 'raw'),
  const Rule('"', CodeToken.string, to: 'text'),
  const Rule(r'\s--?[A-Za-z][\w-]*', CodeToken.meta),
  const Rule(r'[A-Za-z_]\w*(?=\+?=)', CodeToken.property),
  const Rule(r'\d+(?![\w.-])', CodeToken.number),
  words(
    keywords:
        'if then elif else fi for while until do done case esac in function '
        'select return exit break continue local export readonly declare '
        'typeset unset set shift trap source eval exec time',
    constants: 'true false',
    functions:
        'alias awk basename cat cd chmod chown cp curl cut date dirname echo '
        'env find git grep head kill ln ls mkdir mktemp mv printf ps pwd read '
        'rm rmdir sed sleep sort ssh sudo tail tar tee test touch tr uniq wait '
        'wc wget which xargs',
    pattern: r'[A-Za-z_\u0080-\uffff][\w./\u0080-\uffff-]*',
  ),
];

final CodeLanguage shell = Grammar(
  'Shell',
  aliases: const [
    'shell', 'sh', 'bash', 'zsh', 'ksh', 'console', 'shellscript', //
    'bashrc', 'zshrc', 'profile',
  ],
  typing: const CodeTyping(
    comment: '#',
    quotes: '"\'`',
    indentAfter: r'\b(then|do|else)$',
  ),
  {
    'root': Mode(_code),
    'here': Mode(const [], token: CodeToken.string, end: End.line),
    'raw': text("'"),
    'text': text('"', inside: const [escape, ..._values]),
    'command': Mode([
      const Rule(r'\(', CodeToken.plain, to: 'group'),
      const Rule(r'\)\)?', CodeToken.keyword, back: true),
      ..._code,
    ]),
    'group': Mode([
      const Rule(r'\(', CodeToken.plain, to: 'group'),
      const Rule(r'\)', CodeToken.plain, back: true),
      ..._code,
    ]),
  },
);
