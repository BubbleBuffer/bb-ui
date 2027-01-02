// Compiles a Dart file with a `main` into a program that writes pages: the kit's
// widgets in it are drawn by `pageHtml` of package:bb_web_core/server.dart.
//
//   dart run tool/program.dart --entry <dart file> [--out <folder>]
//       [--source name=path ...]
//
// <out>/<name> is the program, and <out>/fonts/ has the kit's fonts and their
// licences, to be served where the pages say. The entry may lie anywhere; it
// may import the kit, `flutter`, and the files given as --source, each at the
// name given, beside it. The kit's web parts are registered before `main` runs.
// Needs Node for the fonts.
import 'dart:io';

import 'staging.dart';
import 'standin.dart';

Never _usage() {
  stderr.writeln(
    'usage: dart run tool/program.dart --entry <dart file> [--out <folder>] [--source name=path ...]',
  );
  exit(64);
}

Future<void> main(List<String> args) async {
  final trial = File.fromUri(Platform.script).parent.parent;
  final repo = trial.parent.parent.path;
  String? entry;
  var out = '${trial.path}/build/program';
  final sources = <String, String>{};
  for (var i = 0; i < args.length; i += 2) {
    if (i + 1 >= args.length) _usage();
    final value = args[i + 1];
    switch (args[i]) {
      case '--entry':
        entry = File(value).absolute.path;
      case '--out':
        out = Directory(value).absolute.path;
      case '--source':
        final at = value.indexOf('=');
        if (at < 1) _usage();
        sources[value.substring(0, at)] = File(value.substring(at + 1))
            .absolute
            .path;
      default:
        _usage();
    }
  }
  if (entry == null || !File(entry).existsSync()) _usage();
  final file = entry.split(Platform.pathSeparator).last;
  final name = file.replaceFirst(RegExp(r'\.dart$'), '');

  final fonts = Directory('$out/fonts')..createSync(recursive: true);
  final licences = '$repo/apps/gallery/assets/fonts/licenses';
  for (final f in Directory(licences).listSync().whereType<File>()) {
    f.copySync('${fonts.path}/${f.uri.pathSegments.last}');
  }
  for (final MapEntry(key: woff2, value: ttf) in kitFonts.entries) {
    await _run('node', [
      '${trial.path}/tool/woff2.mjs',
      '$repo/apps/gallery/assets/fonts/$ttf',
      '${fonts.path}/$woff2',
    ]);
  }
  // Worked out here, so that no page reads a font file.
  final faces = [
    for (final (family, woff2, weights) in const [
      ('Atkinson Hyperlegible Next', 'atkinson.woff2', '200 800'),
      ('Bricolage Grotesque', 'bricolage.woff2', '200 800'),
      ('Fragment Mono', 'fragment-mono.woff2', '400'),
    ])
      standIns(
        family,
        weights,
        FontMetrics(File('${fonts.path}/$woff2').readAsBytesSync()),
      ),
  ].join('\n');

  // Beside the program: a folder above the system's temporary one may hold a
  // package of its own, which the compiler would read.
  final work = Directory('$out/.build-$name');
  if (work.existsSync()) work.deleteSync(recursive: true);
  try {
    final eph = work.path;
    final pruned = stage(repo, eph, {...sources, file: entry}, {name});
    writeRegistry('$eph/app/registry.g.dart', 'registerParts', pruned);
    File('$eph/app/program_main.g.dart').writeAsStringSync("""
import 'package:bb_web_core/server.dart';
import '$file' as entry;
import 'registry.g.dart';

void main(List<String> args) {
  registerParts();
  fallbackFaces = r'''$faces''';
  final Function run = entry.main;
  run is Function(List<String>) ? run(args) : (run as dynamic)();
}
""");
    await _run(Platform.resolvedExecutable, [
      'compile',
      'exe',
      '--packages=$eph/.dart_tool/package_config.json',
      '-o',
      '$out/$name',
      '$eph/app/program_main.g.dart',
    ]);
  } finally {
    work.deleteSync(recursive: true);
  }
}

Future<void> _run(String program, List<String> args) async {
  final result = await Process.run(program, args);
  if (result.exitCode != 0) {
    stderr.writeln('${result.stdout}\n${result.stderr}');
    exit(1);
  }
}
