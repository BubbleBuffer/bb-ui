import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _short = [
  Rule("'", CodeToken.string, to: 'short'),
  Rule('"', CodeToken.string, to: 'shortDouble'),
];

const _block = Rule(r'\{', CodeToken.plain, to: 'block');

const _values = [
  Rule(r'#[\da-fA-F]{3,8}\b', CodeToken.number),
  Rule(r'[+-]?(?:\d+\.?\d*|\.\d+)(?:%|[A-Za-z]+)?', CodeToken.number),
  Rule(r'![A-Za-z]+', CodeToken.keyword),
  Rule(r'--[\w-]+', CodeToken.property),
  Rule(r'[A-Za-z-][\w-]*(?=\()', CodeToken.function),
  Rule(r'[A-Za-z-][\w-]*', CodeToken.plain),
];

const _selectors = [
  Rule(r'[.#][A-Za-z_-][\w-]*', CodeToken.type),
  Rule(r'::?[A-Za-z-]+', CodeToken.meta),
  Rule(r'\[[^\]]*\]?', CodeToken.property),
];

const _shared = [blockComment, Rule(r'@[\w-]+', CodeToken.keyword), ..._short];

final Grammar css = Grammar(
  'CSS',
  aliases: const ['css', 'scss', 'less'],
  typing: const CodeTyping(comment: '/*', commentEnd: '*/'),
  {
    'root': Mode(const [
      ..._shared,
      _block,
      ..._selectors,
      Rule(r'\d[\w.%]*', CodeToken.number),
      Rule(r'[A-Za-z][\w-]*', CodeToken.tag),
    ]),
    'block': Mode(const [
      ..._shared,
      _block,
      Rule(r'\}', CodeToken.plain, back: true),
      Rule(
        r'(?:--)?[A-Za-z-][\w-]*(?=\s*:[^{}]*(?:[;}]|$))',
        CodeToken.property,
        to: 'value',
      ),
      ..._selectors,
      ..._values,
    ]),
    'value': Mode(const [
      ..._shared,
      Rule(';', CodeToken.plain, back: true),
      // The block ends too, or this was a selector: the block reads on here.
      Rule(r'(?=[{}])', CodeToken.plain, back: true),
      ..._values,
    ]),
    'comment': comment(),
    'short': text("'", line: true, inside: const [escape]),
    'shortDouble': text('"', line: true, inside: const [escape]),
  },
);
