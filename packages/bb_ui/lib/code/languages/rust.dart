import '../code_language.dart';
import 'grammar.dart';
import 'parts.dart';

final CodeLanguage rust = Grammar(
  'Rust',
  aliases: const ['rust', 'rs'],
  typing: const CodeTyping(comment: '//', quotes: '"'),
  {
    'root': Mode([
      lineComment,
      blockComment,
      Rule(
        '[bc]?r(#*)"',
        CodeToken.string,
        to: 'raw',
        until: (_, hashes) => '"$hashes',
      ),
      const Rule('[bc]?"', CodeToken.string, to: 'text'),
      const Rule(
        r"b?'(?:\\(?:u\{[^}]*\}|x..|.)|[^\\']{1,2})'",
        CodeToken.string,
      ),
      const Rule(r"'[A-Za-z_]\w*", CodeToken.meta),
      const Rule(r'#!?\[[^\]]*\]?', CodeToken.meta),
      const Rule(r'[A-Za-z_]\w*!(?!=)', CodeToken.function),
      number,
      words(
        keywords:
            'as async await break const continue crate dyn else enum extern fn '
            'for if impl in let loop match mod move mut pub ref return self '
            'static struct super trait type union unsafe use where while yield',
        types:
            'i8 i16 i32 i64 i128 isize u8 u16 u32 u64 u128 usize f32 f64 bool '
            'char str',
        constants: 'true false',
      ),
    ]),
    'comment': comment(nested: true),
    'raw': Mode(const [], token: CodeToken.string, end: End.text),
    'text': text('"', inside: const [escape]),
  },
);
