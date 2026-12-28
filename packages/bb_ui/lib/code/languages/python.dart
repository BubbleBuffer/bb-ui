import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _format = [
  escape,
  Rule(r'\{\{|\}\}', CodeToken.string),
  Rule(r'\{', CodeToken.keyword, to: 'inserted'),
];

const _formatted = '(?:[fF][rR]?|[rR][fF])';
const _prefix = '(?:[bB][rR]?|[rR][bB]?|[uU])?';

final List<Rule> _code = [
  const Rule('#.*', CodeToken.comment),
  const Rule("$_formatted'''", CodeToken.string, to: 'longFormat'),
  const Rule('$_formatted"""', CodeToken.string, to: 'longDoubleFormat'),
  const Rule("$_formatted'", CodeToken.string, to: 'shortFormat'),
  const Rule('$_formatted"', CodeToken.string, to: 'shortDoubleFormat'),
  const Rule("$_prefix'''", CodeToken.string, to: 'long'),
  const Rule('$_prefix"""', CodeToken.string, to: 'longDouble'),
  const Rule("$_prefix'", CodeToken.string, to: 'short'),
  const Rule('$_prefix"', CodeToken.string, to: 'shortDouble'),
  const Rule(r'^\s*@[\w.]+', CodeToken.meta),
  number,
  words(
    keywords:
        'and as assert async await break class continue def del elif else '
        'except finally for from global if import in is lambda nonlocal not or '
        'pass raise return try while with yield',
    types:
        'bool bytes dict float frozenset int list object set str tuple type '
        'self cls',
    constants: 'True False None',
  ),
];

final CodeLanguage python = Grammar(
  'Python',
  aliases: const ['python', 'py', 'pyi', 'pyw', 'python3'],
  typing: const CodeTyping(comment: '#', indentAfter: r':$'),
  {
    'root': Mode(_code),
    'inserted': inserted(_code),
    'long': text("'''", inside: const [escape]),
    'longDouble': text('"""', inside: const [escape]),
    'short': text("'", line: true, inside: const [escape]),
    'shortDouble': text('"', line: true, inside: const [escape]),
    'longFormat': text("'''", inside: _format),
    'longDoubleFormat': text('"""', inside: _format),
    'shortFormat': text("'", line: true, inside: _format),
    'shortDoubleFormat': text('"', line: true, inside: _format),
  },
);
