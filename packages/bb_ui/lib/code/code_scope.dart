// The languages the code below is coloured in.

import 'package:flutter/widgets.dart';

import 'code_language.dart';

/// Gives the code blocks, diffs and code views below it their [languages].
/// Without it, or for a language it does not hold, code is plain text.
///
/// ```dart
/// CodeLanguages(
///   languages: [Languages.dart, Languages.json],
///   child: AgentChatPane(...),
/// )
/// ```
class CodeLanguages extends InheritedWidget {
  const CodeLanguages({
    super.key,
    required this.languages,
    required super.child,
  });

  final List<CodeLanguage> languages;

  /// The language that a fence or a file calls [name], or null.
  static CodeLanguage? find(BuildContext context, String? name) {
    final scope = context.dependOnInheritedWidgetOfExactType<CodeLanguages>();
    return scope == null ? null : CodeLanguage.find(scope.languages, name);
  }

  @override
  bool updateShouldNotify(CodeLanguages old) {
    if (identical(languages, old.languages)) return false;
    if (languages.length != old.languages.length) return true;
    for (var i = 0; i < languages.length; i++) {
      if (!identical(languages[i], old.languages[i])) return true;
    }
    return false;
  }
}
