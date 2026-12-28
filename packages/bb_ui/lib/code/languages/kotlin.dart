import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _values = [
  Rule(r'\$\{', CodeToken.keyword, to: 'inserted'),
  Rule(r'\$[A-Za-z_]\w*', CodeToken.property),
];

final List<Rule> _code = [
  lineComment,
  blockComment,
  const Rule('"""', CodeToken.string, to: 'raw'),
  const Rule('"', CodeToken.string, to: 'text'),
  const Rule(r"'(?:\\[^']*|[^\\'])[^']?'", CodeToken.string),
  const Rule(r'@[A-Za-z_][\w.:]*', CodeToken.meta),
  number,
  words(
    keywords:
        'abstract actual annotation as break by catch class companion const '
        'constructor continue crossinline data do else enum expect external '
        'final finally for fun get if import in infix init inline inner '
        'interface internal is lateinit noinline object open operator out '
        'override package private protected public reified return sealed set '
        'super suspend tailrec this throw try typealias val value var vararg '
        'when where while',
    constants: 'true false null',
  ),
];

final CodeLanguage kotlin = Grammar(
  'Kotlin',
  aliases: const ['kotlin', 'kt', 'kts'],
  typing: const CodeTyping(comment: '//'),
  {
    'root': Mode(_code),
    'comment': comment(nested: true),
    'raw': text('"""', inside: _values),
    'text': text('"', line: true, inside: const [escape, ..._values]),
    'inserted': inserted(_code),
  },
);
