// What a failed step of the build says, cut down to what the stand-in does not
// have: a line for each name and the file that asks for it.

final _compile = RegExp(
  r"^(.+?\.dart):\d+:\d+: Error: (?:"
  r"(?:Type|Method|Member) (?:not found: )?'([^']+)'(?: not found)?"
  r"|Undefined name '([^']+)'"
  r"|The (?:method|getter|setter) '([^']+)' isn't defined for the (?:type|class) '([^']+)'"
  r"|No named parameter with the name '([^']+)')",
  multiLine: true,
);
final _ran = RegExp(r'^Unsupported operation: (.*)$', multiLine: true);

/// Empty when the step failed for anything else, which is then shown whole.
List<String> missing(String output) {
  final lines = <String>{};
  for (final m in _compile.allMatches(output.replaceAll('\r\n', '\n'))) {
    final file = m[1]!
        .replaceAll(r'\', '/')
        .replaceFirst(RegExp(r'^.*?(probe-\w+|eph)/'), '');
    final type = m[5];
    final name =
        m[2] ??
        m[3] ??
        (m[4] != null
            ? (type!.startsWith('_') ? m[4]! : '$type.${m[4]}')
            : "named parameter '${m[6]}'");
    lines.add('Unsupported: $name ($file)');
  }
  for (final m in _ran.allMatches(output.replaceAll('\r\n', '\n'))) {
    lines.add('Unsupported: ${m[1]}');
  }
  return [...lines];
}
