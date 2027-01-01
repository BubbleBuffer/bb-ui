import 'dart:io';

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'":]+)['"]''',
  multiLine: true,
);

/// Of the [sources], by the path each is staged at, those [root] reaches by the
/// files it imports, exports and is made of.
Map<String, String> imported(Map<String, String> sources, String root) {
  final found = <String, String>{};
  void take(String path) {
    final from = sources[path];
    if (from == null || found.containsKey(path)) return;
    found[path] = from;
    for (final match in _directive.allMatches(File(from).readAsStringSync())) {
      take(Uri.parse(path).resolve(match[1]!).path);
    }
  }

  take(root);
  return found;
}
