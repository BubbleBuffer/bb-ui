import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _keywords =
    'as async await break case catch class const continue debugger default '
    'delete do else export extends finally for from function get if import in '
    'instanceof let new of return set static super switch this throw try '
    'typeof var void while with yield';

const _typeKeywords =
    'abstract asserts declare enum implements infer interface is keyof '
    'module namespace override private protected public readonly satisfies '
    'type unique';

Map<String, Mode> _modes({String keywords = '', String types = ''}) {
  final code = [
    lineComment,
    blockComment,
    const Rule('`', CodeToken.string, to: 'template'),
    const Rule("'", CodeToken.string, to: 'short'),
    const Rule('"', CodeToken.string, to: 'shortDouble'),
    const Rule(
      r'/(?:\\.|\[(?:\\.|[^\]\\])*\]|[^/\\\[])+/[a-z]*',
      CodeToken.string,
      notAfterValue: true,
    ),
    const Rule('@$name', CodeToken.meta),
    number,
    words(
      keywords: '$_keywords $keywords',
      types: types,
      constants: 'true false null undefined NaN Infinity',
      pattern: r'[A-Za-z_$#\u0080-\uffff][\w$\u0080-\uffff]*',
    ),
  ];
  return {
    'root': Mode(code),
    'comment': comment(),
    'template': text(
      '`',
      inside: const [
        escape,
        Rule(r'\$\{', CodeToken.keyword, to: 'inserted'),
      ],
    ),
    'short': text("'", line: true, inside: const [escape]),
    'shortDouble': text('"', line: true, inside: const [escape]),
    'inserted': inserted(code),
  };
}

final CodeLanguage javascript = Grammar(
  'JavaScript',
  aliases: const ['javascript', 'js', 'jsx', 'mjs', 'cjs', 'node'],
  typing: const CodeTyping(comment: '//', quotes: '"\'`'),
  _modes(),
);

final CodeLanguage typescript = Grammar(
  'TypeScript',
  aliases: const ['typescript', 'ts', 'tsx', 'mts', 'cts'],
  typing: const CodeTyping(comment: '//', quotes: '"\'`'),
  _modes(
    keywords: _typeKeywords,
    types: 'any bigint boolean never number object string symbol unknown',
  ),
);
