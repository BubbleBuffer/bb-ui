// dart run bb_lints:migrate <directory> [--type-scale <expr>] [--import <uri>]
//                                      [--no-import] [--no-format] [--dry-run]
//                                      [--only tokens|intents|imports|controls]
//                                      [--accent-ink old|new]
//
// Applies the mechanical part of the bb_ui 0.8 migration (tokens) to every
// library under <directory>, marks the calls the 0.12 migration (intents)
// leaves to you with a TODO comment, and points imports at the libraries of
// 0.26 (imports), and moves calls to the names of 0.37 (controls); --only runs
// one of them. Then formats the changed files. Run `dart analyze` afterwards:
// the bb_lints rules list what is left to do by hand.

import 'dart:io';

import 'package:bb_lints/migrate.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty || args.contains('-h') || args.contains('--help')) {
    stdout.writeln(
      'usage: dart run bb_lints:migrate <dir> [--type-scale <expr>] '
      '[--import <uri>] [--no-import] [--no-format] [--dry-run] [--only tokens|intents|imports|controls] [--accent-ink old|new]',
    );
    exit(args.isEmpty ? 64 : 0);
  }
  String? value(String flag) {
    final i = args.indexOf(flag);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
  }

  final only = value('--only');
  final options = MigrateOptions(
    typeScale: value('--type-scale') ?? 'TypeScale.pointer',
    import: args.contains('--no-import')
        ? null
        : value('--import') ?? 'package:bb_ui/bb_ui.dart',
    dryRun: args.contains('--dry-run'),
    tokens: only == null || only == 'tokens',
    intents: only == null || only == 'intents',
    imports: only == null || only == 'imports',
    controls: only == null || only == 'controls',
    accentInk: switch (value('--accent-ink')) {
      'old' => AccentNames.old,
      'new' => AccentNames.current,
      _ => null,
    },
    report: stdout.writeln,
  );
  final changed = await migrate(args.first, options);
  // A dry run writes nothing, so it must not say it did.
  final verb = options.dryRun ? 'would change' : 'migrated';
  for (final path in changed) {
    stdout.writeln('$verb $path');
  }
  // A repository that is not dart-formatted keeps its own layout.
  if (changed.isNotEmpty && !options.dryRun && !args.contains('--no-format')) {
    await Process.run('dart', ['format', ...changed], runInShell: true);
  }
  stdout.writeln(
    options.dryRun
        ? '${changed.length} files would change.'
        : '${changed.length} files changed.',
  );
}
