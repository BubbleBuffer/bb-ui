// Pieces the languages share.

import '../code_language.dart';
import 'grammar.dart';

/// Letters of any script, as most languages allow them in names.
const letter = r'[A-Za-z_\u0080-\uffff]';
const name = r'[A-Za-z_\u0080-\uffff][\w\u0080-\uffff]*';

/// Whole numbers, fractions, exponents, other bases, `_` between digits and a
/// unit or type behind.
const number = Rule(
  r'(?:0[xX][\da-fA-F_]+|0[bB][01_]+|0[oO][0-7_]+'
  r'|\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d+)?)\w*',
  CodeToken.number,
);

const lineComment = Rule('//.*', CodeToken.comment);
const blockComment = Rule(r'/\*', CodeToken.comment, to: 'comment');

/// The inside of a block comment, for `comment`.
Mode comment({bool nested = false}) => Mode([
  if (nested) blockComment,
  const Rule(r'\*/', CodeToken.comment, back: true),
], token: CodeToken.comment);

const escape = Rule(r'\\(?:u\{[^}]*\}|.)', CodeToken.number);

/// A text up to [close].
Mode text(String close, {bool line = false, List<Rule> inside = const []}) =>
    Mode(
      [...inside, Rule(close, CodeToken.string, back: true)],
      token: CodeToken.string,
      line: line,
    );

/// Code inside a text, up to its `}`: the language's own [rules].
Mode inserted(List<Rule> rules) => Mode([
  const Rule(r'\{', CodeToken.plain, to: 'inserted'),
  const Rule(r'\}', CodeToken.keyword, back: true),
  ...rules,
]);

/// The rule for names, with the language's words.
Rule words({
  String keywords = '',
  String types = '',
  String constants = '',
  String functions = '',
  String pattern = name,
}) => Rule(
  pattern,
  CodeToken.plain,
  words: {
    for (final (list, token) in [
      (keywords, CodeToken.keyword),
      (types, CodeToken.type),
      (constants, CodeToken.number),
      (functions, CodeToken.function),
    ])
      for (final word in list.split(RegExp(r'\s+')))
        if (word.isNotEmpty) word: token,
  },
);
