import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `file: uri` for every import and export below [dir].
Iterable<String> _uris(String dir) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .expand(
          (f) =>
              RegExp(r'''^(?:import|export)\s+['"]([^'"]+)''', multiLine: true)
                  .allMatches(f.readAsStringSync())
                  .map((m) => '${f.uri.pathSegments.last}: ${m[1]}'),
        );

void main() {
  test('bb_app stays pure Dart, apart from the error hooks', () {
    expect(
      _uris('lib')
          .where((u) => RegExp(': (dart|package):').hasMatch(u))
          .toSet(),
      {
        'log_buffer.dart: dart:collection',
        'shake.dart: dart:math',
        'error_hooks.dart: package:flutter/foundation.dart',
      },
    );
    // Nothing pulls the Flutter entry into the pure one.
    expect(_uris('lib').where((u) => u.contains(' error_hooks')), isEmpty);
  });

  test('bb_ui does not use bb_app', () {
    final uris = _uris('../bb_ui/lib');
    expect(uris, isNotEmpty);
    expect(uris.where((u) => u.contains('package:bb_app/')), isEmpty);
  });
}
