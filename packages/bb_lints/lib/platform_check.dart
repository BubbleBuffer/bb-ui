/// The check behind `dart run bb_lints:platform_check`: code that touches the
/// operating system stays in an app's platform folder.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

/// Packages that bring native code, as far as our apps use or are likely to
/// use them. An app adds its own with a `package <name>` line.
const nativePackages = {
  'app_links',
  'audioplayers',
  'battery_plus',
  'camera',
  'connectivity_plus',
  'desktop_drop',
  'device_info_plus',
  'file_picker',
  'file_selector',
  'flutter_local_notifications',
  'flutter_secure_storage',
  'image_picker',
  'just_audio',
  'launch_at_startup',
  'local_auth',
  'mobile_scanner',
  'package_info_plus',
  'path_provider',
  'permission_handler',
  'sensors_plus',
  'share_plus',
  'shared_preferences',
  'super_clipboard',
  'tray_manager',
  'url_launcher',
  'video_player',
  'webview_flutter',
  'window_manager',
};

const _systemLibraries = {'dart:io', 'dart:ffi'};

final _platformPlace = RegExp(r'^lib/(?:(?:src/)?platform/|main[^/]*\.dart$)');
final _generatedName = RegExp(r'\.(?:g|gr|freezed|pb|pbenum|pbjson)\.dart$');
final _generatedNote = RegExp(
  r'^\s*//.*\b(?:generated|do not (?:edit|modify))\b',
  caseSensitive: false,
);

/// An app's exceptions file: `package <name>` lines that extend
/// [nativePackages], and one `<file> <import>` line per tolerated import.
class PlatformExceptions {
  PlatformExceptions.parse(String text) {
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      line.startsWith('package ')
          ? packages.add(line.substring('package '.length).trim())
          : imports.add(line);
    }
  }

  final packages = <String>{};
  final imports = <String>{};
}

/// `<file> <import>` for each import or export under [app]`/lib` of `dart:io`,
/// `dart:ffi` or a package with native code (the list plus [packages]) outside
/// `lib/platform/`, `lib/src/platform/` and `lib/main*.dart`, sorted.
/// Conditional imports count, generated files do not.
Set<String> platformImports(Directory app, {Set<String> packages = const {}}) {
  final native = {...nativePackages, ...packages};
  bool banned(String uri) =>
      _systemLibraries.contains(uri) ||
      uri.startsWith('package:') &&
          native.contains(uri.substring('package:'.length).split('/').first);

  final found = <String>[];
  final lib = Directory.fromUri(app.uri.resolve('lib/'));
  for (final file in lib.listSync(recursive: true).whereType<File>()) {
    final path = 'lib/${file.uri.path.substring(lib.uri.path.length)}';
    if (!path.endsWith('.dart') ||
        _platformPlace.hasMatch(path) ||
        _generatedName.hasMatch(path)) {
      continue;
    }
    final source = file.readAsStringSync();
    if (source.split('\n').take(3).any(_generatedNote.hasMatch)) continue;
    final unit = parseString(content: source, throwIfDiagnostics: false).unit;
    for (final d in unit.directives.whereType<NamespaceDirective>()) {
      for (final uri in [d.uri, for (final c in d.configurations) c.uri]) {
        final value = uri.stringValue;
        if (value != null && banned(value)) found.add('$path $value');
      }
    }
  }
  return (found..sort()).toSet();
}

const _usage =
    'usage: dart run bb_lints:platform_check <app> [--exceptions <file>] '
    '[--previous <file>] [--update]';

/// Runs the command with [args], writes the findings to [out] and returns the
/// exit code: 0 when clean, 1 on a finding, 64 on a wrong call.
int runPlatformCheck(List<String> args, StringSink out) {
  final rest = [...args];
  final update = rest.remove('--update');
  String? value(String flag) {
    final i = rest.indexOf(flag);
    if (i < 0 || i + 1 >= rest.length) return null;
    final value = rest[i + 1];
    rest.removeRange(i, i + 2);
    return value;
  }

  final named = value('--exceptions');
  final previous = value('--previous');
  if (rest.length != 1 || rest.single.startsWith('-')) {
    out.writeln(_usage);
    return 64;
  }
  final app = Directory(rest.single);
  if (!Directory('${app.path}/lib').existsSync()) {
    out.writeln('no lib folder in ${app.path}');
    return 64;
  }

  final file = File(named ?? '${app.path}/platform-exceptions.txt');
  final isNew = !file.existsSync();
  final text = isNew ? '' : file.readAsStringSync();
  final exceptions = PlatformExceptions.parse(text);
  final found = platformImports(app, packages: exceptions.packages);

  if (update) {
    // The first run writes the list; after that it can only lose lines.
    final kept = isNew
        ? '${found.join('\n')}\n'
        : text
              .split('\n')
              .where(
                (l) => !exceptions.imports.difference(found).contains(l.trim()),
              )
              .join('\n');
    file.writeAsStringSync(kept);
    exceptions.imports.clear();
    exceptions.imports.addAll(PlatformExceptions.parse(kept).imports);
  }

  final problems = [
    for (final i in found.difference(exceptions.imports))
      'no_platform_in_app: $i: move it to lib/platform/ and call that',
    for (final i in exceptions.imports.difference(found))
      'stale exception: $i: remove the line (or run with --update)',
    if (previous != null)
      for (final i in exceptions.imports.difference(
        PlatformExceptions.parse(File(previous).readAsStringSync()).imports,
      ))
        'new exception: $i: the list may only shrink',
  ];
  problems.forEach(out.writeln);
  out.writeln(
    '${problems.length} problems, ${exceptions.imports.length} exceptions left.',
  );
  return problems.isEmpty ? 0 : 1;
}
