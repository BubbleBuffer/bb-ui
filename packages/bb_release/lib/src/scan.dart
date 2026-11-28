// Reading a checkout as plain files: the Markdown pages and Dart sources the
// doc and consumer checks look through.

import 'dart:io';

const _skipDirs = {'build', 'node_modules', 'target', 'vendor', 'Pods'};

/// Paths of the files under [root], relative and `/`-separated, skipping
/// hidden, build and dependency directories.
List<String> walkFiles(Directory root) {
  final out = <String>[];
  void visit(Directory dir, String prefix) {
    for (final e in dir.listSync(followLinks: false)) {
      final name = e.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
      if (e is Directory) {
        if (name.startsWith('.') || _skipDirs.contains(name)) continue;
        visit(e, '$prefix$name/');
      } else if (e is File) {
        out.add('$prefix$name');
      }
    }
  }

  visit(root, '');
  out.sort();
  return out;
}

/// The Markdown pages of a checkout: `docs/` and `wiki/` at the top, and a
/// README at any depth. Maps path to text.
Map<String, String> markdownPages(Directory root) => {
  for (final path in walkFiles(root))
    if (path.toLowerCase().endsWith('.md') &&
        (path.startsWith('docs/') ||
            path.startsWith('wiki/') ||
            path.split('/').last.toLowerCase() == 'readme.md'))
      path: File('${root.path}/$path').readAsStringSync(),
};

/// Matches [symbol] only as a whole identifier, so `Ico.link` does not match
/// inside `Ico.link2`.
RegExp identifier(String symbol) =>
    RegExp('(?<![A-Za-z0-9_\$])${RegExp.escape(symbol)}(?![A-Za-z0-9_\$])');

/// The last path segment of [dir].
String dirName(String dir) =>
    dir.split(RegExp(r'[\\/]')).lastWhere((s) => s.isNotEmpty && s != '.');
