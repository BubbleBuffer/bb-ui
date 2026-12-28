// What an app carries without asking for it. An app's build holds the libraries
// its imports reach, so the main import must not reach the optional parts.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(
  r'''^(?:import|export|part) '([^']+)''',
  multiLine: true,
);

/// The files under `lib/` that [file] names in its directives.
Iterable<String> _named(String file) sync* {
  final text = File('lib/$file').readAsStringSync();
  for (final match in _directive.allMatches(text)) {
    final uri = Uri.parse(match[1]!);
    if (uri.scheme == 'package' && uri.pathSegments.first == 'bb_ui') {
      yield uri.pathSegments.skip(1).join('/');
    } else if (uri.scheme.isEmpty) {
      yield Uri.parse(file).resolveUri(uri).path;
    }
  }
}

/// The files under `lib/` that [entry] reaches.
Set<String> _reach(String entry) {
  final seen = <String>{};
  final todo = [entry];
  while (todo.isNotEmpty) {
    final file = todo.removeLast();
    if (seen.add(file)) todo.addAll(_named(file));
  }
  return seen;
}

void main() {
  for (final (entry, kept) in [
    (
      'bb_ui.dart',
      [
        'chat/',
        'chat_model/',
        'code/',
        'graph/',
        'surface/',
        'dialogs/feedback_sheet.dart',
        'motion/motion_art.dart',
        'motion/motion_json.dart',
      ],
    ),
    (
      'buttons/buttons.dart',
      ['search/', 'canvas/', 'editor/', 'devices/', 'chat/', 'surface/'],
    ),
    // Chats and pages take colours, and the app says for which languages.
    ('chat.dart', ['code/languages/', 'code/code_view.dart']),
    ('surface.dart', ['code/languages/', 'code/code_view.dart']),
    (
      'code.dart',
      [
        'code/languages/',
        'code/code_editor.dart',
        'devices/',
        'chat/',
        'chat_model/',
        'surface/',
      ],
    ),
    (
      'code_editor.dart',
      ['code/languages/', 'chat/', 'chat_model/', 'surface/'],
    ),
  ]) {
    test('$entry does not reach ${kept.join(', ')}', () {
      final files = _reach(entry);
      expect(files.length, greaterThan(5));
      expect(files.where((f) => kept.any(f.startsWith)), isEmpty);
    });
  }

  test('no import circle spans two folders', () {
    String folder(String file) => file.substring(0, file.lastIndexOf('/') + 1);
    final reach = {
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          entity.path.replaceAll(r'\', '/').substring('lib/'.length):
              <String>{},
    };
    for (final file in reach.keys) {
      reach[file]!.addAll(_reach(file));
    }
    expect([
      for (final MapEntry(key: a, value: files) in reach.entries)
        for (final b in files)
          if (a.compareTo(b) < 0 && folder(a) != folder(b))
            if (reach[b]!.contains(a)) '$a <-> $b',
    ], isEmpty);
  });

  for (final entry in ['chat_model.dart', 'surface_model.dart']) {
    test('$entry is plain Dart', () {
      final flutter = [
        for (final file in _reach(entry))
          if (RegExp(
            "^(?:import|export) '(?:package:flutter|dart:ui)",
            multiLine: true,
          ).hasMatch(File('lib/$file').readAsStringSync()))
            file,
      ];
      expect(flutter, isEmpty);
    });
  }

  test('only surfaces, which name icons in data, bring every icon', () {
    final all = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            RegExp(r'\bIco\.values\b|<Ico, ').hasMatch(file.readAsStringSync()))
          file.path.replaceAll(r'\', '/'),
    ];
    expect(all, ['lib/surface/surface_view.dart']);
  });
}
