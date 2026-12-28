import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _values = [
  Rule('`.', CodeToken.number),
  Rule(r'\$\(', CodeToken.keyword, to: 'command'),
  Rule(r'\$(?:\{[^}]*\}?|[\w:]+|[$?^])', CodeToken.property),
];

final List<Rule> _code = [
  const Rule('<#', CodeToken.comment, to: 'comment'),
  const Rule('#.*', CodeToken.comment),
  Rule(
    '@(["\'])\\s*\$',
    CodeToken.string,
    to: 'here',
    until: (_, quote) => '$quote@',
  ),
  ..._values,
  const Rule("'", CodeToken.string, to: 'raw'),
  const Rule('"', CodeToken.string, to: 'text'),
  const Rule(
    r'-(?:[ic]?(?:eq|ne|gt|ge|lt|le|like|notlike|match|notmatch|contains|notcontains|in|notin|replace|split|join)|is|isnot|as|and|or|xor|not|band|bor|f)\b',
    CodeToken.keyword,
  ),
  const Rule(r'-[A-Za-z]\w*', CodeToken.meta),
  const Rule(r'\[[A-Za-z][\w.]*(?:\[\])?\]', CodeToken.type),
  const Rule(r'[A-Za-z]\w*-[A-Za-z]\w*', CodeToken.function),
  number,
  words(
    keywords:
        'begin break catch class continue data do dynamicparam else elseif end '
        'enum exit filter finally for foreach from function if in param '
        'process return switch throw trap try until using while',
  ),
];

final CodeLanguage powershell = Grammar(
  'PowerShell',
  aliases: const ['powershell', 'pwsh', 'ps1', 'psm1', 'psd1'],
  typing: const CodeTyping(comment: '#'),
  ignoreCase: true,
  {
    'root': Mode(_code),
    'comment': Mode(const [
      Rule('#>', CodeToken.comment, back: true),
    ], token: CodeToken.comment),
    'here': Mode(const [], token: CodeToken.string, end: End.text),
    'raw': text("'"),
    'text': text('"', inside: _values),
    'command': Mode([
      const Rule(r'\(', CodeToken.plain, to: 'group'),
      const Rule(r'\)', CodeToken.keyword, back: true),
      ..._code,
    ]),
    'group': Mode([
      const Rule(r'\(', CodeToken.plain, to: 'group'),
      const Rule(r'\)', CodeToken.plain, back: true),
      ..._code,
    ]),
  },
);
