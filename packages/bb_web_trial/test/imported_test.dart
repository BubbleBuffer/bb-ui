import 'dart:io';

import 'package:test/test.dart';

import '../tool/imported.dart';

void main() {
  test('only the files a root reaches by its imports are taken', () {
    final dir = Directory.systemTemp.createTempSync('imported');
    addTearDown(() => dir.deleteSync(recursive: true));
    final sources = <String, String>{};
    void write(String path, String source) {
      final file = File('${dir.path}/${path.replaceAll('/', '_')}')
        ..writeAsStringSync(source);
      sources[path] = file.path;
    }

    write(
      'roots.dart',
      "import 'cards/one/card.dart' as i0;\nimport 'package:flutter/widgets.dart';\n",
    );
    write('cards/one/card.dart', "export 'head.dart';\n");
    write('cards/one/head.dart', '');
    write('home.dart', "import 'cards/one/card.dart';\n");
    expect(
      imported(sources, 'roots.dart').keys,
      unorderedEquals([
        'roots.dart',
        'cards/one/card.dart',
        'cards/one/head.dart',
      ]),
    );
  });
}
