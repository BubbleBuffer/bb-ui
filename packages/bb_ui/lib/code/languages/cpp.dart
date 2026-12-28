import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

const _keywords =
    'auto break case const continue default do else enum extern for goto if '
    'inline register restrict return sizeof static struct switch typedef union '
    'volatile while';

const _cppKeywords =
    'alignas alignof and catch class co_await co_return co_yield concept '
    'consteval constexpr constinit decltype delete explicit export final '
    'friend mutable namespace new noexcept not operator or override private '
    'protected public requires static_assert static_cast dynamic_cast '
    'reinterpret_cast const_cast template this thread_local throw try typeid '
    'typename using virtual';

const _types =
    'bool char double float int long short signed unsigned void wchar_t '
    'char8_t char16_t char32_t size_t ssize_t ptrdiff_t intptr_t uintptr_t '
    'int8_t int16_t int32_t int64_t uint8_t uint16_t uint32_t uint64_t';

Map<String, Mode> _modes(String more) => {
  'root': Mode([
    lineComment,
    blockComment,
    const Rule(r'^\s*#\s*include\s*<[^>]*>?', CodeToken.meta),
    const Rule(r'^\s*#\s*\w*', CodeToken.meta),
    Rule(
      r'(?:u8|[uUL])?R"([^()\\\s]{0,16})\(',
      CodeToken.string,
      to: 'raw',
      until: (_, mark) => ')$mark"',
    ),
    const Rule('(?:u8|[uUL])?"', CodeToken.string, to: 'text'),
    const Rule(r"(?:u8|[uUL])?'(?:\\[^']*|[^\\'])[^']?'", CodeToken.string),
    const Rule(r'\[\[[^\]]*\]?\]?', CodeToken.meta),
    const Rule(
      r"(?:0[xX][\da-fA-F']+|0[bB][01']+|\d[\d']*(?:\.\d+)?(?:[eE][+-]?\d+)?)\w*",
      CodeToken.number,
    ),
    words(
      keywords: '$_keywords $more',
      types: _types,
      constants: 'true false nullptr NULL',
    ),
  ]),
  'comment': comment(),
  'raw': Mode(const [], token: CodeToken.string, end: End.text),
  'text': text('"', line: true, inside: const [escape]),
};

final CodeLanguage c = Grammar(
  'C',
  aliases: const ['c', 'h'],
  typing: const CodeTyping(comment: '//'),
  _modes(''),
);

final CodeLanguage cpp = Grammar(
  'C++',
  aliases: const ['cpp', 'c++', 'cc', 'cxx', 'hpp', 'hh', 'hxx', 'ino'],
  typing: const CodeTyping(comment: '//'),
  _modes(_cppKeywords),
);
