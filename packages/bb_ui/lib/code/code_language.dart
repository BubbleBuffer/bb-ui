// What a language gives the code widgets: runs of text with a meaning. Plain
// Dart and nothing but types, so a widget that only offers colours carries no
// colouring code. The work is done in `languages/`.

/// What a piece of code is. `CodeColors` gives each its colour.
enum CodeToken {
  plain,
  keyword,
  string,
  comment,
  number,
  type,
  function,

  /// A key in JSON or YAML, an attribute, a CSS property, a shell variable.
  property,

  /// An annotation, an attribute above a function, a preprocessor line.
  meta,

  /// An HTML element.
  tag,
  heading,
  link,
}

/// The characters from [start] up to [end] of a line are a [token].
typedef CodeRun = ({int start, int end, CodeToken token});

/// What an editor does for a language while someone types.
class CodeTyping {
  const CodeTyping({
    this.comment,
    this.commentEnd = '',
    this.quotes = '"\'',
    this.indentAfter,
  });

  /// What starts a comment; null when the language has none.
  final String? comment;

  /// What ends it, when that is not the end of the line.
  final String commentEnd;

  /// The signs that come in pairs around a text.
  final String quotes;

  /// A regular expression for the end of a line that the next one is indented
  /// after. An open bracket always counts.
  final String? indentAfter;
}

/// A language code can be coloured in. The kit's own are in
/// `package:bb_ui/code_languages.dart`; an app passes the ones it wants.
abstract class CodeLanguage {
  const CodeLanguage(
    this.name, {
    this.aliases = const [],
    this.typing = const CodeTyping(),
  });

  /// The language's name, as a screen reader says it: `Dart`.
  final String name;

  /// What a code fence calls it and what its files end in, in lower case:
  /// `dart`, `yml`.
  final List<String> aliases;

  /// What an editor does for it.
  final CodeTyping typing;

  /// Starts colouring a text.
  CodeColoring color();

  /// The one of [languages] that a fence or a file name such as
  /// `lib/main.dart` asks for, or null.
  static CodeLanguage? find(Iterable<CodeLanguage> languages, String? name) {
    if (name == null || name.isEmpty) return null;
    final file = name.toLowerCase().split(RegExp(r'[/\\]')).last;
    final ending = file.substring(file.lastIndexOf('.') + 1);
    for (final language in languages) {
      if (language.name.toLowerCase() == file ||
          language.aliases.contains(ending)) {
        return language;
      }
    }
    return null;
  }
}

/// The colours of one text, worked out line by line and only as far as asked.
abstract interface class CodeColoring {
  /// Takes the whole text anew. Lines that stay the same at the start and at
  /// the end keep what is known about them.
  void setLines(List<String> lines);

  /// Replaces the lines from [start] up to [end].
  void replaceLines(int start, int end, List<String> lines);

  /// The runs of a line, without gaps from its first to its last character.
  /// Reads the lines before it first, as far as that was not done yet.
  List<CodeRun> runs(int line);

  /// Reads on towards [line] for at most [budget]. True once [runs] of that
  /// line costs nothing but the line itself.
  bool readTo(int line, Duration budget);

  /// Like [runs], but for a line that [readTo] has not reached: read as if the
  /// text started a little above it. Right most of the time, wrong inside a
  /// long comment or text.
  List<CodeRun> guess(int line);
}
