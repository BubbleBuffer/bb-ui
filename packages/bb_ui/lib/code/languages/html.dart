import '../code_language.dart';
import 'css.dart';
import 'grammar.dart';
import 'javascript.dart';

const _attributes = [
  Rule('"[^"]*"', CodeToken.string),
  Rule("'[^']*'", CodeToken.string),
  Rule('"', CodeToken.string, to: 'text'),
  Rule("'", CodeToken.string, to: 'raw'),
  Rule(r'''[^\s"'<>/=]+(?=\s*=)''', CodeToken.property),
  Rule(r'''(?:=\s*)[^\s"'<>]+''', CodeToken.string),
  Rule(r'''[^\s"'<>/=]+''', CodeToken.property),
];

/// HTML and XML, with the CSS and JavaScript inside.
final CodeLanguage html = Grammar(
  'HTML',
  aliases: const ['html', 'htm', 'xhtml', 'xml', 'svg', 'vue', 'plist'],
  typing: const CodeTyping(comment: '<!--', commentEnd: '-->'),
  ignoreCase: true,
  {
    'root': Mode(const [
      Rule('<!--', CodeToken.comment, to: 'comment'),
      Rule(r'<!\[CDATA\[', CodeToken.meta, to: 'cdata'),
      Rule(r'<[!?][^>]*>?', CodeToken.meta),
      Rule(r'<script(?=[\s>])', CodeToken.tag, to: 'scriptTag'),
      Rule(r'<style(?=[\s>])', CodeToken.tag, to: 'styleTag'),
      Rule(r'</?[A-Za-z][\w:.-]*', CodeToken.tag, to: 'tag'),
      Rule(r'&#?\w+;', CodeToken.number),
    ]),
    'tag': Mode(const [
      Rule('/?>', CodeToken.tag, back: true),
      Rule('(?=<)', CodeToken.plain, back: true),
      ..._attributes,
    ]),
    'scriptTag': Mode(const [
      Rule('/>', CodeToken.tag, back: true),
      Rule('>', CodeToken.tag, to: 'script'),
      Rule('(?=<)', CodeToken.plain, back: true),
      ..._attributes,
    ]),
    'styleTag': Mode(const [
      Rule('/>', CodeToken.tag, back: true),
      Rule('>', CodeToken.tag, to: 'style'),
      Rule('(?=<)', CodeToken.plain, back: true),
      ..._attributes,
    ]),
    'script': Mode(
      const [],
      embed: (_) => javascript as Grammar,
      embedEnd: r'</script\b',
    ),
    'style': Mode(const [], embed: (_) => css, embedEnd: r'</style\b'),
    'comment': Mode(const [
      Rule('-->', CodeToken.comment, back: true),
    ], token: CodeToken.comment),
    'cdata': Mode(const [
      Rule(r'\]\]>', CodeToken.meta, back: true),
    ], token: CodeToken.string),
    'text': Mode(const [
      Rule('"', CodeToken.string, back: true),
    ], token: CodeToken.string),
    'raw': Mode(const [
      Rule("'", CodeToken.string, back: true),
    ], token: CodeToken.string),
  },
);
