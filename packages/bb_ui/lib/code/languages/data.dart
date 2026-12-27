// JSON, YAML and TOML.

import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _short = [
  Rule("'", CodeToken.string, to: 'short'),
  Rule('"', CodeToken.string, to: 'shortDouble'),
];

/// The value ends here, so what stands before it is all of it.
const _ends = r'(?=\s*(?:[,\]}]|\s#|$))';

final CodeLanguage json = Grammar(
  'JSON',
  aliases: const ['json', 'jsonc', 'json5', 'jsonl', 'arb'],
  typing: const CodeTyping(quotes: '"'),
  {
    'root': Mode([
      lineComment,
      blockComment,
      const Rule(r'"(?:\\.|[^"\\])*"(?=\s*:)', CodeToken.property),
      ..._short,
      const Rule(r'-?\d[\d.]*(?:[eE][+-]?\d+)?', CodeToken.number),
      const Rule(r'\b(?:true|false|null)\b', CodeToken.number),
    ]),
    'comment': comment(),
    'short': text("'", line: true, inside: const [escape]),
    'shortDouble': text('"', line: true, inside: const [escape]),
  },
);

final CodeLanguage yaml = Grammar(
  'YAML',
  aliases: const ['yaml', 'yml'],
  typing: const CodeTyping(comment: '#', indentAfter: r':$'),
  {
    'root': Mode([
      const Rule(r'^#.*|\s#.*', CodeToken.comment),
      const Rule(r'^(?:---|\.\.\.)(?=\s|$)|^%.*', CodeToken.meta),
      const Rule(
        r'''(?:"(?:\\.|[^"\\])*"|'[^']*'|[^\s#'"\[\]{},&*!|>@`-][^#\[\]{},'"]*?|-[^\s#'"\[\]{}][^#\[\]{},'"]*?)(?=\s*:(?:\s|$))''',
        CodeToken.property,
      ),
      const Rule(
        r'[|>][+-]?\d?[+-]?(?=\s*(?:\s#.*)?$)',
        CodeToken.keyword,
        to: 'block',
      ),
      const Rule(
        r'(?:true|false|null|yes|no|on|off|~|[+-]?\d[\d_.]*(?:[eE][+-]?\d+)?|0x[\da-fA-F]+)'
        '$_ends',
        CodeToken.number,
      ),
      const Rule(r'[&*][\w.-]+|![\w!/.-]*', CodeToken.meta),
      ..._short,
      const Rule(r'''[^\s#'"\[\]{},][^\s\[\]{},]*''', CodeToken.plain),
    ]),
    'block': Mode(const [], token: CodeToken.string, end: End.indent),
    'short': text("'"),
    'shortDouble': text('"', inside: const [escape]),
  },
);

final CodeLanguage toml = Grammar(
  'TOML',
  aliases: const ['toml'],
  typing: const CodeTyping(comment: '#'),
  {
    'root': Mode([
      const Rule('#.*', CodeToken.comment),
      const Rule(r'^\s*\[\[?[^\]#]*\]?\]?', CodeToken.type),
      const Rule(
        r'''(?:[\w-]+|"[^"]*"|'[^']*')(?:\s*\.\s*(?:[\w-]+|"[^"]*"|'[^']*'))*(?=\s*=)''',
        CodeToken.property,
      ),
      const Rule("'''", CodeToken.string, to: 'long'),
      const Rule('"""', CodeToken.string, to: 'longDouble'),
      ..._short,
      const Rule(r'\d{4}-\d\d-\d\d[\dT:.Z+-]*', CodeToken.number),
      number,
      const Rule(r'\b(?:true|false|inf|nan)\b', CodeToken.number),
    ]),
    'long': text("'''"),
    'longDouble': text('"""', inside: const [escape]),
    'short': text("'", line: true),
    'shortDouble': text('"', line: true, inside: const [escape]),
  },
);
