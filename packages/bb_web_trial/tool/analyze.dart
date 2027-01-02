// Analyzes what is written against the stand-in, where `flutter` is the
// stand-in: the kit's web parts (`*.web.dart`), the pages of lib/app and the
// programs of program/. The
// repository's own analysis leaves them out, as the real Flutter cannot
// resolve them. Fails on an error or a warning.
import 'dart:io';

import 'packages.dart';

/// What the pages import from a site and from a build.
const _stubs = {
  'app/cards/bb-ui/card.dart':
      "import 'package:flutter/widgets.dart';\n"
      'Widget card(BuildContext context) => const SizedBox.shrink();\n',
  'app/cases.g.dart': "const scenarios = '[]';\n",
};

Future<void> main() async {
  final repo = Platform.script.resolve('../../..').toFilePath();
  final work = Directory.systemTemp.createTempSync('analyze_web');
  final files = <String>[];
  void copy(String from, String to, bool Function(String path) analyzed) {
    final source = Directory('$repo/packages/$from');
    for (final file in source.listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final path =
          '$to${file.path.substring(source.path.length).replaceAll(r'\', '/')}';
      File('${work.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(file.readAsStringSync());
      if (analyzed(path)) files.add(path);
    }
  }

  try {
    for (final name in kit) {
      copy('$name/lib', name, (path) => path.endsWith('.web.dart'));
    }
    copy('bb_web_trial/lib/app', 'app', (_) => true);
    copy('bb_web_trial/program', 'app', (_) => true);
    File('${work.path}/app/nodes.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(File('$repo/parity/nodes.dart').readAsStringSync());
    files.add('app/nodes.dart');
    _stubs.forEach((path, source) {
      File('${work.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(source);
    });
    writePackages(work.path, repo, [...kit, 'app']);
    stdout.writeln('${files.length} files');
    final analyze = await Process.start(
      Platform.resolvedExecutable,
      ['analyze', ...files..sort()],
      workingDirectory: work.path,
      mode: ProcessStartMode.inheritStdio,
    );
    exitCode = await analyze.exitCode;
  } finally {
    work.deleteSync(recursive: true);
  }
}
