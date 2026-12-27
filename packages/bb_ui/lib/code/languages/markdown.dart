import '../code_language.dart';
import 'grammar.dart';

/// Markdown. Its fences are coloured in the [languages] the app gives.
CodeLanguage markdownWith(List<CodeLanguage> languages) => Grammar(
  'Markdown',
  aliases: const ['markdown', 'md', 'mdx'],
  typing: const CodeTyping(comment: '<!--', commentEnd: '-->', quotes: '`'),
  {
    'root': Mode([
      Rule(
        r'^\s*(```+|~~~+)',
        CodeToken.string,
        to: 'fence',
        until: (_, marks) => marks,
      ),
      const Rule(r'^\s{0,3}#{1,6}(?:\s.*|$)', CodeToken.heading),
      const Rule(r'^\s*(?:=+|-{2,}|\*{3,}|_{3,})\s*$', CodeToken.keyword),
      const Rule(r'^\s*(?:>\s?)+', CodeToken.comment),
      const Rule(r'^\s*(?:[-*+]|\d+[.)])(?=\s)', CodeToken.keyword),
      const Rule(r'\\.', CodeToken.plain),
      const Rule(r'``[^`]+``|`[^`]+`', CodeToken.string),
      const Rule(r'!?\[[^\]]*\](?:\([^)]*\)|\[[^\]]*\])', CodeToken.link),
      const Rule(r'https?://[^\s<>)]+', CodeToken.link),
      const Rule(r'\*\*[^*]+\*\*|__[^_]+__', CodeToken.type),
      const Rule(r'\*[^*\s][^*]*\*|\b_[^_\s][^_]*_\b', CodeToken.function),
      const Rule(r'<!--.*?-->|</?[A-Za-z][^<>]*>', CodeToken.tag),
    ]),
    'fence': Mode(
      const [],
      token: CodeToken.string,
      end: End.fence,
      embed: (info) {
        final language = CodeLanguage.find(
          languages,
          info.split(RegExp(r'[\s{]')).first,
        );
        return language is Grammar ? language : null;
      },
    ),
  },
);

final CodeLanguage markdown = markdownWith(const []);
