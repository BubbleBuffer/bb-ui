/// The languages the code widgets can be coloured in. A build holds the ones
/// the app names.
///
/// ```dart
/// CodeLanguages(
///   languages: [Languages.dart, Languages.json],
///   child: app,
/// )
/// ```
library;

import 'code/code_language.dart';
import 'code/languages/cpp.dart' as cpp_;
import 'code/languages/css.dart' as css_;
import 'code/languages/dart.dart' as dart_;
import 'code/languages/data.dart' as data_;
import 'code/languages/html.dart' as html_;
import 'code/languages/javascript.dart' as javascript_;
import 'code/languages/kotlin.dart' as kotlin_;
import 'code/languages/lua.dart' as lua_;
import 'code/languages/markdown.dart' as markdown_;
import 'code/languages/powershell.dart' as powershell_;
import 'code/languages/python.dart' as python_;
import 'code/languages/rust.dart' as rust_;
import 'code/languages/shell.dart' as shell_;

export 'code/code_language.dart' show CodeLanguage;

/// The kit's languages by name.
abstract final class Languages {
  static CodeLanguage get c => cpp_.c;
  static CodeLanguage get cpp => cpp_.cpp;
  static CodeLanguage get css => css_.css;
  static CodeLanguage get dart => dart_.dart;

  /// HTML and XML, with the CSS and JavaScript inside.
  static CodeLanguage get html => html_.html;

  static CodeLanguage get javascript => javascript_.javascript;
  static CodeLanguage get json => data_.json;
  static CodeLanguage get kotlin => kotlin_.kotlin;
  static CodeLanguage get lua => lua_.lua;

  /// Markdown; the code in its fences stays plain.
  static CodeLanguage get markdown => markdown_.markdown;

  static CodeLanguage get powershell => powershell_.powershell;
  static CodeLanguage get python => python_.python;
  static CodeLanguage get rust => rust_.rust;
  static CodeLanguage get shell => shell_.shell;
  static CodeLanguage get toml => data_.toml;
  static CodeLanguage get typescript => javascript_.typescript;
  static CodeLanguage get yaml => data_.yaml;

  /// Markdown with the code in its fences coloured in [languages].
  static CodeLanguage markdownWith(List<CodeLanguage> languages) =>
      markdown_.markdownWith(languages);

  /// Every language, for an app that shows any file.
  static List<CodeLanguage> get all {
    final fences = [
      c,
      cpp,
      css,
      dart,
      html,
      javascript,
      json,
      kotlin,
      lua,
      powershell,
      python,
      rust,
      shell,
      toml,
      typescript,
      yaml,
    ];
    return [...fences, markdownWith(fences)];
  }
}
