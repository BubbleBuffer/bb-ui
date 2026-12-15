import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('journey_core.dart reaches no Flutter code', () {
    // The command-line runner imports it on the plain Dart VM, where any
    // flutter or dart:ui import makes the whole tool fail to compile.
    final pending = ['lib/journey_core.dart'];
    final seen = <String>{};
    while (pending.isNotEmpty) {
      final path = pending.removeLast();
      if (!seen.add(path)) continue;
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains('package:flutter')), reason: path);
      expect(source, isNot(contains('dart:ui')), reason: path);
      final imports = RegExp(r"(?:import|export) '([^':]+\.dart)'");
      for (final match in imports.allMatches(source)) {
        final directory = path.substring(0, path.lastIndexOf('/'));
        pending.add('$directory/${match.group(1)}');
      }
    }
    expect(seen.length, greaterThan(1));
  });
}
