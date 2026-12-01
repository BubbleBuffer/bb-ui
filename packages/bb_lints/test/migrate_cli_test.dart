import 'dart:io';

import 'package:test/test.dart';

/// Runs `bin/migrate.dart` over a one-file project and returns its output.
Future<(String, String)> run(List<String> flags) async {
  final dir = Directory.systemTemp.createTempSync('bb_lints_migrate');
  addTearDown(() => dir.deleteSync(recursive: true));
  Directory('${dir.path}/lib').createSync();
  final file = File('${dir.path}/lib/a.dart')
    ..writeAsStringSync(
      "void f() {\n  PrimaryButton(label: 'Save', onTap: save);\n}\n",
    );
  final before = file.readAsStringSync();
  final result = await Process.run(Platform.resolvedExecutable, [
    'run',
    'bin/migrate.dart',
    dir.path,
    '--only',
    'intents',
    '--no-format',
    ...flags,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return (
    '${result.stdout}',
    file.readAsStringSync() == before ? '' : 'edited',
  );
}

void main() {
  test('a dry run says it would change a file and writes nothing', () async {
    final (out, edited) = await run(['--dry-run']);
    expect(out, contains('would change'));
    expect(out, isNot(contains('migrated')));
    expect(edited, isEmpty);
  });

  test('a real run says it migrated the file and marks the call', () async {
    final (out, edited) = await run([]);
    expect(out, contains('migrated'));
    expect(out, isNot(contains('would change')));
    expect(edited, 'edited');
  });
}
