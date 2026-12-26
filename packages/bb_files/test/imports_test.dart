import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _packages(String path) => {
  for (final file
      in FileSystemEntity.isFileSync(path)
          ? [File(path)]
          : Directory(path).listSync(recursive: true).whereType<File>())
    if (file.path.endsWith('.dart'))
      for (final m in RegExp(
        r'''['"]((?:dart|package):[^'"/]+)''',
      ).allMatches(file.readAsStringSync()))
        m[1]!,
};

void main() {
  test('only the system half uses dart:io and plugins', () {
    expect(_packages('lib/bb_files.dart'), isEmpty);
    expect(_packages('lib/testing.dart'), {'dart:typed_data'});
    expect(_packages('lib/src/files.dart'), {'dart:typed_data'});
    expect(_packages('lib/src/browser_files.dart'), {
      'dart:async',
      'dart:js_interop',
      'dart:math',
      'dart:typed_data',
      'package:web',
    });
  });

  test('no other package here uses bb_files, nor the other way round', () {
    expect(_packages('lib').where((p) => p.startsWith('package:bb_')), isEmpty);
    for (final other in ['bb_ui', 'bb_app', 'bb_tokens']) {
      final used = _packages('../$other/lib');
      expect(used, isNotEmpty);
      expect(used, isNot(contains('package:bb_files')));
    }
  });
}
