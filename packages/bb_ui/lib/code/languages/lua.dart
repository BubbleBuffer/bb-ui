import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

String _bracket(Match _, String level) => ']$level]';

final CodeLanguage lua = Grammar(
  'Lua',
  aliases: const ['lua', 'luau'],
  typing: const CodeTyping(
    comment: '--',
    indentAfter: r'\b(then|do|else|repeat)$|\bfunction\b[^()]*\([^()]*\)$',
  ),
  {
    'root': Mode([
      const Rule(
        r'--\[(=*)\[',
        CodeToken.comment,
        to: 'comment',
        until: _bracket,
      ),
      const Rule('--.*', CodeToken.comment),
      const Rule(r'\[(=*)\[', CodeToken.string, to: 'long', until: _bracket),
      const Rule("'", CodeToken.string, to: 'short'),
      const Rule('"', CodeToken.string, to: 'shortDouble'),
      number,
      words(
        keywords:
            'and break do else elseif end for function goto if in local not or '
            'repeat return then until while',
        constants: 'true false nil',
        types: 'self',
      ),
    ]),
    'comment': Mode(const [], token: CodeToken.comment, end: End.text),
    'long': Mode(const [], token: CodeToken.string, end: End.text),
    'short': text("'", line: true, inside: const [escape]),
    'shortDouble': text('"', line: true, inside: const [escape]),
  },
);
