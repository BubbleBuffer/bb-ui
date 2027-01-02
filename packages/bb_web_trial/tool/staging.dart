// What a build and a program share: the kit's sources copied and pruned, ready
// to compile, the registry of their web parts, and the kit's font files.
import 'dart:io';

import 'packages.dart';
import 'prune.dart';

/// The kit's font files in [repo]'s apps/gallery/assets/fonts, by the names the
/// web compiler's faces ask for.
const kitFonts = {
  'atkinson.woff2': 'AtkinsonHyperlegibleNext[wght].ttf',
  'atkinson-italic.woff2': 'AtkinsonHyperlegibleNext-Italic[wght].ttf',
  'bricolage.woff2': 'BricolageGrotesque[opsz,wdth,wght].ttf',
  'fragment-mono.woff2': 'FragmentMono-Regular.ttf',
};

/// Copies the sources and what they reach of the kit into [eph], ready to compile.
Pruned stage(
  String repo,
  String eph,
  Map<String, String> sources,
  Set<String> roots,
) {
  final app = Directory('$eph/src')..createSync(recursive: true);
  sources.forEach((as, from) {
    File('${app.path}/$as').parent.createSync(recursive: true);
    File(from).copySync('${app.path}/$as');
  });

  final pruned = prune(
    packages: {...kitPackages(repo), 'app': app.path},
    roots: {for (final name in roots) 'package:app/$name.dart'},
    out: eph,
    standIn: '$repo/packages/bb_web_core/lib',
  );

  writePackages(eph, repo, [...kit, 'app']);
  pruned.parts.sort((a, b) => a.type.compareTo(b.type));
  pruned.scopes.sort((a, b) => a.type.compareTo(b.type));
  return pruned;
}

/// Writes to [path] a [function] that registers the web parts of [pruned].
void writeRegistry(
  String path,
  String function,
  Pruned pruned, [
  bool Function(String package)? of,
]) {
  final parts = [
    for (final p in pruned.parts)
      if (of?.call(p.file.package) ?? true) p,
  ];
  final scopes = [
    for (final s in pruned.scopes)
      if (of?.call(s.file.package) ?? true) s,
  ];
  File(path).writeAsStringSync(
    [
      "import 'package:bb_web_core/core.dart';",
      for (var i = 0; i < parts.length; i++)
        "import '${parts[i].file.uri}' as p$i;",
      for (var i = 0; i < scopes.length; i++)
        "import '${scopes[i].file.uri}' as s$i;",
      'void $function() {',
      for (var i = 0; i < parts.length; i++)
        "  ${parts[i].type.endsWith('Decoration') ? 'decorationPart' : 'part'}(p$i.${parts[i].function});",
      for (var i = 0; i < scopes.length; i++)
        "  scope('${scopes[i].type}', s$i.webEncode${scopes[i].type}, s$i.webDecode${scopes[i].type});",
      '}',
    ].join('\n'),
  );
}
